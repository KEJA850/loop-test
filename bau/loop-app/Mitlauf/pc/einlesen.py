"""Liest den Glooko-Export (ZIP oder entpackt) und die Dexcom-Clarity-CSV. Namen aus den Dateien werden verworfen."""
from __future__ import annotations

import csv
import io
import math
import re
import zipfile
import zlib
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path

MGDL_JE_MMOL = 18.0156


class EinleseFehler(Exception):
    pass


@dataclass(frozen=True)
class Bolus:
    zeit: datetime
    einheiten: float
    gramm: float
    verzoegert: bool
    kh_zeit: datetime | None = None    # wann gegessen wurde, wenn nicht zusammen mit der Dosis
    kh_dauer: float | None = None      # wie lange das Essen wirkt, in Sekunden; None = normal
    spaeter: float = 0.0               # verzögerter Teil, nur aus der App-Datei bekannt
    dauer: float = 0.0                 # über so viele Sekunden verteilt


@dataclass(frozen=True)
class BasalZeile:
    zeit: datetime
    art: str                 # geplant | temporaer | pause
    minuten: float
    rate: float | None       # E/h; None, wenn nur ein Prozentsatz bekannt ist
    prozent: float | None = None


@dataclass
class Pumpendaten:
    boli: list = field(default_factory=list)
    basal: list = field(default_factory=list)
    hinweise: list = field(default_factory=list)
    ohne_dauer: list = field(default_factory=list)      # (Zeit, Art): Pausen und Raten, bei denen im Export die Dauer fehlt
    verzoegert_bekannt: bool = True                     # False: Der Export hat keine Spalte für die verzögerte Abgabe


# --- Bausteine ----------------------------------------------------------------
def _zahl(text):
    text = (text or "").strip().replace(",", ".")
    try:
        zahl = float(text) if text else None
    except ValueError:
        return None
    return zahl if zahl is None or math.isfinite(zahl) else None


def _menge(text, datei, zeile):
    """Zahl oder None für leer. Alles andere bricht ab, statt still zu 0 zu werden."""
    zahl = _zahl(text)
    if zahl is None and (text or "").strip(" -–"):
        raise EinleseFehler(f"{datei}, Datenzeile {zeile}: „{text.strip()}“ ist keine Zahl. Bitte den Export unverändert verwenden.")
    return zahl


_FORMATE = ("%Y-%m-%dT%H:%M:%S", "%Y-%m-%d %H:%M:%S", "%Y-%m-%d %H:%M",
            "%d.%m.%Y %H:%M:%S", "%d.%m.%Y %H:%M")


def _zeitleser(texte, datei):
    """Wählt das Datumsformat für die ganze Datei. 03/12 wird nie geraten."""
    schraeg = [m for m in (re.match(r"(\d{1,2})/(\d{1,2})/\d{4}", x) for x in texte) if m]
    formate = _FORMATE
    if schraeg:
        tag_vorn = any(int(m[1]) > 12 for m in schraeg)
        monat_vorn = any(int(m[2]) > 12 for m in schraeg)
        if tag_vorn == monat_vorn:
            raise EinleseFehler(f"{datei}: Das Datum ist nicht eindeutig (Tag oder Monat zuerst?).")
        tag = "%d/%m/%Y" if tag_vorn else "%m/%d/%Y"
        formate = (f"{tag} %H:%M", f"{tag} %H:%M:%S", f"{tag} %I:%M %p")

    def lies(text):
        for f in formate:
            try:
                return datetime.strptime(text.strip(), f)
            except ValueError:
                pass
        raise EinleseFehler(f"{datei}: Zeitangabe {text!r} ist unlesbar. Wurde die Datei in Excel "
                            "gespeichert? Dann bitte neu exportieren.")
    return lies


def _spalte(kopf, datei, *namen, pflicht=True):
    for name in namen:
        for i, titel in enumerate(kopf):
            if name in titel.strip().lower():
                return i
    if pflicht:
        raise EinleseFehler(f"{datei}: Spalte „{namen[0]}“ fehlt.")
    return None


