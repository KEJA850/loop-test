"""Liest das echte PC-Programm (`loop-auswertung`), was der Kern an Kevin schickt, und kommt jede Angabe gleich heraus?

Aufruf in Ubuntu, nach `anschluss.py bauen`:
    taskset -c 0-3 nice -n 19 python3 -B -X utf8 datendatei.py zufall [von bis schritte]   Zufallsprotokolle aus dem Modell
    …                                                          muster [von bis tage]      erfundene Tage aus testdaten_app.py, einmal durch den Kern
    …                                                          vorlage <Ordner>           Tage aus der Vorlage, siehe vorlage_holen.mjs

Was in der Datei stehen muss, rechnet dieses Programm selbst aus dem Protokoll, nach DATENFORMAT.md und nicht nach dem Kern.
"""
import collections
import copy
import json
import os
import random
import re
import sys
import uuid
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

sys.dont_write_bytecode = True
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HIER)
import anschluss as an  # noqa: E402
import zufall as zu  # noqa: E402

m = an.m
PC = os.path.join(HIER, "..", "..", "loop-auswertung")
sys.path.insert(0, PC)
import app_daten as ad  # noqa: E402
import auswerten  # noqa: E402
import durchgaenge as dg  # noqa: E402

APP = {"fassung": "Testfassung 1", "loop_version": "3.14.15", "bau": "17", "iphone": "iPhone17,3", "ios": "27.1"}
NIE = {"stand", "geschrieben", "einrichtung", "merker", "zeitzonen", "gebucht", "rest", "vergleich", "loop_fehler", "fingertest_id", "nur", "notizen"}      # bruecke.md 2.6
ARTEN = dict(re.findall(r'(\w+): "([^"]+)"', re.search(r"const ARTEN = \{(.*?)\}", open(os.path.join(HIER, "..", "seite", "regeln.js"), encoding="utf-8").read())[1]))
zahl_gleich = 0


def gleich(was, soll, ist):
    global zahl_gleich
    assert soll == ist, f"{was}: soll {str(soll)[:700]}\n   ist {str(ist)[:700]}"
    zahl_gleich += 1


def baue(p, sensor, durchgaenge, start, erstellt, zuletzt=None, rechnungen=(), app=APP):
    """Beide Dateien aus dem echten Kern: {Name: Text}"""
    an.Rohr.sage({"tu": "dateien", "p": {"format": 1, **p}, "sensorwerte": sensor, "durchgaenge": durchgaenge, "startprotokoll": start, "erstellt": erstellt, "zuletzt": zuletzt, "rechnungen": list(rechnungen), "app": app})
    aus = an.Rohr.hoer()["fertig"]
    assert isinstance(aus, list), f"{aus}, laut Vertrag: {m.schema_fehler({'$ref': '#/$defs/protokoll'}, {'format': 1, **p})}"
    return dict(aus)


# ---- Was in der Datei stehen muss

def ohne(x, *weg):
    return {k: v for k, v in x.items() if k not in weg}


def wirkliches_ende(pumpe, x):
    """DATENFORMAT.md, `pumpe`: Löst eine neue die alte ab, endet die alte dort, eingetragen mit der neuen. Hier von vorne nach hinten, der Kern rechnet umgekehrt."""
    if x["geloescht"]:
        return x["ende"], x["ende_eingabe"]
    i = pumpe.index(x)
    danach = [y for j, y in enumerate(pumpe) if not y["geloescht"] and (m.ms(y["beginn"]), j) > (m.ms(x["beginn"]), i)]
    naechste = min(danach, key=lambda y: (m.ms(y["beginn"]), pumpe.index(y)), default=None)
    if naechste and (x["ende"] is None or m.ms(naechste["beginn"]) < m.ms(x["ende"])):
        return naechste["beginn"], x["ende_eingabe"] or naechste["eingabe"]
    return x["ende"], x["ende_eingabe"]


