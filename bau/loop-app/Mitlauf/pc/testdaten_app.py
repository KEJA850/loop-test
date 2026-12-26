"""Erfindet eine Datendatei der Testfassung (DATENFORMAT.md): 90 Tage samt Zeitumstellung und allem, was im Alltag vorkommt.

Aufruf: python testdaten_app.py [Ordner] [Tage] [Saat]
"""
from __future__ import annotations

import json
import random
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import app_daten
import testdaten

BEGINN = datetime(2027, 1, 20, 0, 0)                       # Weltzeit
SOMMER, WINTER, PUMPE_UMGESTELLT = datetime(2027, 3, 28, 1, 0), datetime(2027, 10, 31, 1, 0), datetime(2027, 3, 30, 8, 0)
WERTE = {"Basalrate": [["00:00", 0.8]], "Kohlenhydrate zu Insulin": [["00:00", 10]], "Korrekturfaktor": [["00:00", 45]],
         "Korrekturbereich": [["00:00", 100, 110]], "Sicherheitsgrenze": [["00:00", 75]], "Maximaler Bolus": [["00:00", 12]], "Maximale Basalrate": [["00:00", 2]]}


def ort(z):
    """Ortszeit in der Schweiz mit Abstand zur Weltzeit."""
    return z.replace(tzinfo=timezone.utc).astimezone(timezone(timedelta(hours=2 if SOMMER <= z < WINTER else 1))).isoformat()