def _tabelle(text):
    trenner = ";" if text[:2000].count(";") > text[:2000].count(",") else ","
    try:
        return [z for z in csv.reader(io.StringIO(text.lstrip("\ufeff"), newline=None), delimiter=trenner, strict=True)
                if any(f.strip() for f in z)]
    except csv.Error as f:
        raise EinleseFehler("Eine CSV-Datei ist beschädigt (Anführungszeichen oder Zeilenende). Bitte neu exportieren.") from f


def _text(roh, datei):
    try:
        return roh.decode("utf-8-sig")
    except UnicodeDecodeError as f:
        raise EinleseFehler(f"{datei} ist nicht im Original-Zeichensatz. Wurde die Datei in Excel gespeichert? "
                            "Dann bitte neu exportieren.") from f


def _pruefe_breite(kopf, zeilen, datei):
    """Mehr gefüllte Felder als Überschriften heißt: Die Spalten sind verrutscht."""
    for n, r in enumerate(zeilen, 1):
        if any(f.strip() for f in r[len(kopf):]):
            raise EinleseFehler(f"{datei}, Datenzeile {n}: mehr Felder als Überschriften, die Datei ist beschädigt. Bitte neu exportieren.")


def _feld(zeile, index):
    return zeile[index] if index is not None and index < len(zeile) else ""


# --- Glooko -------------------------------------------------------------------
def glooko_ordner(ordner) -> list:
    """Entpackte Exporte in diesem Ordner. Browser und Windows packen das ZIP oft schon aus, manchmal doppelt verschachtelt."""
    treffer = (p.parent for p in Path(ordner).rglob("bolus_data*.csv") if re.fullmatch(r"bolus_data(_\d+)?\.csv", p.name))
    return sorted({p.parent if p.name.lower() == "insulin data" else p for p in treffer})


def _glooko_dateien(pfad):
    """Name im Export -> Inhalt, aus dem ZIP oder aus dem entpackten Ordner."""
    if Path(pfad).is_dir():
        try:
            return {p.relative_to(pfad).as_posix(): p.read_bytes() for p in sorted(Path(pfad).rglob("*.csv"))}
        except OSError as f:
            raise EinleseFehler("Eine Datei im entpackten Glooko-Export lässt sich nicht lesen. Ist sie noch in Excel offen?") from f
    try:
        with zipfile.ZipFile(pfad) as z:
            if z.testzip():
                raise zipfile.BadZipFile
            return {n: z.read(n) for n in z.namelist() if n.lower().endswith(".csv")}
    except (zipfile.BadZipFile, OSError, RuntimeError, zlib.error) as f:
        raise EinleseFehler(f"{Path(pfad).name} lässt sich nicht als ZIP öffnen.") from f


def _glooko_tabellen(dateien, stamm):
    """(Dateiname, Kopfzeile, Datenzeilen). Die erste Zeile mit dem Namen wird übersprungen."""
    for name in sorted(n for n in dateien if re.search(rf"(^|/){stamm}(_\d+)?\.csv$", n)):
        zeilen = _tabelle(_text(dateien[name], Path(name).name))
        start = next((i for i, r in enumerate(zeilen[:3])
                      if any(w in r[0].lower() for w in ("zeitstempel", "timestamp"))), None)
        if start is None:
            raise EinleseFehler(f"{Path(name).name}: Spalte „Zeitstempel“ fehlt.")
        _pruefe_breite(zeilen[start], zeilen[start + 1:], Path(name).name)
        yield Path(name).name, zeilen[start], zeilen[start + 1:]


def _basalart(text):
    t = text.lower()
    if re.search(r"suspen|aussetz|unterbr|pausier|pause|angehalten|ausgesetzt|gestoppt", t):
        return "pause"
    if "temp" in t:
        return "temporaer"
    if re.search(r"geplant|schedul|programm", t):
        return "geplant"
    return None


