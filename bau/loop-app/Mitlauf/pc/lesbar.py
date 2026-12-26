"""Räumt die Datendatei auf, bevor app_daten.py sie liest: Ein kaputtes Feld kostet höchstens den Eintrag, in dem es steht, nie die ganze Datei.

Geraten wird nie. Was nicht sicher lesbar ist, fällt weg und wird genannt: oben in bericht.html mit Zeit und Feld, auf den Blättern fürs Diabetesteam kurz. Eine gesunde Datei geht unverändert durch.
Ganz abgelehnt wird nur, was sich nicht lesen lässt: kein JSON, ein anderes Format, keine Liste der Einträge, keine Sensorwerte, oder die Basalrate steht nirgends richtig."""
from __future__ import annotations

import json
import math
import re
from collections import Counter
from dataclasses import dataclass
from datetime import date, datetime, timedelta

import app_daten as ad
from einlesen import EinleseFehler

FRUEHESTES, SPAETESTES = 2000, 2100          # Jahre. Alles andere ist kaputt, und mit dem Jahr 1 kann niemand rechnen
DANEBEN = timedelta(minutes=5)               # so weit darf ein Zuckerwert nach `erstellt` liegen
EINZELNE = 12                                # liegen mehr Zuckerwerte danach, stimmt nicht der Zucker, sondern `erstellt`
VORHER, LANGE = timedelta(days=30), timedelta(days=400)
GRENZEN = {"Basalrate": (0, 30), "Kohlenhydrate zu Insulin": (.1, 1000), "Korrekturfaktor": (1, 2000), "Korrekturbereich": (40, 400), "Sicherheitsgrenze": (40, 400), "Maximaler Bolus": (0, 1000), "Maximale Basalrate": (0, 1000)}
ERSATZ = {"Kohlenhydrate zu Insulin": [["00:00", 10]], "Korrekturfaktor": [["00:00", 50]], "Korrekturbereich": [["00:00", 100, 110]], "Sicherheitsgrenze": [["00:00", 75]], "Maximaler Bolus": [["00:00", 10]], "Maximale Basalrate": [["00:00", 2]],
          "Automatik": [["00:00", False]], "Abgabeart": [["00:00", "basal"]], "Vor dem Essen": [], "Voreinstellungen": []}      # nur damit gerechnet werden kann. Gezeigt wird „nicht lesbar“, und nachgerechnet wird damit nichts
IRGENDEINER = "ein Wert"                     # der Name selbst ist nicht lesbar
MEHRZAHL = {"Eintrag": "Einträge", "Pumpenänderung": "Pumpenänderungen", "Umstand": "Umstände", "Störung": "Störungen", "besonderer Tag": "besondere Tage", "Zuckerwert": "Zuckerwerte"}


@dataclass
class Fund:
    """Etwas, das nicht lesbar ist."""
    art: str                                 # Eintrag, Pumpenänderung, Umstand, Störung, besonderer Tag, Zuckerwert, oder der Name eines Werts
    warum: str
    ab: datetime | None = None               # Weltzeit, None heißt: Niemand weiß, wann
    bis: datetime | None = None              # None: offen
    ort: datetime | None = None              # Ortszeit, zum Anzeigen
    weg: bool = True                         # ganz weggelassen, sonst nur ein Teil davon
    dosis: bool = False                      # Insulin oder Essen fehlt: Vergleiche in der Nähe zählen nicht
    rechnung: bool = False                   # der PC weiß nicht, womit Loop rechnete: Er rechnet nicht nach
    nachlauf: bool = True                    # das gilt auch noch 16 Stunden danach
    id: str | None = None

    @property
    def wann(self):
        return f"vom {self.ort:%d.%m. %H:%M}" if self.ort else "ohne lesbare Zeit"

    def trifft(self, von, bis) -> bool:
        """`von` bis `bis`: diese Zeit, in Weltzeit."""
        return self.ab is None or self.ab <= bis and (self.bis or datetime.max) >= von


# --- Kleine Prüfungen, die nie abstürzen ------------------------------------------
def _zeit(t):
    if not isinstance(t, str):
        return None
    try:
        z = ad._zeit(t, "")
    except (EinleseFehler, ValueError, TypeError, OverflowError):
        return None
    return z if FRUEHESTES < z.year < SPAETESTES else None


_welt = lambda z: z and ad._welt(z)
_ist_zahl = lambda v, von, bis: isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) and von <= v <= bis
_kennung = lambda v: isinstance(v, str) and v != "" or isinstance(v, int) and not isinstance(v, bool)


def _was(x, feld) -> str:
    """„dosis“ fehlt, ist leer oder stimmt nicht."""
    return f"„{feld}“ " + ("fehlt" if feld not in x else "ist leer" if x[feld] is None else "stimmt nicht")


