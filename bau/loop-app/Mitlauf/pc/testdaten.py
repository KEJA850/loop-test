"""Erzeugt erfundene Exporte im Format von Glooko und Dexcom Clarity.

Der Zucker kommt aus einem eigenen, einfachen Modell, nicht aus dem Loop-Nachbau.
Eingebaute Muster: Frühstücksbolus zu klein, Mittag passend, Abendbolus zu groß.
"""
from __future__ import annotations

import csv
import io
import json
import math
import random
import sys
import zipfile
from datetime import datetime, timedelta
from pathlib import Path

BEGINN = datetime(2026, 11, 20)
MMOL = 18.0156
BASAL, KH_FAKTOR, KORREKTUR, ZIEL = 0.8, 10.0, 45.0, 108.0
#           Stunde, Minute, Gramm, Anteil an der passenden Dosis
MAHLZEITEN = ((7, 15, 50, 0.65), (12, 30, 60, 1.0), (18, 30, 65, 1.35))


def _insulin_gewirkt(minuten):
    """Anteil des Insulins, der nach so vielen Minuten gewirkt hat (S-Kurve über 5,5 Stunden)."""
    x = min(max((minuten - 10) / 330, 0), 1)
    return 1 - (1 - x) ** 2.6 * (1 + 2.6 * x)


def _essen_gewirkt(minuten):
    x = min(max((minuten - 10) / 200, 0), 1)
    return x * x * (3 - 2 * x)


def _simuliere(tage, zufall):
    zucker, rauschen, werte, boli = 120.0, 0.0, [], []
    essen, insulin = [], []           # (Startminute, Menge)
    plan = {}
    for tag in range(tage):
        for stunde, minute, gramm, anteil in MAHLZEITEN:
            start = tag * 1440 + stunde * 60 + minute + zufall.randint(-25, 25)
            plan[start] = (round(gramm * zufall.uniform(0.75, 1.25)), anteil)
    letzte_rettung = -999
    for m in range(tage * 1440):
        if m in plan:
            gramm, anteil = plan[m]
            aktiv = sum(e * (1 - _insulin_gewirkt(m - s)) for s, e in insulin if m - s < 340)
            korrektur = max(0.0, (zucker - ZIEL) / KORREKTUR - aktiv) if zucker > 140 else 0.0
            dosis = round((gramm / KH_FAKTOR * anteil * zufall.uniform(0.95, 1.05) + korrektur) / 0.05) * 0.05
            boli.append((m, dosis, gramm))
            essen.append((m, gramm))
            insulin.append((m, dosis))
        elif zucker < 66 and m - letzte_rettung > 25:
            letzte_rettung = m
            boli.append((m, 0.0, 15))
            essen.append((m, 15))
        delta = 0.0
        for s, g in essen:
            if m - s < 215:
                delta += g * KORREKTUR / KH_FAKTOR * (_essen_gewirkt(m + 1 - s) - _essen_gewirkt(m - s))
        for s, e in insulin:
            if m - s < 345:
                delta -= e * KORREKTUR * (_insulin_gewirkt(m + 1 - s) - _insulin_gewirkt(m - s))
        zucker = min(390, max(42, zucker + delta + (115 - zucker) / 900))
        if m % 5 == 0:
            rauschen = 0.8 * rauschen + zufall.gauss(0, 1.6)
            werte.append((m, min(400, max(40, zucker + rauschen))))
    return werte, boli


def _csv(zeilen):
    puffer = io.StringIO()
    csv.writer(puffer, lineterminator="\n").writerows(zeilen)
    return "\ufeff" + puffer.getvalue()


def _komma(zahl, stellen=2):
    return f"{zahl:.{stellen}f}".replace(".", ",")


def erzeuge(ordner: Path, tage=14, saat=7):
    ordner.mkdir(parents=True, exist_ok=True)
    werte, boli = _simuliere(tage, random.Random(saat))
    zeit = lambda m: BEGINN + timedelta(minutes=m)
    deutsch = lambda m: zeit(m).strftime("%d.%m.%Y %H:%M")
    kopf = ["Name:Testperson Erfunden",
            f"Datumsbereich:{BEGINN:%d.%m.%Y} - {BEGINN + timedelta(days=tage - 1):%d.%m.%Y}"]
    bolus = [kopf, ["Zeitstempel", "Insulin-Typ", "Blutzuckereingabe (mmol/l)", "Kohlenhydrataufnahme (g)",
                    "Kohlenhydratverhältnis", "Abgegebenes Insulin (E)", "Anfängliche Abgabe",
                    "Verzögerte Abgabe", "Seriennummer"]]
    bolus += [[deutsch(m), "Normal", "", _komma(g, 1), _komma(KH_FAKTOR, 1), _komma(e), "", "", "TESTDATEN"]
              for m, e, g in boli]
    basal = [kopf, ["Zeitstempel", "Insulin-Typ", "Dauer (Minuten)", "Prozentsatz (%)", "Rate",
                    "Abgegebenes Insulin (E)", "Seriennummer"]]
    basal += [[deutsch(h * 60), "Eingeplant", 60, "", _komma(BASAL), "", "TESTDATEN"] for h in range(tage * 24)]
    with zipfile.ZipFile(ordner / "glooko_test.zip", "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("Insulin data/bolus_data_1.csv", _csv(bolus))
        z.writestr("Insulin data/basal_data_1.csv", _csv(basal))

    spalten = ["Index", "Event Type", "Event Subtype", "Patient Info", "Device Info", "Source Device ID",
               "Glucose Value (mmol/L)", "Insulin Value (u)", "Carb Value (grams)", "Duration (hh:mm:ss)",
               "Glucose Rate of Change (mmol/L/min)", "Transmitter Time (Long Integer)", "Timestamp"]
    clarity = [spalten, [1, "FirstName", "", "Testperson"] + [""] * 9, [2, "LastName", "", "Erfunden"] + [""] * 9]
    clarity += [[i + 3, "EGV", "", "", "", "TESTDATEN", f"{w / MMOL:.1f}", "", "", "", "", m * 60,
                 zeit(m).strftime("%Y-%m-%dT%H:%M:%S")] for i, (m, w) in enumerate(werte)]
    (ordner / "clarity_test.csv").write_text(_csv(clarity), encoding="utf-8")

    (ordner / "einstellungen.json").write_text(json.dumps({
        "hinweis": "ERFUNDENE Testwerte, nicht zum Dosieren", "einheit": "mmol/L", "insulin": "normal",
        "basalrate": {"00:00": BASAL}, "kh_faktor": {"00:00": KH_FAKTOR},
        "korrekturfaktor": {"00:00": round(KORREKTUR / MMOL, 1)}, "zielwert": {"00:00": round(ZIEL / MMOL, 1)},
        "sicherheitsgrenze": 4.4, "max_bolus": 15, "uhr_abweichung_minuten": 0, "gueltig_ab": None,
    }, indent=2, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    ziel = Path(sys.argv[1] if len(sys.argv) > 1 else "testdaten")
    erzeuge(ziel)
    print(f"Testdaten liegen in {ziel}")