def lies_glooko(pfad) -> Pumpendaten:
    """Aus dem ZIP oder aus dem entpackten Ordner."""
    z, daten, unbekannt = _glooko_dateien(pfad), Pumpendaten(), set()
    tabellen = list(_glooko_tabellen(z, "bolus_data"))
    if not tabellen:
        raise EinleseFehler("Im Glooko-Export fehlt bolus_data. Ist das der CSV-Export aus Glooko?")
    for datei, kopf, zeilen in tabellen:
        zeit = _spalte(kopf, datei, "zeitstempel", "timestamp")
        menge = _spalte(kopf, datei, "abgegebenes insulin", "insulin delivered")
        gramm = _spalte(kopf, datei, "kohlenhydrataufnahme", "carbs input", "carbohydrate intake")
        spaet = _spalte(kopf, datei, "verzögerte", "extended", pflicht=False)
        if not re.search(r"\(g(ramm|rams)?\)", kopf[gramm].lower()):
            raise EinleseFehler(f"{datei}: In „{kopf[gramm]}“ stehen die Kohlenhydrate nicht in Gramm.")
        if spaet is None:
            daten.verzoegert_bekannt = False
            daten.hinweise.append("In Glooko fehlt die Spalte für die verzögerte Abgabe. Verzögerte Boli werden nicht erkannt.")
        lies = _zeitleser([_feld(r, zeit) for r in zeilen], datei)
        for n, r in enumerate(zeilen, 1):
            e, g = _menge(_feld(r, menge), datei, n) or 0.0, _menge(_feld(r, gramm), datei, n) or 0.0
            verzoegert = _feld(r, spaet).strip(" -–")
            if e > 0 or g > 0:
                daten.boli.append(Bolus(lies(_feld(r, zeit)), e, g, bool(verzoegert) and _zahl(verzoegert) != 0))
    basal = list(_glooko_tabellen(z, "basal_data"))
    if not any(b[2] for b in basal):
        daten.hinweise.append("In Glooko fehlen die Basaldaten. Pausen und temporäre Basalraten sind nicht eingerechnet.")
    for datei, kopf, zeilen in basal:
        zeit = _spalte(kopf, datei, "zeitstempel", "timestamp")
        art = _spalte(kopf, datei, "insulin-typ", "insulin type")
        dauer = _spalte(kopf, datei, "dauer", "duration")
        rate = _spalte(kopf, datei, "rate")
        prozent = _spalte(kopf, datei, "prozent", "percent", pflicht=False)
        lies = _zeitleser([_feld(r, zeit) for r in zeilen], datei)
        for n, r in enumerate(zeilen, 1):
            name, minuten = _feld(r, art).strip(), _menge(_feld(r, dauer), datei, n)
            typ = _basalart(name)
            wert = None if typ == "pause" else _menge(_feld(r, rate), datei, n)
            if typ is None:
                unbekannt.add(name)
                typ = "temporaer"        # zählt mit seiner tatsächlichen Rate
            if minuten == 0:                 # unter einer Minute. Alles unter 10 Minuten übergeht der Vergleich
                continue
            if minuten is None:
                daten.ohne_dauer += [(lies(_feld(r, zeit)), typ)] if typ != "geplant" else []
                continue
            anteil = _menge(_feld(r, prozent).replace("%", ""), datei, n)
            if typ == "temporaer" and wert is None and (anteil is None or anteil < 0):
                raise EinleseFehler(f"{datei}, Datenzeile {n}: Weder Rate noch Prozent ist lesbar.")
            daten.basal.append(BasalZeile(lies(_feld(r, zeit)), typ, minuten,
                                          0.0 if typ == "pause" else wert, anteil))
    if daten.ohne_dauer:
        daten.hinweise.append(f"Bei {len(daten.ohne_dauer)} Pausen oder temporären Basalraten fehlt die Dauer, sie sind nicht eingerechnet.")
    if any(len(_tabelle(_text(z[n], Path(n).name))) > 2 for n in z
           if "manual" in n.lower()):
        daten.hinweise.append("In Glooko stehen von Hand eingetragene Daten. Ist Insulin per Pen oder Spritze dabei, "
                              "fehlt es hier, und Loops Zahlen sind in den 6 Stunden danach zu hoch.")
    daten.boli = sorted(set(daten.boli), key=lambda b: b.zeit)
    daten.basal = sorted(set(daten.basal), key=lambda b: b.zeit)
    if unbekannt:
        daten.hinweise.append("Unbekannte Basal-Art in Glooko: " + ", ".join(sorted(unbekannt)))
    return daten


# --- Dexcom Clarity -----------------------------------------------------------
_GRENZWERTE = {"low": 40.0, "niedrig": 40.0, "tief": 40.0, "high": 400.0, "hoch": 400.0}


