"""Startprogramm: liest einen Ordner mit Exporten und schreibt bericht.html und tabelle.csv."""
from __future__ import annotations

import csv
import json
import re
import sys
import webbrowser
from pathlib import Path

import app_daten
import auswertung
import bericht
import einlesen


class Abbruch(Exception):
    pass


def _genau_eine(dateien, was):
    if not dateien:
        raise Abbruch(f"Im Ordner fehlt {was}.")
    if len(dateien) > 1:
        raise Abbruch(f"Im Ordner liegen mehrere Dateien für {was}: " + ", ".join(d.name for d in dateien))
    return dateien[0]


def _ohne_doppelte(paare):
    if len(dict(paare)) != len(paare):
        raise Abbruch("In einstellungen.json steht eine Uhrzeit oder ein Name doppelt: " + ", ".join(k for k, _ in paare))
    return dict(paare)


def _ist_clarity(pfad):
    kopf = pfad.read_text(encoding="utf-8-sig", errors="replace")[:2000].lower()
    return ("glukosewert" in kopf or "glucose value" in kopf) and not kopf.lstrip('"').startswith("name:")      # so beginnen die Dateien aus Glooko


def _reisen(clarity):
    """Hinweis, wenn sich das Handy umgestellt hat und es nicht die Zeitumstellung war. Sonst None."""
    wann = sorted({(danach.date(), h) for davor, danach, h in einlesen.clarity_uhrspruenge(clarity)
                   if not (abs(h) == 1 and auswertung.zeitumstellungen(min(davor, danach), max(davor, danach)))})
    if not wann:
        return None
    return ("Die Uhr am Handy wurde umgestellt, vermutlich eine Reise: " + ", ".join(f"{tag:%d.%m.%Y} um {h:+g} h".replace(".5 h", ",5 h") for tag, h in wann)
            + ". Das Steuergerät stellt sich nicht selbst um. Blieb seine Uhr gleich, passen Pumpe und Zucker in der Zeit nicht zusammen: Diese Boli bitte nicht werten.")


def _tabelle(pfad, ereignisse, mmol):
    f = einlesen.MGDL_JE_MMOL if mmol else 1.0
    zahl = lambda v, n=2: "" if v is None else f"{v:.{n}f}".replace(".", ",")
    einheit = "mmol/L" if mmol else "mg/dL"
    with open(pfad, "w", encoding="utf-8-sig", newline="") as datei:
        w = csv.writer(datei, delimiter=";")
        w.writerow(["Zeit", "Art", "Kohlenhydrate (g)", "Eigene Dosis (E)", "Loop-Vorschlag (E)",
                    f"Zucker vorher ({einheit})", f"Tiefster danach ({einheit})", f"Am Ende ({einheit})",
                    "Zucker danach", "Loop hätte gegeben", "Mit Loops Dosis tiefster, geschätzt",
                    "Mit Loops Dosis am Ende, geschätzt", "Urteil", "Hinweis", "Bewertung", "Am PC nachgerechnet (E)"])
        for x in ereignisse:
            w.writerow([x.zeit.strftime("%Y-%m-%d %H:%M"), x.art, zahl(int(x.gramm + 0.5), 0), zahl(x.gegeben), zahl(x.loop)]
                       + [zahl(None if v is None else v / f, 1 if mmol else 0) for v in (x.zucker, x.tief, x.ende)]
                       + [{"zu wenig": "hoch", "passt": "im Bereich", "zu viel": "tief"}.get(x.ergebnis, ""), x.vergleich or ""]
                       + [zahl(None if v is None else v / f, 1 if mmol else 0) for v in (x.mit_loop_tief if x.mit_loop_tiefster is None else x.mit_loop_tiefster, x.mit_loop_ende)]
                       + [x.urteil or "", x.hinweis, x.note or "", zahl(x.nachgerechnet)])


def _erstellt(p):
    """Zeit aus der Zeile „Erstellt: 23.12.2026, 12:41 Uhr“. Beim Namen allein käme „(1)“ vor dem Punkt, die zweite Datei vom selben Tag gälte als älter."""
    m = re.search(r"^Erstellt: (\d\d)\.(\d\d)\.(\d{4}), (\d\d:\d\d)", p.read_text(encoding="utf-8-sig", errors="replace"), re.M)
    tag = re.search(r"\d{4}-\d\d-\d\d", p.name)
    return f"{m[3]}-{m[2]}-{m[1]} {m[4]}" if m else tag[0] if tag else "", len(p.name), p.name.lower()


def _notizen(ordner, fruehere=()):
    """Die neueste Notizen-Datei der Testperson. Jede enthält alle Notizen, darum reicht die letzte."""
    dateien = sorted((p for p in ordner.glob("*.txt") if p.name.lower().startswith("notizen")), key=lambda p: (_erstellt(p)[0] not in fruehere, *_erstellt(p)))      # gehört sie zu einer älteren Datendatei, ist sie älter, auch wenn die Ortszeit auf Reisen zurücklief
    if not dateien:
        return None
    return {"datei": dateien[-1].name, "text": dateien[-1].read_text(encoding="utf-8-sig", errors="replace"), "aeltere": len(dateien) - 1}


