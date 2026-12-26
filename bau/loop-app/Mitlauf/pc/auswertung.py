"""Vergleicht jede gegebene Bolusdosis mit dem, was Loop vorgeschlagen hätte."""
from __future__ import annotations

import copy
import math
import re
from bisect import bisect_left, bisect_right
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone

import loop_algo as la
from einlesen import MGDL_JE_MMOL, Bolus

ZU_TIEF, ZU_HOCH = 70.0, 10 * MGDL_JE_MMOL + 1e-6           # üblicher Zielbereich in mg/dL
FENSTER, MINDEST_FENSTER = 4 * la.STUNDE, 3 * la.STUNDE
KH_VERLAUF = 12 * la.STUNDE              # so weit schaut Loop beim Essen zurück
ZUCKER_VERLAUF = 24 * la.STUNDE          # und beim Zucker, LoopDataManager.swift:1014 und :1071
DOSIS_VERLAUF = 10 * la.STUNDE + la.WIRKDAUER
SCHRITT = 0.05                           # kleinster Schritt am Omnipod DASH
NACH_VERZOEGERT = 8 * la.STUNDE + la.WIRKDAUER   # längste Abgabe am DASH plus Wirkdauer
TIEF_AB_MINUTEN, SINKEN_MGDL = 30.0, 10.0        # Vorgaben, vom Diabetesteam zu bestätigen


NOCH_IM_SINKEN = "Zucker war am Ende hoch, aber noch im Sinken"


class EinstellungsFehler(Exception):
    pass


# --- Einstellungen ------------------------------------------------------------
def _minute(k):
    if not re.fullmatch(r"([01]\d|2[0-3]):[0-5]\d", k):
        raise ValueError(k)
    return int(k[:2]) * 60 + int(k[3:])


def _plan(name, roh, faktor=1.0):
    try:
        plan = sorted((_minute(k), float(v) * faktor) for k, v in roh.items())
    except (AttributeError, TypeError, ValueError) as f:
        raise EinstellungsFehler(f"„{name}“ ist nicht lesbar. Muster: {{\"00:00\": 10}}") from f
    if not plan or plan[0][0] != 0:
        raise EinstellungsFehler(f"„{name}“ muss mit 00:00 beginnen.")
    if any(v < 0 or (v == 0 and name != "basalrate") or not math.isfinite(v) for _, v in plan):
        raise EinstellungsFehler(f"„{name}“ muss {'mindestens' if name == 'basalrate' else 'größer als'} 0 sein.")
    return plan


def _wahlweise(d, name, vorgabe, wandle):
    """Angabe, die fehlen darf. Unsinn wird mit Namen gemeldet statt übergangen."""
    if d.get(name) is None or d[name] == "":
        return vorgabe
    try:
        return wandle(d[name])
    except (TypeError, ValueError) as f:
        raise EinstellungsFehler(f"„{name}“ ist nicht lesbar: {d[name]}") from f


def _nicht_negativ(wert):
    zahl = float(wert)
    if not 0 <= zahl <= 240:
        raise ValueError(wert)
    return zahl