def _pruefe(x, **regeln) -> list:
    """Je Feld eine Regel, die True gibt, wenn es stimmt. Ein fehlendes Feld stimmt nie."""
    return [_was(x, k) for k, regel in regeln.items() if k not in x or not regel(x[k])]


leer_oder = lambda regel: lambda v: v is None or bool(regel(v))
zeit_ok = lambda t: _zeit(t) is not None
zahl_ok = lambda von, bis: lambda v: _ist_zahl(v, von, bis)


# --- Einträge ------------------------------------------------------------------
def _verzoegert(v) -> bool:
    if not isinstance(v, dict) or not _ist_zahl(v.get("spaeter"), 0, 100) or not _ist_zahl(v.get("dauer_h"), 0, 24) or not leer_oder(zeit_ok)(v.get("abgebrochen")):
        return False
    g = v.get("geplant")
    return g is None or isinstance(g, dict) and _ist_zahl(g.get("dosis"), 0, 100) and _ist_zahl(g.get("spaeter"), 0, 100) and _ist_zahl(g.get("dauer_h"), 0, 24)


def _stand(s, zwei) -> list:
    """Warum Dosis und Essen eines Eintrags oder eines früheren Stands nicht sicher lesbar sind."""
    if not isinstance(s, dict):
        return ["da steht kein Eintrag"]
    art = s.get("art")
    if art not in ("mahlzeit", "korrektur", "nur_essen"):
        return [_was(s, "art")]
    isst, spritzt, regeln = art != "korrektur", art != "nur_essen", {"zeit": zeit_ok}
    if isst:
        regeln |= {"gramm": zahl_ok(.1, 250), "essen_zeit": zeit_ok} | ({"dauer_min": zahl_ok(30, 480)} if zwei else {"tempo": lambda v: isinstance(v, str) and v in ad.TEMPO})
    if spritzt:
        regeln |= {"dosis": zahl_ok(0 if zwei else .01, 100), "womit": lambda v: v in ("pumpe", "pen")} | ({} if zwei else {"verzoegert": leer_oder(_verzoegert)})
    warum = _pruefe(s, **regeln)
    if warum:
        return warum
    if spritzt and not zwei and s["verzoegert"] and s["verzoegert"]["spaeter"] > s["dosis"]:
        return ["„verzoegert“ ist mehr als die Dosis"]
    if not isst and _ist_zahl(s.get("gramm"), .1, math.inf) or not spritzt and _ist_zahl(s.get("dosis"), .001, math.inf):
        return ["„art“ passt nicht zu Dosis und Gramm"]
    if isst and abs(_zeit(s["essen_zeit"]) - _zeit(s["zeit"])) > timedelta(days=1):
        return ["Essen und Dosis liegen über einen Tag auseinander"]
    return []


def _vorschlag(l, zwei) -> bool:
    """Ist Loops Vorschlag lesbar?"""
    if not isinstance(l, dict) or not _ist_zahl(l.get("ie"), 0, 30) or not zeit_ok(l.get("berechnet")) or "null_grund" not in l:
        return False
    grund, finger = l["null_grund"], l.get("fingertest")
    return ((grund is not None) == (l["ie"] == 0) and (grund is None or isinstance(grund, str) and grund in ad.NULL) and (l.get("zucker_zeit") is None or zeit_ok(l["zucker_zeit"]) and _zeit(l["zucker_zeit"]) <= _zeit(l["berechnet"]) + DANEBEN) and l.get("begrenzt") in (None, True, False)
            and leer_oder(zahl_ok(0, 100))(l.get("ie_genau")) and leer_oder(zahl_ok(10, 700))(l.get("zucker")) and all(leer_oder(zahl_ok(-1000, 1000))(l.get(n)) for n in ("insulin_aktiv", "essen_aktiv"))
            and (finger is None or isinstance(finger, list) and len(finger) == 2 and zeit_ok(finger[0]) and _ist_zahl(finger[1], 10, 700)))


def _irgendwann(x, *felder):
    """Eine Zeit, unter der man den Eintrag wiederfindet, auch wenn die richtige kaputt ist."""
    return next((z for f in felder for z in [_zeit(x.get(f))] if z), None) if isinstance(x, dict) else None