def erwartet(p):
    """Alle Listen außer `zucker` und `durchgaenge`."""
    def stand(e):
        return {**ohne(e, "vergleich", "loop_fehler", "frueher"), "loop": e["loop"] and ohne(e["loop"], "fingertest_id")}
    pumpe = []
    for x in p["pumpe"]:
        ende, eingabe = wirkliches_ende(p["pumpe"], x)
        pumpe.append({**x, "ende": ende, "ende_eingabe": eingabe})
    return {"eintraege": [{**stand(e), "frueher": [{"bis": f["bis"], "stand": stand(f["stand"])} for f in e["frueher"]]} for e in p["eintraege"]], "pumpe": pumpe,
            **{l: [ohne(x, "nur") for x in p[l]] for l in ("werte", "insulin", "pumpenuhr")}, "umstaende": p["umstaende"], "tage": p["tage"]}


def zeittext(t, p):
    """Messzeit in Tausendsteln als Text, in der Zeitzone, die das iPhone da hatte."""
    zonen = p["zeitzonen"]
    zone = next((z["zone"] for z in reversed(zonen) if m.ms(z["ab"]) <= t), zonen[0]["zone"])
    o = datetime.fromtimestamp(t // 1000, ZoneInfo(zone))
    ab = int(o.utcoffset().total_seconds() // 60)
    return f"{o:%Y-%m-%dT%H:%M:%S}.{t % 1000:03d}{'-' if ab < 0 else '+'}{abs(ab) // 60:02d}:{abs(ab) % 60:02d}"


# ---- Die Prüfung

def felder(x):
    if isinstance(x, dict):
        for k, v in x.items():
            yield k
            yield from felder(v)
    elif isinstance(x, list):
        for v in x:
            yield from felder(v)


def pruefe(p, sensor, durchgaenge, start, erstellt, zuletzt=None, rechnungen=(), app=APP, hinweise_erlaubt=()):
    dateien = baue(p, sensor, durchgaenge, start, erstellt, zuletzt, rechnungen, app)
    tag, beginn = erstellt[:10], m.ms(p["test_beginn"])
    gleich("Namen", [f"loop-test-{tag}.json", f"notizen-{tag}.txt"], list(dateien))
    text, notizen = dateien.values()
    d = json.loads(text)
    # Die Datei selbst, Feld für Feld
    gleich("Listen und Kopf", {*ad.FELDER[""], *ad.NEUE_LISTEN}, set(d))
    gleich("Kopf", [1, app, "mg/dL", erstellt, p["test_beginn"]], [d[k] for k in ("format", "app", "einheit", "erstellt", "test_beginn")])
    gleich("nichts, was nur die App braucht", set(), NIE & set(felder(d)) - {"stand"})      # `frueher.stand` heißt genauso und gehört hinein
    for name, soll in erwartet(p).items():
        gleich(f"{name}, Anzahl", len(soll), len(d[name]))
        for i, (x, y) in enumerate(zip(soll, d[name])):
            gleich(f"{name}[{i}]", x, y)
    zucker = [(int(t), 40 if art == "tief" else 400 if art == "hoch" else w, art) for t, w, art in sensor if t >= beginn] + [(m.ms(f["zeit"]), f["wert"], "f") for f in p["fingertests"] if not f["geloescht"]]
    fertig = {m.ms(f["zeit"]): f["zeit"] for f in p["fingertests"] if not f["geloescht"]}
    gleich("zucker", [[fertig[t] if art == "f" else zeittext(t, p), w, art] for t, w, art in sorted(zucker, key=lambda z: z[0])], d["zucker"])
    lesbare = {}
    for z in durchgaenge:
        try:
            z = json.loads(z)
        except ValueError:
            continue
        gut, kaputt, _ = dg.lies([z], lambda t: ad._welt(ad._zeit(t, "")))
        if gut and m.ms(z[0]) >= beginn:
            lesbare.setdefault(m.ms(z[0]), z)
    gleich("durchgaenge", [lesbare[t] for t in sorted(lesbare)], d["durchgaenge"])
    # Was das PC-Programm daraus macht
    a = ad.lies(text)
    # Der Zufall erfindet auch Zahlen von Loop ohne Messzeit und ohne Fingertest. Die muss der PC melden, genau so viele
    ohne_zeit = sum(bool(s["loop"]) and not s["loop"]["zucker_zeit"] and not s["loop"]["fingertest"] for e in p["eintraege"] for s in [e, *(f["stand"] for f in e["frueher"])])
    soll = [f"In der Datei steht nichts, wo etwas stehen muss: loop.zucker_zeit ({ohne_zeit} mal). Diese Felder braucht das Programm, bitte sofort klären."] if ohne_zeit else []
    # Wer die ganze Zeit in einer Zone ohne Abstand ist, sieht am PC aus wie eine App, die den Abstand vergisst. Das meldet er, und das darf er nur dann
    in_weltzeit = lambda l: bool(l) and all(t.endswith("+00:00") for t in l)
    gemessen, eingaben = [z[0] for z in d["zucker"] if z[2] != "f"] + [z[0] for z in d["durchgaenge"]], [e["eingabe"] for e in p["eintraege"]]
    if (in_weltzeit(gemessen) or in_weltzeit(eingaben)) and any(abs(ad._abstand(w["abstand"])) >= 900 for w in p["pumpenuhr"]):
        soll.append("Die Zeiten in der Datei stehen in Weltzeit, die Pumpe zeigt aber eine andere Uhrzeit. Vermutlich schreibt die App den Abstand nicht dazu, dann stimmen Tag und Uhrzeit im Bericht nicht. Bitte sofort klären.")
    gleich("Hinweise am PC", soll, [h for h in a.hinweise if not any(re.search(e, h) for e in hinweise_erlaubt)])
    gleich("nicht lesbar am PC", ([], set()), (a.unlesbar, a.nirgends))
    gleich_am_pc(p, d, a)
    pruefe_notizen(p, notizen, d, a, start, durchgaenge, zuletzt, rechnungen, app)
    return d, a


welt = lambda t: t and ad._welt(datetime.fromisoformat(t))


def gleich_am_pc(p, d, a):
    """Nach dem Einlesen: dieselben Mengen, Zeiten und Stände wie im Protokoll."""
    gleich("PC, Kopf", (d["app"], False, welt(d["erstellt"]), welt(p["test_beginn"])), (a.kopf, a.mmol, ad._welt(a.erstellt), a.beginn))
    je = {e.id: e for e in a.alle}
    gleich("PC, Einträge", (sorted(e["id"] for e in p["eintraege"]), [e["id"] for e in p["eintraege"]]), (sorted(je), a.reihenfolge))
    dauer = {"schnell": 1800, "normal": 10800, "langsam": 18000, None: None}
    for e in p["eintraege"]:
        x, wo = je[e["id"]], f"PC, Eintrag {e['id']}"
        staende = [(e["eingabe"] if not i else e["frueher"][i - 1]["bis"], s) for i, s in enumerate([*(f["stand"] for f in e["frueher"]), e])]
        gleich(wo + ", Zahl der Stände", len(staende) + bool(e["geloescht"]), len(x.staende))
        for (ab, s), (pc_ab, b) in zip(staende, x.staende):
            v = s["verzoegert"] or {"spaeter": 0, "dauer_h": 0}
            gleich(wo, (welt(ab), welt(s["zeit"]), s["dosis"] or 0, s["gramm"] or 0, bool(s["verzoegert"]), welt(s["essen_zeit"]), dauer[s["tempo"]], v["spaeter"], v["dauer_h"] * 3600),
                   (pc_ab, b.zeit, b.einheiten, b.gramm, b.verzoegert, b.kh_zeit, b.kh_dauer, b.spaeter, b.dauer))
        if e["geloescht"]:
            gleich(wo + ", gelöscht", (welt(e["geloescht"]), None), x.staende[-1])
        l, note = e["loop"], e["bewertungen"][-1]["note"] if e["bewertungen"] else None
        gleich(wo + ", Vergleich", (l and l["ie"], l and welt(l["berechnet"]), None if l else e["ohne_vergleich"], note, l and l["fingertest"] and l["fingertest"][1], l and welt(l["zucker_zeit"]), bool(l and l["begrenzt"]), l and l["ie_genau"],
                                    (l["zucker"], l["insulin_aktiv"], l["essen_aktiv"]) if l else (None, None, None)), (x.loop, x.berechnet, x.ohne, x.note, x.fingertest, x.zucker_zeit, x.begrenzt, x.genau, x.davor))
        gleich(wo + ", Null", l and l["null_grund"] and ad.NULL[l["null_grund"]], x.grund)
        v = e["verzoegert"] or {}
        gleich(wo + ", Rest", (e["womit"] == "pumpe", e["gegen_unterzucker"], welt(v.get("abgebrochen")), v.get("geplant") and (v["geplant"]["dosis"], v["geplant"]["spaeter"], v["geplant"]["dauer_h"] * 3600), datetime.fromisoformat(e["zeit"]).replace(tzinfo=None)),
               (x.pumpe, x.gegen, x.abbruch, x.geplant and (x.geplant["einheiten"], x.geplant["spaeter"], x.geplant["dauer"]), x.ort))
    gleich("PC, Zahlen", {"eintraege": sum(not e["geloescht"] for e in p["eintraege"]), "geloescht": sum(bool(e["geloescht"]) for e in p["eintraege"]), "geaendert": sum(bool(e["frueher"]) and not e["geloescht"] for e in p["eintraege"])}, a.zahlen)
    for x, y in zip(p["pumpe"], a.pumpe):
        ende, eingabe = wirkliches_ende(p["pumpe"], x)
        prozent = x["prozent"] and (100 + x["prozent"] if x["art"] == "mehr" else 100 - x["prozent"])
        gleich(f"PC, Pumpe {x['id']}", (welt(x["eingabe"]), welt(x["geloescht"]), welt(x["beginn"]), welt(ende), welt(x["geplant"]), 0.0 if x["art"] == "pausiert" else x["rate"], prozent, welt(eingabe), x["art"]),
               (y.eingabe, y.geloescht, y.beginn, y.ende, y.geplant, y.rate, y.prozent, y.ende_eingabe, y.art))
    minute = lambda t: int(t[:2]) * 60 + int(t[3:])
    nach_eingabe = lambda l: sorted(l, key=lambda w: welt(w["eingabe"]))
    gleich("PC, Werte", [(welt(w["eingabe"]), welt(w["ab"]), w["name"], [(minute(z[0]), *map(float, z[1:])) for z in w["zeilen"]]) for w in nach_eingabe(p["werte"])], a.werte)
    gleich("PC, Insulin", [(welt(w["eingabe"]), welt(w["ab"]), "Insulin", w["name"]) for w in nach_eingabe(p["insulin"])], a.insulin)
    gleich("PC, Uhr", [(welt(w["eingabe"]), welt(w["ab"]), "Uhr", ad._abstand(float(w["abstand"]))) for w in nach_eingabe(p["pumpenuhr"])], a.uhr)
    gleich("PC, besondere Tage", {t["datum"] for t in p["tage"]}, a.besonders)
    gleich("PC, Fingertests", sorted((welt(f["zeit"]), f["wert"]) for f in p["fingertests"] if not f["geloescht"]), a.finger)
    gleich("PC, Zucker", sorted({welt(z[0]): z[1] for z in d["zucker"] if z[2] != "f"}.items()), a.zucker)
    gleich("PC, kalibriert", {welt(z[0]) for z in d["zucker"] if z[2] == "k"}, a.kalibriert)
    gleich("PC, Umstände", sorted((welt(u["beginn"]), u["art"], welt(u["ende"])) for u in p["umstaende"] if not u["geloescht"]) if not any(u["art"] == "krank" for u in p["umstaende"]) else None,
           sorted((u.beginn, u.art, u.ende) for u in a.umstaende) if not any(u["art"] == "krank" for u in p["umstaende"]) else None)      # „krank“ ohne Ende gilt am PC bis zum Senden
    gleich("PC, Durchgänge", [(welt(z[0]), welt(z[1]), *z[2:]) for z in d["durchgaenge"]], [tuple(getattr(x, n) for n in x.__dataclass_fields__) for x in a.durchgaenge])


def pruefe_notizen(p, text, d, a, start, durchgaenge, zuletzt, rechnungen, app):
    schoen = lambda t: f"{t[8:10]}.{t[5:7]}.{t[:4]}, {t[11:16]}"
    kopf, technik = text.split("\nTECHNIK\n\n")
    zeilen = text.split("\n")
    alle = [n for n in p["notizen"] if not n["geloescht"] and n["text"]]
    gleich("Notizen, Kopf", [f"Notizen zur {app['fassung']}", f"Erstellt: {schoen(d['erstellt'])} Uhr", f"Anzahl: {len(alle)}"], zeilen[:3])
    # So findet der PC die neueste Datei, und so gehört sie zur Datendatei
    pfad = f"/root/kern-bau/notizen-probe-{os.getpid()}.txt"      # mehrere Läufe zugleich
    with open(pfad, "w", encoding="utf-8", newline="") as f:
        f.write(text)
    from pathlib import Path
    am_pc = auswerten._erstellt(Path(pfad))[0]
    os.remove(pfad)
    gleich("Notizen, Erstellt am PC", a.erstellt.strftime("%Y-%m-%d %H:%M"), am_pc)
    arten = {u["id"]: ARTEN[u["art"]] for u in p["umstaende"]}
    alte = [json.dumps(n, sort_keys=True) for n in (zuletzt or {}).get("notizen", [])]
    block = lambda l: "\n".join(f"{schoen(n['zeit'])} Uhr, Seite „{n['seite']}“, Zucker: {n['zucker']}{', Art: ' + arten[n['umstand']] if n['umstand'] else ''}\n{n['text']}\n" for n in sorted(l, key=lambda n: (m.ms(n["zeit"]), p["notizen"].index(n)), reverse=True))
    neu, alt = ([n for n in alle if (json.dumps(n, sort_keys=True) in alte) == da] for da in (False, True))
    gleich("Notizen", "\n".join(zeilen[:3]) + "\n" + (f"\nNEU SEIT DEM LETZTEN SENDEN\n\n{block(neu)}" if neu else "") + (f"\nSCHON GESENDET\n\n{block(alt)}" if alt else "") + ("" if alle else "\nKeine Notizen.\n"), kopf)
    luecken = []
    for von, bis in dg.luecken(a.durchgaenge, ad._welt(a.erstellt), a.beginn):
        ort = lambda z: next(t for t in (d["erstellt"], p["test_beginn"], *(x[0] for x in d["durchgaenge"])) if welt(t) == z)
        if bis == ad._welt(a.erstellt) and not any(x.zeit == bis for x in dg.neue(a.durchgaenge)):
            luecken.append(f"Lücke seit {schoen(ort(von))}, noch offen")
        else:
            bekannt = next(x.bekannt for x in a.durchgaenge if x.zeit == bis)
            v, b = schoen(ort(von)), schoen(ort(bis))
            luecken.append(f"Lücke {v} bis {b[12:] if v[:10] == b[:10] else b}" + ("" if bekannt is None else f", danach kannte Loop {bekannt} Wert{'e' * (bekannt != 1)} aus 2 Stunden"))
    gleich("Technik, Lücken wie am PC", luecken, [z for z in technik.split("\n") if z.startswith("Lücke")])
    gleich("Technik, Startprotokoll", [z for z in start if z], technik.split("\n")[:len([z for z in start if z])])
    unklar = []
    for e in p["eintraege"]:
        # Ein alter Stand mit `rechnet` ist kein Fehler: Sie hat den Eintrag geändert, während Loop noch rechnete
        fehlt = lambda s: s["ohne_vergleich"] == "unklar" and (s["vergleich"] != "rechnet" or s is e and e["id"] not in rechnungen)
        s = next((s for s in [e, *(f["stand"] for f in e["frueher"])] if fehlt(s)), None)
        if s:
            unklar.append(f"{schoen(e['zeit'])} Uhr, Eintrag {e['id']}: Loop konnte nicht rechnen ({s['loop_fehler'] or 'ohne Angabe'})")
    gleich("Technik, ohne Zahl", unklar, [z for z in technik.split("\n") if "Loop konnte nicht rechnen" in z])


# ---- Eingaben der Hülle, erfunden

def zeile(p, t, zucker, r):
    """Ein Durchgang, wie ihn die Hülle in die Tagesdatei schreibt."""
    if zucker is None:
        return [zeittext(t, p), None, "missingDataError:glucose", *[None] * 7]
    if r.random() < .05:
        return [zeittext(t, p), zeittext(zucker, p), r.choice(["glucoseTooOld", "bolusInProgress"]), None, None, None, None, 1.2, 0, r.randrange(1, 25)]
    rate = None if r.random() < .5 else round(r.uniform(-1, 3), 4)
    return [zeittext(t, p), zeittext(zucker, p), None, rate, None if rate is None else r.choice([0, 30]), round(r.uniform(40, 300), 1), round(r.uniform(20, 200), 1), round(r.uniform(-1, 8), 3), round(r.uniform(0, 60), 1), r.randrange(0, 25)]


def huelle(p, jetzt, r):
    """Sensorwerte alle 5 Minuten mit Ausfällen und Funklücken, dazu Loops Durchgänge mit halben und doppelten Zeilen."""
    beginn = m.ms(p["test_beginn"])
    ab = max(beginn - 20 * 60_000, jetzt - r.choice([2, 20, 60]) * 3_600_000)
    sensor, durchgaenge, t, luecke_bis = [], [], ab + r.randrange(300_000), 0
    while t < jetzt:
        x = r.random()
        art = "k" if x < .03 else "tief" if x < .06 else "hoch" if x < .09 else "s"
        sensor.append([t, 40 if art == "tief" else 400 if art == "hoch" else r.randrange(40, 401), art])
        if r.random() < .02:
            luecke_bis = t + r.randrange(10, 200) * 60_000
        if t >= luecke_bis:
            durchgaenge.append(json.dumps(zeile(p, t + r.randrange(1500, 6500), t, r), separators=r.choice([(",", ":"), (", ", ": ")])))
        elif r.random() < .1:
            durchgaenge.append(json.dumps(zeile(p, t + 5000, None, r)))
        t += 300_000 + r.randrange(-900, 900) + (r.random() < .02) * r.randrange(3_600_000)
    for _ in range(r.randrange(4)):
        if durchgaenge:
            i = r.randrange(len(durchgaenge))
            durchgaenge.insert(i, r.choice([durchgaenge[i], durchgaenge[i][:r.randrange(1, len(durchgaenge[i]))], "[]", '["x",1]']))
    if r.random() < .3:
        r.shuffle(durchgaenge)
    if not any(t >= beginn for t, _, _ in sensor):
        sensor.append([jetzt, 122, "s"])
    start = [f"{r.randrange(1, 28):02d}.01.2027, 07:02:11 Uhr: App gestartet", "", "Loop läuft"][:r.randrange(4)]
    return sensor, durchgaenge, start


# ---- Die drei Läufe

def lauf_zufall(von=1, bis=40, schritte=120):
    stand_zu_datei = {}
    folgen = 0
    for saat in range(von, bis + 1):
        r = random.Random(50_000 + saat)
        z = zu.Zufall(r, zu.LAGEN[saat % len(zu.LAGEN)], nur_modell=True)
        m.GEPRUEFT.clear()
        zuletzt = None
        for i in range(schritte):
            z.schritt()
            if i % 12 != 11 or z.p["einrichtung"]:
                continue
            # Die Lage „erster_tag“ hat Zahlen von vor dem Testbeginn. Die gibt es in Wirklichkeit nicht, und der PC nimmt sie nicht an
            if any(s["loop"] and m.ms(s["loop"]["berechnet"]) < m.ms(z.p["test_beginn"]) for e in z.p["eintraege"] for s in [e, *(f["stand"] for f in e["frueher"])]):
                continue
            k = z.kerne[0]
            p, jetzt = json.loads(json.dumps(zu.glatt(k.p))), z.u.jetzt
            sensor, durchgaenge, start = huelle(p, jetzt, r)
            try:
                d, _ = pruefe(p, sensor, durchgaenge, start, z.u.jetzt_text(), zuletzt, list(k.rechnungen), hinweise_erlaubt=ERLAUBT)
            except Exception as f:
                sys.exit(f"FEHLER Saat {saat} ({z.name}), Schritt {i}: {type(f).__name__} {f}")
            folgen += 1
            # Woran der Kern „Neu seitdem“ sieht, muss sich mit jeder Änderung in der Datei ändern. Sonst ginge sie verloren
            stand = json.dumps(zu.glatt(k._dateistand()), sort_keys=True)
            inhalt = json.dumps({n: d[n] for n in d if n not in ("erstellt", "app", "zucker", "durchgaenge")} | {"f": [x for x in d["zucker"] if x[2] == "f"]}, sort_keys=True)
            gleich("gleicher Stand, gleiche Datei", stand_zu_datei.setdefault(stand, inhalt), inhalt)
            if r.random() < .4:
                zuletzt = json.loads(json.dumps(zu.glatt(k._dateistand())))
    print(f"{folgen} Dateien aus {bis - von + 1} Zufallsfolgen, {zahl_gleich} Angaben gleich, kein Unterschied")


# Das sagt der PC zu Recht: Es steht so im Protokoll und ist keine Lücke in der Datei.
ERLAUBT = (r"^Umstand vom ",)


def aus_datei(d, ids=None):
    """Aus einer fremden Datendatei ein Protokoll, wie es der Kern geschrieben hätte. Erfundene haben kurze Kennungen und Zeiten ohne Bruchteile."""
    neu = {}
    kennung = lambda k: neu.setdefault(k, str(uuid.UUID(bytes=uuid.uuid5(uuid.NAMESPACE_OID, str(k)).bytes, version=4)).upper())
    zeit = lambda t: t and (t if "." in t else t[:19] + ".000" + t[19:])

    def stand(e):
        l = e["loop"] and {**e["loop"], "fingertest_id": None, "berechnet": zeit(e["loop"]["berechnet"]), "zucker_zeit": zeit(e["loop"]["zucker_zeit"]), "fingertest": e["loop"]["fingertest"] and [zeit(e["loop"]["fingertest"][0]), e["loop"]["fingertest"][1]],
                           **{n: 100 if n == "zucker" else 1 for n in ("zucker", "insulin_aktiv", "essen_aktiv") if e["loop"][n] is None}}
        v = e["verzoegert"] and {**e["verzoegert"], "abgebrochen": zeit(e["verzoegert"]["abgebrochen"])}
        hat = e["art"] != "nur_essen"
        return {**e, "id": kennung(e["id"]), "zeit": zeit(e["zeit"]), "eingabe": zeit(e["eingabe"]), "essen_zeit": zeit(e["essen_zeit"]), "loop": l, "verzoegert": v, "geloescht": zeit(e["geloescht"]), "vergleich": ("da" if l else "keiner") if hat else None,
                "loop_fehler": None, "bewertungen": [{**b, "zeit": zeit(b["zeit"])} for b in e["bewertungen"]]}

    zeiten = lambda x: {k: zeit(v) if k in ("ab", "eingabe", "beginn", "ende", "ende_eingabe", "geplant", "geloescht") else v for k, v in x.items()}
    finger = [{"id": kennung(f"f{i}"), "zeit": zeit(z[0]), "wert": z[1], "eingabe": zeit(z[0]), "geloescht": None} for i, z in enumerate(z for z in d["zucker"] if z[2] == "f")]
    p = {"stand": 1, "geschrieben": zeit(d["erstellt"]), "test_beginn": zeit(d["test_beginn"]), "einrichtung": None,
         "eintraege": [{**stand(e), "frueher": [{"bis": zeit(f["bis"]), "stand": ohne(stand(f["stand"]), "frueher")} for f in e["frueher"]]} for e in d["eintraege"]],
         "pumpe": [{**zeiten(x), "id": kennung(x["id"])} for x in d["pumpe"]], "fingertests": finger, "umstaende": [{**zeiten(x), "id": kennung(x["id"])} for x in d["umstaende"]], "notizen": [], "tage": d["tage"],
         **{l: [{**zeiten(x), "nur": False} for x in d[l]] for l in ("werte", "insulin", "pumpenuhr")}, "zeitzonen": [], "merker": {"uhr_antwort": None, "aenderung_fehlt": None}, "gebucht": [], "rest": {"folge": 0, "inhalt": None}}
    return p, kennung, zeit


def wieder_wie_vorher(d, neu, kennung, zeit, weg=("zucker", "insulin_aktiv", "essen_aktiv")):
    """Beide Dateien auf dieselbe Schreibweise gebracht, dann muss jedes Feld gleich sein."""
    def glatt(x, name=None):
        if isinstance(x, dict):
            return {k: (None if name == "loop" and k in weg else kennung(v) if k == "id" and not re.fullmatch(r"[0-9A-F-]{36}", str(v)) else glatt(v, k)) for k, v in x.items()}
        if isinstance(x, list):
            return [glatt(v) for v in x]
        if isinstance(x, str) and len(x) > 18 and x[10] == "T":
            return zeit(x)
        return int(x) if isinstance(x, float) and x == int(x) else x
    a, b = glatt(d), glatt(neu)
    gleich("dieselben Listen", set(a), set(b))
    for name in a:
        if name in ("app", "erstellt"):
            continue
        links, rechts = a[name], b[name]
        if name == "zucker":      # die Vorlage schreibt die Fingertests hintereinander ans Ende
            links, rechts = (sorted(l, key=lambda z: (m.ms(z[0]), z[2] == "f")) for l in (links, rechts))
        if isinstance(links, list):
            gleich(f"{name}, Anzahl", len(links), len(rechts))
            for i, (x, y) in enumerate(zip(links, rechts)):
                gleich(f"{name}[{i}]", x, y)
        else:
            gleich(name, links, rechts)


def lauf_muster(von=1, bis=6, tage=20):
    import testdaten_app
    ausgelassen = 0
    for saat in range(von, bis + 1):
        d = testdaten_app.erzeuge(tage, saat)
        # Manchmal ist schon die erfundene Datei nicht sauber: ein Nachtrag, eingetragen erst nach dem Senden
        if ad.lies(json.dumps(d)).unlesbar:
            ausgelassen += 1
            continue
        p, kennung, zeit = aus_datei(d)
        p["zeitzonen"] = [{"ab": zeit(d["test_beginn"]), "zone": "Europe/Zurich"}]
        sensor = [[m.ms(zeit(z[0])), z[1], z[2]] for z in d["zucker"] if z[2] != "f"]
        durchgaenge = [json.dumps([z[0], zeit(z[1]), *z[2:]]) for z in d["durchgaenge"]]
        neu, _ = pruefe(p, sensor, durchgaenge, [], zeit(d["erstellt"]), hinweise_erlaubt=ERLAUBT)
        wieder_wie_vorher(d, neu, kennung, zeit)
    print(f"{bis - von + 1 - ausgelassen} erfundene Dateien mit {tage} Tagen, {ausgelassen} ausgelassen, {zahl_gleich} Angaben gleich, kein Unterschied")


def lauf_vorlage(ordner):
    """Je Datei {datei: datenDatei(), pumpe: [{id, bis, ende_eingabe}]}. Aus der Vorlage kommt das Protokoll, daraus schreibt der Kern dieselbe Datei."""
    dateien = sorted(x for x in os.listdir(ordner) if x.endswith(".json"))
    ohne_sensor = 0
    for name in dateien:
        r = json.load(open(os.path.join(ordner, name), encoding="utf-8"))
        d = r["datei"]
        p, kennung, zeit = aus_datei(d)
        # In der Vorlage steht hier schon das wirkliche Ende. Im Protokoll steht das eigene, das Ablösen rechnet der Kern selbst
        eigene = {kennung(str(x["id"])): x for x in r["pumpe"]}
        for x in p["pumpe"]:
            x["ende"], x["ende_eingabe"] = zeit(eigene[x["id"]]["ende"]), zeit(eigene[x["id"]]["ende_eingabe"])
        p["zeitzonen"] = [{"ab": zeit(d["test_beginn"]), "zone": "Etc/GMT-1"}]      # die Vorlage steht fest auf 60 Minuten
        sensor = [[m.ms(zeit(z[0])), z[1], z[2]] for z in d["zucker"] if z[2] != "f"]
        try:
            neu = json.loads(list(baue(p, sensor, [json.dumps([zeit(z[0]), zeit(z[1]), *z[2:]]) for z in d["durchgaenge"]], [], zeit(d["erstellt"])).values())[0])
            wieder_wie_vorher(d, neu, kennung, zeit)
            if sensor:
                gleich_am_pc(p, neu, ad.lies(json.dumps(neu)))
            else:
                ohne_sensor += 1
        except Exception as f:
            sys.exit(f"FEHLER {name}: {type(f).__name__} {f}")
    print(f"{len(dateien)} Tage aus der Vorlage, {ohne_sensor} davon ohne Sensor, {zahl_gleich} Angaben gleich, kein Unterschied")


if __name__ == "__main__":
    was, rest = sys.argv[1], sys.argv[2:]
    {"zufall": lauf_zufall, "muster": lauf_muster, "vorlage": lauf_vorlage}[was](*(int(x) if x.isdigit() else x for x in rest))
