"""Nachbau der Bolus-Berechnung von Loop in Python.

Übertragen aus LoopKit/LoopAlgorithm (Swift, MIT-Lizenz, Stand 7d33682, 2026-12-01).
Nachgebaut ist nur, was für die Bolus-Empfehlung nötig ist, mit den Voreinstellungen
der Loop-App: normale Rückschau-Korrektur, stückweise lineare Kohlenhydrat-Aufnahme.

Zeiten sind Sekunden (float), Glukose ist immer mg/dL, Insulin in Einheiten.
NUR zur Auswertung vergangener Daten. Nicht zum Dosieren verwenden.
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field

MINUTE, STUNDE = 60.0, 3600.0
RASTER = 5 * MINUTE
FLOAT_ULP = 2.0 ** -23          # Swift: Float.ulpOfOne
DOUBLE_ULP = sys.float_info.epsilon
WIRKDAUER = 6 * STUNDE + 10 * MINUTE
KH_VERZUG = 10 * MINUTE
KH_DAUER = 3 * STUNDE
KH_UEBERZUG = 1.5
RUECKSCHAU = 30 * MINUTE


class NichtBerechenbar(Exception):
    """Für diesen Zeitpunkt würde auch Loop keine Empfehlung geben."""


# --- Datentypen ---------------------------------------------------------------
@dataclass
class Glukose:
    zeit: float
    wert: float
    kalibriert: bool = False      # isDisplayOnly, zaehlt nicht fuer Trend und Gegenwirkung


@dataclass
class Dosis:
    """art 'bolus' oder 'basal' (temporäre Rate oder Unterbrechung)."""
    art: str
    start: float
    ende: float
    einheiten: float


@dataclass
class Kohlenhydrate:
    zeit: float
    gramm: float
    dauer: float | None = None


@dataclass
class Abschnitt:
    start: float
    ende: float
    wert: object


class Insulinmodell:
    def __init__(self, wirkdauer=360 * MINUTE, maximum=75 * MINUTE, verzug=10 * MINUTE):
        self.wirkdauer, self.verzug = wirkdauer, verzug
        self.tau = maximum * (1 - maximum / wirkdauer) / (1 - 2 * maximum / wirkdauer)
        self.a = 2 * self.tau / wirkdauer
        self.s = 1 / (1 - self.a + (1 + self.a) * math.exp(-wirkdauer / self.tau))

    @property
    def gesamtdauer(self):
        return self.wirkdauer + self.verzug

    def rest(self, sekunden):
        """Anteil der Wirkung, der nach dieser Zeit noch aussteht."""
        t = sekunden - self.verzug
        if t <= 0:
            return 1.0
        if t >= self.wirkdauer:
            return 0.0
        tau, a = self.tau, self.a
        return 1 - self.s * (1 - a) * (
            (t * t / (tau * self.wirkdauer * (1 - a)) - t / tau - 1) * math.exp(-t / tau) + 1)


MODELLE = {
    "normal": Insulinmodell(),                          # NovoRapid, Humalog, Apidra
    "fiasp": Insulinmodell(maximum=55 * MINUTE),
    "lyumjev": Insulinmodell(maximum=55 * MINUTE),
}


@dataclass
class Eingabe:
    jetzt: float
    glukose: list
    dosen: list
    kohlenhydrate: list
    basal: list
    korrekturfaktor: list
    kh_faktor: list
    ziel: list
    sicherheitsgrenze: float | None = None
    max_bolus: float = 10.0
    isf_im_verlauf: bool = True      # neuere LoopAlgorithm-Bibliothek, NICHT Loop 3.14.15
    loop3: bool = False              # Rechenweg von Loop 3.14.15: Wirkung endet mit der letzten Dosis, Vorhersage haengt am letzten Sensorwert
    neu: Kohlenhydrate | None = None   # nur mit loop3: das Essen von jetzt, steht dann nicht in kohlenhydrate
    sprung_grenze: float = 40.0
    trend_zeit: float | None = None    # nur mit loop3: wann Loop den Trend gerechnet hat. Ohne Angabe 10 Sekunden nach dem Messen
    modell: Insulinmodell = field(default_factory=lambda: MODELLE["normal"])


@dataclass
class Vorhersage:
    glukose: list
    insulin_ende: float


@dataclass
class Empfehlung:
    einheiten: float
    grund: str
    vorhersage: list


# --- Zeitachsen ---------------------------------------------------------------
def _ab(z):
    return math.floor(z / RASTER) * RASTER


def _auf(z):
    return math.ceil(z / RASTER) * RASTER


def _raster(start, ende):
    z = _ab(start)
    ende = _auf(ende)
    while True:
        yield z
        z += RASTER
        if z > ende:
            return


def _gueltig(abschnitte, zeit):
    """Letzter Abschnitt, der zu dieser Zeit schon begonnen hat."""
    treffer = None
    for a in abschnitte:
        if a.start > zeit:
            break
        treffer = a
    return treffer


def _zwischen(abschnitte, von, bis):
    return [a for a in abschnitte if a.ende >= von and a.start <= bis]


# --- Insulin ------------------------------------------------------------------
def _netto_dosen(dosen, basal):
    """Jede Dosis im Verhältnis zur programmierten Basalrate: (start, ende, einheiten)."""
    aus = []
    for d in dosen:
        if d.art == "bolus":
            aus.append((d.start, d.ende, d.einheiten))
            continue
        teile = _zwischen(basal, d.start, d.ende)
        dauer = d.ende - d.start
        for i, teil in enumerate(teile):
            start = d.start if i == 0 else teil.start
            ende = d.ende if i == len(teile) - 1 else teile[i + 1].start
            von, bis = max(start, d.start), max(start, min(ende, d.ende))
            menge = d.einheiten * (bis - von) / dauer if dauer > 0 else 0.0
            rest = menge - teil.wert * (bis - von) / STUNDE if bis > von else 0.0
            aus.append((von, bis, rest if abs(rest) > 1e-9 else 0.0))      # genau der Plan: Loop lässt das Stück weg (InsulinMath.swift:623), ein Rechenrest von rund 1e-16 zählte sonst als wirksam
    return aus


def _anteil_gewirkt(von, bis, zeit, modell):
    """Anteil einer Dosis, der bis `zeit` gewirkt hat."""
    t = zeit - von
    dauer = bis - von
    if dauer <= 1.05 * RASTER:
        return 1 - modell.rest(t)
    summe, i = 0.0, 0.0
    grenze = min(math.floor((t + modell.verzug) / RASTER) * RASTER, dauer)
    while True:
        teil = max(0.0, min(i + RASTER, dauer) - i) / dauer
        summe += teil * (1 - modell.rest(t - i))
        i += RASTER
        if i > grenze:
            return summe


def _insulin_effekte(netto, isf, von, bis, modell, im_verlauf):
    punkte = list(_raster(von, bis))
    netto = [d for d in netto if d[2] != 0]
    if not im_verlauf:
        fest = [(d, _gueltig(isf, d[0]).wert) for d in netto]
        return [(z, sum(-e * f * _anteil_gewirkt(s, b, z, modell) for (s, b, e), f in fest if z >= s))
                for z in punkte]
    werte, laufend = [(punkte[0], 0.0)], 0.0
    for alt, neu in zip(punkte, punkte[1:]):
        for abschnitt in _zwischen(isf, alt, neu):
            a, b = max(alt, abschnitt.start), min(neu, abschnitt.ende)
            if a == b:
                continue
            for s, e, menge in netto:
                if b <= s or a >= e + modell.gesamtdauer + RASTER:
                    continue
                laufend -= menge * abschnitt.wert * (
                    _anteil_gewirkt(s, e, b, modell) - _anteil_gewirkt(s, e, a, modell))
        werte.append((neu, laufend))
    return werte


# --- Glukose ------------------------------------------------------------------
def _gegenwirkung(glukose, effekte):
    """Was der Zucker anders gemacht hat, als das Insulin erklärt: (start, ende, mg/dL je s)."""
    if not glukose or not effekte:
        return []
    a = next((i for i, g in enumerate(glukose) if g.zeit >= effekte[0][0]), None)
    if a is None:
        return []
    aus, b, idx = [], a + 1, 0
    while b < len(glukose):
        ga, gb = glukose[a], glukose[b]
        dauer = gb.zeit - ga.zeit
        if dauer <= 4 * MINUTE:
            b += 1
            continue
        if ga.kalibriert or gb.kalibriert:                      # GlucoseMath.swift:188-192
            a, b = b, b + 1
            continue
        erster = letzter = None
        for i in range(idx, len(effekte)):
            zeit, wert = effekte[i]
            if erster is None and zeit >= ga.zeit:
                erster = wert
            elif letzter is None and zeit >= gb.zeit:
                letzter = wert
                break
            idx += 1
        if erster is None or letzter is None:
            break
        aus.append((ga.zeit, gb.zeit, ((gb.wert - ga.wert) - (letzter - erster)) / dauer))
        a, b = b, b + 1
    return aus


def _ohne_spruenge(glukose, grenze):
    return grenze == math.inf or len(glukose) > 1 and all(abs(b.wert - a.wert) <= grenze for a, b in zip(glukose, glukose[1:]))


def _trend(glukose, grenze=40.0):
    n = len(glukose)
    if n <= 2 or not _ohne_spruenge(glukose, grenze) or any(g.kalibriert for g in glukose):      # GlucoseMath.swift:94
        return []
    if abs(glukose[0].zeit - glukose[-1].zeit) >= RASTER * n:
        return []
    x = [g.zeit - glukose[0].zeit for g in glukose]
    y = [g.wert for g in glukose]
    nenner = n * sum(v * v for v in x) - sum(x) ** 2
    if nenner == 0:
        return []
    steigung = (n * sum(p * q for p, q in zip(x, y)) - sum(x) * sum(y)) / nenner
    steigung = min(steigung, 4.0 / 60)
    letzte = glukose[-1].zeit
    return [(z, max(0.0, z - letzte) * steigung) for z in _raster(letzte, letzte + 15 * MINUTE)]


# --- Kohlenhydrate ------------------------------------------------------------
_ANSTIEG, _ABFALL = 0.15, 0.5
_SKALA = 2.0 / (1.0 + _ABFALL - _ANSTIEG)


def _aufgenommen(p):
    if p <= 0:
        return 0.0
    if p < _ANSTIEG:
        return 0.5 * _SKALA * p * p / _ANSTIEG
    if p < _ABFALL:
        return _SKALA * (p - 0.5 * _ANSTIEG)
    if p < 1:
        q = p - _ABFALL
        return _SKALA * (_ABFALL - 0.5 * _ANSTIEG + q * (1 - 0.5 * q / (1 - _ABFALL)))
    return 1.0


def _zeit_fuer(a):
    if a <= 0:
        return 0.0
    if a < 0.5 * _SKALA * _ANSTIEG:
        return math.sqrt(2 * _ANSTIEG * a / _SKALA)
    if a < _SKALA * (_ABFALL - 0.5 * _ANSTIEG):
        return 0.5 * _ANSTIEG + a / _SKALA
    if a < 1:
        return 1 - math.sqrt((1 - _ABFALL) * (1 + _ABFALL - _ANSTIEG) * (1 - a))
    return 1.0


def _tempo(p):
    if 0 < p < _ANSTIEG:
        return _SKALA * p / _ANSTIEG
    if _ANSTIEG <= p < _ABFALL:
        return _SKALA
    if _ABFALL <= p < 1:
        return _SKALA * (1 - p) / (1 - _ABFALL)
    return 0.0


class _Mahlzeit:
    """Schätzt aus dem Zuckerverlauf, wie viel von einem Eintrag schon angekommen ist."""

    def __init__(self, eintrag, faktor, letzter_effekt):
        self.start, self.gramm, self.faktor = eintrag.zeit, eintrag.gramm, faktor
        dauer = eintrag.dauer if eintrag.dauer is not None else KH_DAUER
        self.max_dauer = dauer * KH_UEBERZUG
        self.max_ende = self.start + self.max_dauer + KH_VERZUG
        self.letzter = min(self.max_ende, max(letzter_effekt if letzter_effekt is not None else self.start, self.start))
        self.beobachtet, self.fertig, self.verlauf = 0.0, None, []

    @property
    def gesamt(self):
        return self.gramm * self.faktor

    @property
    def offen(self):
        return max(self.gesamt - self.beobachtet, 0.0)

    @property
    def _mindest_gramm(self):
        return self.gramm * _aufgenommen((self.letzter - self.start - KH_VERZUG) / self.max_dauer)

    @property
    def beobachtungsdauer(self):
        return (self.fertig if self.fertig is not None else self.letzter) - self.start

    @property
    def zeit_bisher(self):
        if self.letzter - self.start - KH_VERZUG <= 0:
            return 0.0
        anteil = min(self.gramm, max(self._mindest_gramm, self.beobachtet / self.faktor)) / self.gramm
        return min(_zeit_fuer(anteil) * self.max_dauer, self.max_dauer)

    @property
    def zeit_rest(self):
        t = self.letzter - self.start - KH_VERZUG
        if t <= 0:
            return self.max_dauer
        hoechstens = max(self.max_dauer - t, 0.0)
        return min(self.max_dauer - self.zeit_bisher, hoechstens) if hoechstens > 0 else 0.0

    def tempo(self, t):
        dauer = min(self.beobachtungsdauer + self.zeit_rest, self.max_dauer)
        return self.gramm / dauer * _tempo(t / dauer) if dauer > 0 else 0.0

    def dazu(self, effekt, start, ende):
        if start < self.start:
            return
        self.beobachtet += effekt
        if self.fertig is None:
            self.verlauf.append((start, ende, effekt / self.faktor))
            if self.beobachtet + FLOAT_ULP >= self.gesamt:
                self.fertig = ende

    def abschliessen(self):
        self.gesamtdauer = self.beobachtungsdauer + self.zeit_rest
        self._bisher, self._rest = self.zeit_bisher, self.zeit_rest
        zeigt_genug = self.beobachtet / self.faktor >= self._mindest_gramm
        self._linie = self.verlauf if zeigt_genug and self.verlauf else None
        return self

    def aufgenommen(self, zeit):
        def modell(t, dauer):
            return self.gramm * _aufgenommen(t / dauer) if dauer > 0 else self.gramm
        if zeit < self.start:
            return 0.0
        if self._linie is None:
            return modell(zeit - self.start - KH_VERZUG, self.gesamtdauer)
        ende = self._linie[-1][1]
        if zeit > ende:
            return min(modell(zeit - ende + self._bisher, self._bisher + self._rest), self.gramm)
        davor = [v for v in self._linie if v[0] + RASTER <= zeit]
        summe = 0.0
        if davor:
            s, e, g = davor.pop()
            if e > s:
                summe = max(0.0, min(e, zeit) - s) / (e - s) * g
        return min(summe + sum(v[2] for v in davor), self.gramm)


def _mahlzeiten(eintraege, gegenwirkung, kh_faktor, isf):
    letzter = gegenwirkung[-1][1] if gegenwirkung else None
    alle = [_Mahlzeit(k, _gueltig(isf, k.zeit).wert / _gueltig(kh_faktor, k.zeit).wert, letzter)
            for k in eintraege if k.gramm > 0]
    for start, ende, tempo in gegenwirkung:
        aktiv = [m for m in alle if m.start <= start < m.max_ende]
        effekt = max(0.0, tempo * (ende - start))
        summe = sum(m.tempo(start - m.start) for m in aktiv)
        for m in aktiv:
            eigen, teil = m.tempo(start - m.start), 0.0
            if summe > 0:
                teil = min(m.offen, eigen / summe * effekt)
                summe -= eigen
                effekt -= teil
            m.dazu(teil, start, ende)
            if effekt > FLOAT_ULP and m is aktiv[-1]:
                m.dazu(effekt, start, ende)
    return [m.abschliessen() for m in alle]


def _kh_effekte(mahlzeiten, von):
    if not mahlzeiten:
        return []
    ende = max(m.start + m.gesamtdauer + KH_VERZUG for m in mahlzeiten)
    return [(z, sum(m.faktor * m.aufgenommen(z) for m in mahlzeiten)) for z in _raster(von, ende)]


# --- Rückschau und Vorhersage -------------------------------------------------
def _abziehen(gegenwirkung, effekte):
    if gegenwirkung:
        effekte = [e for e in effekte if e[0] >= gegenwirkung[0][1]]
    if effekte:
        gegenwirkung = [g for g in gegenwirkung if g[1] >= effekte[0][0]]
    aus, i = [], 0
    vorher = effekte[0][1] if effekte else 0.0
    for zeit, wert in effekte[1:]:
        if i >= len(gegenwirkung):
            break
        aenderung, vorher = wert - vorher, wert
        _, ende, tempo = gegenwirkung[i]
        if ende > zeit:
            continue
        i += 1
        aus.append((ende, tempo * RASTER - aenderung))
    aus += [(ende, tempo * RASTER) for _, ende, tempo in gegenwirkung[i:]]
    return aus


def _rueckschau_korrektur(letzte, abweichungen, loop3=False):
    if not abweichungen:
        return []
    ende = abweichungen[-1][0]
    if letzte.zeit - ende > 15 * MINUTE:
        return []
    fenster = [a for a in abweichungen if ende <= a[0] + RUECKSCHAU * 1.01]
    dauer = max(ende - fenster[0][0], RUECKSCHAU)
    erste = sum(a[1] for a in fenster) / dauer * RASTER
    zweite = erste * (1 - RASTER / (STUNDE - RASTER))
    a = (zweite - erste) / (2 * RASTER * RASTER)
    b = (erste + zweite - 4 * a * RASTER * RASTER) / (2 * RASTER)
    start, schluss = _ab(letzte.zeit), _auf(letzte.zeit + STUNDE)
    werte, z = [(start, letzte.wert)], start + RASTER
    while True:
        t = min(STUNDE, z - letzte.zeit)
        werte.append((z, werte[-1][1] + erste * (1 - (z - start - RASTER) / (STUNDE - RASTER)) if loop3 else a * t * t + b * t + letzte.wert))
        z += RASTER
        if z >= schluss:
            return werte


def _zusammensetzen(letzte, trend, effekte):
    aenderung = {}
    for reihe in effekte:
        vorher = reihe[0][1] if reihe else 0.0
        for zeit, wert in reihe:
            aenderung[zeit] = aenderung.get(zeit, 0.0) + wert - vorher
            vorher = wert
    if len(trend) > 1:
        vorher, n = trend[0][1], len(trend) - 2
        schritt = 1.0 / n
        versatz = (letzte.zeit - trend[0][0]) / (trend[1][0] - trend[0][0]) * schritt
        for i, (zeit, wert) in enumerate(trend):
            anteil = min(1.0, max(0.0, (len(trend) - i) / n - schritt + versatz))
            aenderung[zeit] = (1 - anteil) * aenderung.get(zeit, 0.0) + anteil * (wert - vorher)
            vorher = wert
    aus = [Glukose(letzte.zeit, letzte.wert)]
    for zeit in sorted(aenderung):
        if zeit > letzte.zeit:
            aus.append(Glukose(zeit, aus[-1].wert + aenderung[zeit]))
    return aus


def vorhersage(e: Eingabe) -> Vorhersage:
    modell, letzte = e.modell, e.glukose[-1]
    netto = _netto_dosen(e.dosen, e.basal)
    von = min([d[0] for d in netto] or [e.jetzt])
    bis = max([d[1] + modell.gesamtdauer for d in netto] or [e.jetzt])
    if e.loop3:                                       # DoseStore.swift:1345, LoopMath.swift:20: ohne wirksame Dosis gibt es keine Wirkung
        wirksam = [d[1] + modell.gesamtdauer for d in netto if d[2] != 0]
        insulin = _insulin_effekte(netto, e.korrekturfaktor, min(von, e.glukose[0].zeit), max(wirksam), modell, e.isf_im_verlauf) if wirksam else []
    else:
        insulin = _insulin_effekte(netto, e.korrekturfaktor, min(von, e.glukose[0].zeit), max(bis, letzte.zeit), modell, e.isf_im_verlauf)
    gegen = _gegenwirkung(e.glukose, insulin)
    essen = lambda eintraege: _kh_effekte(_mahlzeiten(eintraege, gegen, e.kh_faktor, e.korrekturfaktor), letzte.zeit - RUECKSCHAU if e.loop3 else e.jetzt - 3 * STUNDE)      # Loop beginnt genau dort (LoopDataManager.swift:1012)
    if e.loop3:                                       # LoopDataManager.swift:1268-1312, CarbStore.swift:1149
        dabei = [k for k in e.kohlenhydrate if k.zeit >= letzte.zeit - RUECKSCHAU - 10 * STUNDE]
        if e.neu and dabei and e.neu.zeit <= letzte.zeit:
            kh = essen(sorted([*dabei, e.neu], key=lambda k: -k.zeit))
            effekte = [kh, insulin]
        else:                                         # das neue Essen zählt für sich, die Rückschau kennt es nicht
            kh = essen(dabei)
            effekte = [kh, insulin] + ([essen([e.neu])] if e.neu else [])
    else:
        kh = essen(e.kohlenhydrate)
        effekte = [kh, insulin]
    if _ohne_spruenge([g for g in e.glukose if e.jetzt - RUECKSCHAU <= g.zeit <= e.jetzt], e.sprung_grenze):
        effekte.append(_rueckschau_korrektur(letzte, _abziehen(gegen, kh), e.loop3))
    gerechnet = min(e.jetzt, e.trend_zeit or letzte.zeit + 10) if e.loop3 else e.jetzt      # LoopDataManager.swift:200, :1018: Loop rechnet den Trend, wenn der Wert ankommt, und merkt ihn sich
    trend = _trend([g for g in e.glukose if gerechnet - 15 * MINUTE <= g.zeit <= e.jetzt], e.sprung_grenze)
    kurve = _zusammensetzen(letzte, trend, effekte)
    ende = (letzte.zeit if e.loop3 else e.jetzt) + WIRKDAUER                # LoopDataManager.swift:1362
    if kurve[-1].zeit < ende:
        kurve.append(Glukose(ende, kurve[-1].wert))
    return Vorhersage(kurve, insulin[-1][0] if insulin else e.jetzt)


# --- Bolus --------------------------------------------------------------------
def _zielwert(anteil, unten, oben):
    if anteil <= 0.5:
        return unten
    if anteil >= 1:
        return oben
    return unten + (oben - unten) / 0.5 * (anteil - 0.5)


def empfehle_bolus(e: Eingabe) -> Empfehlung:
    """Bolus, den Loop zu diesem Zeitpunkt vorgeschlagen hätte."""
    if not e.glukose:
        raise NichtBerechenbar("keine Sensorwerte")
    if e.jetzt - e.glukose[-1].zeit > 15 * MINUTE:            # LoopDataManager.swift:1249: genau 15 Minuten zaehlen noch
        raise NichtBerechenbar("letzter Sensorwert ist älter als 15 Minuten")
    v = vorhersage(e)
    kurve, modell = v.glukose, e.modell
    grenze = e.sicherheitsgrenze if e.sicherheitsgrenze is not None else _gueltig(e.ziel, e.jetzt).wert[0]
    isf = e.korrekturfaktor
    if not e.isf_im_verlauf:
        jetzt = _gueltig(isf, e.jetzt)
        isf = [Abschnitt(jetzt.start, max(_auf(e.jetzt + modell.gesamtdauer), v.insulin_ende), jetzt.wert)]

    kleinster = letzter = noetig = None
    for p in kurve:
        if p.zeit < e.jetzt:
            continue
        if e.loop3 and p.zeit > e.jetzt + modell.gesamtdauer:         # DoseMath.swift:270, :277: nur bis genau zum Ende der Wirkdauer
            break
        if p.wert < grenze:
            return Empfehlung(0.0, "sicherheitsgrenze", kurve)
        letzter = p
        unten, oben = _gueltig(e.ziel, p.zeit).wert
        ziel = _zielwert((p.zeit - e.jetzt) / modell.gesamtdauer, grenze, (unten + oben) / 2)
        wirkung = sum(
            (modell.rest(max(e.jetzt, a.start) - e.jetzt) - modell.rest(min(p.zeit, a.ende) - e.jetzt)) * a.wert
            for a in _zwischen(isf, e.jetzt, p.zeit))
        if kleinster is None or p.wert < kleinster.wert:
            kleinster = p
        einheiten = (p.wert - ziel) / max(DOUBLE_ULP, wirkung)
        if einheiten > 0 and (noetig is None or einheiten < noetig):
            noetig = einheiten
        if p.zeit >= e.jetzt + modell.gesamtdauer:
            break
    ziel_ende = _gueltig(e.ziel, letzter.zeit).wert
    if kleinster.wert < _gueltig(e.ziel, kleinster.zeit).wert[0] and letzter.wert < ziel_ende[0]:
        return Empfehlung(0.0, "unter_ziel", kurve)
    if letzter.wert > ziel_ende[1] and noetig is not None:
        return Empfehlung(min(e.max_bolus, noetig), "ueber_ziel", kurve)
    return Empfehlung(0.0, "im_ziel", kurve)