def _eintrag(e, nummer, zwei, rahmen, ab, spaetestens):
    """(aufgeräumter Eintrag oder None, Funde)"""
    ort = _irgendwann(e, "zeit", "essen_zeit", "eingabe")
    if ort is None and isinstance(e, dict):
        ort = _irgendwann(e.get("loop"), "berechnet")
    name = str(e["id"]) if isinstance(e, dict) and _kennung(e.get("id")) else None
    fund = lambda warum, **mehr: Fund("Eintrag", warum, _welt(ort), _welt(ort), ort and ort.replace(tzinfo=None), id=name, **mehr)
    warum = _stand(e, zwei) or _pruefe(e, geloescht=leer_oder(zeit_ok), **({"automatisch": lambda v: isinstance(v, bool)} if zwei else {}))
    if isinstance(e, dict) and zeit_ok(e.get("zeit")) and not e.get("geloescht"):
        warum = rahmen(_zeit(e["zeit"])) or warum                              # stimmt die Zeit nicht, ist das der Grund, nicht was daraus folgt
    if warum:
        return None, [fund(", ".join(warum), dosis=True, rechnung=True)]
    neu, teile, ungenau, ohne_loop = dict(e), [], False, False
    vorschlag = lambda l: _vorschlag(l, zwei) and ab <= _zeit(l["berechnet"]) <= spaetestens      # vor dem Test rechnete Loop noch nichts
    if name is None:                                                           # die Kennung sagt nichts über den Inhalt
        neu["id"] = f"ohne Kennung {nummer}"; teile.append(_was(e, "id"))
    bis_jetzt = lambda t: zeit_ok(t) and _zeit(t) <= spaetestens               # was nach dem Erstellen steht, kann nicht stimmen
    if not bis_jetzt(e.get("eingabe")):
        neu["eingabe"], ungenau = e["zeit"], True; teile.append(_was(e, "eingabe"))
    gut = isinstance(e.get("frueher"), list) and all(isinstance(f, dict) and bis_jetzt(f.get("bis")) and not _stand(f.get("stand"), zwei) for f in e["frueher"])
    frueher = sorted(e["frueher"], key=lambda f: _zeit(f["bis"])) if gut else []      # die App hängt einen älteren Stand manchmal erst später an. Bei gleichem `bis` gilt die Reihenfolge der Datei
    if not gut or frueher and bis_jetzt(e.get("eingabe")) and _zeit(frueher[0]["bis"]) < _zeit(e["eingabe"]):      # geändert, bevor sie ihn eintrug, gibt es nicht
        neu["frueher"], ungenau = [], True; teile.append("frühere Stände")
    elif any(f["stand"].get("loop") is not None and not vorschlag(f["stand"]["loop"]) for f in frueher):
        neu["frueher"] = [f | {"stand": f["stand"] | ({} if f["stand"].get("loop") is None or vorschlag(f["stand"]["loop"]) else {"loop": None})} for f in frueher]; teile.append("Loops Vorschlag in einem früheren Stand")
    else:
        neu["frueher"] = frueher
    if not isinstance(e.get("bewertungen"), list) or any(not isinstance(b, dict) or not zeit_ok(b.get("zeit")) or "note" not in b or not (b["note"] is None or isinstance(b["note"], str) and b["note"] in ad.NOTEN) for b in e["bewertungen"]):
        neu["bewertungen"] = []; teile.append("Bewertung")
    if not isinstance(e.get("gegen_unterzucker"), bool) and "gegen_unterzucker" in e:
        neu["gegen_unterzucker"] = False; teile.append(_was(e, "gegen_unterzucker"))
    if zwei and not leer_oder(_kennung)(e.get("zu")):
        neu["zu"] = None; teile.append(_was(e, "zu"))
    if zwei and not leer_oder(zahl_ok(0, 100))(e.get("bestellt")):
        neu["bestellt"], ohne_loop = None, True; teile.append(_was(e, "bestellt"))
    woerter = ad.OHNE_2 if zwei else ad.OHNE
    if "loop" not in e or e["loop"] is not None and not vorschlag(e["loop"]):
        ohne_loop = True; teile.append("Loops Vorschlag")
    elif e["loop"] is None and not (zwei and e["automatisch"]) and (zwei or e["art"] != "nur_essen") and not (isinstance(e.get("ohne_vergleich"), str) and e["ohne_vergleich"] in woerter and e["ohne_vergleich"] != "unlesbar"):
        ohne_loop = True; teile.append(_was(e, "ohne_vergleich"))
    if "ohne_vergleich" not in e and not ohne_loop:
        neu["ohne_vergleich"] = None; teile.append(_was(e, "ohne_vergleich"))
    if ohne_loop:
        neu["loop"], neu["ohne_vergleich"] = None, "unlesbar"
    return neu, [fund(", ".join(teile), weg=False, rechnung=ungenau)] if teile else []