def erzeuge(tage=90, saat=7, beginn=BEGINN, luecken=None, automatik=False):
    """`luecken`: (von, bis) in Weltzeit, da war das iPhone zu weit weg. Die Werte kommen danach nach. None nimmt drei übliche, () keine.
    `automatik`: in `durchgaenge` steht wirklich, was die Automatik wollte (dauert bei 14 Tagen rund 8 Sekunden), sonst nur Platzhalter."""
    zufall = random.Random(saat)
    if luecken is None:                                     # eine Nacht, ein Einkauf, ein Nachmittag
        luecken = [(a, a + timedelta(minutes=d)) for t, h, d in ((5, 1, 200), (17, 15, 40), (33, 12, 130)) if t < tage for a in [beginn + timedelta(days=t, hours=h)]]
    zucker, boli = testdaten._simuliere(tage, zufall)
    zeit = lambda m: beginn + timedelta(minutes=m)
    d = {"format": 1, "app": {"fassung": "ERFUNDEN", "loop_version": "3.14.15", "bau": "1", "iphone": "iPhone", "ios": "26.2"}, "einheit": "mg/dL",
         "erstellt": ort(zeit(tage * 1440)), "test_beginn": ort(beginn),
         "zucker": [[ort(zeit(m)), round(w), "tief" if w <= 40 else "hoch" if w >= 400 else "s"] for m, w in zucker if zufall.random() > 0.01],
         "eintraege": [], "pumpe": [], "tage": [], "insulin": [{"name": "NovoRapid", "ab": ort(beginn), "eingabe": ort(beginn)}],
         "werte": [{"name": n, "ab": ort(beginn), "eingabe": ort(beginn), "zeilen": z} for n, z in WERTE.items()],
         "pumpenuhr": [{"abstand": 60, "ab": ort(beginn), "eingabe": ort(beginn)}]}
    if zeit(tage * 1440) > PUMPE_UMGESTELLT:
        d["pumpenuhr"].append({"abstand": 120, "ab": ort(PUMPE_UMGESTELLT), "eingabe": ort(PUMPE_UMGESTELLT)})
    if tage > 45:
        d["werte"].append({"name": "Basalrate", "ab": ort(zeit(40 * 1440 + 600)), "eingabe": ort(zeit(40 * 1440 + 700)), "zeilen": [["00:00", 0.8], ["06:00", 0.9]]})
    for i, (m, dosis, gramm) in enumerate(boli, 1):
        z, verspaetet = zeit(m), zufall.random() < 0.05
        e = {"id": str(i), "art": "nur_essen" if not dosis else "mahlzeit", "zeit": ort(z), "eingabe": ort(z + timedelta(minutes=40 if verspaetet else 1)),
             "gramm": gramm, "essen_zeit": ort(z), "tempo": "normal", "gegen_unterzucker": not dosis, "dosis": round(dosis, 2) if dosis else None,
             "womit": "pumpe" if dosis else None, "verzoegert": None, "loop": None, "ohne_vergleich": "nachtrag" if dosis else None,
             "_rechnen": bool(dosis) and not verspaetet,
             "bewertungen": [], "frueher": [], "geloescht": None}
        if not dosis:
            e["tempo"] = "schnell"
        elif zufall.random() < 0.08:
            e["tempo"], e["essen_zeit"] = "langsam", ort(z + timedelta(minutes=20))
        elif zufall.random() < 0.04:
            e["womit"] = "pen"
        elif zufall.random() < 0.03 and dosis > 1:
            e["verzoegert"] = {"spaeter": 1.0, "dauer_h": 2, "abgebrochen": None, "geplant": None}
            e["ohne_vergleich"], e["_rechnen"] = "verz", False
        d["eintraege"].append(e)
    n = len(d["eintraege"])
    for tag in range(3, tage, 11):                          # Pod-Störung, weniger Basal, mehr Basal in Prozent
        art = ("pausiert", "weniger", "mehr")[tag % 3]
        von = zeit(tag * 1440 + 600)
        d["pumpe"].append({"id": f"p{tag}", "art": art, "beginn": ort(von), "ende": ort(von + timedelta(hours=2)), "ende_eingabe": ort(von + timedelta(hours=2)) if art == "pausiert" else None, "geplant": None if art == "pausiert" else ort(von + timedelta(hours=2)), "rate": 0.4 if art == "weniger" else None,
                           "prozent": 30 if art == "mehr" else None, "eingabe": ort(von), "geloescht": None})
        d["zucker"].append([ort(von + timedelta(minutes=2)), 118, "f"])
    for tag in range(6, tage, 20):
        d["tage"].append({"datum": (beginn + timedelta(days=tag)).date().isoformat(), "besonders": True})
    kopie = json.loads(json.dumps(d["eintraege"][n // 2]))
    spaeter = (datetime.fromisoformat(kopie["eingabe"]) + timedelta(minutes=3)).isoformat()
    d["eintraege"].append(kopie | {"id": str(n + 1), "geloescht": spaeter, "_rechnen": False, "ohne_vergleich": "nachtrag" if kopie["dosis"] else None})      # doppelt, dann gelöscht
    e = next(e for e in d["eintraege"][n // 3:] if e["art"] == "mahlzeit" and e["_rechnen"])
    stand = {k: v for k, v in e.items() if k not in ("frueher", "_rechnen")} | {"dosis": round(e["dosis"] + 1, 2)}
    e["frueher"] = [{"bis": (datetime.fromisoformat(e["eingabe"]) + timedelta(minutes=5)).isoformat(), "stand": stand}]      # vertippt, dann berichtigt
    d["zucker"].sort(key=lambda z: datetime.fromisoformat(z[0]))
    d["durchgaenge"], d["umstaende"] = _durchgaenge(d, luecken, random.Random(saat + 1000)), _umstaende(d, beginn, tage, random.Random(saat + 2000))
    d = _mit_vorschlaegen(d, zufall, luecken)
    return _mit_automatik(d) if automatik else d


def _mit_automatik(d):
    import automatik as au
    je = {x.zeit: x for x in au.durchgaenge(app_daten.lies(json.dumps(d)))}
    for z in d["durchgaenge"]:
        x = je[app_daten._welt(datetime.fromisoformat(z[0]))]
        if e := x.empfehlung:
            z[3:8] = [*((None, None) if x.genau == e.plan else (round(x.genau, 4), 30)), round(e.ende, 1), round(e.tief, 1), round(x.insulin, 3)]
    return d


def _durchgaenge(d, luecken, zufall):
    """Ein Durchgang ein paar Sekunden nach jedem Wert. In einer Lücke keiner, danach fehlen die nachgelieferten Werte beim ersten noch."""
    aus, da, fehlt = [], [], []
    for text, wert, art in d["zucker"]:
        if art == "f":
            continue
        w = datetime.fromisoformat(text)
        welt = w.astimezone(timezone.utc).replace(tzinfo=None)
        if any(a <= welt < b for a, b in luecken):
            fehlt.append(welt)
            continue
        zeit = w + timedelta(milliseconds=zufall.randrange(1500, 6500))
        da.append(welt)
        grenze = zeit.astimezone(timezone.utc).replace(tzinfo=None) - timedelta(hours=2)
        da = [x for x in da if x >= grenze]
        aus.append([zeit.isoformat(timespec="milliseconds"), text, None, None, None, wert, wert, 0, 0, len(da)])      # Empfehlung und Vorhersage: nur Platzhalter
        da, fehlt = sorted([*da, *(x for x in fehlt if x >= grenze)]), []
    return aus


def _umstaende(d, beginn, tage, zufall):
    aus = []
    def dazu(tag, art, stunde, dauer=None, weg=False):
        von = beginn + timedelta(days=tag, hours=stunde, minutes=5 * zufall.randrange(12))
        ende = dauer and von + timedelta(minutes=dauer)
        aus.append({"id": f"u{len(aus) + 1}", "art": art, "beginn": ort(von), "ende": ort(ende) if ende else None, "eingabe": ort((ende or von) + timedelta(minutes=3)), "geloescht": ort(von + timedelta(minutes=9)) if weg else None})
    for tag in range(1, tage):
        if tag % 3 == 1: dazu(tag, "pod", 17)
        if tag % 7 in (2, 5): dazu(tag, "sport", 16, 60)
        if tag % 14 == 6: dazu(tag, "auswaerts", 18)
        if tag % 28 in (9, 10): dazu(tag, "periode", 7)
        if tag % 30 == 12: dazu(tag, "alkohol", 20)
        if tag % 45 == 20: dazu(tag, "krank", 6, 2 * 1440)
        if tag == 8: dazu(tag, "stress", 10, weg=True)
        if tag == 41: dazu(tag, "schwer", 3)
        if tag == 19:                                       # erst bis 19:00 eingetragen, dann das Ende berichtigt: alte Zeile gelöscht, neue dazu
            dazu(tag, "sport", 18, 60)
            alt = aus[-1]; spaeter = (datetime.fromisoformat(alt["eingabe"]) + timedelta(minutes=30)).isoformat()
            aus.append(alt | {"id": f"u{len(aus) + 1}", "ende": (datetime.fromisoformat(alt["ende"]) + timedelta(minutes=20)).isoformat(), "eingabe": spaeter})
            alt["geloescht"] = spaeter
    return sorted(aus, key=lambda u: datetime.fromisoformat(u["eingabe"]))


def _mit_vorschlaegen(d, zufall, luecken=()):
    """Trägt ein, was die App angezeigt hätte. Hier rechnet dafür das Auswertungsprogramm selbst."""
    rechnen = [e for e in d["eintraege"] if e.pop("_rechnen")]
    a = app_daten.lies(json.dumps(d))
    r, je_id = app_daten.Rechner(a), {e.id: e for e in a.alle}
    umgekehrt = {v: k for k, v in app_daten.NULL.items()}
    welt = app_daten._welt
    da = lambda t: next((b for a, b in luecken if a <= t < b), t)                      # wann ein Wert wirklich ankam
    messung = [(welt(datetime.fromisoformat(t)), t) for t, _, art in d["zucker"] if art != "f"]
    for e in rechnen:
        x = je_id[e["id"]]
        x.berechnet = welt(datetime.fromisoformat(e["eingabe"]))
        letzter = next(t for w, t in reversed(messung) if da(w) <= x.berechnet)
        if x.berechnet - welt(datetime.fromisoformat(letzter)) > timedelta(minutes=15):
            e["ohne_vergleich"] = "alt"
            continue
        x.zucker_zeit = welt(datetime.fromisoformat(letzter))
        ie, grund = r.vorschlag(x)
        if ie is None:
            e["ohne_vergleich"] = "lernt" if "Vorgeschichte" in grund else "alt"
            continue
        e["loop"], e["ohne_vergleich"] = {"ie": ie, "ie_genau": ie, "begrenzt": ie >= 12, "null_grund": umgekehrt.get(grund, "klein") if not ie else None, "berechnet": e["eingabe"],
                                          "zucker": None, "zucker_zeit": letzter, "insulin_aktiv": None, "essen_aktiv": None, "fingertest": None}, None
        u = ie - e["dosis"]
        if zufall.random() < 0.85:
            e["bewertungen"] = [{"zeit": e["eingabe"], "note": "passend" if abs(u) < 1 else "zu viel" if u > 0 else "zu wenig"}]
        if zufall.random() < 0.05:
            e["bewertungen"].append({"zeit": e["eingabe"], "note": None})
    return d


def schreibe(ordner, tage=90, saat=7):
    ordner = Path(ordner)
    ordner.mkdir(parents=True, exist_ok=True)
    d = erzeuge(tage, saat)
    ziel = ordner / f"loop-test-{d['erstellt'][:10]}.json"
    ziel.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
    return ziel


if __name__ == "__main__":
    print(schreibe(sys.argv[1] if len(sys.argv) > 1 else "testdaten/app", *(int(a) for a in sys.argv[2:4])))
