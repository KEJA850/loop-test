"""Liest die Datendatei der Testfassung (DATENFORMAT.md) und wertet sie aus."""
from __future__ import annotations

import json
import math
from bisect import bisect_left, bisect_right
import re
from collections import Counter
from dataclasses import dataclass, field, replace
from datetime import datetime, timedelta, timezone

import auswertung as aw
import durchgaenge as dg
import lesbar
import loop_algo as la
import pumpenvergleich as pv
from einlesen import MGDL_JE_MMOL, BasalZeile, Bolus, EinleseFehler, Pumpendaten

FORMAT = 1
TEMPO = {"schnell": 30 * la.MINUTE, "normal": 3 * la.STUNDE, "langsam": 5 * la.STUNDE}      # wie Loop 3.14.15
INSULIN = {"NovoRapid": "normal", "Humalog": "normal", "Apidra": "normal", "Fiasp": "fiasp", "Lyumjev": "fiasp"}      # beide haben in Loop 3.14.15 dieselbe Kurve, ExponentialInsulinModelPreset.swift
PLAN = {"Basalrate": "basalrate", "Kohlenhydrate zu Insulin": "kh_faktor", "Korrekturfaktor": "korrekturfaktor"}
EINZELN = {"Sicherheitsgrenze", "Maximaler Bolus", "Maximale Basalrate"}
WERTE = {*PLAN, *EINZELN, "Korrekturbereich"}
OHNE = {"nachtrag": "Nachgetragen, in der App ohne Vergleich", "verz": "Bolus wurde verzögert abgegeben, Vergleich nicht möglich",
        "geaendert": "Eintrag wurde geändert, in der App ohne Vergleich", "alt": "Der letzte Zuckerwert war zu alt", "keinsensor": "Kein Sensor verbunden",
        "lernt": "Erste 24 Stunden, Vorgeschichte fehlt", "unklar": "Loop konnte gerade nicht rechnen", "finger": "Der Fingertest dazu wurde gelöscht",
        "unlesbar": "Loops Vorschlag ist in der Datei nicht lesbar"}      # das schreibt nur lesbar.py
NULL = {"tief": "sicherheitsgrenze", "unter_bereich": "unter_ziel", "bereich": "im_ziel", "klein": "klein"}
FELDER = {"": {"format", "app", "einheit", "erstellt", "test_beginn", "zucker", "eintraege", "pumpe", "werte", "insulin", "pumpenuhr", "tage"},
          "eintraege": {"id", "art", "zeit", "eingabe", "gramm", "essen_zeit", "tempo", "gegen_unterzucker", "dosis", "womit", "verzoegert", "loop",
                        "ohne_vergleich", "bewertungen", "frueher", "geloescht"},
          "pumpe": {"id", "art", "beginn", "ende", "ende_eingabe", "geplant", "rate", "prozent", "eingabe", "geloescht"}, "werte": {"name", "ab", "eingabe", "zeilen"},
          "insulin": {"name", "ab", "eingabe"}, "pumpenuhr": {"abstand", "ab", "eingabe"}, "tage": {"datum", "besonders"}}
NEUE_LISTEN = ("durchgaenge", "umstaende")                  # kamen später dazu, ältere Dateien haben sie nicht
UMSTAND = {"id", "art", "beginn", "ende", "eingabe", "geloescht"}
UMSTAENDE = {"sport": "Sport", "krank": "krank", "auswaerts": "auswärts gegessen", "periode": "Periode", "stress": "Stress", "alkohol": "Alkohol", "eigene": "eigene",
             "schwer": "schweres Ereignis", "pod": "Pod gewechselt"}
INNEN = {"app": {"fassung", "loop_version", "bau", "iphone", "ios"}, "loop": {"ie", "ie_genau", "begrenzt", "null_grund", "berechnet", "zucker", "zucker_zeit", "insulin_aktiv", "essen_aktiv", "fingertest"},
         "verzoegert": {"spaeter", "dauer_h", "abgebrochen", "geplant"}, "geplant": {"dosis", "spaeter", "dauer_h"}, "bewertungen": {"zeit", "note"}, "frueher": {"bis", "stand"}}


def _felder(d):
    """Jedes Feld gegen DATENFORMAT.md: (unbekannte, fehlende mit Anzahl)."""
    fremd, fehlt = set(), Counter()
    def pruefe(name, x, soll):
        if isinstance(x, dict):
            fremd.update(f"{name}.{k}" for k in x if k not in soll); fehlt.update(f"{name}.{k}" for k in soll if k not in x)
    pruefe("app", d["app"], INNEN["app"])
    for liste in FELDER:
        for x in d[liste] if liste else []:
            pruefe(liste, x, FELDER[liste])
    for x in d.get("umstaende") or []:
        pruefe("umstaende", x, UMSTAND)
    for e in (e for e in d["eintraege"] if isinstance(e, dict)):
        for s in [e, *(f.get("stand") for f in e.get("frueher") or [] if isinstance(f, dict))]:
            s = s if isinstance(s, dict) else {}; v = s.get("verzoegert") if isinstance(s.get("verzoegert"), dict) else {}
            pruefe("loop", s.get("loop"), INNEN["loop"]); pruefe("verzoegert", v or None, INNEN["verzoegert"]); pruefe("geplant", v.get("geplant"), INNEN["geplant"])
        for f in (f for f in e.get("frueher") or [] if isinstance(f, dict) and isinstance(f.get("stand"), dict)):
            pruefe("frueher.stand", {k: v for k, v in f["stand"].items() if k != "frueher"}, FELDER["eintraege"] - {"frueher"})
        for n in ("bewertungen", "frueher"):
            for x in e.get(n) or []:
                pruefe(n, x, INNEN[n])
    return sorted(fremd | {k for k in d if k not in FELDER[""] and k not in NEUE_LISTEN}), sorted(fehlt.items())


def _leer(d):
    """null, wo nach DATENFORMAT.md ein Wert stehen muss. Die Vorlage spielt einen Teil nur und füllt ihn nicht."""
    leer = Counter()
    if isinstance(d["app"], dict) and d["app"].get("bau") == "Vorlage":
        return []
    for p in (p for p in d["pumpe"] if isinstance(p, dict)):
        leer["pumpe.eingabe"] += p.get("eingabe") is None
        leer["pumpe.ende_eingabe"] += p.get("ende") is not None and p.get("ende") != p.get("geplant") and p.get("ende_eingabe") is None
    alle = [s for e in d["eintraege"] if isinstance(e, dict) for s in [e, *(f.get("stand") for f in e.get("frueher") or [] if isinstance(f, dict))]]      # nach einer Änderung steht Loops Zahl nur noch im alten Stand
    for e in (s for s in alle if isinstance(s, dict)):
        v, l = e.get("verzoegert"), e.get("loop")
        if isinstance(v, dict):
            leer["verzoegert.geplant"] += bool(v.get("abgebrochen")) and not v.get("geplant"); leer["verzoegert.abgebrochen"] += bool(v.get("geplant")) and not v.get("abgebrochen")
        if isinstance(l, dict) and l:
            leer["loop.zucker_zeit"] += l.get("zucker_zeit") is None and not l.get("fingertest")
            for n in ("ie_genau", "begrenzt"):
                leer["loop." + n] += l.get(n) is None
    return sorted((k, n) for k, n in leer.items() if n)