# --- Pumpe ---------------------------------------------------------------------
def _pumpe(p, nummer, zwei, rahmen, ab, spaetestens):
    ort, ende = _irgendwann(p, "beginn", "eingabe", "ende", "geplant"), _irgendwann(p, "ende", "geplant")
    if not isinstance(p, dict):
        warum = ["da steht keine Pumpenänderung"]
    elif p.get("art") not in ("pausiert", "weniger", "mehr", *(["gleich"] if zwei else [])):
        warum = [_was(p, "art")]
    else:
        steht = p["art"] == "pausiert"
        warum = _pruefe(p, beginn=zeit_ok, ende=leer_oder(zeit_ok), geloescht=leer_oder(zeit_ok), **({} if steht else {"rate": leer_oder(zahl_ok(0, 30)), "prozent": leer_oder(zahl_ok(0, 100))}), **({"automatisch": lambda v: isinstance(v, bool)} if zwei and not steht else {}))
        if not warum and not steht:
            if (p["rate"] is None) == (p["prozent"] is None):
                warum = ["rate und prozent, genau eines davon muss da sein"]
            elif p["ende"] is None and not zeit_ok(p.get("geplant")):
                warum = ["weder „ende“ noch „geplant“ ist lesbar"]
        if not warum and ende and p["ende"] is not None and ende < _zeit(p["beginn"]):
            warum = ["das Ende liegt vor dem Beginn"]
        warum = warum or not p["geloescht"] and rahmen(_zeit(p["beginn"])) or []
    kennung = str(p["id"]) if isinstance(p, dict) and _kennung(p.get("id")) else None
    fund = lambda warum, bis, **mehr: Fund("Pumpenänderung", warum, _welt(ort), _welt(bis), ort and ort.replace(tzinfo=None), id=kennung, **mehr)
    if warum:
        return None, [fund(", ".join(warum), max(ort, ende) if ort and ende else ort, dosis=True, rechnung=True)]
    neu, funde, teile = dict(p), [], []
    if kennung is None:
        neu["id"] = f"ohne Kennung {nummer}"; teile.append(_was(p, "id"))
    if p["art"] != "pausiert" and (not zeit_ok(p.get("geplant")) or _zeit(p["geplant"]) < _zeit(p["beginn"])):      # Loop kannte das geplante Ende, der PC nicht. Solange sie lief, rechnet er nicht nach
        neu["geplant"] = None; funde.append(fund(_was(p, "geplant"), ende, weg=False, rechnung=True, nachlauf=False))
    if p["art"] == "pausiert" and ("geplant" not in p or not leer_oder(zeit_ok)(p["geplant"])):
        neu["geplant"] = None; teile.append(_was(p, "geplant"))
    for feld in ("eingabe", "ende_eingabe"):
        if feld in p and not (p[feld] is None or zeit_ok(p[feld]) and _zeit(p[feld]) <= spaetestens) or feld == "eingabe" and feld not in p:
            neu[feld] = None; funde.append(fund(_was(p, feld), ende, weg=False, rechnung=True))
    if p["art"] == "pausiert":
        neu |= {n: None for n in ("rate", "prozent") if n not in p or not leer_oder(zahl_ok(0, 100))(p[n])}
        teile += [_was(p, n) for n in ("rate", "prozent") if n not in p or not leer_oder(zahl_ok(0, 100))(p[n])]
    if zwei and not leer_oder(zahl_ok(0, 200))(p.get("abgegeben")):
        neu["abgegeben"] = None; teile.append(_was(p, "abgegeben"))
    return neu, funde + ([fund(", ".join(teile), ende, weg=False)] if teile else [])


# --- Werte ---------------------------------------------------------------------
def _zeilen_ok(name, zeilen) -> bool:
    """Was app_daten noch durchlässt, womit aber niemand rechnen kann, zum Beispiel 0 Gramm je IE."""
    if name == "Voreinstellungen":
        return all(_kennung(z["kennung"]) and (z["von"] is None) == (z["bis"] is None) for z in zeilen)
    if name not in GRENZEN:                                                    # Automatik, Abgabeart, Vor dem Essen: ein Wert für den ganzen Tag
        return all(z[0] == "00:00" for z in zeilen)
    von, bis = GRENZEN[name]
    return all(_ist_zahl(v, von, bis) for z in zeilen for v in z[1:]) and (name != "Korrekturbereich" or all(z[1] <= z[2] for z in zeilen))


IRGENDEINE = "2027-01-01T00:00:00+01:00"


def _wert(w, zwei) -> str:
    """Warum Name und Zeilen nicht lesbar sind, sonst leer."""
    warum = _pruefe(w, name=lambda n: isinstance(n, str) and n in (ad.WERTE_2 if zwei else ad.WERTE), zeilen=lambda z: isinstance(z, list))
    if warum:
        return ", ".join(warum)
    try:
        ad._wert(w | {"ab": IRGENDEINE, "eingabe": IRGENDEINE}, "", *([True] if zwei else []))
    except Exception:
        return "die Zeilen stimmen nicht"
    return "" if _zeilen_ok(w["name"], w["zeilen"]) else "die Zahlen können nicht stimmen"