def _app_datei(ordner):
    """Die neueste Datei aus der Testfassung. Jede enthält den ganzen Test, darum darf in der neuesten nichts aus den älteren fehlen."""
    alle, kaputt = [], []
    for p in ordner.glob("*.json"):
        if p.name.lower().startswith("loop-test"):
            try:
                alle.append((app_daten.lies(p.read_text(encoding="utf-8-sig", errors="replace")), p.name))      # ein kaputtes Zeichen kostet nicht die ganze Datei
            except einlesen.EinleseFehler as f:
                kaputt.append((p.name.lower()[10:20], p.name, str(f)))          # Tag im Namen: loop-test-JJJJ-MM-TT
    if kaputt and (not alle or max(kaputt)[0] > max(n.lower()[10:20] for _, n in alle)):
        raise Abbruch(f"{max(kaputt)[1]}: {max(kaputt)[2]}")                    # die neueste muss lesbar sein
    if not alle:
        return None
    alle.sort(key=lambda a: a[0].erstellt)
    neu, name = alle[-1]
    minute = lambda a: f"{a.erstellt:%Y-%m-%d %H:%M}"
    neu.fruehere = {minute(a) for a, _ in alle} - {minute(neu)}
    if neu.kopf.get("fassung") in ("ERFUNDEN", "Prüfbau"):
        neu.hinweise.insert(0, "Das sind erfundene Testdaten." if neu.kopf["fassung"] == "ERFUNDEN" else "Das ist eine Datei aus dem Prüfbau mit gespieltem Sensor.")
    for alt, alter_name in alle[:-1]:
        if alt.kopf.get("fassung") in ("ERFUNDEN", "Prüfbau") and alt.kopf["fassung"] != neu.kopf.get("fassung"):      # gespielte Daten neben echten: nichts verloren
            continue
        for was, alte in reversed(alt.spur.items()):
            fehlt = alte - neu.spur[was]
            if was == "Zuckerwerte" and neu.fehlt_bis and any(z < neu.fehlt_bis for z in fehlt):      # Loops Datenbank hat neu angefangen, dafür gibt es einen eigenen Satz
                neu.aeltere, fehlt = alter_name, {z for z in fehlt if z >= neu.fehlt_bis}
            weg = len(fehlt)
            if weg:
                neu.hinweise.insert(0, f"Achtung: {weg} {was} aus {alter_name} fehlen in {name}. Da ist etwas verloren gegangen. Bitte klären, bevor sie die App löscht.")
        anders = sum(k in neu.abstaende and neu.abstaende[k] != v for k, v in alt.abstaende.items())
        if anders:
            neu.hinweise.insert(0, f"Achtung: {anders} {'Zeit' if anders == 1 else 'Zeiten'} aus {alter_name} {'steht' if anders == 1 else 'stehen'} in {name} mit einem anderen Abstand zur Weltzeit. "
                                   "Die App hat sie beim Senden umgerechnet, im Bericht stehen sie dann unter einer falschen Uhrzeit. Bitte sofort klären.")
        if alt.beginn != neu.beginn:
            neu.hinweise.insert(0, f"Achtung: {alter_name} und {name} haben einen anderen Testbeginn. Wurde die App neu installiert? Dann fehlt der erste Teil im Bericht.")
    for tag, n, f in kaputt:
        if tag == name.lower()[10:20]:
            neu.hinweise.insert(0, f"Achtung: {n} vom selben Tag ist nicht lesbar und wurde übergangen. Gerechnet wurde mit {name}, erstellt um {neu.erstellt:%H:%M} Uhr. Hat sie danach nochmal gesendet, bitte nochmal senden lassen.")
        else:
            neu.hinweise.append(f"Die ältere Datei {n} ist nicht lesbar und wurde übergangen: {f}")
    return neu


def _einstellungen(datei):
    try:
        return json.loads(datei.read_text(encoding="utf-8-sig"), object_pairs_hook=_ohne_doppelte)
    except UnicodeDecodeError as f:
        raise Abbruch("einstellungen.json bitte mit Zeichensatz UTF-8 speichern.") from f
    except json.JSONDecodeError as f:
        raise Abbruch(f"einstellungen.json hat einen Tippfehler in Zeile {f.lineno}.") from f


def _grenzen(ordner, mmol=False):
    """Die zwei Grenzen vom Diabetesteam, falls eine einstellungen.json daliegt. Alles andere steht in der App-Datei."""
    datei = ordner / "einstellungen.json"
    if not datei.exists():
        return {}
    roh = _einstellungen(datei)
    einheit = roh.get("einheit") or ("mmol/L" if mmol else "mg/dL")
    if einheit not in ("mmol/L", "mg/dL"):
        raise Abbruch("einstellungen.json: „einheit“ muss mg/dL oder mmol/L sein.")
    try:
        sinken = auswertung.sinken_grenze(roh, einheit)
        tief_ab = 60 * auswertung._wahlweise(roh, "tief_zaehlt_ab_minuten", auswertung.TIEF_AB_MINUTEN, auswertung._nicht_negativ)
    except auswertung.EinstellungsFehler as f:
        raise Abbruch(str(f)) from f
    return {"grenzen_bestaetigt": roh.get("grenzen_bestaetigt") is True,
            "tief_ab": tief_ab,
            "sinken": sinken}


