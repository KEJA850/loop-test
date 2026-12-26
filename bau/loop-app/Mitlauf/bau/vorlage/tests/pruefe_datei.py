"""Vergleicht, was in der Vorlage steht, mit dem, was das Auswertungsprogramm aus der Datendatei liest."""
import json, os, sys
from datetime import datetime, timedelta
from pathlib import Path
sys.path.insert(0, sys.argv[2])
import app_daten
from einlesen import EinleseFehler
MITTERNACHT = datetime(2026, 12, 23) - timedelta(minutes=int(os.environ.get("ABSTAND") or 60))      # 23.12. 00:00 Ortszeit als Weltzeit, ABSTAND=120 ist Sommerzeit
welt = lambda m: MITTERNACHT + timedelta(minutes=round(m))
ok, fehler = 0, []
def gleich(was, a, b):
    global ok
    if a == b: ok += 1
    else: fehler.append(f"{was}: getippt {a!r}, am PC {b!r}")
for p in sorted(Path(sys.argv[1]).glob("*.json")):
    r = json.loads(p.read_text(encoding="utf-8")); d = r["datei"]
    neu = hasattr(app_daten, "NEUE_LISTEN")                       # kennt der PC `durchgaenge` und `umstaende` schon?
    try: a = app_daten.lies(json.dumps(d if neu else {k: v for k, v in d.items() if k not in ("durchgaenge", "umstaende")}))
    except EinleseFehler as f:
        if len(r["werte"]) < 7: gleich(f"{p.stem} mitten in der Einrichtung", True, "fehlen Werte" in str(f) or "keine Sensorwerte" in str(f)); continue
        gleich(f"{p.stem} lesbar", r["sensor"], False if "keine Sensorwerte" in str(f) else str(f)); continue
    gleich(f"{p.stem} keine fremden Felder", [], a.hinweise)
    essen = [e for e in r["eintraege"] if e["typ"] not in ("Pumpe", "Zucker")]; da = {e.id: e for e in a.eintraege}
    gleich(f"{p.stem} Einträge", sorted(str(e["id"]) for e in essen), sorted(da))
    for e in essen:
        x, w = da[str(e["id"])], f"{p.stem} Eintrag {e['id']}"
        gleich(w + " Zeit", welt(e["abs"]), x.bolus.zeit); gleich(w + " Dosis", e.get("du") or 0, x.bolus.einheiten); gleich(w + " Gramm", e.get("g") or 0, x.bolus.gramm)
        gleich(w + " verzögert", bool(e.get("verz")), x.bolus.verzoegert); gleich(w + " später", (e.get("spaeter") or 0, (e.get("std") or 0) * 3600) if e.get("verz") else (0, 0), (x.bolus.spaeter, x.bolus.dauer)); gleich(w + " frühere Stände", len(e.get("frueher") or []), len(x.staende) - 1); gleich(w + " Loop", e.get("loop"), x.loop); gleich(w + " Bewertung", e.get("note"), x.note)
        if e.get("g"):
            gleich(w + " Essenszeit", welt(e["abs"] + (e.get("essvor") or 0)), x.bolus.kh_zeit); gleich(w + " Tempo", {"schnell": 1800, "langsam": 18000}.get(e.get("tempo"), 10800), x.bolus.kh_dauer)
    roh = {e["id"]: e for e in d["eintraege"]}
    for e in essen: gleich(f"{p.stem} Pen {e['id']}", (bool(e.get("pen") and e.get("du")), bool(e.get("hypo"))), (roh[str(e["id"])]["womit"] == "pen", roh[str(e["id"])]["gegen_unterzucker"]))
    pumpe = [e for e in r["eintraege"] if e["typ"] == "Pumpe"]
    gleich(f"{p.stem} Pumpe", sorted((welt(e["abs"]), 0.0 if e["art"] == "Pausiert" else e.get("rate"), None if e["art"] == "Pausiert" or e.get("prozent") is None else (100 + e["prozent"] if e["art"] == "Mehr" else 100 - e["prozent"])) for e in pumpe),
           sorted((b.beginn, b.rate, b.prozent) for b in a.pumpe if not b.geloescht))
    gleich(f"{p.stem} Fingertests", sorted((welt(e["abs"]), e["wert"]) for e in r["eintraege"] if e["typ"] == "Zucker"), [(z, w) for z, w in a.finger])
    gleich(f"{p.stem} gelöscht", sorted(str(e["id"]) for e in r["geloescht"] if e["typ"] not in ("Pumpe", "Zucker")), sorted(e["id"] for e in d["eintraege"] if e["geloescht"]))
    r_ = app_daten.Rechner(a); jetzt = r_.stand(datetime.max); jetzt_ab = r_.stand(app_daten._welt(a.erstellt))
    for n, zl in r["werte"].items():
        zahl = lambda t: float(t.replace(",", "."))
        soll = [(zl[i][0], zahl(zl[i][1]), zahl(zl[i + 1][1])) for i in range(0, len(zl), 2)] if n == "Korrekturbereich" else [(m, zahl(v)) for m, v in zl]
        gleich(f"{p.stem} Wert {n}", soll, [tuple(z) for z in jetzt[n]]); gleich(f"{p.stem} Wert {n} jetzt", soll, [tuple(z) for z in jetzt_ab[n]])
    gleich(f"{p.stem} Insulin", r["insulin"], jetzt["Insulin"]); gleich(f"{p.stem} Pumpenuhr", r["abstand"] * 60, jetzt["Uhr"])
    gleich(f"{p.stem} zehn Stellen", [], [x for x in d["durchgaenge"] if len(x) != 10])
    gleich(f"{p.stem} Notiz und Umstand", sorted((u["id"], u["art"], u["beginn"]) for u in r["umstaende"] if u["geloescht"] is None), sorted((n["umstand"], u["art"], n["zeit"]) for n in r["notizen"] for u in r["umstaende"] if n.get("umstand") == u["id"]))
    if neu:
        gleich(f"{p.stem} Umstände", sorted((welt(u["beginn"]), u["art"], u["ende"] is not None and welt(u["ende"])) for u in r["umstaende"] if u["geloescht"] is None), sorted((u.beginn, u.art, bool(u.ende) and not getattr(u, "offen", False) and u.ende) for u in a.umstaende))      # „krank“ ohne Ende setzt der PC seit Runde 19 selbst auf das Senden
        gleich(f"{p.stem} Umstände, Ende und gelöscht", sorted((str(u["id"]), u["ende"] is not None, u["geloescht"] is not None) for u in r["umstaende"]), sorted((u["id"], u["ende"] is not None, u["geloescht"] is not None) for u in d["umstaende"]))
        gleich(f"{p.stem} Durchgänge", len(d["durchgaenge"]), len(a.durchgaenge)); um = lambda t: t and app_daten._welt(datetime.fromisoformat(t))
        for x, y in zip(sorted(d["durchgaenge"], key=lambda x: um(x[0])), a.durchgaenge): gleich(f"{p.stem} Durchgang {x[0]}", [um(x[0]), um(x[1]), *x[2:]], [y.zeit, y.zucker_zeit, y.grund, y.rate, y.dauer, y.ende, y.tief, y.insulin, y.essen, y.bekannt])
        gleich(f"{p.stem} Zucker und Durchgänge", [z for z, _ in a.zucker], [y.zucker_zeit for y in a.durchgaenge])      # in der Vorlage kommt jeder Wert sofort an
        gleich(f"{p.stem} keine Lücke", (0, 0), (len(app_daten.dg.luecken(a.durchgaenge)), sum(app_daten.dg.fehlend([z for z, _ in a.zucker], y) for y in a.durchgaenge)))
    gleich(f"{p.stem} besondere Tage", sum(map(bool, r["besonders"].values())), len(a.besonders))
    if any(x.bolus.einheiten for x in a.eintraege):
        erg = app_daten.auswerten(a); gleich(f"{p.stem} im Bericht", sum(bool(e.get("du")) for e in essen), len(erg.ereignisse))
for f in fehler[:40]: print("FEHLER", f[:300])
print(f"{ok} Angaben gleich, {len(fehler)} Fehler"); sys.exit(bool(fehler))