def _gilt_ab(liste, inhalt, art, funde, namen, spaetestens):
    """Werte, Insulin und Uhr: Es gilt der letzte lesbare. Ab dem kaputten weiß der PC bis zum nächsten nicht, womit Loop rechnete. Fehlt nur die Zeit, der Wert selbst ist aber lesbar, zählt er."""
    aus, kaputt, ohne_ab = [], [], []
    heisst = lambda x: art or (x["name"] if isinstance(x, dict) and isinstance(x.get("name"), str) and x["name"] in namen else IRGENDEINER)
    for x in liste:
        grund = inhalt(x) if isinstance(x, dict) else "da steht nichts Lesbares"
        if grund: kaputt.append((x, grund, True))
        elif not zeit_ok(x.get("ab")): ohne_ab.append(x)
        elif not zeit_ok(x.get("eingabe")) or _zeit(x["eingabe"]) > spaetestens: aus.append(x | {"eingabe": x["ab"]}); kaputt.append((x, _was(x, "eingabe"), False))
        else: aus.append(x)
    da = {heisst(x) for x in aus}
    for x in ohne_ab:                                                          # seit wann er gilt, weiß niemand. Gibt es nur diesen, galt er
        einziger = heisst(x) not in da and sum(heisst(y) == heisst(x) for y in ohne_ab) == 1 and zeit_ok(x.get("eingabe"))
        aus += [x | {"ab": x["eingabe"]}] if einziger else []
        kaputt.append((x if not einziger else {}, _was(x, "ab"), not einziger, heisst(x)))
    for x, grund, weg, *name in kaputt:
        ort, name = _irgendwann(x, "ab", "eingabe"), name[0] if name else heisst(x)
        danach = min((_welt(_zeit(y["ab"])) for y in aus if ort and heisst(y) == name and _zeit(y["ab"]) > ort), default=None)
        funde.append(Fund(name, grund, _welt(ort), danach, ort and ort.replace(tzinfo=None), weg=weg, rechnung=True))
    return aus


# --- Der Kopf --------------------------------------------------------------------
def _kopf(d, zucker, zwei, saetze):
    """Zeiten und Angaben über die ganze Datei. Was fehlt, steht meist auch in den Daten."""
    if not isinstance(d.get("app"), dict):
        d["app"] = {}; saetze.append("Das Feld „app“ ist nicht lesbar. Welche Fassung der App die Datei schrieb, weiß niemand.")
    schlecht = [k for k, v in d["app"].items() if not (v is None or isinstance(v, (str, int, float)))]
    if schlecht:
        d["app"] = {k: v for k, v in d["app"].items() if k not in schlecht}; saetze.append("Unter „app“ ist nicht lesbar: " + ", ".join(sorted(schlecht)) + ".")
    if d.get("einheit") not in ("mmol/L", "mg/dL"):
        d["einheit"] = "mg/dL"; saetze.append("Die Einheit ist nicht lesbar. In der Datei steht der Zucker immer in mg/dL, so zeigt ihn auch der Bericht.")
    erster, letzter = zucker[0], zucker[-1]
    ende = _zeit(d.get("erstellt"))
    if ende is None or sum(z > ende + DANEBEN for z in zucker) > EINZELNE or ende > letzter + LANGE:
        d["erstellt"], ende = letzter.isoformat(timespec="milliseconds"), letzter
        saetze.append(f"Wann die Datei erstellt wurde, ist nicht lesbar. Gerechnet wird bis zum letzten Zuckerwert, {letzter:%d.%m. %H:%M}.")
    beginn = _zeit(d.get("test_beginn"))
    if beginn is None or beginn > ende or beginn < erster - LANGE:
        d["test_beginn"], beginn = erster.isoformat(timespec="milliseconds"), erster
        saetze.append(f"Der Testbeginn ist nicht lesbar. Gerechnet wird ab dem ersten Zuckerwert, {erster:%d.%m. %H:%M}.")
    if zwei:
        tag = lambda t: _datum(d.get(t))
        if not tag("von") or not tag("bis") or not tag("von") <= tag("bis") < ende.date() or tag("bis") - tag("von") > LANGE:
            von, bis = beginn.date() + timedelta(days=beginn.time() != datetime.min.time()), ende.date() - timedelta(days=1)
            if von > bis:
                raise EinleseFehler("Datendatei: „von“ und „bis“ sind nicht lesbar, und es ist kein ganzer Tag da.")
            d["von"], d["bis"] = von.isoformat(), bis.isoformat()
            saetze.append(f"Der gewählte Zeitraum ist nicht lesbar. Gezeigt wird alles, was in der Datei steht, {von:%d.%m.} bis {bis:%d.%m.}")
        if not isinstance(d.get("umstaende_dabei"), bool):
            d["umstaende_dabei"] = False; saetze.append("Ob sie die Umstände mitgeben wollte, ist nicht lesbar. Sie gelten als nicht mitgegeben.")
    return beginn, ende