@dataclass
class Einstellungen:
    basalrate: list
    kh_faktor: list
    korrekturfaktor: list
    zielwert: list
    sicherheitsgrenze: float
    max_bolus: float
    modell: la.Insulinmodell
    mmol: bool
    uhr_abweichung: timedelta
    gueltig_ab: datetime | None
    tief_ab: float = TIEF_AB_MINUTEN * 60      # Sekunden nach dem Bolus
    sinken: float = SINKEN_MGDL                # mg/dL in den letzten 30 Minuten
    grenzen_bestaetigt: bool = False
    zielbereich: list | None = None            # nur App-Datei: (Minute, (von, bis))
    uhr: float | None = None                   # nur App-Datei, deren Zeiten Weltzeit sind: Pumpenuhr minus Weltzeit in Sekunden
    max_basal: float = math.inf                # nur App-Datei: Prozent geht an der Pumpe nur bis zur maximalen Basalrate
    pumpenuhr: datetime | None = None          # Tag, an dem die Uhr am Steuergerät umgestellt wurde

    @classmethod
    def aus_dict(cls, d):
        for name in ("einheit", "insulin", "basalrate", "kh_faktor", "korrekturfaktor", "zielwert",
                     "sicherheitsgrenze", "max_bolus"):
            if d.get(name) is None:
                raise EinstellungsFehler(f"In den Einstellungen fehlt „{name}“.")
        if d["einheit"] not in ("mmol/L", "mg/dL"):
            raise EinstellungsFehler("Einheit muss mmol/L oder mg/dL sein.")
        if d["insulin"] not in la.MODELLE:
            raise EinstellungsFehler("insulin muss eines davon sein: " + ", ".join(la.MODELLE))
        mmol = d["einheit"] == "mmol/L"
        f = MGDL_JE_MMOL if mmol else 1.0
        e = cls(basalrate=_plan("basalrate", d["basalrate"]), kh_faktor=_plan("kh_faktor", d["kh_faktor"]),
                korrekturfaktor=_plan("korrekturfaktor", d["korrekturfaktor"], f),
                zielwert=_plan("zielwert", d["zielwert"], f), sicherheitsgrenze=_wahlweise(d, "sicherheitsgrenze", 0, float) * f,
                max_bolus=_wahlweise(d, "max_bolus", 0, float), modell=la.MODELLE[d["insulin"]], mmol=mmol,
                uhr_abweichung=timedelta(minutes=_wahlweise(d, "uhr_abweichung_minuten", 0.0, float)),
                gueltig_ab=_wahlweise(d, "gueltig_ab", None, lambda v: datetime.fromisoformat(v).replace(tzinfo=None)),
                pumpenuhr=_wahlweise(d, "pumpenuhr_umgestellt_am", None, lambda v: datetime.fromisoformat(v).replace(tzinfo=None)),
                tief_ab=60 * _wahlweise(d, "tief_zaehlt_ab_minuten", TIEF_AB_MINUTEN, _nicht_negativ),
                sinken=sinken_grenze(d, d["einheit"]),
                grenzen_bestaetigt=d.get("grenzen_bestaetigt") is True)
        if not all(70 <= v <= 200 for _, v in e.zielwert) or not 54 <= e.sicherheitsgrenze <= 120:
            raise EinstellungsFehler("Zielwert oder Sicherheitsgrenze passen nicht. Stimmt die Einheit?")
        if not 0 < e.max_bolus <= 30:
            raise EinstellungsFehler("„max_bolus“ muss über 0 und höchstens 30 sein, mehr gibt der DASH nicht auf einmal ab.")
        return e


def sinken_grenze(d, einheit):
    """Abfall in mg/dL, ab dem der Zucker als „noch im Sinken“ gilt. Dieselbe Prüfung für beide Wege."""
    f = MGDL_JE_MMOL if einheit == "mmol/L" else 1.0
    sinken = _wahlweise(d, "sinken_grenze", SINKEN_MGDL, lambda v: _nicht_negativ(v) * f)
    if not 3 <= sinken <= 90:
        raise EinstellungsFehler(f"einstellungen.json: „sinken_grenze“ {d['sinken_grenze']} kann in {einheit} nicht stimmen. Bitte Zahl und „einheit“ prüfen.")
    return sinken


# --- Ergebnis -----------------------------------------------------------------
@dataclass
class Ereignis:
    zeit: datetime
    art: str
    gramm: float
    gegeben: float
    loop: float | None = None
    grund: str = ""
    zucker: float | None = None
    tief: float | None = None
    ende: float | None = None
    ergebnis: str | None = None          # zu wenig | passt | zu viel
    vergleich: str | None = None         # Loop hätte mehr | gleich | weniger gegeben
    urteil: str | None = None            # loop besser | loop zu viel | loop zu wenig | eigene passte | gleich
    mit_loop_tief: float | None = None   # grob geschätzt: tiefster Wert mit Loops Dosis
    mit_loop_ende: float | None = None   # grob geschätzt: Wert am Ende mit Loops Dosis
    hinweis: str = ""
    note: str | None = None              # Bewertung aus der App
    nachgerechnet: float | None = None   # was dieses Programm statt der App vorgeschlagen hätte
    id: str = ""
    zaehlt: bool = True                  # False = kommt in keinen Vergleich und keinen Durchschnitt
    verlauf: list = field(default_factory=list)   # (Minuten ab Bolus, mg/dL)
    mit_loop_tiefster: float | None = None        # nur zum Anzeigen, ab der ersten Minute wie „tief“. Fürs Urteil zählt mit_loop_tief


