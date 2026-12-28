"""Alle Zahlen für die Blätter fürs Diabetesteam (praxisbericht.py). Nur Rechnung, kein Bild und kein Urteil.

Die Regeln stehen im Bauplan, F22 und F27. Die fertige App rechnet später mit denselben, darum ist jede hier einzeln und ohne Loop geprüft. Zucker immer in mg/dL.
Uhrzeiten sind die vom iPhone, so wie sie und Clarity sie sehen. Nur die vier Pläne (Basalrate, Kohlenhydratfaktor, Korrekturfaktor, Korrekturbereich) laufen nach der Uhr der Pumpe."""
from __future__ import annotations

import math
from bisect import bisect_right
from collections import Counter
from dataclasses import dataclass, field, replace
from datetime import date, datetime, timedelta
from functools import cached_property

import app_daten
import auswertung as aw
import lesbar
import loop_algo as la
from bericht import REIHENFOLGE, tageszeit

GRENZEN = (54, 70, 181, 251)                 # gerundete Werte: unter 54, 54 bis 69, 70 bis 180, 181 bis 250, über 250
QUANTILE = (.05, .25, .5, .75, .95)
AB_TAGEN = 5                                 # mit weniger Tagen oder Mahlzeiten gibt es keine Flächen
MINDESTZAHL = 5                              # Boli je Zeile, solange das Diabetesteam nichts anderes sagt
ABSTAND = timedelta(minutes=15)               # darüber liegen Bolus und Essen zu weit auseinander für einen Vergleich, gemessen in kontrolle/arbeit23/stimmt.md
TEILE = timedelta(minutes=90)                 # kommt in dieser Zeit nach dem Essensbolus noch Insulin, war es vielleicht eine Dosis in zwei Teilen
OHNE_BASAL = timedelta(hours=6)               # floss an einem Tag so lange kein Basalinsulin, sagt seine Tagesmenge nichts über ihren Bedarf
VERSCHOBEN = 0.5                             # IE. Verschieben Pausen und Raten von Hand Loops Vorschlag so weit, sagt der Unterschied nichts mehr über den Bolus
NICHT = ("grenze", "hand", "offen", "langsam", "abstand", "teile", "ohne")      # was auf „Loops Vorschlag und ihre Dosis“ nicht dabei ist
ETWA_GLEICH = (0.3, 0.1)                     # IE oder Anteil ihrer Dosis, eigene Zahl vom PC-Programm. Das Diabetesteam legt sie fest
VIERTEL = 15
DANACH = timedelta(hours=4)                  # so lange zählt der Zucker nach einer Mahlzeit oder Dosis
TIEF_AB = timedelta(minutes=30)                # ab da kommt ein Unterzucker von dieser Dosis, davor war er schon da
rund = lambda v: math.floor(v + 0.5)              # wie Math.round
je1 = lambda v: rund((v + 1e-9) * 10) / 10        # kaufmännisch wie in der App: 38,95 liegt manchmal knapp darunter und wird trotzdem 39,0
je2 = lambda v: rund(v * 100) / 100
_welt = lambda sekunden: datetime(1970, 1, 1) + timedelta(seconds=sekunden)
_minuten = lambda t: t.hour * 60 + t.minute + t.second / 60


# --- Zucker ---------------------------------------------------------------------
def _verteile(anteile, summe):
    """Ganze Zahlen, die zusammen genau `summe` geben: abrunden, dann bekommt der größte Rest dazu."""
    aus = [math.floor(v) for v in anteile]
    for i in sorted(range(len(aus)), key=lambda i: -(anteile[i] - aus[i]))[:max(0, summe - sum(aus))]:
        aus[i] += 1
    return aus


def bereiche(werte) -> dict | None:
    """Anteile und Grundzahlen. Zuerst werden die drei Zahlen aus dem Rückblick gerundet, dann „unter 70“ und „über 180“ geteilt. So steht nirgends 4 % und daneben 3 %."""
    if not werte:
        return None
    l = [rund(w) for w in werte]
    n, z = len(l), Counter(bisect_right(GRENZEN, w) for w in l)
    zahl = [z[i] for i in range(5)]
    unter, im, ueber = _verteile([v / n * 100 for v in (zahl[0] + zahl[1], zahl[2], zahl[3] + zahl[4])], 100)
    ab1 = lambda z: 0 if z / n < .01 else rund(z / n * 100)      # ein Teil unter 1 % zählt beim Aufteilen als 0, der Nachbar bekommt den Rest
    ganz_unten, ganz_oben = min(unter, ab1(zahl[0])), min(ueber, ab1(zahl[4]))
    mittel = sum(l) / n
    return {"zahl": zahl, "unter70": unter, "im": im, "ueber180": ueber, "teile": [ganz_unten, unter - ganz_unten, im, ueber - ganz_oben, ganz_oben],
            "mittel": mittel, "gmi": 3.31 + 0.02392 * mittel, "cv": math.sqrt(sum((w - mittel) ** 2 for w in l) / max(1, n - 1)) / mittel * 100}