def _pumpenexport(ordner, hinweise):
    """Liegt neben der Datei aus der App ein Glooko-Export, wird er zum Vergleichen gelesen. Klappt das nicht, geht es ohne ihn weiter."""
    funde = sorted(ordner.glob("*.zip")) + einlesen.glooko_ordner(ordner)
    if len(funde) > 1:
        hinweise.append("Im Ordner liegen mehrere Glooko-Exporte. Verglichen wurde mit keinem, bitte nur den neuesten liegen lassen.")
    if len(funde) != 1:
        return None
    try:
        pumpe = einlesen.lies_glooko(funde[0])
    except einlesen.EinleseFehler as f:
        hinweise.append(f"Mit dem Glooko-Export wurde nicht verglichen: {str(f).replace(funde[0].name, 'Die Datei')}")      # im Dateinamen steht oft ihr Name
        return None
    if not pumpe.basal:                                      # gerechnet wird mit der App-Datei, darum fehlt Loop nichts: Nur der Vergleich hat eine Lücke
        hinweise.append("Glooko-Export: Die Basaldaten fehlen. Pausen und geänderte Basalraten wurden nicht verglichen.")
    betrifft = lambda h: h.startswith("Unbekannte Basal-Art") or "fehlt die Dauer" in h or "fehlt die Spalte" in h      # die übrigen Sätze gelten nur, wenn mit dem Export gerechnet wird
    hinweise += [f"Glooko-Export: {h}".replace("sie sind nicht eingerechnet", "verglichen wurde nur ihr Beginn") for h in pumpe.hinweise if betrifft(h)]
    return pumpe


def verarbeite(ordner) -> Path:
    ordner = Path(ordner)
    if not ordner.is_dir():
        raise Abbruch(f"Den Ordner {ordner} gibt es nicht.")
    app = _app_datei(ordner)
    if app:
        try:
            pumpe = _pumpenexport(ordner, app.hinweise)
            return _schreibe(ordner, app_daten.auswerten(app, _grenzen(ordner, app.mmol), pumpe), app.mmol, app.fruehere)
        except (einlesen.EinleseFehler, auswertung.EinstellungsFehler, ValueError) as f:
            raise Abbruch(str(f)) from f
    glooko = _genau_eine(sorted(ordner.glob("*.zip")) + einlesen.glooko_ordner(ordner), "der Glooko-Export (ZIP oder entpackt)")
    clarity = _genau_eine([p for p in sorted(ordner.glob("*.csv")) if p.name != "tabelle.csv" and _ist_clarity(p)],
                          "der Dexcom-Clarity-Export (CSV)")
    datei = ordner / "einstellungen.json"
    if not datei.exists():
        raise Abbruch("Im Ordner fehlt einstellungen.json. Vorlage kopieren, umbenennen und ausfüllen.")
    roh = _einstellungen(datei)
    try:
        einst = auswertung.Einstellungen.aus_dict(roh)
        ergebnis = auswertung.auswerten(einlesen.lies_glooko(glooko), einlesen.lies_clarity(clarity), einst)
    except (einlesen.EinleseFehler, auswertung.EinstellungsFehler) as f:
        raise Abbruch(str(f)) from f
    reisen = _reisen(clarity)
    if reisen:
        ergebnis.hinweise.insert(0, reisen)
    if "ERFUNDEN" in str(roh.get("hinweis", "")):
        ergebnis.hinweise.insert(0, "Das sind erfundene Testdaten.")
    if einlesen.clarity_insulin(clarity):
        ergebnis.hinweise.append("In der Dexcom-Datei steht eingetragenes Insulin. Es ist hier nicht eingerechnet. War es nicht aus der Pumpe, sind Loops Zahlen in den 6 Stunden danach zu hoch.")
    return _schreibe(ordner, ergebnis, einst.mmol)


def _schreibe(ordner, ergebnis, mmol, fruehere=()):
    ziel = ordner / "bericht.html"
    try:
        _tabelle(ordner / "tabelle.csv", ergebnis.ereignisse, mmol)            # zuerst, weil Excel sie sperren kann
        ziel.write_text(bericht.html(ergebnis, mmol, _notizen(ordner, fruehere)), encoding="utf-8")
    except PermissionError as f:
        raise Abbruch(f"{Path(f.filename).name} ist noch offen, zum Beispiel in Excel. Bitte schließen und nochmal starten.") from f
    return ziel


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ordner = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent / "daten"
    try:
        ziel = verarbeite(ordner)
    except Abbruch as f:
        print(f"\nAbgebrochen: {f}")
        return 1
    print(f"\nFertig. Der Bericht liegt hier:\n{ziel.resolve()}")
    if "--nicht-oeffnen" not in sys.argv:
        webbrowser.open(ziel.resolve().as_uri())
    return 0


if __name__ == "__main__":
    sys.exit(main())