def lies_clarity(pfad) -> list:
    """Liste (Zeit, mg/dL), sortiert und ohne Doppelte."""
    datei = Path(pfad).name
    zeilen = _tabelle(_text(Path(pfad).read_bytes(), datei))
    kopf = zeilen[0] if zeilen else []
    _pruefe_breite(kopf, zeilen[1:], datei)
    zeit = _spalte(kopf, datei, "zeitstempel", "timestamp")
    art = _spalte(kopf, datei, "ereignistyp", "ereignisart", "event type")
    wert = _spalte(kopf, datei, "glukosewert", "glucose value")
    einheit = kopf[wert].lower()
    if "mmol" not in einheit and "mg" not in einheit:
        raise EinleseFehler(f"{datei}: In der Überschrift „{kopf[wert]}“ fehlt die Einheit (mmol/L oder mg/dL).")
    faktor = MGDL_JE_MMOL if "mmol" in einheit else 1.0
    egv = [r for r in zeilen[1:] if _feld(r, art).strip().upper() == "EGV"]
    lies, werte = _zeitleser([_feld(r, zeit) for r in egv], datei), {}
    for r in egv:
        text = _feld(r, wert).strip()
        zahl = _zahl(text)
        mgdl = _GRENZWERTE.get(text.lower()) if zahl is None else zahl * faktor
        if mgdl is None and text:
            raise EinleseFehler(f"{datei}: Der Zuckerwert „{text}“ ist unlesbar.")
        if mgdl is not None:
            werte.setdefault(lies(_feld(r, zeit)), mgdl)
    if not werte:
        raise EinleseFehler(f"{datei}: keine Zuckerwerte gefunden. Ist das der Export aus Dexcom Clarity?")
    aus = []
    for z, w in sorted(werte.items()):       # zweites Anzeigegerät: denselben Sensorwert nur einmal zählen
        if not aus or (z - aus[-1][0]).total_seconds() >= 150:
            aus.append((z, w))
    return aus


def clarity_insulin(pfad) -> bool:
    """Steht in der Dexcom-Datei von Hand eingetragenes Insulin?"""
    zeilen = _tabelle(_text(Path(pfad).read_bytes(), Path(pfad).name))
    art = _spalte(zeilen[0], Path(pfad).name, "ereignistyp", "ereignisart", "event type")
    return any("insulin" in _feld(r, art).lower() for r in zeilen[1:])


def clarity_uhrspruenge(pfad) -> list:
    """(letzter Wert davor, erster danach, Stunden): Hier wurde die Uhr am Handy verstellt.

    Die Transmitterzeit zählt ab dem Start des Sensors weiter. Zeitstempel minus Transmitterzeit bleibt darum je Sensor und Gerät gleich."""
    datei = Path(pfad).name
    zeilen = _tabelle(_text(Path(pfad).read_bytes(), datei))
    kopf = zeilen[0]
    zeit, art = _spalte(kopf, datei, "zeitstempel", "timestamp"), _spalte(kopf, datei, "ereignistyp", "ereignisart", "event type")
    lauf = _spalte(kopf, datei, "transmitterzeit", "transmitter time", pflicht=False)
    sensor = _spalte(kopf, datei, "transmitter-id", "transmitter id", pflicht=False)
    geraet = _spalte(kopf, datei, "quellengerät-id", "source device id", pflicht=False)
    if lauf is None or sensor is None:
        return []
    egv = [r for r in zeilen[1:] if _feld(r, art).strip().upper() == "EGV" and _zahl(_feld(r, lauf)) is not None]
    lies, reihen, aus = _zeitleser([_feld(r, zeit) for r in egv], datei), {}, []
    for r in egv:
        reihen.setdefault((_feld(r, sensor), _feld(r, geraet)), []).append((_zahl(_feld(r, lauf)), lies(_feld(r, zeit))))
    for reihe in reihen.values():
        reihe.sort()                         # nach dem Sensor, denn nach Uhrzeit liegen die Stunden rund ums Umstellen durcheinander
        for (l1, z1), (l2, z2) in zip(reihe, reihe[1:]):
            sprung = (z2 - z1).total_seconds() - (l2 - l1)
            if abs(sprung) > 900:
                aus.append((z1, z2, round(sprung / 1800) / 2))
    return aus