def _datum(t):
    try:
        tag = date.fromisoformat(t) if isinstance(t, str) and len(t) == 10 else None
    except ValueError:
        return None
    return tag if tag and FRUEHESTES < tag.year < SPAETESTES else None


# --- Alles zusammen ----------------------------------------------------------------
def raeume_auf(d) -> tuple:
    """(Datei, Funde, Sätze für oben im Bericht, Namen der Werte, die nirgends lesbar sind). `d` ist das gelesene JSON mit bekanntem Format."""
    zwei, funde, saetze = d["format"] == 2, [], []
    neu = {k: v for k, v in d.items()}
    for name in ("eintraege", "zucker", "werte"):
        if not isinstance(d.get(name), list):
            raise EinleseFehler(f"Datendatei: „{name}“ {'fehlt' if name not in d else 'ist keine Liste'}. Ohne das lässt sich kein Bericht machen.")
    andere = ["pumpe", "insulin", "pumpenuhr", "tage"] + (["durchgaenge", "umstaende", "stoerungen"] if zwei else [n for n in ad.NEUE_LISTEN if n in d])
    fehlt = [n for n in andere if not isinstance(d.get(n), list)]
    if fehlt:
        neu |= {n: [] for n in fehlt}
        saetze.append("Diese Listen sind nicht lesbar und fehlen im Bericht: " + ", ".join(fehlt) + ".")
        funde += [Fund({"pumpe": "Pumpenänderung", "stoerungen": "Störung", "umstaende": "Umstand", "tage": "besonderer Tag"}[n], "die ganze Liste", dosis=n in ("pumpe", "stoerungen"), rechnung=n in ("pumpe", "stoerungen")) for n in fehlt if n in ("pumpe", "stoerungen", "umstaende", "tage")]
    # Zucker
    zeile = lambda z: _zeit(z[0]) if isinstance(z, list) and len(z) == 3 and z[2] in ("s", "k", "f", "tief", "hoch") and _ist_zahl(z[1], 10, 700) else None
    zeiten = [zeile(z) for z in d["zucker"]]
    sensor = sorted(t for t, z in zip(zeiten, d["zucker"]) if t and z[2] != "f")
    if not sensor:
        raise EinleseFehler("In der Datendatei stehen keine Sensorwerte.")
    beginn, ende = _kopf(neu, sensor, zwei, saetze)
    gut = [t is not None and beginn - LANGE < t <= ende + DANEBEN for t in zeiten]
    if not any(g and z[2] != "f" for g, z in zip(gut, d["zucker"])):
        raise EinleseFehler("In der Datendatei stehen keine Sensorwerte.")
    if not all(gut):
        neu["zucker"] = [z for g, z in zip(gut, d["zucker"]) if g]
        for i, ok in enumerate(gut):
            if not ok:                                                         # die Liste steht nach Zeit, also lag er zwischen den Nachbarn
                davor, danach = next((zeiten[j] for j in range(i - 1, -1, -1) if gut[j]), None), next((zeiten[j] for j in range(i + 1, len(gut)) if gut[j]), None)
                von, bis = (davor or danach, danach or davor) if not (davor and danach) or davor <= danach else (None, None)
                funde.append(Fund("Zuckerwert", "", _welt(von), _welt(bis), von and von.replace(tzinfo=None), rechnung=True))
    spaetestens = ende + timedelta(minutes=1)
    rahmen = lambda t: ["liegt nach dem Erstellen der Datei, stimmt die Uhr am iPhone?"] if t > spaetestens else ["liegt lange vor dem Testbeginn"] if t < beginn - VORHER else []
    # Einträge und Pumpe
    for liste, lies, art in (("eintraege", _eintrag, "Eintrag"), ("pumpe", _pumpe, "Pumpenänderung")):
        aus, roh, gleich = [], neu[liste], Counter(str(x["id"]) for x in neu[liste] if isinstance(x, dict) and _kennung(x.get("id")))
        for i, x in enumerate(roh, 1):
            kennung = str(x["id"]) if isinstance(x, dict) and _kennung(x.get("id")) else None
            if gleich.get(kennung, 0) > 1:                                    # dieselbe Kennung mehrmals: Steht überall dasselbe, zählt es einmal. Sonst weiß niemand, was stimmt
                alle = [y for y in roh if isinstance(y, dict) and _kennung(y.get("id")) and str(y["id"]) == kennung]
                if any(y != x for y in alle):
                    ort = _irgendwann(x, "zeit", "beginn", "eingabe")
                    funde.append(Fund(art, "dieselbe Kennung steht mehrmals mit Verschiedenem da", _welt(ort), _welt(ort), ort and ort.replace(tzinfo=None), dosis=True, rechnung=True, id=kennung)); continue
                if any(y is x for y in alle[1:]):
                    funde.append(Fund(art, "steht mehrmals gleich da und zählt einmal", weg=False, ab=datetime.min, bis=datetime.min, ort=(o := _irgendwann(x, "zeit", "beginn")) and o.replace(tzinfo=None), id=kennung)); continue
            geputzt, dazu = lies(x, i, zwei, rahmen, beginn - DANEBEN, spaetestens)
            funde += dazu
            if geputzt is not None:
                aus.append(geputzt)
        neu[liste] = aus
    # Werte, Insulin, Uhr der Pumpe
    namen, nirgends = ad.WERTE_2 if zwei else ad.WERTE, set()
    werte = _gilt_ab(d["werte"], lambda w: _wert(w, zwei), "", funde, namen, spaetestens)
    start = neu["test_beginn"]
    for name in sorted(namen - {w["name"] for w in werte}):
        if name == "Basalrate":
            grund = next((f.warum for f in funde if f.art in (name, IRGENDEINER)), "sie fehlt")
            raise EinleseFehler(f"In der Datendatei ist die Basalrate nirgends lesbar ({grund}). Ohne sie lässt sich kein Insulin rechnen. Alles andere steht weiter in der Datei.")
        nirgends.add(name); funde += [] if any(f.art == name for f in funde) else [Fund(name, "steht nirgends in der Datei", rechnung=True)]
        werte.append({"name": name, "ab": start, "eingabe": start, "zeilen": ERSATZ[name], **({"stand": ""} if zwei else {})})
    insulin = _gilt_ab(neu["insulin"], lambda i: ", ".join(_pruefe(i, name=lambda n: isinstance(n, str) and n in ad.INSULIN)), "Insulin", funde, (), spaetestens)
    uhr = _gilt_ab(neu["pumpenuhr"], lambda u: ", ".join(_pruefe(u, abstand=zahl_ok(-1560, 1560))), "Uhr", funde, (), spaetestens)
    if not insulin:
        nirgends.add("Insulin"); insulin = [{"name": "Lyumjev", "ab": start, "eingabe": start}]
        funde += [] if any(f.art == "Insulin" for f in funde) else [Fund("Insulin", "steht nirgends in der Datei", rechnung=True)]
    if not uhr:                                                                # bis das geklärt ist, gilt die Uhr vom iPhone
        nirgends.add("Uhr"); uhr = [{"abstand": sensor[0].utcoffset().total_seconds() / 60, "ab": start, "eingabe": start}]
        funde += [] if any(f.art == "Uhr" for f in funde) else [Fund("Uhr", "steht nirgends in der Datei", rechnung=True)]
    anfang, erste = max(beginn, sensor[0]), {}                                  # ab hier muss jeder Wert dastehen, auch wenn er schon viel länger gilt
    for name, x in [(w["name"], w) for w in werte] + [("Insulin", i) for i in insulin] + [("Uhr", u) for u in uhr]:
        erste[name] = min(_zeit(x["ab"]), erste.get(name, ende + LANGE))
    for name, ab in erste.items():                                             # sonst zählte der erste Wert auch für die Zeit davor
        if ab > anfang + timedelta(days=1) and name not in nirgends and not any(f.art == name and (f.ab is None or f.ab < _welt(ab)) for f in funde):
            funde.append(Fund(name, "am Anfang steht keiner da", _welt(anfang), _welt(ab), anfang.replace(tzinfo=None), rechnung=True))
    for name, liste in (("werte", werte), ("insulin", insulin), ("pumpenuhr", uhr)):
        neu[name] = liste
    # Was an keiner Rechnung etwas ändert
    def einfach(liste, art, warum, **mehr):
        aus = []
        for x in neu.get(liste) or []:
            grund = warum(x) if isinstance(x, dict) else ["da steht nichts Lesbares"]
            if grund:
                ort = _irgendwann(x, "beginn", "eingabe"); funde.append(Fund(art, ", ".join(grund), _welt(ort), _welt(_irgendwann(x, "ende")) or _welt(ort), ort and ort.replace(tzinfo=None), id=str(x["id"]) if isinstance(x, dict) and _kennung(x.get("id")) else None, **mehr))
            else:
                aus.append(x if _kennung(x.get("id")) or liste == "tage" else x | {"id": f"ohne Kennung {len(aus)}"})
        if liste in neu:
            neu[liste] = aus
    wort = lambda v: isinstance(v, str) and v != ""
    einfach("umstaende", "Umstand", lambda u: _pruefe(u, art=wort, beginn=zeit_ok) + [_was(u, n) for n in ("ende", "geloescht") if not leer_oder(zeit_ok)(u.get(n))])
    einfach("stoerungen", "Störung", lambda s: _pruefe(s, art=wort, beginn=zeit_ok, ende=leer_oder(zeit_ok)), dosis=True, rechnung=True)
    einfach("tage", "besonderer Tag", lambda t: [_was(t, n) for n, gut in (("datum", _datum(t.get("datum"))), ("besonders", isinstance(t.get("besonders"), bool))) if not gut])
    if isinstance(neu.get("durchgaenge"), list):                               # die einzelnen Zeilen prüft durchgaenge.py und zählt die kaputten
        nah = lambda t: t is None or (z := _zeit(t)) is not None and beginn - LANGE < z <= ende + DANEBEN
        if any(isinstance(z, list) and not all(map(nah, z[:2])) for z in neu["durchgaenge"]):
            neu["durchgaenge"] = [None if isinstance(z, list) and not all(map(nah, z[:2])) else z for z in neu["durchgaenge"]]
    return (neu if funde or saetze or neu != d else d), funde, saetze + _saetze(funde), nirgends