@dataclass
class Ergebnis:
    ereignisse: list
    hinweise: list
    app: dict | None = None              # Überblick, nur bei der Datei aus der App


# --- Hilfen -------------------------------------------------------------------
def _sek(zeit):
    return zeit.replace(tzinfo=timezone.utc).timestamp()


def _letzter_sonntag(jahr, monat):
    tag = datetime(jahr, monat, 31)
    return tag - timedelta(days=(tag.weekday() + 1) % 7)


def nahe_zeitumstellung(zeit):
    """Rund um die Umstellung passen Pumpen- und Sensorzeit nicht verlässlich zusammen."""
    for monat in (3, 10):
        umstellung = _letzter_sonntag(zeit.year, monat) + timedelta(hours=2)
        if umstellung - timedelta(hours=4) <= zeit <= umstellung + timedelta(hours=28):      # bis 6 Uhr am Tag danach, die Uhr wird manchmal erst abends umgestellt
            return True
    return False


def zeitumstellungen(von, bis):
    """Tage zwischen `von` und `bis`, an denen die Uhr umgestellt wurde."""
    tage = (_letzter_sonntag(jahr, monat) for jahr in range(von.year, bis.year + 1) for monat in (3, 10))
    return [t for t in tage if von.date() <= t.date() <= bis.date()]


def _letzte_umstellung(tag):
    """Die letzte Zeitumstellung an oder vor diesem Tag."""
    return zeitumstellungen(tag - timedelta(days=250), tag)[-1]


def _abschnitte(plan, von, bis, versatz, wandle=lambda v: v):
    aus, tag = [], math.floor(von / 86400) * 86400 - 86400
    while tag < bis + 86400:
        for i, (minute, wert) in enumerate(plan):
            ende = plan[i + 1][0] if i + 1 < len(plan) else 1440
            aus.append(la.Abschnitt(tag + minute * 60 - versatz, tag + ende * 60 - versatz, wandle(wert)))
        tag += 86400
    return aus


def _zusammenfassen(boli, versatz):
    je_zeit = {}
    for b in boli:
        zeit = b.zeit - versatz
        alt = je_zeit.get(zeit)
        je_zeit[zeit] = Bolus(zeit, b.einheiten + (alt.einheiten if alt else 0), b.gramm + (alt.gramm if alt else 0),
                              b.verzoegert or bool(alt and alt.verzoegert))
    return [je_zeit[z] for z in sorted(je_zeit)]