def _ohne_bruchteile(x, wo="", zahl=None):
    """Wie oft in welchem Feld eine Zeit ohne Nachkommastellen steht."""
    zahl = Counter() if zahl is None else zahl
    if isinstance(x, dict):
        for k, v in x.items():
            _ohne_bruchteile(v, f"{wo}.{k}" if wo else k, zahl)
    elif isinstance(x, list):
        for v in x:
            _ohne_bruchteile(v, wo, zahl)
    elif isinstance(x, str) and len(x) > 18 and x[10] == "T" and x[19:20] != "." and re.match(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d", x):
        zahl[wo] += 1
    return zahl


NOTEN = ("zu wenig", "passend", "zu viel")


@dataclass
class Eintrag:
    id: str
    staende: list                # (bekannt ab, Bolus oder None): was die App wann wusste, Zeiten als Weltzeit
    ort: datetime                # Ortszeit, nur zum Anzeigen
    loop: float | None
    berechnet: datetime | None   # wann die App den Vorschlag gerechnet hat
    grund: str | None
    ohne: str | None
    note: str | None
    fingertest: float | None = None      # mg/dL, wenn Loop mit dem Fingertest rechnete
    note_spaet: bool = False     # mehr als 30 Minuten nach der Dosis bewertet
    abbruch: datetime | None = None              # wann ein verzoegerter Bolus wirklich abgebrochen wurde
    geplant: dict | None = None                  # Mengen und Dauer vor dem Abbruch
    zucker_zeit: datetime | None = None          # letzter Sensorwert, den Loop beim Rechnen kannte
    begrenzt: bool = False       # am maximalen Bolus, die App bietet dann keine Bewertung an
    pumpe: bool = False          # Dosis aus der Pumpe, nicht vom Pen
    genau: float | None = None   # Loops Zahl vor dem Abrunden
    gegen: bool = False          # Essen gegen Unterzucker
    gezeigt: tuple = (None, None)      # Loops erste Zahl und wann sie sie sah, auch wenn der Vergleich später wegfiel
    davor: tuple = (None, None, None)  # Zucker, aktives Insulin und aktives Essen, von denen Loop ausging
    essen_ort: datetime | None = None  # Ortszeit vom Essen, nur zum Anzeigen

    @property
    def bolus(self):
        return self.staende[-1][1]

    def damals(self, zeit):
        return next((b for ab, b in reversed(self.staende) if ab <= zeit), None)


@dataclass
class Aenderung:
    """Eine Pumpenänderung. Loop kannte damals nur das geplante Ende, das echte kam später."""
    eingabe: datetime
    geloescht: datetime | None
    beginn: datetime
    ende: datetime | None        # None = läuft noch
    geplant: datetime | None
    rate: float | None
    prozent: float | None
    ende_eingabe: datetime | None = None     # wann sie das Ende eingetragen hat
    art: str = ""

    @property
    def pause(self):
        return self.art == "pausiert" if self.art else self.geplant is None      # `geplant` kann auch bei weniger und mehr fehlen

    def zeile(self, schluss):
        return BasalZeile(self.beginn, "pause" if self.rate == 0 else "temporaer", max(0.0, ((self.ende or schluss) - self.beginn).total_seconds() / 60), self.rate, self.prozent)

    def damals(self, zeit):
        if self.eingabe > zeit or (self.geloescht and self.geloescht <= zeit):
            return None
        ende = self.ende if self.ende and max(self.ende, self.ende_eingabe or self.ende) <= zeit else self.geplant
        return replace(self, ende=ende)


@dataclass
class Umstand:
    art: str
    beginn: datetime             # Weltzeit
    ort: datetime                # Ortszeit, zum Anzeigen
    ende: datetime | None
    ort_ende: datetime | None
    offen: bool = False          # „krank“ ohne eingetragenes Ende. Es gilt dann bis zum Senden, wie in der App


@dataclass
class AppDaten:
    kopf: dict
    mmol: bool
    erstellt: datetime
    beginn: datetime
    zucker: list                 # (Weltzeit, mg/dL) vom Sensor
    finger: list
    alle: list                   # auch gelöschte Einträge
    pumpe: list
    werte: list                  # (eingabe, ab, Name, Zeilen), ebenso Insulin und Uhr
    insulin: list
    uhr: list                    # Abstand der Pumpenuhr zur Weltzeit in Sekunden
    besonders: set
    zahlen: dict
    hinweise: list = field(default_factory=list)
    reihenfolge: list = field(default_factory=list)      # Kennungen, wie sie in der Datei stehen
    spur: dict = field(default_factory=dict)      # was in keiner spaeteren Datei fehlen darf
    kalibriert: set = field(default_factory=set)  # Sensorwerte nach dem Kalibrieren (Art k)
    fruehere: set = field(default_factory=set)    # „Erstellt“ der älteren Dateien im Ordner
    fehlt_bis: datetime | None = None             # Loops Datenbank hat neu angefangen: Vor diesem ersten Wert fehlen alle, obwohl Loop sie hatte
    aeltere: str = ""                             # ältere Datei im Ordner, in der sie noch stehen
    durchgaenge: list | None = None               # Loops Durchgänge, None in älteren Dateien
    umstaende: list = field(default_factory=list)      # ohne die gelöschten
    abstaende: dict = field(default_factory=dict)      # Abstand zur Weltzeit, je Messzeit und je (Kennung, Zeit der Eingabe). Ändert sich nie
    unlesbar: list = field(default_factory=list)       # was in der Datei kaputt ist (lesbar.Fund)
    nirgends: set = field(default_factory=set)         # Werte, die nirgends lesbar sind. Gerechnet wird mit einem Ersatz, gezeigt wird er nie

    @property
    def eintraege(self):
        return [e for e in self.alle if e.bolus]

    @property
    def ids(self):
        return {e.id for e in self.alle}


# --- Lesen --------------------------------------------------------------------
def _zeit(text, wo):
    try:
        z = datetime.fromisoformat(text)
        if z.utcoffset() is None:
            raise ValueError
    except (TypeError, ValueError) as f:
        raise EinleseFehler(f"{wo}: Zeit „{text}“ ist nicht lesbar oder ohne Abstand zur Weltzeit.") from f
    return z


_welt = lambda z: z.astimezone(timezone.utc).replace(tzinfo=None)


def _zahl(wert, wo, von=0.0, bis=math.inf):
    if isinstance(wert, bool) or not isinstance(wert, (int, float)) or not math.isfinite(wert) or not von <= wert <= bis:
        raise EinleseFehler(f"{wo}: Zahl „{wert}“ kann nicht stimmen.")
    return float(wert)


# Uhr der Pumpe minus Weltzeit in Sekunden. Über 14 Stunden gibt es keine Zeitzone, das ist dieselbe Uhrzeit einen Tag daneben
_abstand = lambda m: (m - 1440 if m > 840 else m + 1440 if m < -840 else m) * 60


def _nimm(d, name, wo):
    if not isinstance(d, dict) or name not in d:
        raise EinleseFehler(f"{wo}: Feld „{name}“ fehlt.")
    return d[name]


def _bolus(e, wo):
    """Dosis und Essen eines Eintrags oder eines früheren Stands."""
    n = lambda name: _nimm(e, name, wo)
    art, zeit = n("art"), _welt(_zeit(n("zeit"), wo))
    if art not in ("mahlzeit", "korrektur", "nur_essen"):
        raise EinleseFehler(f"{wo}: Art „{art}“ ist unbekannt.")
    isst, spritzt = art != "korrektur", art != "nur_essen"
    gramm = _zahl(n("gramm"), wo, 0.1, 250) if isst else 0.0
    dosis = _zahl(n("dosis"), wo, 0.01, 100) if spritzt else 0.0
    tempo = n("tempo") if isst else None
    if isst and tempo not in TEMPO:
        raise EinleseFehler(f"{wo}: Tempo „{tempo}“ ist unbekannt.")
    essen = _welt(_zeit(n("essen_zeit"), wo)) if isst else None
    if spritzt and n("womit") not in ("pumpe", "pen"):
        raise EinleseFehler(f"{wo}: „womit“ muss pumpe oder pen sein.")
    v = n("verzoegert") if spritzt else None
    spaeter, dauer = (_zahl(_nimm(v, "spaeter", wo), wo, 0, dosis), _zahl(_nimm(v, "dauer_h", wo), wo, 0, 24) * la.STUNDE) if v else (0.0, 0.0)
    return Bolus(zeit, dosis, gramm, bool(v), essen, TEMPO.get(tempo), spaeter, dauer)


def _eintrag(e, wo):
    n = lambda name: _nimm(e, name, wo)
    loop, ohne, note, weg = n("loop"), n("ohne_vergleich"), None, n("geloescht")
    for b in n("bewertungen"):
        note = _nimm(b, "note", wo)
        if note is not None and note not in NOTEN:
            raise EinleseFehler(f"{wo}: Bewertung „{note}“ ist unbekannt.")
    if n("art") != "nur_essen" and loop is None and ohne not in OHNE:
        raise EinleseFehler(f"{wo}: Es gibt keinen Vergleich, aber auch keinen Grund dafür.")
    ab, staende = _welt(_zeit(n("eingabe"), wo)), []
    for f in n("frueher"):
        staende.append((ab, _bolus(_nimm(f, "stand", wo), wo + ", früherer Stand")))
        ab = _welt(_zeit(_nimm(f, "bis", wo), wo))
    staende.append((ab, _bolus(e, wo)))
    if weg:
        staende.append((_welt(_zeit(weg, wo)), None))
    ie = berechnet = grund = None
    if loop:
        ie, berechnet = _zahl(_nimm(loop, "ie", wo), wo, 0, 30), _welt(_zeit(_nimm(loop, "berechnet", wo), wo))
        grund = _nimm(loop, "null_grund", wo)
        if (grund is not None) != (ie == 0) or (grund is not None and grund not in NULL):
            raise EinleseFehler(f"{wo}: Grund „{grund}“ passt nicht zu Loops {ie} IE.")
    v = e["verzoegert"] if n("art") != "nur_essen" else None
    abbruch = _welt(_zeit(v["abgebrochen"], wo)) if v and v.get("abgebrochen") else None
    g = v.get("geplant") if abbruch else None
    geplant = g and {"einheiten": _zahl(_nimm(g, "dosis", wo), wo, 0, 100), "spaeter": _zahl(_nimm(g, "spaeter", wo), wo, 0, 100), "dauer": _zahl(_nimm(g, "dauer_h", wo), wo, 0, 24) * la.STUNDE}
    return Eintrag(str(n("id")), staende, _zeit(n("zeit"), wo).replace(tzinfo=None), ie, berechnet, NULL.get(grund), None if loop else ohne, note,
                   _zahl(loop["fingertest"][1], wo, 10, 700) if loop and loop.get("fingertest") else None,
                   note is not None and _welt(_zeit(_nimm(n("bewertungen")[-1], "zeit", wo), wo)) - _welt(_zeit(n("zeit"), wo)) > timedelta(minutes=30), abbruch, geplant,
                   _welt(_zeit(loop["zucker_zeit"], wo)) if loop and loop.get("zucker_zeit") else None, bool(loop and loop.get("begrenzt")), e.get("womit") == "pumpe",
                   _zahl(loop["ie_genau"], wo, 0, 100) if loop and loop.get("ie_genau") is not None else None, bool(e.get("gegen_unterzucker")),
                   davor=(loop.get("zucker"), loop.get("insulin_aktiv"), loop.get("essen_aktiv")) if loop else (None, None, None),
                   essen_ort=_zeit(n("essen_zeit"), wo).replace(tzinfo=None) if n("art") != "korrektur" else None,
                   gezeigt=next(((_zahl(_nimm(l, "ie", wo), wo, 0, 30), _welt(_zeit(_nimm(l, "berechnet", wo), wo))) for l in [*(f["stand"].get("loop") for f in n("frueher")), loop] if l), (None, None)))


def _pumpe(p, wo):
    zeit = lambda name: _welt(_zeit(_nimm(p, name, wo), wo)) if _nimm(p, name, wo) else None
    beginn, ende, geplant, art = zeit("beginn"), zeit("ende"), zeit("geplant"), _nimm(p, "art", wo)
    if art not in ("pausiert", "weniger", "mehr") or beginn is None:
        raise EinleseFehler(f"{wo}: Art „{art}“ ist unbekannt oder der Beginn fehlt.")
    if ende and ende < beginn:
        raise EinleseFehler(f"{wo}: Das Ende liegt vor dem Beginn.")
    rate, prozent = _nimm(p, "rate", wo), _nimm(p, "prozent", wo)
    if art == "pausiert":
        rate, prozent = 0.0, None
    elif (rate is None) == (prozent is None):
        raise EinleseFehler(f"{wo}: Es muss genau eines da sein, rate oder prozent.")
    if rate is not None:
        rate = _zahl(rate, wo, 0, 30)
    else:
        prozent = _zahl(prozent, wo, 0, 100)
        prozent = 100 + prozent if art == "mehr" else 100 - prozent
    if art != "pausiert":
        if geplant is None and ende is None:
            raise EinleseFehler(f"{wo}: Bei weniger und mehr muss das Ende oder das geplante Ende da sein.")
        ende = ende or geplant                     # läuft von selbst aus
    return Aenderung(zeit("eingabe") or beginn, zeit("geloescht"), beginn, ende, geplant, rate, prozent, zeit("ende_eingabe") if "ende_eingabe" in p else None, art)


def _gilt_ab(w, wo):
    return _welt(_zeit(_nimm(w, "eingabe", wo), wo)), _welt(_zeit(_nimm(w, "ab", wo), wo))


def _wert(w, wo):
    name, zeilen = _nimm(w, "name", wo), _nimm(w, "zeilen", wo)
    if name not in WERTE:
        raise EinleseFehler(f"{wo}: Wert „{name}“ ist unbekannt.")
    breite = 3 if name == "Korrekturbereich" else 2
    if not isinstance(zeilen, list) or not zeilen or any(not isinstance(z, list) or len(z) != breite for z in zeilen):
        raise EinleseFehler(f"{wo}: Zeilen von „{name}“ sind nicht lesbar.")
    try:
        plan = sorted((aw._minute(z[0]), *(_zahl(v, wo) for v in z[1:])) for z in zeilen)
    except (TypeError, ValueError) as f:
        raise EinleseFehler(f"{wo}: Uhrzeit in „{name}“ ist nicht lesbar.") from f
    if plan[0][0] != 0 or len({z[0] for z in plan}) < len(plan):
        raise EinleseFehler(f"{wo}: „{name}“ muss mit 00:00 beginnen und darf keine Uhrzeit doppelt haben.")
    return *_gilt_ab(w, wo), name, plan


def _umstaende(liste, hinweise, erstellt):
    """Sport, krank und so weiter. Ändert an keiner Rechnung etwas, darum meldet das Programm Unstimmiges nur."""
    aus = []
    for u in liste:
        if not isinstance(u, dict) or u.get("geloescht"):
            continue
        art, wo = u.get("art"), f"Umstand {u.get('id')}"
        beginn, ende = _zeit(_nimm(u, "beginn", wo), wo), _zeit(u["ende"], wo) if u.get("ende") else None
        if art not in UMSTAENDE:
            hinweise.append(f"Umstand vom {beginn:%d.%m. %H:%M}: Die Art „{art}“ kennt das Programm nicht.")
            continue
        if ende and (ende < beginn or art in ("pod", "schwer")):
            hinweise.append(f"Umstand vom {beginn:%d.%m. %H:%M}: " + ("Das Ende liegt vor dem Beginn" if ende < beginn else f"{art} mit Ende, das ist ein Zeitpunkt") + ". Das Ende wird nicht benutzt.")
            ende = None
        offen = art == "krank" and ende is None and beginn <= erstellt
        ende = erstellt if offen else ende
        aus.append(Umstand(art, _welt(beginn), beginn.replace(tzinfo=None), ende and _welt(ende), ende and ende.replace(tzinfo=None), offen))
    return sorted(aus, key=lambda u: u.beginn)


def _fehlt_bis(zucker, zeilen, beginn):
    """Der erste Zuckerwert der Datei, wenn Loops Datenbank mitten im Test neu angefangen hat, sonst None. Zu erkennen an mindestens 12 Werten, die Loop laut `durchgaenge` hatte, die in der Datei fehlen und die alle davor liegen."""
    da, erster = {z for z, _ in zucker}, zucker[0][0]
    weg = [d.zucker_zeit for d in dg.neue(zeilen or []) if d.zucker_zeit >= beginn and d.zucker_zeit not in da]
    return erster if len(weg) >= 12 and max(weg) < erster else None


def lies(text) -> AppDaten:
    """Ein kaputtes Feld kostet höchstens den Eintrag, in dem es steht (lesbar.py). Abstürzen darf hier nichts, egal was in der Datei steht."""
    try:
        return _lies(text)
    except EinleseFehler:
        raise
    except Exception as f:
        raise EinleseFehler(f"Die Datendatei ist nicht lesbar ({type(f).__name__}). Das hätte das Programm genauer sagen müssen, bitte melden und die Datei aufheben.") from f


def _lies(text) -> AppDaten:
    d = lesbar.lade(text)
    if not isinstance(d, dict) or d.get("format") != FORMAT:
        raise EinleseFehler(f"Die Datendatei hat ein anderes Format ({d.get('format') if isinstance(d, dict) else '?'}), erwartet ist {FORMAT}.")
    d, unlesbar, hinweise, nirgends = lesbar.raeume_auf(d)
    for name in FELDER[""]:
        _nimm(d, name, "Datendatei")
    if d["einheit"] not in ("mmol/L", "mg/dL"):
        raise EinleseFehler("Datendatei: Einheit muss mmol/L oder mg/dL sein.")
    erstellt, beginn = _zeit(d["erstellt"], "Datendatei"), _welt(_zeit(d["test_beginn"], "Datendatei"))
    schluss = _welt(erstellt)
    keine = sorted({n for n in (*FELDER, "zucker") if n and not isinstance(d[n], list)} | {n for n in NEUE_LISTEN if n in d and not isinstance(d[n], list)} | {f"eintraege.{n}" for e in (d["eintraege"] if isinstance(d["eintraege"], list) else []) if isinstance(e, dict) for n in ("bewertungen", "frueher") if n in e and not isinstance(e[n], list)})
    if keine:
        raise EinleseFehler("Datendatei: Das muss eine Liste sein, leer als []: " + ", ".join(keine) + ".")
    if not isinstance(d["app"], dict):
        raise EinleseFehler("Datendatei: Das Feld „app“ ist leer.")
    fremd, fehlt_innen = _felder(d)
    if fremd:
        hinweise.append("Die Datei enthält Felder, die das Programm nicht kennt: " + ", ".join(fremd) + ".")
    if fehlt_innen:
        hinweise.append("In der Datei fehlen Felder aus DATENFORMAT.md: " + ", ".join(f"{k} ({n} mal)" for k, n in fehlt_innen) + ". Das lässt sich nicht nachholen, bitte sofort klären.")
    zeilen, kaputt, ohne = dg.lies(d["durchgaenge"], lambda t: _welt(_zeit(t, "Durchgang"))) if "durchgaenge" in d else (None, 0, {})
    if kaputt:
        hinweise.append(f"{kaputt} Zeilen in durchgaenge sind nicht lesbar und wurden übergangen. Bitte klären, das lässt sich nicht nachholen.")
    alt = [n for n in NEUE_LISTEN if n not in d]
    if alt:
        hinweise.append(f"In der Datei {'fehlt die Liste' if len(alt) == 1 else 'fehlen die Listen'} {' und '.join(alt)}. Bei einer älteren Fassung der App ist das normal, dann weiß niemand, wann ein Sensorwert wirklich ankam. Sonst bitte sofort klären, das lässt sich nicht nachholen.")
    umstaende = _umstaende(d.get("umstaende") or [], hinweise, erstellt)
    leer = sorted([*_leer(d), *((f"durchgaenge.{k}", n) for k, n in ohne.items())])
    if leer:
        hinweise.append("In der Datei steht nichts, wo etwas stehen muss: " + ", ".join(f"{k} ({n} mal)" for k, n in leer) + ". Diese Felder braucht das Programm, bitte sofort klären.")
    zucker, finger, abstaende = [], [], {}
    for i, z in enumerate(d["zucker"], 1):
        if not isinstance(z, list) or len(z) != 3 or z[2] not in ("s", "k", "f", "tief", "hoch"):
            raise EinleseFehler(f"Zuckerwert {i} ist nicht lesbar.")
        zeit = _zeit(z[0], f"Zuckerwert {i}")
        (finger if z[2] == "f" else zucker).append((_welt(zeit), _zahl(z[1], f"Zuckerwert {i}", 10, 700)))
        if z[2] != "f":
            abstaende[_welt(zeit)] = zeit.utcoffset()
    for z in zeilen and d["durchgaenge"] or []:                # auch für Zeiten, aus denen die Zuckerwerte fehlen, weil Loops Datenbank neu ist
        try:
            zeit = _zeit(z[0], "Durchgang")
            abstaende.setdefault(_welt(zeit), zeit.utcoffset())
        except (EinleseFehler, TypeError, IndexError, KeyError):
            pass                                               # unlesbare Zeilen sind oben schon gezählt
    kalibriert = {_welt(_zeit(z[0], "Zuckerwert")) for z in d["zucker"] if z[2] == "k"}
    zucker = sorted(dict(zucker).items())                      # gleicher Zeitpunkt doppelt: einer reicht
    if not zucker:
        raise EinleseFehler("In der Datendatei stehen keine Sensorwerte.")
    if zeilen is not None and not dg.neue(zeilen) and zucker[-1][0] - zucker[0][0] > timedelta(days=1):
        hinweise.append("Die App hat keinen einzigen Durchgang von Loop mit Zuckerwert aufgeschrieben, obwohl Zuckerwerte da sind. Bitte sofort klären, das lässt sich nicht nachholen.")
    ids = [str(_nimm(e, "id", "Eintrag")) for e in d["eintraege"]]
    if len(set(ids)) < len(ids):
        raise EinleseFehler("Zwei Einträge haben dieselbe Kennung: " + ", ".join(k for k, n in Counter(ids).items() if n > 1))
    alle = sorted((_eintrag(e, f"Eintrag {e['id']}") for e in d["eintraege"]), key=lambda e: next(b.zeit for _, b in reversed(e.staende) if b))
    if any(e.bolus and e.bolus.zeit > schluss + timedelta(minutes=1) for e in alle):
        raise EinleseFehler("Ein Eintrag liegt nach dem Erstellen der Datei. Stimmt die Uhr am iPhone?")
    for e in d["eintraege"]:
        eingabe = _zeit(e["eingabe"], "Eintrag")
        abstaende[str(e["id"]), _welt(eingabe)] = eingabe.utcoffset()
    werte = sorted((_wert(w, f"Wert {i}") for i, w in enumerate(d["werte"], 1)), key=lambda w: w[0])
    insulin = sorted(((*_gilt_ab(i, "Insulin"), "Insulin", _nimm(i, "name", "Insulin")) for i in d["insulin"]), key=lambda w: w[0])
    uhr = sorted(((*_gilt_ab(u, "Pumpenuhr"), "Uhr", _abstand(_zahl(_nimm(u, "abstand", "Pumpenuhr"), "Pumpenuhr", -1560, 1560))) for u in d["pumpenuhr"]), key=lambda w: w[0])
    fehlt = [n for n in sorted(WERTE) if n not in {w[2] for w in werte}] + ([] if insulin else ["Insulinsorte"]) + ([] if uhr else ["Uhr der Pumpe"])
    if fehlt:
        raise EinleseFehler("In der Datendatei fehlen Werte: " + ", ".join(fehlt))
    unbekannt = sorted({str(n) for *_, n in insulin if n not in INSULIN})
    if unbekannt:
        raise EinleseFehler("Insulin ist nicht bekannt: " + ", ".join(unbekannt))
    if d["app"].get("bau") != "Vorlage" and d["app"].get("fassung") != "ERFUNDEN":
        ganze = _ohne_bruchteile(d)
        if ganze:
            hinweise.append("Diese Zeiten stehen ohne Nachkommastellen da, DATENFORMAT.md verlangt drei: " + ", ".join(f"{k} ({n} mal)" for k, n in sorted(ganze.items())) + ". Das lässt sich nicht nachholen, bitte sofort klären.")
        if any(abs(u[3]) >= 900 for u in uhr) and any(a and not any(a) for a in ([v for k, v in abstaende.items() if isinstance(k, tuple) == e] for e in (False, True))):
            hinweise.append("Die Zeiten in der Datei stehen in Weltzeit, die Pumpe zeigt aber eine andere Uhrzeit. Vermutlich schreibt die App den Abstand nicht dazu, dann stimmen Tag und Uhrzeit im Bericht nicht. Bitte sofort klären.")
    if any(not re.fullmatch(r"\d{4}-\d\d-\d\d", str(_nimm(t, "datum", "Besonderer Tag"))) for t in d["tage"]):
        raise EinleseFehler("Besonderer Tag: Das Datum muss JJJJ-MM-TT heißen, ohne Uhrzeit.")
    zahlen = {"eintraege": sum(bool(e.bolus) for e in alle), "geloescht": sum(not e.bolus for e in alle), "geaendert": sum(bool(e["frueher"]) and not e["geloescht"] for e in d["eintraege"])}
    weg = lambda art: {f.id for f in unlesbar if f.art == art and f.weg and f.id}      # steht ja da, nur kaputt
    spur = {"Einträge": set(ids) | weg("Eintrag"), "Zuckerwerte": {z for z, _ in zucker}, "Pumpenänderungen": {str(_nimm(p, "id", "Pumpenänderung")) for p in d["pumpe"]} | weg("Pumpenänderung"),
            "Änderungen an den Werten": {(w[2], w[0]) for w in [*werte, *insulin, *uhr]}, "Berichtigungen": {(str(e["id"]), _zeit(f.get("bis"), "Früherer Stand")) for e in d["eintraege"] for f in e["frueher"]},
             "Durchgänge": {r.zeit for r in zeilen or []}, "Umstände": {(str(u.get("id")), u.get("art"), _zeit(u.get("beginn"), "Umstand")) for u in d.get("umstaende") or [] if isinstance(u, dict)}, "Enden von Umständen": {(str(u.get("id")), _zeit(u["ende"], "Umstand")) for u in d.get("umstaende") or [] if isinstance(u, dict) and u.get("ende")},
             "Löschungen": {str(x["id"]) for x in [*d["eintraege"], *d["pumpe"], *(d.get("umstaende") or [])] if x.get("geloescht")}, "Bewertungen": {(e["id"], _zeit(b.get("zeit"), "Bewertung")) for e in d["eintraege"] for b in e["bewertungen"]}}
    return AppDaten(d["app"], d["einheit"] == "mmol/L", erstellt, beginn, zucker, sorted(finger), alle, [_pumpe(p, f"Pumpenänderung {i}") for i, p in enumerate(d["pumpe"], 1)],
                    werte, insulin, uhr, {t["datum"] for t in d["tage"] if t.get("besonders")}, zahlen, hinweise, ids, spur, kalibriert, set(), _fehlt_bis(zucker, zeilen, beginn), "", zeilen, umstaende, abstaende, unlesbar, nirgends)


# --- Auswerten ----------------------------------------------------------------
class Rechner:
    """Rechnet mit den Werten und Einträgen, die zu einer Zeit galten, wahlweise so, wie die App sie damals kannte."""

    def __init__(self, d, grenzen=None):
        self.d, self.grenzen, self.fertig, self.hinweise, self.je_wert, self.trend, self.unklar = d, grenzen or {}, {}, [], None, {}, {}
        self.schluss = _welt(d.erstellt)
        self.reihe = {k: i for i, k in enumerate(d.reihenfolge)}
        self.wahr = ([e.bolus for e in d.eintraege], [p.zeile(self.schluss) for p in d.pumpe if not p.geloescht])

    def stand(self, zeit, wissen=datetime.max):
        """Der zuletzt eingetragene Wert gewinnt, sofern er zu dieser Zeit schon galt."""
        s = {}
        for eingabe, ab, name, wert in [*self.d.werte, *self.d.insulin, *self.d.uhr]:
            if eingabe <= wissen and (ab <= zeit or name not in s):
                s[name] = wert
        if wissen < datetime.max:                                  # fehlt der erste, gilt der nächste, auch wenn sie ihn erst später eintrug
            s = {name: wert for *_, name, wert in reversed([*self.d.werte, *self.d.insulin, *self.d.uhr])} | s
        return s

    def auswerter(self, s):
        k = repr(sorted(s.items()))
        if k not in self.fertig:
            bereich = s["Korrekturbereich"]
            e = aw.Einstellungen(**{feld: s[name] for name, feld in PLAN.items()}, zielwert=[(m, (a + b) / 2) for m, a, b in bereich],
                                 sicherheitsgrenze=s["Sicherheitsgrenze"][0][1], max_bolus=s["Maximaler Bolus"][0][1], max_basal=s["Maximale Basalrate"][0][1], modell=la.MODELLE[INSULIN[s["Insulin"]]],
                                 mmol=self.d.mmol, uhr_abweichung=timedelta(0), gueltig_ab=None, zielbereich=[(m, (a, b)) for m, a, b in bereich], uhr=s["Uhr"], **self.grenzen)
            self.fertig[k] = aw._Auswerter(Pumpendaten(*self.wahr), self.d.zucker, e)
            self.fertig[k].schluss, self.fertig[k].kalibriert = aw._sek(self.schluss), {aw._sek(z) for z in self.d.kalibriert}
            self.hinweise += [h for h in self.fertig[k].hinweise if h not in self.hinweise and "nur in Prozent" not in h]
        return self.fertig[k]

    def davor(self, x, b, e):
        """Bei gleicher Zeit zählt die Reihenfolge in der Datei."""
        return b.zeit < e.berechnet or b.zeit == e.berechnet and self.reihe[x.id] < self.reihe[e.id]

    def damals(self, e):
        """Was die App beim Rechnen wusste, ohne die eigene neue Dosis, aber mit dem Essen dazu."""
        c, eigen = e.berechnet, e.damals(e.berechnet) or e.staende[0][1]
        boli = [b for x in self.d.alle if x.id != e.id for b in [x.damals(c)] if b and self.davor(x, b, e)]
        pumpe = [p for x in self.d.pumpe for p in [x.damals(c)] if p]
        # Eine neue Umstellung löste die alte ab, auch wenn sie später gelöscht wurde
        pumpe = [replace(p, ende=min([q.beginn for q in pumpe if q.eingabe > p.eingabe and q.beginn >= p.beginn] + [p.ende or datetime.max])) for p in pumpe]
        pumpe = [replace(p, ende=None) if p.ende == datetime.max else p for p in pumpe]
        return boli + [replace(eigen, einheiten=0.0, spaeter=0.0, dauer=0.0)], pumpe, eigen

    def richtig(self, e):
        """Dasselbe mit allem, was heute in der Datei steht. Was erst nach der Rechnung geschah (Abbruch, Ende einer Umstellung), konnte niemand wissen."""
        c, eigen = e.berechnet, e.damals(e.berechnet) or e.staende[0][1]
        boli = [replace(x.bolus, **x.geplant) if x.geplant and x.abbruch > c else x.bolus for x in self.d.eintraege if x.id != e.id and self.davor(x, x.bolus, e)]
        pumpe = [replace(p, ende=p.ende if p.ende and p.ende <= c else p.geplant) for p in self.d.pumpe if not p.geloescht and p.beginn < c]
        return boli + [replace(eigen, einheiten=0.0, spaeter=0.0, dauer=0.0)], pumpe, eigen

    def _lage(self, e, richtig=False, ohne=()):
        """Alles, womit Loop rechnete, oder mit den heute bekannten Angaben. `ohne`: Sensorwerte, die noch fehlten."""
        wissen = datetime.max if richtig else e.berechnet
        boli, pumpe, eigen = self.richtig(e) if richtig else self.damals(e)
        boli = [replace(b, zeit=b.zeit - timedelta(seconds=1)) if b.zeit == e.berechnet else b for b in boli[:-1]] + boli[-1:]      # gleichzeitig, aber vorher
        a = self.auswerter(self.stand(e.berechnet, wissen)).mit(boli, [p.zeile(self.schluss) for p in pumpe], aw._sek(self.d.beginn),
                                                                       lambda zeit: self.auswerter(self.stand(zeit, wissen)))
        if e.zucker_zeit:                                              # spaeter Nachgeliefertes kannte die App nicht
            n, weg = bisect_right(a.gz, aw._sek(e.zucker_zeit)), {aw._sek(z) for z in ohne}
            a.gz, a.gw = ([v for z, v in zip(a.gz[:n], x) if z not in weg] if weg else x[:n] for x in (a.gz, a.gw))
            a.trend_zeit = self.trend_zeit(e, ohne)
        return a, eigen

    def passt(self, e, genau, grund):
        """Kommt Loops Zahl vor dem Abrunden heraus, bei 0 IE der Grund?"""
        return genau is not None and (aw.gerundet(genau, grund) == (0, e.grund) if e.loop == 0 else abs(genau - e.genau) <= GENAU)

    def trend_zeit(self, e, ohne=()):
        """Wann Loop den Trend rechnete. Meist lässt die Datei nur eine Möglichkeit offen. Sonst gilt die, mit der Loops Zahl herauskommt, die übliche zuerst. Einmal je Vorschlag, damit die Rechnung mit den späteren Angaben denselben Trend nimmt."""
        k = e.id, ohne
        if k not in self.trend:
            zeiten = self._trendzeiten(e, ohne)
            for z in zeiten if len(zeiten) > 1 and e.genau is not None else []:
                self.trend[k] = z
                a, eigen = self._lage(e, ohne=ohne)
                if self.passt(e, *a.genau(eigen, aw._sek(e.berechnet), True)):
                    break
            else:
                self.trend[k] = zeiten[0]
        return self.trend[k]

    def _trendzeiten(self, e, ohne=()):
        """Alle Zeiten, zu denen Loop den Trend nach der Datei gerechnet haben kann, je verschiedener Auswahl an Werten eine. Die übliche zuerst, dann die späteste.
        Loop rechnet ihn, wenn Werte ankommen oder die App startet (LoopDataManager.swift:200, :1018), aus den 15 Minuten davor. „Neu suchen“ ändert ihn nicht. In `durchgaenge` steht beides nur, wenn der letzte Anstoß über 4,2 Minuten her war (DeviceDataManager.swift:1028, :1129).
        Gerechnet hat Loop ihn darum kurz vor einem Durchgang mit diesem Wert oder in den 4,2 Minuten nach irgendeinem Durchgang. None heißt 10 Sekunden nach dem Messen."""
        m, c = aw._sek(e.zucker_zeit), aw._sek(e.berechnet)
        eigene = [aw._sek(d.zeit) for d in self.mit_diesem_wert(e)]
        ueblich = next((z for z in reversed(eigene) if z <= c), None)
        if self.d.durchgaenge is None:
            return [None]
        i = bisect_left(self.zeiten, min([c, *eigene[:1]]))
        davor = self.zeiten[max(0, i - 1):i]
        spannen = [(z - VOR, z + RUHE) for z in eigene] + [(m, z + RUHE) for z in davor]
        spannen += [(m, eigene[0])] if eigene and eigene[0] - m > 300 else []      # so spät kommt ein Wert nie an, da ist schon der nächste da
        spannen = [(max(a, m), min(b, c)) for a, b in spannen if a <= c and b > m] or [(m, c)]      # gar kein Durchgang dazu: Es kann jederzeit gewesen sein
        werte = [z for z, _ in self.d.zucker[bisect_left(self.d.zucker, (e.zucker_zeit - TREND_AUS, 0)):bisect_right(self.d.zucker, (e.zucker_zeit, math.inf))] if z not in ohne]
        werte = [aw._sek(z) for z in werte]
        def auswahl(z):
            n = len(werte) - bisect_left(werte, z - TREND_AUS.total_seconds())
            return n if n > 2 else 0                            # aus zwei Werten macht Loop keinen Trend
        aus = {auswahl(min(c, m + 10) if ueblich is None else ueblich): ueblich}
        for z in sorted({b for _, b in spannen} | {w + TREND_AUS.total_seconds() for w in werte for a, b in spannen if a <= w + TREND_AUS.total_seconds() < b}, reverse=True):
            aus.setdefault(auswahl(z), z)
        return list(aus.values())

    def trend_anders(self, e, ohne=()) -> str:
        """„alt“ oder „neu“, wenn Loop den Trend früher oder später rechnete als beim letzten Durchgang mit diesem Wert."""
        z, ueblich = self.trend[e.id, ohne], self._trendzeiten(e, ohne)[0]
        return "" if z == ueblich or ueblich is None else "alt" if z < ueblich else "neu"

    def mit_diesem_wert(self, e):
        """Die Durchgänge, die mit demselben letzten Zuckerwert rechneten wie dieser Vorschlag, nach Zeit. Mehr als einen gibt es nach einem App-Start und nach „Neu suchen“, keinen, wenn der letzte Anstoß noch keine 4,2 Minuten her war."""
        if self.je_wert is None:
            self.je_wert, zeilen = {}, self.d.durchgaenge or []
            self.zeiten = [aw._sek(d.zeit) for d in zeilen]
            self.unbekannt = dict(zip((d.zeit for d in zeilen), dg.unbekannt([z for z, _ in self.d.zucker], zeilen)))
            for d in zeilen:
                self.je_wert.setdefault(d.zucker_zeit, []).append(d)
        return self.je_wert.get(e.zucker_zeit, [])

    def vorschlag(self, e, richtig=False, ohne=()):
        """Loops Zahl, so wie die App sie rechnete, oder mit den heute bekannten Angaben."""
        a, eigen = self._lage(e, richtig, ohne)
        return a.vorschlag(eigen, aw._sek(e.berechnet), bool(ohne) or bool(self.mit_diesem_wert(e)))      # steht der Durchgang in der Datei, ist bekannt, welche Werte Loop hatte

    def fehlte(self, e):
        """Zuckerwerte, die Loop laut `durchgaenge` beim letzten Durchgang vor dieser Rechnung noch nicht kannte: (vielleicht, wahrscheinlich). Seitdem können sie gekommen sein. Leer ohne die Liste."""
        if not self.d.durchgaenge or not e.zucker_zeit:
            return (), ()
        eigene, i = self.mit_diesem_wert(e), bisect_right(self.zeiten, aw._sek(e.berechnet))
        offen, wahrscheinlich, n = self.unbekannt[self.d.durchgaenge[i - 1].zeit] if i else ((), (), 0)
        dazu = tuple(z for z, _ in self.d.zucker[n:bisect_left(self.d.zucker, (e.zucker_zeit, 0))]) if i else ()
        if eigene and eigene[0].zeit > e.berechnet:            # gerechnet zwischen dem Ankommen und dem Durchgang dazu: Was da noch fehlt, fehlte auch vorher
            return (*offen, *dazu), self.unbekannt[eigene[0].zeit][1]
        return (*offen, *dazu), (*wahrscheinlich, *dazu)

    def funkluecke(self, e):
        """Nach einer Funklücke schickt der G7 zuerst den neuen Wert und erst Sekunden später die fehlenden, manchmal erst beim nächsten Wert (G7Sensor.swift, handleGlucoseMessage und flushBackfillBuffer).
        Rechnete Loop dazwischen, kommt seine Zahl nur ohne sie heraus. Gibt (die fehlenden Werte, Vorschlag) oder None.
        Steht in `durchgaenge`, welche fehlten, wird nur diese Lage gerechnet. Ohne die Liste muss der PC probieren.
        Damit kein echter Rechenfehler zufällig passt, muss Loops Zahl vor dem Abrunden stimmen, bei 0 IE der Grund."""
        if not e.zucker_zeit or e.genau is None:
            return None
        moeglich = [x for x in dict.fromkeys(self.fehlte(e)[::-1]) if x]
        if self.d.durchgaenge is None and e.berechnet - e.zucker_zeit <= timedelta(minutes=1):
            bekannt = max((o.zucker_zeit for o in self.d.alle if o.zucker_zeit and o.berechnet <= e.berechnet and o.zucker_zeit < e.zucker_zeit), default=self.d.beginn - timedelta(days=1))
            davor = [z for z, _ in self.d.zucker if bekannt < z < e.zucker_zeit][-18:]      # was eine frühere Rechnung schon kannte, fehlte nicht. Geraten wird nur bis 90 Minuten, je mehr Möglichkeiten, desto eher passt eine zufällig
            moeglich = [tuple(davor[-n:]) for n in range(1, len(davor) + 1)]
        for ohne in moeglich:
            a, eigen = self._lage(e, ohne=ohne)
            genau, grund = a.genau(eigen, aw._sek(e.berechnet), True)
            if self.passt(e, genau, grund):
                return ohne, aw.gerundet(genau, grund)[0]
        return None

    def nicht_sicher(self, e):
        """Warum der PC hier nicht wissen kann, womit Loop rechnete, oder None. Dann ist eine andere Zahl kein Beleg für einen Rechenfehler (Tabelle in LIESMICH.md)."""
        if self.d.durchgaenge is None or not e.zucker_zeit:
            return None
        m, eigene = aw._sek(e.zucker_zeit), [aw._sek(d.zeit) for d in self.mit_diesem_wert(e)][:1]
        i = bisect_right(self.zeiten, aw._sek(e.berechnet))
        davor = self.zeiten[max(0, i - 1):i]
        if not any(z <= max(aw._sek(e.berechnet), m + 300) for z in eigene) and not (davor and davor[0] + RUHE > m):
            return "zum letzten Zuckerwert fehlt Loops Durchgang"
        if self.fehlte(e)[0]:
            return "gleich nach einer Funklücke, es fehlt, welche Werte schon nachgeliefert waren"
        if any(aw._sek(p.ende_eingabe) <= aw._sek(e.berechnet) < aw._sek(q.eingabe) and p.ende == q.beginn and p.ende > e.berechnet - timedelta(seconds=aw.DOSIS_VERLAUF)
               for p in self.d.pumpe if p.ende_eingabe and not p.geloescht for q in self.d.pumpe if q is not p):
            return "zwei Umstellungen der Pumpe überschneiden sich, es fehlt, wann die erste endete"
        return None

    def zu_alt_geloescht(self, e):
        """Kurz nach der Grenze, vor der die App ihre Zuckerwerte nach 120 Tagen löscht: Loop kannte damals mehr Werte, als in der Datei stehen. Essen zählt dabei bis 10,5 Stunden zurück, dazu das Alter des letzten Werts."""
        return wie_geplant_geloescht(self.d) and e.berechnet < self.d.fehlt_bis + timedelta(hours=11)

    def unlesbar(self, e, dosis=False):
        """Ist etwas nicht lesbar, das Loop für diesen Vorschlag kannte? `dosis`: Fehlt darum Insulin oder Essen, auch noch bis 4 Stunden nach dieser Dosis, denn dann stimmt „Zucker danach“ nicht."""
        c, lang = e.berechnet or e.bolus.zeit, timedelta(seconds=aw.DOSIS_VERLAUF)
        if dosis:
            return any(f.dosis and f.trifft(c - lang, max(c, e.bolus.zeit) + timedelta(hours=4)) for f in self.d.unlesbar)
        return any(f.rechnung and f.trifft(c - lang if f.nachlauf else c, c) for f in self.d.unlesbar)

    def gewechselt(self, e):
        return self.sorte_gewechselt(e.berechnet, self.damals(e)[1])

    def sorte_gewechselt(self, bis, pumpe):
        """Loop rechnet jede Dosis mit ihrer eigenen Sorte, dieses Programm nur mit einer."""
        ab = bis - timedelta(seconds=aw.DOSIS_VERLAUF)
        ab = min([ab, *(p.beginn for p in pumpe if (p.ende or bis) > ab)])      # eine lange Pause behaelt die Sorte von ihrem Beginn
        zeiten = [ab, bis, *(w[1] for w in self.d.insulin if w[0] <= bis and ab < w[1] < bis)]      # auch hin und wieder zurück
        return len({INSULIN[self.stand(z, bis)["Insulin"]] for z in zeiten}) > 1

    def unvollstaendig(self, e, ohne=()):
        """Fehlte damals etwas, das sie erst später eingetragen, geändert oder gelöscht hat, und wäre Loops Zahl damit anders?"""
        c = e.berechnet
        ab, essen_ab = c - timedelta(seconds=aw.DOSIS_VERLAUF), c - timedelta(seconds=aw.KH_VERLAUF)
        isst = lambda b: b.gramm > 0 and (b.kh_zeit or b.zeit) >= essen_ab      # älteres Essen sieht Loop nicht mehr an, CarbStore.swift:1149
        kern = lambda b: (b.zeit, *((b.gramm, b.kh_zeit, b.kh_dauer) if isst(b) else (0, None, None)), b.einheiten, b.spaeter, b.dauer)
        lief = lambda p: p.beginn < c and (p.ende or c) > ab
        angaben = lambda boli, pumpe: ({kern(b) for b in boli[:-1] if b.zeit >= ab and (b.einheiten or isst(b))}, {(p.beginn, p.ende, p.rate, p.prozent) for p in pumpe if lief(p)})
        damals, heute = self.damals(e)[:2], self.richtig(e)[:2]
        zeiten = [c, *(b.zeit for b in damals[0][:-1] + heute[0][:-1] if b.einheiten and b.zeit >= ab), *(p.beginn for p in damals[1] + heute[1] if lief(p))]
        if angaben(*damals) == angaben(*heute) and all(self.stand(z, c) == self.stand(z) for z in zeiten):
            return False
        modell = lambda z, wissen: la.MODELLE[INSULIN[self.stand(z, wissen)["Insulin"]]]
        if e.fingertest or self.gewechselt(e) or self.zu_alt_geloescht(e) or e.id in self.unklar or any(modell(z, c) != modell(z, datetime.max) for z in zeiten):      # das rechnet dieses Programm nicht nach
            return True
        alt, neu = self.vorschlag(e, ohne=ohne)[0], self.vorschlag(e, True, ohne)[0]
        return alt is None or neu is None or abs(alt - neu) > 0.05 + 1e-9


# --- Was die App als „Noch offen“ zeigt. Dieselben Regeln wie dort, verglichen werden ganze Minuten --------------
_minute = lambda z: z.replace(second=0, microsecond=0)
TREND_AUS = timedelta(minutes=15)      # aus so vielen Minuten macht Loop den Trend
RUHE = 254                           # Sekunden: So lange nach einem Durchgang stößt ein neuer Wert oder App-Start keinen eigenen an (4,2 Minuten, dazu die Zeit zum Rechnen)
VOR = 2                              # Sekunden: So lange vor der Zeit im Durchgang kann Loop den Trend gerechnet haben
GENAU = 0.001                        # IE, so genau trifft das Programm Loops Zahl vor dem Abrunden
GLEICH = 0.05 + 1e-9                 # bis dahin gilt die nachgerechnete Zahl als dieselbe
FAST = timedelta(minutes=4)          # die App wählt Uhrzeiten in 5er-Schritten: bis 4 Minuten Unterschied ist es dasselbe Ereignis


def _offene_abbrueche(d):
    """Eine Pause oder der nächste verzögerte Bolus bricht einen verzögerten Bolus ab. Fehlt der Abbruch oder steht er zu spät, zählt Insulin, das nie kam. Gibt (Eintrag, Zeit des Ereignisses)."""
    pausen, verz, aus = [p.beginn for p in d.pumpe if not p.geloescht and p.geplant is None], [e for e in d.eintraege if e.bolus.verzoegert], []
    for e in verz:
        von = _minute(e.bolus.zeit)
        bis = _minute(e.abbruch) - FAST if e.abbruch else von + timedelta(seconds=e.bolus.dauer)
        zeiten = [z for z in pausen if von <= _minute(z) < bis] + [x.bolus.zeit for x in verz if von < _minute(x.bolus.zeit) < bis]
        if e.abbruch and e.geplant and _minute(e.abbruch) - _minute(e.bolus.zeit + timedelta(seconds=e.geplant["dauer"])) > FAST:      # der Abbruch steht hinter dem geplanten Ende
            zeiten.append(e.bolus.zeit + timedelta(seconds=e.geplant["dauer"]))
        if zeiten:
            aus.append((e, min(zeiten)))
    return aus


def _dosen_in_pause(d):
    """Dosen aus der Pumpe mitten in einer eingetragenen Pause: Die Zeiten der Pause stimmen nicht, das Insulin kam nie an oder es kam vom Pen. Gibt (Eintrag, bis wann Loop damit falsch rechnet)."""
    pausen, aus = [(p.beginn, p.ende or datetime.max) for p in d.pumpe if not p.geloescht and p.pause], []
    for e in d.eintraege:
        enden = [ende for beginn, ende in pausen if e.pumpe and e.bolus.einheiten and _minute(beginn) < _minute(e.bolus.zeit) < _minute(ende) - FAST]
        if enden:
            aus.append((e, max(enden)))
    return aus


def auswerten(d: AppDaten, grenzen=None, pumpe=None, vergleich=None):
    """`pumpe`: Pumpendaten aus Glooko, falls ein Export danebenliegt. Er dient nur zum Vergleich, gerechnet wird mit der App-Datei. `vergleich`: der fertige Vergleich, wenn es ihn schon gibt."""
    if not any(e.bolus.einheiten > 0 for e in d.eintraege) and not any(f.dosis for f in d.unlesbar):
        raise EinleseFehler("In der Datendatei steht noch keine eigene Dosis.")
    r, aus, gerechnet, unsicher, offen, in_pause = Rechner(d, grenzen), [], [], [], _offene_abbrueche(d), _dosen_in_pause(d)
    vergleich = vergleich or (pv.vergleiche(d, pumpe) if pumpe else None)
    stoerungen = vergleich.stoerungen() if vergleich else []
    for e in d.eintraege:
        b = e.bolus
        if b.einheiten <= 0:
            continue
        a = r.auswerter(r.stand(b.zeit))
        x = a.anfang(b)
        x.note, x.id, x.zeit, x.zucker = e.note, e.id, e.ort, e.fingertest or x.zucker
        if e.loop is None:
            x.hinweis = OHNE[e.ohne]
        else:
            x.loop, x.grund = e.loop, e.grund
            warum = "nicht alles in der Datei ist lesbar" if r.unlesbar(e) else "mit einem Fingertest gerechnet" if e.fingertest else "bis 16 Stunden nach einem Wechsel des Insulins" if r.gewechselt(e) else "kurz nach den geplant gelöschten Zuckerwerten" if r.zu_alt_geloescht(e) else None
            pc, l = (None, None) if warum else r.vorschlag(e)
            warum, l = warum or pc is None and (FEHLT if d.fehlt_bis and e.zucker_zeit < d.fehlt_bis else l), None
            if pc is not None and abs(pc - e.loop) > GLEICH:
                l = r.funkluecke(e)
                warum = None if l else r.nicht_sicher(e)
                unsicher += [(e, warum)] if warum else []
            if warum:
                r.unklar[e.id] = warum
            else:
                x.nachgerechnet = pc
                gerechnet.append((e, x, l))
            x.vergleich = a.richtung(x)
            if e.ort.date().isoformat() in d.besonders:
                x.hinweis, x.zaehlt = "Besonderer Tag, zählt beim Vergleich nicht mit", False
            elif any(um < e.berechnet and v.bolus.zeit >= e.berechnet - timedelta(seconds=aw.DOSIS_VERLAUF) for v, um in offen if v.id != e.id):
                x.hinweis, x.zaehlt = "Davor wurde ein verzögerter Bolus abgebrochen, der Abbruch fehlt oder steht zu spät", False
            elif any(v.id == e.id or v.bolus.zeit <= e.berechnet and e.berechnet - timedelta(seconds=aw.DOSIS_VERLAUF) <= bis for v, bis in in_pause):
                x.hinweis, x.zaehlt = "Davor oder dabei liegt eine Dosis aus der Pumpe in einer eingetragenen Pause, eines davon stimmt nicht", False
            elif any(t <= e.berechnet and e.berechnet - timedelta(seconds=aw.DOSIS_VERLAUF) <= t for t in stoerungen):
                x.hinweis, x.zaehlt = "Dabei oder in den rund 16 Stunden davor passen App und Pumpenexport nicht zusammen", False
            elif vergleich and any(timedelta(0) <= e.bolus.zeit - p.welt < timedelta(hours=4) for p in vergleich.essen):
                x.hinweis, x.zaehlt = "Dabei oder in den 4 Stunden davor stehen an der Pumpe andere Gramm als in der App", False
            elif r.unlesbar(e, dosis=True):
                x.hinweis, x.zaehlt = "Dabei oder in der Nähe ist ein Eintrag in der Datei nicht lesbar", False
            elif r.unvollstaendig(e, l[0] if l else ()) or not l and pc is not None and r.fehlte(e)[0] and r.unvollstaendig(e, (r.funkluecke(e) or ((),))[0]):      # passt Loops Zahl mit und ohne Lücke, beides prüfen
                x.hinweis, x.zaehlt = "Als die App rechnete, fehlte ein Eintrag oder war falsch, er wurde erst später berichtigt", False
            else:
                a.vergleiche(x, b)
        if d.fehlt_bis and b.zeit < d.fehlt_bis and x.hinweis == "Sensorlücke nach dem Bolus":
            x.hinweis = FEHLT
        aus.append(x)
    export = lambda e: bool(vergleich and vergleich.von and vergleich.von <= pv._uhr(d)(e.bolus.zeit) <= vergleich.bis)      # dann sagt es der Vergleich
    dosen = sorted((e for e in d.eintraege if e.bolus.einheiten > 0), key=lambda e: e.bolus.zeit)
    zweimal = [y for x, y in zip(dosen, dosen[1:]) if (x.bolus.einheiten, x.bolus.gramm, x.pumpe) == (y.bolus.einheiten, y.bolus.gramm, y.pumpe) and y.bolus.zeit - x.bolus.zeit <= timedelta(minutes=15) and not export(y)]
    if zweimal:
        r.hinweise.append("Diese Dosen stehen zweimal kurz hintereinander da, mit derselben Menge und denselben Gramm: " + ", ".join(f"{e.ort:%d.%m. %H:%M}" for e in zweimal)
                          + ". War es nur eine, ist eine zu viel eingetragen, und Loop rechnete danach mit zu viel Insulin. Bitte nachfragen und in der App löschen.")
    if offen:
        r.hinweise.append("Diese verzögerten Boli wurden an der Pumpe vermutlich abgebrochen, der Abbruch fehlt oder steht zu spät: " + ", ".join(f"{z:%d.%m. %H:%M}" for z in (v.ort for v, _ in offen))
                          + ". Loop rechnet danach mit zu viel Insulin. Bitte nachfragen.")
    if in_pause:
        r.hinweise.append("Diese Dosen aus der Pumpe liegen mitten in einer eingetragenen Pause: " + ", ".join(f"{e.ort:%d.%m. %H:%M}" for e, _ in in_pause)
                          + ". Entweder stimmen die Zeiten der Pause nicht, das Insulin kam nie an oder es kam vom Pen. Loop rechnet danach falsch. Bitte nachfragen.")
    if vergleich:
        r.hinweise += vergleich.hinweise()
    treffer = pv.nachkorrigiert(d, vergleich)
    if treffer:
        r.hinweise.insert(0, pv.nachkorrigiert_hinweis(treffer))
    wann = lambda l: ", ".join(f"{e.ort:%d.%m. %H:%M}" for e in l)
    trend = {art: [e for e, _, l in gerechnet if e.zucker_zeit and r.trend_anders(e, l[0] if l else ()) == art] for art in ("alt", "neu")}
    if trend["alt"]:
        r.hinweise.append(f"Bei diesen Vorschlägen rechnete Loop noch mit dem Trend von davor: {wann(trend['alt'])}. Das passt, wenn sie kurz davor „Neu suchen“ getippt hat. Steht im Startprotokoll zu dieser Zeit ein App-Start, stimmt etwas nicht, dann bitte klären.")
    if trend["neu"]:
        r.hinweise.append(f"Bei diesen Vorschlägen hatte Loop den Trend kurz davor neu gerechnet: {wann(trend['neu'])}. Das passt nach einem App-Start. Steht im Startprotokoll zu dieser Zeit keiner, stimmt etwas nicht, dann bitte klären.")
    if unsicher:
        r.hinweise.append("Diese Vorschläge kann das Programm nicht nachrechnen, denn nicht alles, was Loop da wusste, steht in der Datei: " + ", ".join(f"{e.ort:%d.%m. %H:%M} ({w})" for e, w in unsicher)
                          + ". Das heißt nicht, dass etwas falsch ist. Loops Zahl und der Vergleich zählen wie sonst.")
    luecken = [(e, x, l) for e, x, l in gerechnet if l]
    if luecken:
        zahl = lambda v: f"{v:.2f}".replace(".", ",")
        sicher = d.durchgaenge is not None                      # dann steht in der Datei, wie viele Werte fehlten
        lang = lambda n: f"{5 * n} Minuten" if n < 36 else f"{zahl(n / 12).removesuffix(',00')} Stunden"
        wann = ", ".join(f"{e.ort:%d.%m. %H:%M} ({'' if sicher else 'mindestens '}{lang(len(n))} ohne Werte, App {zahl(e.loop)} E, mit allen Werten {zahl(x.nachgerechnet)} E)" for e, x, (n, _) in luecken)
        if not sicher and any(abs(x.nachgerechnet - e.loop) > GLEICH for e, x, l in gerechnet if not l):      # dann stimmt vielleicht die Rechnung nicht, und nichts wird damit erklärt
            r.hinweise.append(f"Bei diesen Vorschlägen könnte eine Funklücke der Grund für den Unterschied sein: {wann}. Weil auch andere Zahlen abweichen, gilt das hier nicht als Erklärung.")
        else:
            r.hinweise.append(f"Diese Vorschläge rechnete Loop {'' if sicher else 'vermutlich '}gleich nach einer Funklücke, als die Werte davor noch nicht nachgeliefert waren: {wann}. "
                              + ("Das ist kein Fehler." if sicher else "War das iPhone da nicht in der Nähe des Sensors, passt das. Sonst oder wenn es öfter vorkommt, bitte klären."))
            for _, x, (_, ie) in luecken:
                x.nachgerechnet = ie
    abweichung = [abs(x.nachgerechnet - e.loop) for e, x, _ in gerechnet]
    weit = sum(v > 0.3 + 1e-6 for v in abweichung)
    if weit:
        r.hinweise.append(f"Bei {weit} von {len(abweichung)} Vorschlägen rechnet dieses Programm mehr als 0,3 E anders als die App, "
                          f"höchstens {f'{max(abweichung):.2f}'.replace('.', ',')} E. Das bitte zuerst klären.")
    return aw.Ergebnis(aus, _datenbank_neu(d, aus) + d.hinweise + r.hinweise, _ueberblick(d, r, aus, abweichung) | {"pumpenvergleich": vergleich.fuer_bericht() if vergleich else None, "nachkorrigiert": len(treffer), "nicht_nachgerechnet": dict(Counter(r.unklar.values()))})


FEHLT = "Zuckerwerte fehlen in der Datei"
ALTERT = timedelta(days=119)           # die App hebt Zuckerwerte 120 Tage auf (Umbauplan T22). Fehlt auch ein jüngerer, war es etwas anderes


def wie_geplant_geloescht(d) -> bool:
    """Fehlen am Anfang der Datei nur Zuckerwerte, die älter als 120 Tage sind?"""
    return bool(d.fehlt_bis) and _welt(d.erstellt) - max(z.zucker_zeit for z in dg.neue(d.durchgaenge) if d.beginn <= z.zucker_zeit < d.fehlt_bis) > ALTERT


def _datenbank_neu(d, ereignisse) -> list:
    """Der Satz ganz oben, wenn Loops Datenbank neu angefangen hat."""
    if not d.fehlt_bis:
        return []
    from kennzahlen import Uhr                                # erst hier, kennzahlen lädt selbst app_daten
    ort = Uhr(d).ort
    weg, n = [z.zucker_zeit for z in dg.neue(d.durchgaenge) if d.beginn <= z.zucker_zeit < d.fehlt_bis], sum(x.hinweis == FEHLT for x in ereignisse)
    boli = f"{n} {'Bolus' if n == 1 else 'Boli'} aus dieser Zeit {'ist' if n == 1 else 'sind'} darum nicht bewertbar. " if n else ""
    if wie_geplant_geloescht(d):
        return [f"Der Test dauert schon länger als 120 Tage. Zuckerwerte vor dem {ort(d.fehlt_bis):%d.%m.%Y} hat die App wie geplant gelöscht. {boli}Die Werte stehen noch in Dexcom Clarity und in den Dateien, die davor gesendet wurden. Bitte keine davon löschen."]
    von = weg[0]
    return [f"Achtung: Vom {ort(von):%d.%m.} bis {ort(d.fehlt_bis):%d.%m.%Y, %H:%M} Uhr fehlen alle Zuckerwerte, obwohl Loop sie damals hatte. Loops Datenbank hat neu angefangen. "
            + boli
            + f"Die Werte stehen noch in Dexcom Clarity{f', die bis zum Senden davor auch in {d.aeltere}' if d.aeltere else ''}. Das Programm holt sie nicht von selbst. Bitte klären, bevor du auswertest."]


def _umstand_tage(d):
    """Je Art die Tage, auch jeden dazwischen. Der Pod-Wechsel fehlt, er sagt nichts über den Tag."""
    tage = {}
    for u in d.umstaende:
        if u.art != "pod":
            erster, letzter = u.ort.date(), (u.ort_ende or u.ort).date()
            tage.setdefault(u.art, set()).update(erster + timedelta(days=i) for i in range((letzter - erster).days + 1))
    return {k: sorted(t) for k, t in tage.items()}


def _tage_nennen(d, art, tage) -> list:
    """Jeder Tag einzeln. Fehlt das Ende, nur der Beginn, sonst stünden hier vielleicht Wochen."""
    ab = min((u.ort.date() for u in d.umstaende if u.art == art and u.offen), default=None)
    besonders = [f"{t:%d.%m.}" for t in tage if t.isoformat() in d.besonders and ab and t >= ab]
    aus = [f"{t:%d.%m.}" + (" besonderer Tag" if t.isoformat() in d.besonders else "") for t in tage if not ab or t < ab]
    return aus + ([f"seit {ab:%d.%m.} ohne Ende, gilt bis zum Senden" + (f", {'besonderer Tag' if len(besonders) == 1 else 'besondere Tage'} darin: {' und '.join(besonders)}" if besonders else "")] if ab else [])


def _ueberblick(d, r, ereignisse, abweichung):
    """Ist alles angekommen? Je Tag Sensorwerte und Einträge."""
    stufen = sorted({ab for _, ab, *_ in d.uhr})
    werte = [(ab, r.stand(ab)["Uhr"]) for ab in stufen]
    uhren = lambda z: next((v for ab, v in reversed(werte) if ab <= z), werte[0][1])
    tag = lambda z: (z + timedelta(seconds=uhren(z))).date()
    sensor, eintrag = Counter(tag(z) for z, _ in d.zucker if z >= d.beginn), Counter(e.ort.date() for e in d.eintraege)
    erster, letzter = tag(d.beginn), tag(_welt(d.erstellt))
    tage = [erster + timedelta(days=i) for i in range((letzter - erster).days + 1)]
    ganze, soll = tage[1:-1], Counter(tag(d.beginn + timedelta(minutes=5 * i)) for i in range(int((_welt(d.erstellt) - d.beginn).total_seconds() // 300)))      # so viele Werte kann jeder Tag haben
    voll = [t for t in tage if soll[t] >= 12]                 # unter einer Stunde sagt nichts
    lauf = dg.ueberblick([z for z, _ in d.zucker], d.durchgaenge, tag, soll, voll, _welt(d.erstellt), d.beginn, d.fehlt_bis) if d.durchgaenge is not None else None
    for ab in ("laengste_ab", "stumm_ab") if lauf else ():
        from kennzahlen import Uhr                            # erst hier, kennzahlen lädt selbst app_daten
        lauf[ab] = lauf[ab] and Uhr(d).ort(lauf[ab]).strftime("%d.%m. %H:%M")      # Uhr vom iPhone, wie im Startprotokoll der App
    return {"tage": len(tage), "sensor": round(100 * sum(min(soll[t], sensor[t]) for t in voll) / sum(soll[t] for t in voll)) if voll else None,
            "ohne_sensor": [t.isoformat() for t in voll if sensor[t] < soll[t] / 2], "ohne_eintrag": [t.isoformat() for t in ganze if not eintrag[t]],
            "durchgaenge": lauf, "umstaende": {UMSTAENDE[k]: n for k, n in Counter(u.art for u in d.umstaende).items()},
            "umstand_tage": {UMSTAENDE[k]: _tage_nennen(d, k, tage) for k, tage in _umstand_tage(d).items()}, **d.zahlen, "fingertests": len(d.finger), "pumpe": len(r.wahr[1]), "besondere": len(d.besonders), "werte_staende": len({w[:2] for w in d.werte}),
            "vorschlaege": sum(x.loop is not None for x in ereignisse), "nachgerechnet": len(abweichung), "groesste_abweichung": round(max(abweichung), 2) if abweichung else None,
            "noten_spaet": sum(e.note_spaet for e in d.eintraege if e.loop is not None), "noten": {n: sum(x.note == n for x in ereignisse) for n in NOTEN}, "ohne_note": sum(e.note is None and e.loop is not None and not e.begrenzt for e in d.eintraege if e.bolus.einheiten > 0), "begrenzt": sum(e.begrenzt for e in d.eintraege if e.loop is not None),
            "note_und_ergebnis": [[n, k, sum(x.note == n and x.vergleich == k for x in ereignisse)] for n in NOTEN for k in ("weniger", "gleich", "mehr")],
            "fassung": str(d.kopf.get("fassung", "")), "erstellt": d.erstellt.strftime("%d.%m.%Y %H:%M")}