def _saetze(funde) -> list:
    """Was fehlt, mit Zeit und Feld."""
    nenne = lambda l: ", ".join(l[:15]) + (f" und {len(l) - 15} weitere" if len(l) > 15 else "")
    einer = lambda f: (f"{f.art} {f.wann}" if f.art in MEHRZAHL else f"{f.art}, gilt ab {f.ort:%d.%m. %H:%M}" if f.ort else f.art) + f" ({f.warum})"
    zucker, rest, aus = [f for f in funde if f.art == "Zuckerwert"], [f for f in funde if f.art != "Zuckerwert"], []
    weg, teil = [f for f in rest if f.weg], [f for f in rest if not f.weg]
    if weg:
        aus.append(f"Achtung: Das ist in der Datei nicht lesbar und fehlt im Bericht: {nenne([einer(f) for f in weg])}. Alles andere ist gelesen. "
                   + ("Vergleiche mit Loop von 4 Stunden davor bis rund 16 Stunden danach zählen nicht. " if any(f.dosis for f in weg) else "") + "Bitte sofort klären und die Datei aufheben.")
    if teil:
        aus.append(f"Hier ist ein Teil nicht lesbar, der Eintrag selbst zählt: {nenne([einer(f) for f in teil])}. Bitte klären.")
    if zucker:
        erster = next((f.wann for f in zucker if f.ort), "ohne lesbare Zeit")
        aus.append(f"{len(zucker)} {'Zuckerwert ist' if len(zucker) == 1 else 'Zuckerwerte sind'} nicht lesbar und {'fehlt' if len(zucker) == 1 else 'fehlen'} im Bericht, der erste {erster}. Bitte klären.")
    return aus