def anteil(b, i) -> str:
    """„3 %“. Ob „unter 1 %“ dasteht, entscheidet der echte Anteil, nicht der gerundete. Nie „0 %“, wenn es doch welche gab."""
    z = b["zahl"][i]
    return "unter 1 %" if z and (z / sum(b["zahl"]) < .01 or not b["teile"][i]) else f"{b['teile'][i]} %"


def minuten_am_tag(b) -> list:
    """Je Bereich „13:15 Std.“ oder „11 Min.“, zusammen genau 24 Stunden."""
    n = sum(b["zahl"])
    return [f"{m} Min." if m < 60 else f"{m // 60}:{m % 60:02d} Std." for m in _verteile([z / n * 1440 for z in b["zahl"]], 1440)]


def quantil(sortiert, p):
    x = (len(sortiert) - 1) * p
    u = math.floor(x)
    return sortiert[u] + (sortiert[min(u + 1, len(sortiert) - 1)] - sortiert[u]) * (x - u)


def mitte(sortiert) -> float:
    """Der Median auf 2 Stellen, die genaue Hälfte aufgerundet. 0,875 ist als Kommazahl manchmal 0,8749…, darum der winzige Zuschlag."""
    return je2(quantil(sortiert, .5) + 1e-9)


def fuenf(werte) -> list | None:
    """5, 25, 50, 75 und 95 %. Unter 5 Werten nur die Mitte, die anderen sind None: Zwei Nächte sähen sonst aus wie sehr gleichmäßige Nächte."""
    s = sorted(werte)
    return [quantil(s, p) if p == .5 or len(s) >= AB_TAGEN else None for p in QUANTILE] if s else None


def _naechster(reihe, m):
    """Der nächste Wert, höchstens 7 Minuten entfernt. `reihe`: (Minute, Wert), geordnet."""
    i = bisect_right(reihe, (m, -math.inf))
    nah = min((x for x in reihe[max(0, i - 1):i + 1]), key=lambda x: abs(x[0] - m), default=None)
    return nah[1] if nah and abs(nah[0] - m) <= 7 else None


def typisch(tage) -> list:
    """Je Viertelstunde von 0 bis 24 Uhr: (Minute, fünf Quantile oder None)."""
    return [(m, fuenf([w for t in tage for w in [_naechster(t, m)] if w is not None])) for m in range(0, 1441, VIERTEL)]


def ohne_doppelte_stunde(reihe) -> list:
    """Am Tag der Zeitumstellung im Herbst gibt es eine Stunde zweimal, die Kurve zeigt die zweite."""
    aus = []
    for m, w in reihe:
        while aus and aus[-1][0] >= m:
            aus.pop()
        aus.append((m, w))
    return aus


# --- Tage -----------------------------------------------------------------------
class Uhr:
    """Weltzeit und die Uhr am iPhone, aus dem Abstand, der bei jedem Sensorwert steht."""

    def __init__(self, d):
        self.ab, self.abstand = [], []
        for t, v in sorted((k if isinstance(k, datetime) else k[1], v) for k, v in d.abstaende.items()):      # auch vom Moment, in dem sie etwas eintrug: In einer Sensorlücke steht der Wechsel der Uhr nur dort
            if not self.abstand or v != self.abstand[-1]:
                self.ab.append(t); self.abstand.append(v)

    def ort(self, t):
        return t + self.abstand[max(0, bisect_right(self.ab, t) - 1)]

    def welt(self, ort):
        """Bei zwei Möglichkeiten die spätere: Ein Tag endet mit der zweiten Mitternacht, dann gehört der Abend am Ziel noch dazu."""
        return max((t for v in set(self.abstand) for t in [ort - v] if self.ort(t) == ort), default=next((ab for ab, v in zip(self.ab, self.abstand) if ab + v > ort), ort - self.abstand[0]))      # diese Uhrzeit gab es nicht: der Moment des Sprungs


@dataclass
class Tag:
    datum: date
    von: datetime                            # Weltzeit
    bis: datetime
    zucker: list                             # (Minute am Tag, mg/dL)
    werte: list                              # alle, auch beide gleichen Stunden
    lueckig: bool                            # es fehlen mehr als 2 Stunden
    eintraege: list = field(default_factory=list)
    basalkurve: list = field(default_factory=list)      # (von, bis, IE/h, plan | pause | geaendert), Weltzeit
    basal: float = 0.0

    @property
    def stunden(self):
        return (self.bis - self.von).total_seconds() / 3600

    @property
    def insulin(self):
        """(gesamt, basal, bolus), auf eine Stelle. Bolus ist der Rest, so stimmt die Summe immer."""
        gesamt, basal = (je1(v) for v in (self.basal + sum(e.bolus.einheiten for e in self.eintraege), self.basal))
        return gesamt, basal, je1(gesamt - basal)

    gramm = property(lambda self: sum(e.bolus.gramm for e in self.eintraege))