# --- Auswertung ---------------------------------------------------------------
class _Auswerter:
    def __init__(self, pumpe, glukose, e):
        self.e, self.hinweise = e, list(pumpe.hinweise)
        self.versatz, self.app, self.schluss, self.kalibriert, self.trend_zeit = e.uhr_abweichung.total_seconds(), e.uhr is not None, None, frozenset(), None
        self.boli = sorted(pumpe.boli, key=lambda b: b.zeit) if self.app else _zusammenfassen(pumpe.boli, e.uhr_abweichung)
        self.essen = self._essen(pumpe.boli)
        self.gz = [_sek(z) for z, _ in glukose]
        self.gw = [w for _, w in glukose]
        if not self.gz or not self.app and (not self.boli or self.gz[-1] < _sek(self.boli[0].zeit) or self.gz[0] > _sek(self.boli[-1].zeit)):
            raise EinstellungsFehler("Pumpe und Sensor haben keinen gemeinsamen Zeitraum.")
        zeilen = [_sek(b.zeit) for b in pumpe.basal]
        von, bis = min([self.gz[0], *(_sek(b.zeit) for b in self.boli[:1])] + zeilen), max([self.gz[-1]] + zeilen) + 86400
        plan = lambda p, w=lambda v: v: _abschnitte(p, von, bis, e.uhr if self.app else self.versatz, w)
        self.basal, self.isf = plan(e.basalrate), plan(e.korrekturfaktor)
        self.kh = plan(e.kh_faktor)
        self.ziel = plan(e.zielbereich) if e.zielbereich else plan(e.zielwert, lambda v: (v, v))
        self.temp = self._basalabweichungen(pumpe.basal)
        self._hinweise_zu_grenzen_und_uhr()
        self.zeilen = self._lueckenlose_zeilen(pumpe.basal)
        self.beginn = min([_sek(b.zeit) for b in self.boli[:1]] or [self.gz[0]]) if not pumpe.basal else min([_sek(b.zeit) for b in self.boli[:1]] + [_sek(b.zeit) - self.versatz for b in pumpe.basal])

    def _essen(self, boli):
        """(bekannt ab, gegessen um, Dauer, Gramm), gleiche Angaben zusammengezählt"""
        essen = {}
        for b in boli:
            k = (_sek(b.zeit) - self.versatz, _sek(b.kh_zeit or b.zeit) - self.versatz, b.kh_dauer)
            essen[k] = essen.get(k, 0) + b.gramm
        return sorted(((*k, g) for k, g in essen.items() if g > 0), key=lambda k: k[:2])

    def mit(self, boli, basal, beginn, plan=None):
        """Dieselbe Rechnung mit anderen Einträgen, zum Beispiel dem Stand von damals."""
        a = copy.copy(self)
        a.hinweise, a.boli, a.essen, a.beginn, a.zeilen = [], sorted(boli, key=lambda b: b.zeit), self._essen(boli), beginn, []
        a.temp = a._basalabweichungen(basal, plan)
        return a

    def _hinweise_zu_grenzen_und_uhr(self):
        for tag in [] if self.app else zeitumstellungen(max(self.boli[0].zeit, self.e.gueltig_ab or self.boli[0].zeit), self.boli[-1].zeit):
            danach, abstand = f"„{tag + timedelta(days=2):%Y-%m-%d}“", self.versatz / 60
            if 45 <= abs(abstand) <= 75:
                raise EinstellungsFehler(f"Die Uhr am Steuergerät geht rund eine Stunde anders als das Handy, und im Zeitraum liegt die Zeitumstellung vom {tag:%d.%m.%Y}. "
                                         "Vermutlich ist das Steuergerät noch nicht umgestellt, dann stimmt die Stunde nur für die Zeit danach. Zwei Wege: "
                                         f"Bei „gueltig_ab“ {danach} eintragen, dann zählt nur die Zeit danach. Oder bei „uhr_abweichung_minuten“ {abstand - math.copysign(60, abstand):g} "
                                         "und bei „pumpenuhr_umgestellt_am“ den Tag des Exports eintragen, dann zählt nur die Zeit davor.")
            if self._uhr_nachgestellt(tag):
                continue
            self.hinweise.append(f"Im Zeitraum liegt die Zeitumstellung vom {tag:%d.%m.%Y}. Das Steuergerät stellt sich nicht "
                                 "selbst um. Wurde seine Uhr am selben Tag umgestellt, ist nichts zu tun. Sonst trag bei "
                                 "„pumpenuhr_umgestellt_am“ den Tag ein, dann fallen nur die Tage dazwischen weg. Wurde sie nie umgestellt und "
                                 f"geht heute trotzdem richtig, trag bei „gueltig_ab“ {danach} ein, dann zählt nur die Zeit danach.")
        if not self.e.grenzen_bestaetigt:
            sinken = f"{self.e.sinken / MGDL_JE_MMOL:.1f} mmol/L".replace(".", ",") if self.e.mmol else f"{self.e.sinken:.0f} mg/dL"
            self.hinweise.append(f"Zwei Grenzen sind vom Diabetesteam noch nicht bestätigt: Tiefer Zucker zählt ab "
                                 f"{self.e.tief_ab / 60:.0f} Minuten nach dem Bolus, und ab {sinken} Abfall in den letzten "
                                 "30 Minuten gilt der Zucker als noch im Sinken.")

    def _uhr_nachgestellt(self, tag):
        return self.e.pumpenuhr is not None and tag == _letzte_umstellung(self.e.pumpenuhr)

    def _lueckenlose_zeilen(self, basal):
        """Zeiträume mit Pumpendaten. Liefert der Export nur einzelne Zeilen, lässt sich daran keine Lücke erkennen."""
        roh, aus = sorted((_sek(b.zeit) - self.versatz, _sek(b.zeit) - self.versatz + b.minuten * 60) for b in basal), []
        for a, b in roh:
            if aus and a <= aus[-1][1] + la.STUNDE:
                aus[-1][1] = max(aus[-1][1], b)
            else:
                aus.append([a, b])
        if not any(b.art == "geplant" for b in basal):
            return []
        von, bis = min(aus[0][0], _sek(self.boli[0].zeit)), max(aus[-1][1], _sek(self.boli[-1].zeit))
        if sum(b - a for a, b in aus) >= 0.8 * (bis - von):
            return aus
        self.hinweise.append("Die Basalzeilen im Pumpenexport haben viele Lücken. Fehlen Boli, kann das Programm das nicht erkennen.")
        return []

    def _pumpenluecke(self, t):
        """Fehlen in den Stunden vor dem Bolus Pumpendaten, fehlt Loop vielleicht noch wirkendes Insulin."""
        if not self.zeilen:
            return False
        bis = t - DOSIS_VERLAUF
        for a, b in self.zeilen:
            if a >= t:
                break
            if a - bis > la.STUNDE:
                return True
            bis = max(bis, b)
        return t - bis > 2 * la.STUNDE

    def _basalabweichungen(self, zeilen, plan=None):
        aus, geplant, anders, nur_prozent = [], 0, 0, False
        for z in zeilen:
            start = _sek(z.zeit) - self.versatz
            soll = la._gueltig(self.basal, start)
            soll = soll.wert if soll else 0.0
            if z.art == "geplant":
                if self.e.gueltig_ab and z.zeit - self.e.uhr_abweichung < self.e.gueltig_ab:
                    continue
                geplant += 1
                anders += z.rate is not None and abs(z.rate - soll) > 0.03
                continue
            ende = start + z.minuten * 60
            if z.rate is not None:
                aus.append((z.rate, [la.Dosis("basal", start, ende, z.rate * z.minuten / 60)]))
                continue
            nur_prozent, teile, anteil = True, [], 100 if z.prozent is None else z.prozent
            damals = plan(z.zeit) if plan else self
            for a in la._zwischen(damals.basal, start, ende):          # Prozent folgt dem Tagesprofil von damals
                von, bis = max(start, a.start), min(ende, a.ende)
                if bis > von:
                    teile.append(la.Dosis("basal", von, bis, min(a.wert * anteil / 100, max(a.wert, damals.e.max_basal)) * (bis - von) / la.STUNDE))
            aus.append((None, teile))
        if geplant and anders / geplant > 0.1:
            self.hinweise.append(f"Bei {anders} von {geplant} Einträgen weicht die Basalrate der Pumpe von den "
                                 "Einstellungen ab. Wurden sie geändert oder falsch abgeschrieben?")
        if nur_prozent:
            self.hinweise.append("Temporäre Basalraten stehen teils nur in Prozent da. Gerechnet wird mit "
                                 "Prozent der normalen Rate, bitte an einem Beispiel prüfen.")
        return aus

    def _werte(self, von, bis):
        a, b = bisect_left(self.gz, von), bisect_right(self.gz, bis)
        return list(zip(self.gz[a:b], self.gw[a:b]))

    def _ausschluss(self, b, t, funkluecke=False):
        if self.e.gueltig_ab and b.zeit < self.e.gueltig_ab:
            return "Damals galten andere Einstellungen"
        if not self.app and nahe_zeitumstellung(b.zeit):
            return "Zu nah an der Zeitumstellung"
        u = self.e.pumpenuhr
        if u and _letzte_umstellung(u).date() < u.date() and _letzte_umstellung(u) <= b.zeit < u + timedelta(days=2):
            return "Uhr am Steuergerät war noch nicht umgestellt"
        if b.verzoegert and not self.app:
            return "Bolus wurde verzögert abgegeben, Vergleich nicht möglich"
        if not self.app and any(v.verzoegert and 0 < t - _sek(v.zeit) < NACH_VERZOEGERT for v in self.boli):
            return "Davor lief ein verzögerter Bolus, das wirkende Insulin ist nicht genau bekannt"
        if t - self.beginn < DOSIS_VERLAUF:
            return "Vorgeschichte fehlt, die Daten beginnen erst kurz davor"
        if self._pumpenluecke(t):
            return "Lücke in den Pumpendaten davor"
        if not funkluecke and len(self._werte(t - 6 * la.STUNDE, t)) < 54:
            return "Sensorlücke in den 6 Stunden davor"
        return ""

    def _anderes_essen(self, t, neu):
        """Alles Essen, das zur Zeit t bekannt war, ohne das neue. Das bekommt Loop getrennt."""
        aus = []
        for bekannt, gegessen, dauer, gramm in self.essen:
            if bekannt <= t and gegessen >= t - KH_VERLAUF:
                if neu and (gegessen, dauer) == (neu.zeit, neu.dauer) and gramm >= neu.gramm:
                    gramm, neu = gramm - neu.gramm, None
                if gramm > 0:
                    aus.append(la.Kohlenhydrate(gegessen, gramm, dauer))
        return sorted(aus, key=lambda k: k.zeit)              # Loop liest sein Essen nach der Essenszeit geordnet

    def dosen(self, t, rest="erhoeht"):
        """Was Loop zur Zeit t an Insulin kennt. `rest` einer laufenden Rate: „erhoeht“ zählt nur mit, was über dem Plan liegt (Vorschlag von Hand), „nie“ gar nicht (Automatik), „ganz“ immer (aktives Insulin)."""
        davor = [(_sek(b.zeit), b) for b in self.boli if b.einheiten > 0 and t - DOSIS_VERLAUF - b.dauer <= _sek(b.zeit) < t]
        dosen = [la.Dosis("bolus", z, z, b.einheiten - b.spaeter) for z, b in davor if b.einheiten > b.spaeter]
        dosen += [la.Dosis("bolus", z, z + b.dauer, b.spaeter) for z, b in davor if b.spaeter > 0]
        jetzt = la._gueltig(self.basal, t)
        for rate, teile in self.temp:                    # Loop 3.14.15, getPendingInsulin: Was jetzt über dem Plan liegt, zählt bis zum Ende
            if rate is None:                             # Prozent: die Rate, die jetzt läuft, nach dem Plan vom Beginn
                rate = next((d.einheiten / (d.ende - d.start) * la.STUNDE for d in teile if d.start <= t < d.ende), 0.0)
            erhoeht = rate > (jetzt.wert if jetzt else 0.0) + 1e-9
            for d in teile if teile and teile[0].start < t else []:
                bis = d.ende if rest == "ganz" or erhoeht and rest == "erhoeht" else min(d.ende, t)
                if bis > d.start and bis > t - DOSIS_VERLAUF:
                    dosen.append(la.Dosis("basal", d.start, bis, d.einheiten * (bis - d.start) / (d.ende - d.start)))
        return sorted(dosen, key=lambda d: d.start)

    def eingabe(self, t, neu=None, rest="erhoeht"):
        return la.Eingabe(
            jetzt=t, glukose=[la.Glukose(z, w, z in self.kalibriert) for z, w in self._werte(t - ZUCKER_VERLAUF, t)],
            dosen=self.dosen(t, rest),
            kohlenhydrate=self._anderes_essen(t, neu),
            basal=self.basal, korrekturfaktor=self.isf, kh_faktor=self.kh, ziel=self.ziel,
            sicherheitsgrenze=self.e.sicherheitsgrenze, max_bolus=self.e.max_bolus, modell=self.e.modell,
            sprung_grenze=math.inf, isf_im_verlauf=False, loop3=True, neu=neu, trend_zeit=self.trend_zeit)           # wie Loop 3.14.15: Faktor im Moment der Abgabe

    def _loop(self, t, neu=None):
        return la.empfehle_bolus(self.eingabe(t, neu))

    def _bewerte(self, x, b, t):
        """Schaut, wo der Zucker danach gelandet ist."""
        if self.app and any(n is not b and n.zeit == b.zeit for n in self.boli):
            x.hinweis = "In derselben Minute gab es noch eine Dosis oder Mahlzeit"
            return []
        naechster = min((max(t, _sek(min(n.zeit, n.kh_zeit or n.zeit) if n.gramm else n.zeit)) for n in self.boli if _sek(n.zeit) > t), default=math.inf)      # schon vor der nächsten Dosis gegessen: ab da zählt das Essen
        ende = min(t + FENSTER, naechster)
        danach = self._werte(t + 1, ende)
        if danach:
            x.tief = min(w for _, w in danach)
            x.ende = sum(w for _, w in danach[-3:]) / len(danach[-3:])
        frueher = [w for z, w in danach if 25 * 60 <= ende - z <= 35 * 60]
        if x.zucker is not None and x.zucker < ZU_TIEF:
            x.hinweis = "Zucker war schon beim Bolus zu tief"
        elif any(w < ZU_TIEF for z, w in danach if z - t >= self.e.tief_ab):
            x.ergebnis = "zu viel"
        elif sum(max(0, min(d.ende, ende) - max(d.start, t)) for _, teile in self.temp for d in teile if d.einheiten == 0) > 30 * 60:
            x.hinweis = "Danach stand die Pumpe still, der Verlauf sagt nichts über die Dosis"
        elif ende - t < MINDEST_FENSTER:
            x.hinweis = "Innerhalb von 3 Stunden kam eine weitere Dosis oder Mahlzeit"
        elif self.schluss is not None and self.schluss < ende:
            x.hinweis = "Die Datei endet, bevor die 4 Stunden nach dem Bolus um sind"
        elif len(danach) < 0.7 * (ende - t) / la.RASTER or ende - danach[-1][0] > 10 * 60:
            x.hinweis = "Sensorlücke nach dem Bolus"
        elif round(x.ende) <= ZU_HOCH:      # gerundet wie im Bericht
            x.ergebnis = "passt"
        elif ende - t < FENSTER:
            x.hinweis = "Zucker war hoch, aber vor Ablauf von 4 Stunden kam die nächste Dosis oder Mahlzeit"
        elif not frueher:
            x.hinweis = "Sensorlücke nach dem Bolus"
        elif max(frueher) - danach[-1][1] >= self.e.sinken - 1e-6:
            x.hinweis = NOCH_IM_SINKEN
        else:
            x.ergebnis = "zu wenig"
        return danach

    def _schaetze_mit_loop(self, x, danach, t):
        """Grobe Schätzung: gemessener Zucker minus das, was Loops Unterschied bis dahin bewirkt hätte."""
        mehr, faktor = x.loop - x.gegeben, la._gueltig(self.isf, t).wert
        werte = [(z, w - mehr * faktor * (1 - self.e.modell.rest(z - t))) for z, w in danach]
        spaeter = [w for z, w in werte if z - t >= self.e.tief_ab]
        if spaeter:                          # leer, wenn nach dieser Grenze kein Zuckerwert mehr kommt
            x.mit_loop_tief = min(spaeter)
        x.mit_loop_tiefster = min(w for _, w in werte)
        x.mit_loop_ende = sum(w for _, w in werte[-3:]) / len(werte[-3:])

    def anfang(self, b):
        t = _sek(b.zeit)
        x = Ereignis(b.zeit, "Mahlzeit" if b.gramm > 0 else "Korrektur", b.gramm, round(b.einheiten, 2))
        x.verlauf = [(round((z - t) / 60), w) for z, w in self._werte(t - la.STUNDE, t + FENSTER)]
        davor = self._werte(t - 15 * 60, t)
        x.zucker = davor[-1][1] if davor else None
        return x

    def genau(self, b, t, funkluecke=False):
        """Loops Vorschlag vor dem Abrunden und sein Grund, oder None und warum es keinen gibt. Nach einer Funklücke rechnet Loop auch mit wenigen Werten."""
        hinweis = self._ausschluss(b, t, funkluecke)
        if hinweis:
            return None, hinweis
        try:
            v = self._loop(t, la.Kohlenhydrate(_sek(b.kh_zeit or b.zeit), b.gramm, b.kh_dauer) if b.gramm else None)
        except la.NichtBerechenbar as f:
            return None, f"Loop hätte nichts vorgeschlagen: {f}"
        return v.einheiten, v.grund

    def vorschlag(self, b, t=None, funkluecke=False):
        """Loops Vorschlag zur Zeit t und sein Grund, oder None und warum es keinen gibt."""
        return gerundet(*self.genau(b, _sek(b.zeit) if t is None else t, funkluecke))

    def ereignis(self, b):
        x = self.anfang(b)
        x.loop, text = self.vorschlag(b)
        if x.loop is None:
            x.hinweis = text
            return x
        x.grund = text
        return self.vergleiche(x, b)

    def richtung(self, x):
        unterschied = x.loop - x.gegeben
        return "gleich" if abs(unterschied) <= max(0.3, 0.1 * x.gegeben) + 1e-6 else "mehr" if unterschied > 0 else "weniger"

    def vergleiche(self, x, b):
        t, unterschied, x.vergleich = _sek(b.zeit), x.loop - x.gegeben, self.richtung(x)
        danach = self._bewerte(x, b, t)
        if x.ergebnis:
            self._schaetze_mit_loop(x, danach, t)
            x.urteil = _urteil(x)
            if x.urteil == "loop besser" and danach[-1][0] - t < MINDEST_FENSTER:      # zum Beispiel Traubenzucker nach 45 Minuten
                spaet = x.ende - unterschied * la._gueltig(self.isf, t).wert * (1 - self.e.modell.rest(FENSTER))
                if spaet > ZU_HOCH:
                    x.urteil, x.hinweis = None, "Bald danach kam die nächste Dosis oder Mahlzeit. Ob Loops kleinere Dosis gereicht hätte, ist nicht sicher"
        return x


def gerundet(einheiten, grund):
    """Auf 0,05 abgerundet, wie Loop es anzeigt."""
    if einheiten is None:
        return None, grund
    ie = round(math.floor(einheiten / SCHRITT + 1e-9) * SCHRITT, 2)
    return ie, "klein" if ie == 0 and grund == "ueber_ziel" else grund


def _urteil(x):
    """Zählt die Menge, nicht nur die Richtung: Loop ist nur besser, wenn es nicht ins andere Extrem gegangen wäre."""
    if x.vergleich == "gleich":
        return "gleich"
    if x.vergleich == "mehr" and x.mit_loop_tief is not None and round(x.mit_loop_tief) < ZU_TIEF:
        return "loop zu viel"
    if x.vergleich == "weniger" and round(x.mit_loop_ende) > ZU_HOCH:
        return "loop zu wenig"
    return "eigene passte" if x.ergebnis == "passt" else "loop besser"


def auswerten(pumpe, glukose, einstellungen) -> Ergebnis:
    a = _Auswerter(pumpe, glukose, einstellungen)
    return Ergebnis([a.ereignis(b) for b in a.boli if b.einheiten > 0], a.hinweise)