def aufzaehlung(funde) -> str:
    """„2 Einträge, 1 Pumpenänderung“ für die Blätter."""
    return ", ".join(f"{n} {a if n == 1 else MEHRZAHL[a]}" for a, n in Counter(f.art for f in funde).items())


def _schreibbar(x):
    """Halbe Zeichen (\\ud800 ohne die zweite Hälfte) lässt JSON durch, schreiben lässt sich der Bericht damit nicht."""
    if isinstance(x, str):
        return x.encode("utf-16", "surrogatepass").decode("utf-16", "replace")
    return {_schreibbar(k): _schreibbar(v) for k, v in x.items()} if isinstance(x, dict) else [_schreibbar(v) for v in x] if isinstance(x, list) else x


def lade(text) -> dict:
    """Das JSON mit bekanntem Format, oder ein Satz, warum es nicht geht."""
    try:
        d = json.loads(text)
        if re.search(r"\\u[dD][89a-fA-F]", text if isinstance(text, str) else ""):
            d = _schreibbar(d)
    except json.JSONDecodeError as f:
        raise EinleseFehler(f"Die Datendatei ist beschädigt oder unvollständig (Zeile {f.lineno}). Bitte nochmal senden lassen.") from f
    except (RecursionError, ValueError) as f:
        raise EinleseFehler("Die Datendatei ist beschädigt. Bitte nochmal senden lassen.") from f
    return d