def ganze_tage(d, zahl) -> list:
    """Die letzten ganzen Tage, höchstens `zahl`. Heute zählt nie mit, ein angebrochener erster Tag auch nicht."""
    uhr = Uhr(d)
    heute, beginn = uhr.ort(app_daten._welt(d.erstellt)).date(), uhr.ort(d.beginn)
    erster = beginn.date() + timedelta(days=beginn.time() != datetime.min.time())
    return [t for i in range(zahl, 0, -1) for t in [heute - timedelta(days=i)] if t >= erster]


class Bericht:
    """Alles für einen Zeitraum. `zahl`: so viele ganze Tage höchstens."""

    def __init__(self, d, zahl=14):
        self.d, self.uhr, self.r = d, Uhr(d), app_daten.Rechner(d)
        self.zeiten, self.tage = [z for z, _ in d.zucker], []
        for t in ganze_tage(d, zahl):
            von, bis = (self.uhr.welt(datetime.combine(x, datetime.min.time())) for x in (t, t + timedelta(days=1)))
            da = self._zucker(von, bis)
            self.tage.append(Tag(t, von, bis, ohne_doppelte_stunde([(_minuten(o), w) for z, w in da for o in [self.uhr.ort(z)] if o.date() == t]), [w for _, w in da], len(da) * 5 < (bis - von).total_seconds() / 60 - 120,
                                 [e for e in d.eintraege if e.ort.date() == t]))
        if self.tage:
            self.basalkurve = self._basal(self.tage[0].von, self.tage[-1].bis)
            for t in self.tage:
                t.basalkurve = [(max(a, t.von), min(b, t.bis), rate, art) for a, b, rate, art in self.basalkurve if a < t.bis and b > t.von]
                t.basal = sum(rate * (b - a).total_seconds() / 3600 for a, b, rate, _ in t.basalkurve)
        self.eintraege = [e for t in self.tage for e in t.eintraege]
        self.alle_werte = [w for t in self.tage for w in t.werte]
        self.unlesbar = [f for f in d.unlesbar if f.weg and f.art != "Zuckerwert" and self.tage and f.trifft(self.tage[0].von, self.tage[-1].bis)]      # was hier fehlt, weil es in der Datei kaputt ist
        self.umstaende = [u for u in d.umstaende if any(u.ort.date() <= t.datum <= (u.ort_ende or u.ort).date() for t in self.tage)]

    def _zucker(self, von, bis):
        i, j = (bisect_right(self.zeiten, x - timedelta(microseconds=1)) for x in (von, bis))
        return self.d.zucker[i:j]

    def sensor(self):
        """Prozent der erwarteten Werte, einer alle 5 Minuten. 100 steht nur da, wenn keiner fehlt."""
        soll = [rund(t.stunden * 12) for t in self.tage]
        da = sum(min(s, len(t.werte)) for s, t in zip(soll, self.tage))
        return 100 if da == sum(soll) else min(99, rund(da / sum(soll) * 100))

    def viele(self):
        return sum(bool(t.werte) for t in self.tage) >= AB_TAGEN

    def typisch(self):
        return typisch([t.zucker for t in self.tage])

    # --- Insulin und Essen ---
    def _plan(self, e, von, bis):
        """Der Basalplan aus diesen Einstellungen, über die ganze Zeit und auch da, wo es keine Sensorwerte gibt."""
        von, bis = aw._sek(von), aw._sek(bis)
        return la._zwischen(aw._abschnitte(e.basalrate, von, bis, e.uhr), von, bis)

    def _basal(self, von, bis):
        """Was laut Einträgen wirklich floss: Plan nach der Uhr der Pumpe, dazu Pausen und geänderte Raten."""
        s, zurueck = aw._sek, _welt
        schnitte = sorted({von, bis, *(ab for _, ab, *_ in [*self.d.werte, *self.d.uhr] if von < ab < bis)})
        plan = []
        for a, b in zip(schnitte, schnitte[1:]):
            aus = self.r.auswerter(self.r.stand(a))
            plan += [(max(s(a), x.start), min(s(b), x.ende), x.wert) for x in self._plan(aus.e, a, b) if min(s(b), x.ende) > max(s(a), x.start)]
        gueltig = [p for p in self.d.pumpe if not p.geloescht]
        anders = []
        for p in gueltig:                                      # eine neue löst die alte ab
            ende = min([q.beginn for q in gueltig if q.eingabe > p.eingabe and q.beginn >= p.beginn] + [p.ende or self.r.schluss])
            if ende > p.beginn:
                damals = self.r.auswerter(self.r.stand(p.beginn)).e if p.prozent is not None else None      # Prozent gilt vom Plan und von der höchsten Rate beim Beginn (T14)
                anders.append((s(p.beginn), s(ende), p, damals and damals.max_basal, self._plan(damals, p.beginn, ende) if damals else []))
        aus = []
        for a, b, wert in plan:
            for x, y in zip(k := sorted({a, b, *(v for q in anders for v in (*q[:2], *(d.start for d in q[4])) if a < v < b)}), k[1:]):
                _, _, p, hoechstens, damals = next((q for q in anders if q[0] <= x < q[1]), (0, 0, None, None, []))
                soll = la._gueltig(damals, x).wert if damals else wert
                rate = wert if p is None else p.rate if p.rate is not None else min(soll * p.prozent / 100, max(soll, hoechstens))
                art = "plan" if p is None else "pause" if p.pause else "geaendert"
                if aus and aus[-1][2:] == (rate, art) and aus[-1][1] == zurueck(x):
                    aus[-1] = (aus[-1][0], zurueck(y), rate, art)
                else:
                    aus.append((zurueck(x), zurueck(y), rate, art))
        return aus

    @cached_property
    def fremd_tage(self) -> set:
        """Tage, an denen die Pumpe mindestens 6 Stunden lang kein Basalinsulin abgab. Dann kam es woanders her, meist als Langzeitinsulin, und das kann sie im Test nicht eintragen. Ihre Tagesmenge ist zu klein und drückt den Schnitt."""
        return {t.datum for t in self.tage if sum((b - a for a, b, rate, art in t.basalkurve if not rate and art != "plan"), timedelta()) >= OHNE_BASAL}

    def schnitt(self) -> dict:
        """Je Tag im Schnitt und im ganzen Zeitraum. Pausen und geänderte Raten als (Anzahl, Stunden)."""
        mit, e = [t for t in self.tage if t.eintraege] or self.tage, self.eintraege      # ein Tag ganz ohne Eintrag ist vergessen oder ohne Pumpe, nie „0 IE“: Er zählt im Schnitt nicht mit
        n = len(mit)
        von, bis = self.tage[0].von, self.tage[-1].bis
        def teile(art):
            da = [p for p in self.d.pumpe if not p.geloescht and p.pause == (art == "pause") and p.beginn < bis and (p.ende or self.r.schluss) > von]
            return len(da), round(sum((b - a).total_seconds() for a, b, _, x in self.basalkurve if x == art) / 3600, 2)
        zaehlt = [t for t in mit if t.datum not in self.fremd_tage] or mit      # beim Essen zählen auch die anderen
        gesamt, basal = (je1(sum(t.insulin[i] for t in zaehlt) / len(zaehlt)) for i in (0, 1)); ids = {x.id for t in zaehlt for x in t.eintraege}
        boli, essen = [x for x in e if x.bolus.einheiten > 0], [x for x in e if x.bolus.gramm > 0]
        return {"gesamt": gesamt, "basal": basal, "bolus": je1(gesamt - basal), "bolus_prozent": rund(je1(gesamt - basal) / gesamt * 100) if gesamt else 0,
                "boli": len(boli), "mahlzeit": sum(x.bolus.gramm > 0 for x in boli), "korrektur": sum(x.bolus.gramm == 0 for x in boli), "pen": sum(not x.pumpe for x in boli), "verzoegert": sum(x.bolus.spaeter > 0 for x in boli),
                "je_tag": {k: sum(x.id in ids and gilt(x) for x in boli) / len(zaehlt) for k, gilt in (("boli", bool), ("mahlzeit", lambda x: x.bolus.gramm > 0), ("korrektur", lambda x: not (x.bolus.gramm > 0)), ("pen", lambda x: not x.pumpe))}, "fremd": sum(t.datum in self.fremd_tage for t in mit), "alle_fremd": zaehlt is mit and bool(self.fremd_tage) and all(t.datum in self.fremd_tage for t in mit),
                "gramm": rund(sum(t.gramm for t in mit) / n), "tage_mit": n, "essen": len(essen), "gegen": sum(x.gegen for x in essen), "gegen_gramm": rund(sum(x.bolus.gramm for x in essen if x.gegen) / n),
                "ohne_bolus": sum(not any(x.bolus.einheiten for x in t.eintraege) for t in self.tage), "ohne_eintrag": sum(not t.eintraege for t in self.tage),
                "pausen": teile("pause"), "geaendert": teile("geaendert"), "auf_null": sum(not p.pause and 0 in (p.rate, p.prozent) and not p.geloescht and p.beginn < bis and (p.ende or self.r.schluss) > von for p in self.d.pumpe), "pod": sum(u.art == "pod" for u in self.umstaende), "umstaende": Counter(u.art for u in self.umstaende if u.art != "pod")}

    def von_hand(self) -> list:
        """[({gesenkt | erhöht | pausiert: (Anzahl, davon auf 0)}, [(von, bis, wenigstens, höchstens so viele Tage), …], was an den anderen Tagen lief)]. Die Stunden, in denen es an mindestens der Hälfte der Tage so war. Senkt sie jede Nacht von Hand, ist die Kurve gerade, obwohl der Plan nicht stimmt.
        Eine frühere Pause trägt sie als „100 % weniger“ ein: Ergänzen sich Pausen und „Weniger“ in denselben Stunden, zählen sie gemeinsam. Zuletzt „nie“: Dort lief an keinem Tag der Plan. „immer“: An den anderen Tagen lief er. „manchmal“: weder noch."""
        von, bis, ende, tage = self.tage[0].von, self.tage[-1].bis, lambda p: p.ende or self.r.schluss, len(self.tage)
        worte = {"weniger": "gesenkt", "mehr": "erhöht", "pausiert": "pausiert"}
        da = {a: [p for p in self.d.pumpe if p.art == a and not p.geloescht and p.beginn < bis and ende(p) > von] for a in worte}
        mitten = [[self.uhr.welt(datetime.combine(t.datum, datetime.min.time()) + timedelta(hours=h, minutes=30)) for t in self.tage] for h in range(24)]
        lief = {a: [[any(p.beginn <= z < ende(p) for p in da[a]) for z in mitten[h]] for h in range(24)] for a in worte}
        an = lambda h, arten: sum(any(lief[a][h][i] for a in arten) for i in range(tage))
        oft = lambda arten: [h for h in range(24) if 2 * an(h, arten) >= tage]
        beide, aus = ("weniger", "pausiert"), []
        zusammen = any(an(h, beide) > max(an(h, ("weniger",)), an(h, ("pausiert",))) for h in oft(beide))
        for arten in (beide, ("mehr",)) if zusammen else (("weniger",), ("mehr",), ("pausiert",)):
            stunden = oft(arten)
            zahl = {worte[a]: (len(l), 0 if a == "pausiert" else sum(0 in (p.rate, p.prozent) for p in l)) for a in arten for l in [[p for p in da[a] if a != "pausiert" or any(p.beginn <= z < ende(p) for h in stunden for z in mitten[h])]] if l}      # einzelne Pausen stehen schon in der Tabelle
            sprung = lambda h: 4 * abs(an(h, arten) - an((h - 1) % 24, arten)) >= tage      # so viel mehr oder weniger Tage als in der Stunde davor: eine andere Gewohnheit, sie bekommt ihre eigene Zahl
            anfang = [h for h in stunden if (h - 1) % 24 not in stunden or sprung(h)]
            stuecke = [(h, next((n for n in range(h + 1, h + 24) if n % 24 not in stunden or n % 24 in anfang), h + 24)) for h in anfang] or [(0, 24)] * bool(stunden)
            if zahl:
                alle = [an(h, worte) for h in stunden]
                aus.append((zahl, [(*((0, 24) if y - x == 24 else (x, y % 24 or 24)), min(l), max(l)) for x, y in stuecke for l in [[an(h % 24, arten) for h in range(x, y)]]], "nie" if all(n == tage for n in alle) else "immer" if alle == [an(h, arten) for h in stunden] else "manchmal"))
        return aus

    def _nahe(self, t, von, bis):
        """Je 5 Minuten ab `t` der nächste Wert, höchstens 7 Minuten entfernt: (Minute, Wert)."""
        reihe = [((z - t).total_seconds() / 60, w) for z, w in self._zucker(t + timedelta(minutes=von - 8), t + timedelta(minutes=bis + 8))]
        return {m: w for m in range(von, bis + 1, 5) for w in [_naechster(reihe, m)] if w is not None}

    gegessen = staticmethod(lambda e: e.bolus.kh_zeit or e.bolus.zeit)

    def gegessen_ort(self, e):
        """Die Uhrzeit vom Essen, wie sie in der Datei steht: In einer Sensorlücke weiß `uhr` noch nichts von der neuen Zeit, der Eintrag schon."""
        return e.essen_ort or e.ort

    def abstand(self, essen):
        """So viele Minuten nach dem Essen kam das Insulin, in der Mitte dieser Mahlzeiten. Unter 0: davor."""
        l = sorted((e.bolus.zeit - self.gegessen(e)).total_seconds() / 60 for e in essen)
        return rund(quantil(l, .5)) if l else 0

    def mit_insulin(self, e):
        """Eine Mahlzeit, zu der sie Insulin nahm, mit der Pumpe oder dem Pen. „Nur Essen“ mit später eingetragener „Korrektur“ gehört nicht dazu."""
        return e.bolus.gramm > 0 and e.bolus.einheiten > 0

    def gegen_tief(self, x):
        """Essen ohne Insulin gegen einen zu tiefen Zucker, auch wenn sie den Schalter „Gegen Unterzucker“ vergaß."""
        return x.bolus.gramm > 0 and not x.bolus.einheiten and (x.gegen or self._nahe(self.gegessen(x), 0, 0).get(0, 999) < 80)

    def naechste(self, e):
        """Kommt in den 4 Stunden danach das nächste Essen? Was sie gegen einen zu tiefen Zucker isst, zählt nicht, das ist eine Folge von dieser Dosis, auch wenn sie den Schalter „Gegen Unterzucker“ vergaß."""
        t, zu = self.gegessen(e), lambda x: self.mit_insulin(x) or x.bolus.gramm > 0 and not self.gegen_tief(x)
        return any(x.id != e.id and t <= self.gegessen(x) < t + DANACH and zu(x) for x in self.d.eintraege)

    def dazu(self, e, ab):
        """Kam in den 4 Stunden danach noch Essen oder Insulin dazu? Dann sagt der Zucker nichts über diese Dosis allein."""
        return any(x.id != e.id and (x.bolus.einheiten > 0 and ab <= x.bolus.zeit < ab + DANACH or x.bolus.gramm > 0 and ab <= self.gegessen(x) < ab + DANACH) for x in self.d.eintraege)

    def rund_ums_essen(self) -> dict:
        """Je Tageszeit die Kurve von 1 Stunde vor bis 4 Stunden nach einer Mahlzeit mit Insulin (F27, Regel 11). Daran beurteilt ein Team den Kohlenhydratfaktor.
        Alles Essen ohne Insulin bleibt draußen, auch wenn sie den Schalter „Gegen Unterzucker“ vergaß: Danach steigt der Zucker, mit dem Faktor hat das nichts zu tun. Und Mahlzeiten ohne einen einzigen Sensorwert danach, von denen weiß niemand etwas (`ohne`). `dazu`: Bei so vielen kam noch Essen oder Insulin dazu, `gegen`: bei so vielen Essen gegen Unterzucker. Ist das oft so, hebt es die Kurve wieder an, und sie sieht aus wie bei einem richtigen Faktor."""
        aus = {}
        for name in REIHENFOLGE[:4]:
            essen = [e for e in self.eintraege if self.mit_insulin(e) and tageszeit(self.gegessen_ort(e)) == name]
            alle = [(e, self._nahe(self.gegessen(e), -60, 240)) for e in essen]
            essen, reihen = [e for e, r in alle if any(m > 0 for m in r)], [r for _, r in alle if any(m > 0 for m in r)]
            folgt = sum(map(self.naechste, essen)) * 2 > len(essen)            # dann zeigt das Ende der Kurve die nächste Mahlzeit, nicht diese
            aus[name] = {"zahl": len(essen), "folgt": folgt, "abstand": self.abstand(essen), "essen": essen, "gramm": rund(sum(e.bolus.gramm for e in essen) / len(essen)) if essen else None,
                         "ohne": len(alle) - len(essen), "dazu": sum(self.dazu(e, self.gegessen(e)) for e in essen),
                         "gegen": sum(any(x.id != e.id and TIEF_AB <= self.gegessen(x) - self.gegessen(e) < DANACH and self.gegen_tief(x) for x in self.d.eintraege) for e in essen),
                         "kurve": [(m, fuenf([r[m] for r in reihen if m in r])) for m in range(-60, 241, VIERTEL)] if len(essen) >= AB_TAGEN and not folgt else []}
        return aus

    # --- Loop und sie ---
    def offenes_essen(self, e):
        """Steht vor dieser Dosis Essen ohne Insulin, das Loop noch mitrechnet? Dann schlägt Loop das Insulin dafür mit vor, und der Unterschied sagt nichts über ihre Werte. Ob sie den Bolus vergaß oder später als „Korrektur“ eintrug, ist egal.
        Loop rechnet Essen höchstens 1,5 mal so lang mit, wie es laut Tempo dauert. Schreibt die App dazu, dass kein Essen mehr aktiv ist, gilt das."""
        t = e.berechnet or e.bolus.zeit
        return not (e.davor[2] is not None and e.davor[2] < 1) and any(x.id != e.id and x.bolus.gramm > 0 and not x.bolus.einheiten and not x.gegen and timedelta(0) <= t - self.gegessen(x) < timedelta(seconds=x.bolus.kh_dauer * la.KH_UEBERZUG) for x in self.d.eintraege)

    def essen_folgt(self, e):
        """Eine Dosis ohne Essen, und in den 2 Stunden danach steht Essen ohne eigenes Insulin: Sie hat fürs Essen gespritzt, und es kam viel später. Dann verlangt die App „Korrektur“ und danach „Nur Essen“."""
        return not e.bolus.gramm and any(x.bolus.gramm > 0 and not x.gegen and not x.bolus.einheiten and timedelta(0) <= self.gegessen(x) - e.bolus.zeit <= timedelta(hours=2) for x in self.d.eintraege)

    @cached_property
    def _ohne_grenze(self):
        """Derselbe Rechner mit einer Sicherheitsgrenze, die nie bremst (54 mg/dL)."""
        return app_daten.Rechner(replace(self.d, werte=[(a, b, n, [(w[0][0], 54.0)] if n == "Sicherheitsgrenze" else w) for a, b, n, w in self.d.werte]))

    def gebremst(self, e, x):
        """Hielt Loop sich wegen der Sicherheitsgrenze zurück, ganz oder zum Teil? Dann hängt seine Zahl am tiefen Zucker und nicht an Faktor und Basal. Nur, wenn der PC auf Loops Zahl kommt, sonst wäre es geraten."""
        if not e.zucker_zeit or not e.berechnet:                               # auch bei 0 IE: Bremst sie bis kurz vor 0, nennt Loop als Grund „zu klein“
            return False
        self._ohne_grenze.trend[e.id, ()] = self.r.trend_zeit(e)               # derselbe Trend wie bei Loops echter Zahl
        mit, ohne = self.r.vorschlag(e)[0], self._ohne_grenze.vorschlag(e)[0]
        return mit is not None and ohne is not None and abs(mit - x.loop) <= app_daten.GLEICH and ohne - mit > max(ETWA_GLEICH[0], ETWA_GLEICH[1] * x.gegeben) + 1e-6

    def verschoben(self, e):
        """So viele IE aus Pausen und Raten von Hand rechnet Loop bei diesem Vorschlag mit: was davon noch wirkt, und bei einer laufenden erhöhten Rate auch der Rest bis zum geplanten Ende (LoopDataManager.swift, getPendingInsulin)."""
        a, t = self.r._lage(e)[0], aw._sek(e.berechnet)
        return sum(m * (1 - la._anteil_gewirkt(von, bis, t, a.e.modell)) for von, bis, m in la._netto_dosen([d for d in a.dosen(t) if d.art == "basal"], a.basal))

    def _nicht_dabei(self, e, x):
        """Warum ein Vorschlag nicht verglichen wird, obwohl es ihn gibt. Alle Werte können stimmen, und trotzdem lägen Loop und sie hier weit auseinander (gemessen mit tests_langsam/stimmt.py)."""
        if x.loop == 0 and x.grund == "sicherheitsgrenze" or self.gebremst(e, x):      # da gibt Loop nichts, egal was Faktor und Basal ergeben. Die anderen Gründe für 0 kommen aus der Rechnung und zählen
            return "grenze"
        if abs(self.verschoben(e)) >= VERSCHOBEN:
            return "hand"
        if self.offenes_essen(e) or self.essen_folgt(e):
            return "offen"
        if e.bolus.gramm and e.bolus.kh_dauer >= app_daten.TEMPO["langsam"]:
            return "langsam"
        if e.bolus.gramm and abs(self.gegessen(e) - e.bolus.zeit) > ABSTAND:
            return "abstand"
        if e.bolus.gramm and any(y.bolus.einheiten and not y.bolus.gramm and timedelta(0) < y.bolus.zeit - e.bolus.zeit <= TEILE for y in self.d.eintraege):
            return "teile"                                                    # den Rest gab sie später als „Korrektur“, zusammen kann es genau Loops Vorschlag sein
        if e.bolus.gramm and e.bolus.zeit + TEILE > app_daten._welt(self.d.erstellt):      # die Datei ging vorher raus, der zweite Teil kann noch kommen
            return "ohne"
        return None

    def loop_und_sie(self, ereignisse, mindestzahl=MINDESTZAHL) -> dict:
        """`ereignisse` aus app_daten.auswerten. Bis ETWA_GLEICH gilt ein Unterschied als keiner.

        „weniger“ und „mehr“ heißt hier: Sie hat weniger oder mehr genommen als Loop vorschlug."""
        tag, je_id = {t.datum: i for i, t in enumerate(self.tage)}, {e.id: e for e in self.d.eintraege}
        alle = [x for x in ereignisse if x.zeit.date() in tag]
        besondere = [x for x in alle if x.zeit.date().isoformat() in self.d.besonders]
        alle = [x for x in alle if x.zeit.date().isoformat() not in self.d.besonders]
        da = [(je2(x.loop - x.gegeben), x) for x in alle if x.loop is not None and x.zaehlt]
        grenze = lambda x: max(ETWA_GLEICH[0], ETWA_GLEICH[1] * x.gegeben) + 1e-6
        warum = {x.id: self._nicht_dabei(je_id[x.id], x) for _, x in da}; nicht = Counter(w for w in warum.values() if w); nicht["ohne"] += len(alle) - len(da)
        da = [(d, x) for d, x in da if not warum[x.id]]
        wie = {x.id: "gleich" if abs(d) <= grenze(x) else "weniger" if d > 0 else "mehr" for d, x in da}
        tabelle = []
        for zeit in REIHENFOLGE:
            zeile = [(d, x) for d, x in da if tageszeit(x.zeit) == zeit and x.gramm > 0]      # nur Mahlzeiten. Bei Korrekturen kommt der Unterschied davon, ob der Zucker gerade steigt oder fällt, nie vom Korrekturfaktor: Den benutzen beide
            u, k = sorted(d for d, _ in zeile), Counter(wie[x.id] for _, x in zeile)
            if u:
                tabelle.append({"zeit": zeit, "zahl": len(u), "zu_wenige": len(u) < mindestzahl, "weniger": k["weniger"], "gleich": k["gleich"], "mehr": k["mehr"], "unterschied": mitte(u)})      # Median: Hält Loop sich einmal wegen tiefem Zucker zurück, verschiebt das allein einen Durchschnitt aus 14 Mahlzeiten um eine halbe IE
        groesste = []
        for d, x in sorted(((d, x) for d, x in da if d), key=lambda p: (-abs(p[0]), -tag[p[1].zeit.date()]))[:5]:      # bei gleichen zuerst der neueste Tag
            e = je_id[x.id]
            groesste.append({"zeit": x.zeit, "gramm": x.gramm, "zucker": e.davor[0] if e.davor[0] is not None else x.zucker, "aktiv": e.davor[1], "loop": x.loop, "eigene": x.gegeben, "unterschied": d})
        k = Counter(wie.values())
        return {"zeile": {"alle": len(alle), **{n: k[n] for n in ("gleich", "weniger", "mehr")}, "verglichen": len(da), "nicht": {n: nicht[n] for n in NICHT}, "besondere": len(besondere)}, "wie": wie, "tabelle": tabelle,
                "punkte": [(_minuten(x.zeit), d, x.gramm > 0) for d, x in da], "groesste": groesste, "begrenzt": sum(je_id[x.id].begrenzt for _, x in da), "besondere_tage": len({x.zeit.date() for x in besondere})}

    # --- Eingestellte Werte ---
    def werte(self) -> dict:
        """Was am Ende des Zeitraums galt."""
        return self.r.stand(self.tage[-1].bis - timedelta(seconds=1))

    def unbekannt(self, u) -> dict:
        """{Name: seit wann (Ortszeit oder None)} der Werte, die zur Weltzeit `u` nicht sicher sind, weil die letzte Änderung in der Datei nicht lesbar ist. Gerechnet wird dann mit dem Wert davor, gezeigt wird er nie."""
        aus = dict.fromkeys(self.d.nirgends)
        for f in self.d.unlesbar:
            if f.art == lesbar.IRGENDEINER and f.trifft(u, u):                  # niemand weiß, welcher es war: Sicher ist nur, was danach geändert wurde
                aus |= {w[2]: f.ort for w in self.d.werte if w[2] not in {x[2] for x in self.d.werte if f.ab and f.ab < x[1] <= u}}
            elif f.weg and f.art not in lesbar.MEHRZAHL and f.trifft(u, u) and (f.bis is None or u < f.bis):
                aus[f.art] = f.ort
        return aus

    def aenderungen(self) -> list:
        """Jede Änderung im Zeitraum mit altem und neuem Wert. Ein Wert, der nicht lesbar ist, steht als None da."""
        if any(f.weg and f.art not in lesbar.MEHRZAHL for f in self.d.unlesbar):
            return self._mit_unlesbaren()
        aus = []                                                # was wirklich galt, nicht jede Zeile: Beim Berichtigen eines Datums stehen mehrere da
        for ab, name in sorted({(w[1], w[2]) for w in [*self.d.werte, *self.d.insulin, *self.d.uhr] if w[1] > self.d.beginn and self.tage[0].von <= w[1] < self.tage[-1].bis}):
            alt, neu = self.r.stand(ab - timedelta(milliseconds=1))[name], self.r.stand(ab)[name]
            if alt != neu:
                aus.append({"ab": self.uhr.ort(ab), "name": name, "alt": alt, "neu": neu})
        return aus

    def _mit_unlesbaren(self) -> list:
        kaputt = {(f.ab, f.art) for f in self.d.unlesbar if f.weg and f.ab and f.art not in lesbar.MEHRZAHL}
        def galt(u, name):
            return None if name == lesbar.IRGENDEINER or name in self.unbekannt(u) else self.r.stand(u)[name]
        aus = []
        for ab, name in sorted({(w[1], w[2]) for w in [*self.d.werte, *self.d.insulin, *self.d.uhr]} | kaputt):
            alt, neu = (galt(u, name) for u in (ab - timedelta(milliseconds=1), ab))
            if ab > self.d.beginn and self.tage[0].von <= ab < self.tage[-1].bis and (alt != neu or (ab, name) in kaputt):
                aus.append({"ab": self.uhr.ort(ab), "name": name, "alt": alt, "neu": neu})
        return aus
