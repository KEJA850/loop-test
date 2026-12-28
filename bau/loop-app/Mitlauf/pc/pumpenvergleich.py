"""Vergleicht die Einträge der App mit dem Export der Pumpe (Glooko) und sucht Dosen, mit denen sie nach dem Aufdecken auf Loops Zahl nachkorrigiert hat.

Verglichen wird nach der Uhr der Pumpe, so wie ihr Abstand in der App steht. Nach jedem Unterschied beim Insulin rechnete Loop mit etwas Falschem: `stoerungen` nennt die Zeiten, app_daten.auswerten nimmt die Vergleiche danach heraus.

Was sich auch dadurch erklären lässt, dass sie alles zu spät eintrug oder zwei Boli zusammenzählte, heißt nie „fehlt“, „andere Gramm“ oder „anderer Basalplan“. Dann steht da, dass es sich nicht zuordnen lässt."""
from __future__ import annotations

import math
from bisect import bisect_right
from dataclasses import dataclass, field, replace
from datetime import datetime, timedelta, timezone
from itertools import combinations
from statistics import median

NAH, GLEICH = timedelta(minutes=10), 0.051        # so weit dürfen Uhrzeit und Menge auseinanderliegen
ANDERE_ZEIT = timedelta(hours=2)                   # dieselbe Menge bis hierhin: derselbe Bolus, falsche Uhrzeit
ANDERE_UHR = timedelta(hours=14)                   # so weit kann die Uhr an der Pumpe höchstens danebengehen
PAUSE_AB = 10                                      # Minuten, darunter ändert es an Loops Rechnung kaum etwas
RATE_GLEICH = 0.051                                # IE/h, der DASH rundet auf 0,05
NACHHER, GETROFFEN = timedelta(hours=1), 0.15      # Nachkorrigieren: bis eine Stunde nach dem Aufdecken und so nah an Loops Zahl
VERSATZ_AB, VERSATZ_BOLI = 5, 5                    # Minuten und wie viele Boli es dafür braucht
SPRUNG = 15                                        # Minuten, ab da wurde die Uhr umgestellt
GLEICH_BOLI, GLEICH_NAH, GLEICH_ANTEIL = 5, 5, .85  # fast alle gleich weit daneben: mindestens so viele Boli, höchstens so viele Minuten neben der Mitte, dieser Anteil. Gemessen in kontrolle/arbeit26/stimmt.md
STOERT_AB = 35                                     # Minuten. Ab da verschiebt ein zu spät eingetragener Bolus Loops Vorschlag um mehr als „etwa gleich“
SPRICHT_AB = 45                                    # Minuten. Darunter ist es genauso gut ein bisschen spätes Eintragen
HALBE = timedelta(minutes=30)                      # Schritt im Basalplan vom DASH
PLAN_GLEICH = 0.026                                # IE/h, eine Stufe vom DASH sind 0,05


@dataclass
class Paar:
    ort: datetime                                  # nach der Uhr der Pumpe
    app: float | None = None
    pumpe: float | None = None
    minuten: int = 0
    was: str = ""
    welt: datetime | None = None                   # Weltzeit, für die Rechnung danach
    stoert: bool = True                            # False: andere Uhrzeit, aber zu wenig, um die Vergleiche danach zu verfälschen
    ab_app: datetime | None = None                 # nur bei „andere Zeiten“: Beginn in der App, nach der Uhr der Pumpe


@dataclass
class Plan:
    """Eine Zeit, in der der normale Basalplan an der Pumpe anders ist als in der App."""
    von: datetime                                  # nach der Uhr der Pumpe
    bis: datetime
    offen: bool                                    # bis zum Ende des Exports nicht behoben
    stunden: list                                  # (von, bis, Pumpe, App), Minuten am Tag und IE/h


BOLI = ("fehlt_app", "fehlt_pumpe", "menge", "unklar", "zeit", "verzoegert")      # Unterschiede beim Insulin
LISTEN = (*BOLI, "als_pen", "essen", "basal_fehlt_app", "basal_fehlt_pumpe", "basal_anders", "basal_rate")


@dataclass
class Vergleich:
    von: datetime | None = None
    bis: datetime | None = None
    gleich: int = 0
    fehlt_app: list = field(default_factory=list)
    fehlt_pumpe: list = field(default_factory=list)
    menge: list = field(default_factory=list)
    unklar: list = field(default_factory=list)              # in App und Export blieb in der Nähe etwas übrig, und niemand weiß, was wozu gehört. Fehlt auf einer Seite der Partner, ist sie None
    zeit: list = field(default_factory=list)
    verzoegert: list = field(default_factory=list)          # an der Pumpe teilweise verzögert, in der App nicht
    als_pen: list = field(default_factory=list)             # in der App als Pen, im Export mit derselben Menge
    essen: list = field(default_factory=list)
    basal_fehlt_app: list = field(default_factory=list)     # Pausen und geänderte Raten
    basal_fehlt_pumpe: list = field(default_factory=list)
    basal_anders: list = field(default_factory=list)        # steht in beiden, beginnt oder endet aber mehr als 10 Minuten anders
    basal_rate: list = field(default_factory=list)          # dieselbe Zeit, andere Rate
    nur_prozent: int = 0                                    # geänderte Raten, für die der Export nur Prozent nennt: Ob 20 „auf 20 %“ oder „um 20 %“ heißt, ist nicht belegt, also wird nicht geraten
    basalplan: list = field(default_factory=list)           # Plan: Zeiten mit anderem normalen Basalplan
    basalplan_geprueft: int = 0                             # Prozent der Zeit, für die der Export eine normale Rate nennt
    basal_ab: list = field(default_factory=list)            # Weltzeiten von Beginn und Ende dieser Unterschiede
    unvollstaendig: list = field(default_factory=list)      # Tage, an denen ein Bolus der Pumpe in der App fehlt
    basal_da: bool = False                                  # Der Export hat Basaldaten
    verzoegert_bekannt: bool = True                         # False: Der Export sagt nicht, was verzögert war
    unlesbar: set = field(default_factory=set)              # Arten, von denen in der Datei etwas nicht lesbar ist: Ob es in der App fehlt, weiß dann niemand
    uhr_offen: set = field(default_factory=set)             # Nummern der Abschnitte, in denen es auch an den Einträgen liegen kann: Pausen und Raten zeigen, dass die Uhr stimmt, es sind zu wenige Boli, oder sie streuen
    uhren: list = field(default_factory=list)               # (ab, Minuten) je Abschnitt: So viel später stehen dieselben Boli an der Pumpe

    abstaende: list = field(default_factory=list)           # (Uhrzeit an der Pumpe, Minuten) je Bolus, daraus `uhren`

    @property
    def versatz(self):
        """Der letzte Abschnitt, None bei zu wenigen Boli."""
        return self.uhren[-1][1] if self.uhren else None

    def spricht_fuer_uhr(self, i):
        """Liegen in diesem Abschnitt fast alle Boli gleich weit daneben, und weit? Sicher ist es nie: Trägt sie alles genau eine Stunde später ein, sieht es genauso aus. Darum steht überall „oder“."""
        return abs(self.uhren[i][1]) >= SPRICHT_AB and i not in self.uhr_offen

    def stoerungen(self):
        """Weltzeiten, ab denen Loop mit falschem Insulin rechnete."""
        return sorted([p.welt for n in BOLI for p in getattr(self, n) if p.stoert] + self.basal_ab)

    def wie_viele_unklar(self, liste=None):
        """So viele Boli sind es auf der Seite, auf der mehr übrig blieben. Sonst zählte derselbe Bolus in App und Export zweimal."""
        l = self.unklar if liste is None else liste
        return max(sum(p.app is not None for p in l), sum(p.pumpe is not None for p in l))

    def _uhr_satz(self) -> list:
        if all(abs(m) < VERSATZ_AB for _, m in self.uhren):
            return []
        dafuer = " Fast alle liegen gleich weit daneben, das spricht für die Uhr." if any(map(self.spricht_fuer_uhr, range(len(self.uhren)))) else ""
        if len(self.uhren) == 1:
            m = self.versatz
            return [f"Dieselben Boli stehen an der Pumpe im Mittel {abs(m)} Minuten {'später' if m > 0 else 'früher'} als in der App. Entweder geht ihre Uhr {'vor' if m > 0 else 'nach'}, dann bitte in der App „Uhr an der Pumpe“ prüfen, "
                    f"oder die Boli wurden mit einer {'früheren' if m > 0 else 'späteren'} Uhrzeit eingetragen.{dafuer} Bitte nachfragen. Uhrzeiten hier nach der Uhr der Pumpe."]
        teil = lambda i, ab, m: (f"ab {ab:%d.%m.} " if i else "zuerst ") + ("gleich" if abs(m) < VERSATZ_AB else f"rund {abs(m)} Minuten {'vor' if m > 0 else 'nach'}")
        return ["Entweder geht die Uhr an der Pumpe anders, als in der App steht, oder die Boli wurden mit einer anderen Uhrzeit eingetragen: " + ", ".join(teil(i, *u) for i, u in enumerate(self.uhren)) + f".{dafuer} Bitte dort „Uhr an der Pumpe“ prüfen. Uhrzeiten hier nach der Uhr der Pumpe."]

    def _plan_satz(self) -> list:
        if not self.basalplan:
            return []
        uhr = lambda m: f"{m // 60:02d}" + (f":{m % 60:02d}" if m % 60 else "")
        rate = lambda v: f"{v:.2f}".replace(".", ",")
        tage = lambda p: f"am {p.von:%d.%m.}" if not p.offen and p.von.date() == p.bis.date() else f"ab {p.von:%d.%m.} bis {'zuletzt' if p.offen else f'{p.bis:%d.%m.}'}"
        zeit = lambda p: tage(p) + " " + ", ".join(f"von {uhr(a)} bis {uhr(b)} Uhr: Pumpe {rate(x)}, App {rate(y)} IE/h" for a, b, x, y in p.stunden)
        return ["Die normale Basalrate an der Pumpe ist anders als in der App: " + "; ".join(map(zeit, self.basalplan)) + ". Loops Zahlen danach stimmen nicht. Bitte nachfragen und in der App nachtragen."]

    def hinweise(self) -> list:
        if self.von is None:
            return ["Der Pumpenexport und die Datei aus der App haben keinen gemeinsamen Zeitraum. Verglichen wurde nichts."]
        wann, zahl = (lambda p: f"{p.ort:%d.%m. %H:%M}"), lambda v: f"{v:g}".replace(".", ",")
        falsch = ". Loops Zahlen danach stimmen nicht. Bitte nachfragen."
        dauer = lambda p: f"{wann(p)} ({p.was}, {f'{p.minuten} Minuten' if p.minuten else 'Dauer fehlt'})"
        zusammen = lambda p: f"{wann(p)} (" + (f"App {zahl(p.app)} E" if p.app is not None else "") + (", " if None not in (p.app, p.pumpe) else "") + (f"Pumpe {zahl(p.pumpe)} E" if p.pumpe is not None else "") + (f" um {p.ort + timedelta(minutes=p.minuten):%H:%M}" if None not in (p.app, p.pumpe) and abs(p.minuten) > 10 else "") + ")"
        saetze = (("fehlt_app", "Diese Boli stehen im Pumpenexport und fehlen in der App: ", lambda p: f"{wann(p)} ({zahl(p.pumpe)} E)", ". Loop rechnete danach mit zu wenig Insulin. Bitte nachfragen."),
                  ("fehlt_pumpe", "Diese Dosen stehen in der App als „mit der Pumpe“ und nicht im Pumpenexport: ", lambda p: f"{wann(p)} ({zahl(p.app)} E)", ". Kamen sie vom Pen, oder kam das Insulin nie an? Bitte nachfragen."),
                  ("als_pen", "Diese Dosen stehen in der App als Pen, der Pumpenexport hat zur selben Zeit dieselbe Menge: ", lambda p: f"{wann(p)} ({zahl(p.app)} E)", ". War es nur eine Dosis, hat Loop richtig gerechnet. Bitte nachfragen."),
                  ("menge", "Andere Menge als im Pumpenexport: ", lambda p: f"{wann(p)} (App {zahl(p.app)} E, Pumpe {zahl(p.pumpe)} E)", "."),
                  ("unklar", "Diese Boli lassen sich nicht zuordnen, die Uhrzeit oder die Menge ist anders: ", zusammen, ". Vielleicht ist eine Menge vertippt, oder in der App steht die Summe. Bitte nachfragen."),
                  ("zeit", "Andere Uhrzeit als im Pumpenexport: ", lambda p: f"{wann(p)} ({abs(p.minuten)} Minuten {'später' if p.minuten > 0 else 'früher'} an der Pumpe)", "."),
                  ("essen", "Andere Gramm als im Pumpenexport: ", lambda p: f"{wann(p)} (App {zahl(p.app)} g, Pumpe {zahl(p.pumpe)} g)", ". Loops Vorschlag rechnete mit den Gramm aus der App. Bitte nachfragen."),
                  ("verzoegert", "An der Pumpe wurde ein Teil verzögert abgegeben, in der App steht davon nichts: ", lambda p: f"{wann(p)} ({zahl(p.app)} E)", ". Loop rechnete danach, als wäre alles sofort gekommen."),
                  ("basal_fehlt_app", "Diese Pausen und geänderten Basalraten stehen im Pumpenexport und fehlen in der App: ", dauer, falsch),
                  ("basal_fehlt_pumpe", "Diese Pausen und geänderten Basalraten stehen in der App und nicht im Pumpenexport: ", dauer, ". Bitte nachfragen."),
                  ("basal_anders", "Andere Zeiten als im Pumpenexport: ", lambda p: f"{wann(p)} ({p.was}, App {f'ab {p.ab_app:%H:%M}, ' if abs(p.ab_app - p.ort) > NAH else ''}{p.app:g} Minuten, Pumpe {p.pumpe:g} Minuten)", falsch),
                  ("basal_rate", "Andere Basalrate als im Pumpenexport: ", lambda p: f"{wann(p)} (App {zahl(round(p.app, 2))} IE/h, Pumpe {zahl(round(p.pumpe, 2))} IE/h)", falsch))
        ohne = ["Der normale Basalplan wurde nicht verglichen: Im Pumpenexport stehen dafür keine Raten."] if self.basal_da and not self.basalplan_geprueft else []
        if self.nur_prozent:
            ohne.append(f"Bei {self.nur_prozent} geänderten {'Basalrate' if self.nur_prozent == 1 else 'Basalraten'} nennt der Pumpenexport nur Prozent und keine Rate. Verglichen sind dort Beginn und Ende, nicht die Höhe. Bitte an der Pumpe nachsehen.")
        plan = ["Der normale Basalplan wurde nicht verglichen: In der Datei ist eine Basalrate nicht lesbar."] if self.basalplan and self.unlesbar & {"Basalrate", "ein Wert"} else self._plan_satz()
        kaputt = {"fehlt_app": "Eintrag", "basal_fehlt_app": "Pumpenänderung"}
        vorn = lambda n, s: s.replace("fehlen in der App", "fehlen in der Datei. Dort ist auch etwas nicht lesbar, in der App steht es vielleicht richtig") if kaputt.get(n) in self.unlesbar else s
        return self._uhr_satz() + plan + ohne + [vorn(n, vorne) + ", ".join(map(text, getattr(self, n))) + hinten for n, vorne, text, hinten in saetze if getattr(self, n)]

    def fuer_bericht(self) -> dict:
        if self.von is None:
            return {"von": None}
        return {"von": f"{self.von:%d.%m.%Y}", "bis": f"{self.bis:%d.%m.%Y}", "gleich": self.gleich, "versatz": self.versatz, "verzoegert_bekannt": self.verzoegert_bekannt, "basalplan": len(self.basalplan), "basalplan_geprueft": self.basalplan_geprueft, "unvollstaendig": [t.isoformat() for t in self.unvollstaendig],
                **{n: [[f"{p.ort:%d.%m. %H:%M}", p.app, p.pumpe, p.minuten, p.was] for p in getattr(self, n)] for n in LISTEN}}


def _uhr(d):
    """Weltzeit -> Uhrzeit an der Pumpe. Der zuletzt eingetragene Abstand gilt, sofern er zu dieser Zeit schon galt."""
    staende = sorted(d.uhr, key=lambda w: w[0])
    def lokal(t):
        gueltig = [w for _, ab, _, w in staende if ab <= t] or [staende[0][3]]
        return t + timedelta(seconds=gueltig[-1])
    return lokal


def _uhrabschnitte(paare) -> list:
    """[(ab, Minuten)] aus (Uhrzeit an der Pumpe, Abstand) je Bolus. Die Mitte aus 9 Boli in Folge, so stören einzelne Ausreißer nicht. Springt sie um 15 Minuten, beginnt ein neuer Abschnitt."""
    mitte = [median(m for _, m in paare[max(0, i - 4):i + 5]) for i in range(len(paare))]
    ab = [0] + [i for i in range(1, len(mitte)) if abs(mitte[i] - mitte[i - 1]) >= SPRUNG]
    aus = []
    for a, b in zip(ab, [*ab[1:], len(paare)]):
        m = round(median(m for _, m in paare[a:b]))
        if not aus or abs(m - aus[-1][1]) >= SPRUNG and sum(abs(x - m) <= 10 for _, x in paare[a:b]) >= 2:      # am Rand springt die Mitte manchmal zweimal, umgestellt wurde einmal. Und ein einzelner Bolus ist keine umgestellte Uhr
            aus.append((paare[a][0], m))
    return aus


def _paare(links, rechts, passt):
    """Nächste zuerst, jeder höchstens einmal. `passt(l, r)` gibt den Abstand oder None. Beide Listen werden kürzer."""
    alle = sorted(((a, i, j) for i, l in enumerate(links) for j, r in enumerate(rechts) for a in [passt(l, r)] if a is not None), key=lambda x: x[0])
    li, re_, aus = set(), set(), []
    for _, i, j in alle:
        if i not in li and j not in re_:
            li.add(i); re_.add(j); aus.append((links[i], rechts[j]))
    links[:] = [l for i, l in enumerate(links) if i not in li]
    rechts[:] = [r for j, r in enumerate(rechts) if j not in re_]
    return sorted(aus, key=lambda p: p[0][0])


def _geteilt(ganze, teile, genau, zeit, dreh):
    """Dieselbe Menge, auf einer Seite in zwei Dosen: 6 IE in der App, 4 und kurz danach 2 an der Pumpe. Dann fehlt nichts. Die zweite darf bis 30 Minuten danebenliegen, ab 10 Minuten heißt es „andere Uhrzeit“."""
    for g in list(ganze):
        weg = lambda t: abs(t[0] - g[0])
        for a, b in combinations(sorted((t for t in teile if weg(t) <= 3 * NAH), key=weg), 2):
            if weg(a) <= NAH and abs(a[1] + b[1] - g[1]) <= GLEICH:
                ganze.remove(g); teile.remove(a); teile.remove(b)
                (genau if weg(b) <= NAH else zeit).append(dreh(g, (b[0], a[1] + b[1], a[2] + b[2], *b[3:-1], a[-1] or b[-1])))
                break


def _tausche(genau, zeit, app, dort, passt):
    """Bleibt auf beiden Seiten einer übrig, und mit einem Paar dazwischen ginge alles auf, dann ist es so gemeint: Bei gleichen Mengen hintereinander und verstellter Uhr trifft der nächste den falschen."""
    for l in list(app):
        frei = [(liste, p) for liste in (zeit, genau) for p in liste if passt(l, p[1]) is not None]
        for liste, p in frei:
            r = next((r for r in dort if passt(p[0], r) is not None), None)
            if r:
                liste.remove(p); app.remove(l); dort.remove(r)
                zeit += [(l, p[1]), (p[0], r)]
                break


def _unklar(app, dort, menge, weit) -> list:
    """Was in App und Export nahe beieinander übrig bleibt: [(App oder None, Export oder None)]. Vielleicht ist die Menge vertippt, eine Summe eingetragen oder die Uhrzeit weit daneben. „Fehlt“ heißt nur, wofür es keine solche Erklärung gibt. Alle drei Listen werden kürzer."""
    aus, ab = [], lambda l, r: abs(l[0] - r[0])
    for l, r in list(menge):                                                   # „andere Menge“, und der Rest liegt auf derselben Seite daneben: Das ist eine Summe
        ganz, teil, rest = (l, r, dort) if l[1] > r[1] else (r, l, app)
        nahe = sorted((x for x in rest if ab(x, ganz) <= weit), key=lambda x: ab(x, ganz))[:6]
        for x in next((c for n in (1, 2, 3) for c in combinations(nahe, n) if abs(teil[1] + sum(x[1] for x in c) - ganz[1]) <= GLEICH), ()):
            aus.append((None, x) if rest is dort else (x, None)); rest.remove(x)
            if (l, r) in menge:
                menge.remove((l, r)); aus.append((l, r))
    beide = _paare(app, dort, lambda l, r: ab(l, r) if ab(l, r) <= weit else None)
    for x in [x for x in dort if any(ab(x, l) <= weit for l, _ in beide)]:
        dort.remove(x); aus.append((None, x))
    for x in [x for x in app if any(ab(x, r) <= weit for _, r in beide)]:
        app.remove(x); aus.append((x, None))
    return aus + beide


_welt = lambda z: z.astimezone(timezone.utc).replace(tzinfo=None)


def vergleiche(d, pumpe) -> Vergleich:
    v, weg = _einmal(d, pumpe), lambda t: t
    wege = [weg]
    umst = lambda v: len(v.basal_anders) + len(v.basal_fehlt_app) + len(v.basal_fehlt_pumpe)
    if any(abs(m) >= VERSATZ_AB for _, m in v.uhren):                          # die Uhr geht anders: danach noch einmal vergleichen, sonst wäre jede Uhrzeit falsch
        uhren, lokal, dort, abstaende = v.uhren, _uhr(d), _im_export(pumpe), v.abstaende
        eigene = [("Pause" if p.pause else "geänderte Basalrate", lokal(p.beginn), lokal(p.ende)) for p in d.pumpe if p.ende and not p.geloescht]
        def mit(abschnitte, einzeln=(), nur_umst=False, paare=None):
            """Vergleicht, als ginge die Uhr so. `einzeln`: Pausen und Raten, für die der Abstand vom Abschnitt daneben gilt: (von, bis, Minuten)."""
            weg = lambda t: t - timedelta(minutes=[m for a, m in abschnitte if a <= t or a == abschnitte[0][0]][-1])
            weg_basal = lambda t: next((t - timedelta(minutes=m) for a, b, m in einzeln if a <= t < b), weg(t))
            falsch = lambda t: timedelta(minutes=next((m for a, b, m in einzeln if a <= t + timedelta(minutes=m) < b), [m for a, m in abschnitte if weg(a) <= t or a == abschnitte[0][0]][-1]))
            minuten = [0, *(m for _, m in abschnitte)]
            spanne = timedelta(minutes=max(minuten) - min(minuten))            # rund um das Umstellen steht mancher Bolus im falschen Abschnitt
            return _einmal(d, replace(pumpe, boli=[replace(b, zeit=weg(b.zeit)) for b in pumpe.boli], basal=[replace(b, zeit=weg_basal(b.zeit)) for b in pumpe.basal], ohne_dauer=[(weg(t), art) for t, art in pumpe.ohne_dauer]), spanne, falsch, nur_umst, paare), weg
        def aus_pausen(i):
            """Um so viele Minuten liegen gleich lange Pausen und Raten in diesem Abschnitt auseinander, die Mitte der größten Gruppe. Trägt sie die Boli zu spät ein, kennt man die Uhr nur von hier."""
            von, bis = uhren[i][0] if i else datetime.min, uhren[i + 1][0] if i + 1 < len(uhren) else datetime.max
            l = sorted((x[1] - y[1]).total_seconds() / 60 for x in dort if von <= x[1] < bis for y in eigene if x[0] == y[0] and abs(x[2] - x[1] - (y[2] - y[1])) <= NAH and abs(x[1] - y[1]) <= ANDERE_UHR)
            gruppe = max(([q for q in l if p <= q <= p + 10] for p in l), key=len, default=[])
            return [round(median(gruppe))] if len(gruppe) >= 2 else []
        gilt, stimmt = list(uhren), set()
        v, weg = mit(gilt)
        for i, (a, m) in enumerate(uhren):                                     # jeden Abschnitt einzeln, egal wie groß der Abstand ist: Passen Pausen und Raten ohne ihn besser, stimmt die Uhr, und die Boli sind zu einer anderen Zeit eingetragen
            daneben = [gilt[j][1] for j in (i - 1, i + 1) if 0 <= j < len(gilt)]      # ein paar zu spät eingetragene Boli sehen aus wie ein eigener Abschnitt
            for x in (*daneben, *aus_pausen(i), 0) if abs(m) >= VERSATZ_AB else ():
                probe = [*gilt[:i], (a, x), *gilt[i + 1:]]
                if umst((anders := mit(probe, nur_umst=True))[0]) < umst(v):
                    gilt, (v, weg) = probe, anders
            if abs(gilt[i][1]) < VERSATZ_AB <= abs(m):
                stimmt.add(i)
        v, weg = mit(gilt)
        # Ein Abschnitt beginnt erst beim ersten Bolus danach. Eine Pause kurz davor oder danach passt dann nur mit dem Abstand von nebenan
        passt = lambda x, m: any(x[0] == y[0] and max(abs(x[k] - timedelta(minutes=m) - y[k]) for k in (1, 2)) <= NAH for y in eigene)
        am_rand = lambda x: [m for j in range(1, len(gilt)) if abs(x[1] - gilt[j][0]) <= timedelta(days=2) for m in (gilt[j - 1][1], gilt[j][1]) if passt(x, m)]
        if einzeln := [(x[1], x[2], am_rand(x)[0]) for x in dort if am_rand(x) and not passt(x, (x[1] - weg(x[1])).total_seconds() / 60)]:
            if umst((anders := mit(gilt, einzeln))[0]) < umst(v):
                v, weg = anders
        nr = lambda t: max((i for i, (a, _) in enumerate(uhren) if a <= t), default=0)
        def belegt(i):
            """Eine falsche Uhr verschiebt jeden Bolus gleich weit, zu spät Eingetragenes streut. Pausen und Raten belegen nichts, die kann sie genauso zu spät eintragen."""
            l = [m for t, m in abstaende if nr(t) == i]
            return len(l) >= GLEICH_BOLI and sum(abs(m - median(l)) <= GLEICH_NAH for m in l) >= GLEICH_ANTEIL * len(l)
        offen = {i for i, (_, x) in enumerate(gilt) if abs(x) >= VERSATZ_AB and not belegt(i)}
        # Ist offen, ob es die Uhr ist, stehen die Boli da, wie sie eingetragen sind: Dass App und Pumpe verschiedene Uhrzeiten haben, stimmt immer. Über 90 Minuten war es eine Reise
        ohne = [(a, 0 if i in offen and abs(x) <= 90 else x) for i, (a, x) in enumerate(gilt)]
        boli, weg_boli = mit(ohne, paare=lambda t: timedelta(minutes=gilt[nr(t)][1] - ohne[nr(t)][1])) if ohne != gilt else (v, weg)      # wer zu wem gehört, sagt trotzdem der Abstand, der am besten passt
        v.gleich, v.uhr_offen, v.uhren = boli.gleich, stimmt | offen, [(a, m if i in stimmt else x) for i, ((a, m), (_, x)) in enumerate(zip(uhren, gilt))]
        zeigt = lambda t, l, weg: next((x for _, m in l for x in [t + timedelta(minutes=m)] if weg(x) == t), t)      # verglichen ist umgerechnet, hinschreiben muss man die Uhrzeit, die im Export steht
        for n in LISTEN:
            aus, *wie = (v, gilt, weg) if n.startswith("basal") else (boli, ohne, weg_boli)      # Pausen und Raten mit der Uhr, die am besten passt
            setattr(v, n, [replace(p, ort=zeigt(p.ort, *wie), ab_app=p.ab_app and zeigt(p.ab_app, *wie)) for p in getattr(aus, n)])
        v.unvollstaendig = sorted({p.ort.date() for p in v.fehlt_app}); wege = [weg, lambda t: t, *(lambda t, k=k: weg(t) - k * HALBE for k in range(1, 5) if offen)]      # trägt sie bis zu 2 Stunden zu spät ein, geht die Uhr um so viel weiter vor, als die Boli zeigen
    if v.von and pumpe.basal:
        v.basal_da = True
        plaene = [Vergleich(von=v.von, bis=v.bis) for _ in wege]
        for p, w in zip(plaene, wege):
            _basalplan(p, d, pumpe.basal, w)
        p = min(plaene, key=lambda p: sum((x.bis - x.von + HALBE for x in p.basalplan), timedelta()))      # ob es die Uhr ist oder sie zu spät einträgt, weiß niemand: Anders ist der Plan nur, wenn er es mit jeder dieser Uhren ist
        v.basalplan, v.basalplan_geprueft = p.basalplan, p.basalplan_geprueft; v.basal_ab += p.basal_ab
    v.unlesbar = {f.art for f in d.unlesbar if f.weg}
    return v


def _einmal(d, pumpe, spanne=timedelta(), falsch=lambda t: timedelta(), nur_umst=False, paare=None) -> Vergleich:
    """`spanne`: so weit darf dieselbe Menge zusätzlich danebenliegen, bevor es heißt, sie fehlt. `falsch`: um so viel geht die Uhr in der App zu dieser Zeit falsch. `nur_umst`: nur Beginn und Ende der Pausen und Raten, das reicht beim Ausprobieren der Uhr. `paare`: um so viel früher sucht jeder Bolus der Pumpe seinen Eintrag, verglichen wird danach mit der Uhrzeit, die dasteht."""
    lokal, v = _uhr(d), Vergleich()
    zeilen = [b.zeit for b in pumpe.basal] + [b.zeit for b in pumpe.boli]
    if not zeilen:
        return v
    schluss = max([b.zeit + timedelta(minutes=b.minuten) for b in pumpe.basal] or [max(zeilen)])
    von, bis = max(lokal(d.beginn), min(zeilen)), min(lokal(_welt(d.erstellt)), max(schluss, max(zeilen)))
    if von >= bis:
        return v
    v.von, v.bis, v.verzoegert_bekannt = von, bis, pumpe.verzoegert_bekannt
    drin, zurueck = lambda t: von <= t <= bis, lambda t: t - (lokal(t) - t)      # zurueck: Uhr der Pumpe -> Weltzeit
    if nur_umst:
        if pumpe.basal:
            _basal(v, d, pumpe, lokal, zurueck, drin, falsch, False)
        return v
    app = [(lokal(e.bolus.zeit), e.bolus.einheiten, e.bolus.gramm, e.bolus.zeit, e.bolus.verzoegert) for e in d.eintraege if e.pumpe and e.bolus.einheiten > 0]
    alle_app, alle_dort = len(app), sum(b.einheiten > 0 for b in pumpe.boli)
    pen = [(lokal(e.bolus.zeit), e.bolus.einheiten, 0.0, e.bolus.zeit, False) for e in d.eintraege if not e.pumpe and e.bolus.einheiten > 0]
    dort = [(b.zeit - (paare(b.zeit) if paare else timedelta()), b.einheiten, b.gramm, b.zeit, b.verzoegert) for b in pumpe.boli if b.einheiten > 0]      # vorne die Uhrzeit fürs Zuordnen, dahinter die echte
    ab = lambda l, r: abs(l[0] - r[0])
    knapp = lambda l, r: timedelta(days=1) * (abs(l[1] - r[1]) > 0.011)          # genau dieselbe Menge geht vor, auch wenn sie weiter weg ist
    selbe = lambda grenze: lambda l, r: ab(l, r) + knapp(l, r) if ab(l, r) <= grenze and abs(l[1] - r[1]) <= GLEICH else None
    genau = _paare(app, dort, selbe(NAH))
    zeit = _paare(app, dort, selbe(ANDERE_ZEIT + spanne))
    if abstaende := sorted((r[0] - l[0], i, j) for i, l in enumerate(app) for j, r in enumerate(dort) if abs(l[1] - r[1]) <= GLEICH and ab(l, r) <= ANDERE_UHR):
        # die Uhr geht um mehr als 2 Stunden anders, etwa nach einem Flug: Mehrere Boli haben dieselbe Menge und denselben Abstand, auf 20 Minuten genau
        for breite, teil in ((2 * NAH, .5), (6 * NAH, .7)):                    # trägt sie auch noch verstreut zu spät ein, reichen 20 Minuten nicht. Dann müssen es mehr Boli sein
            dichteste = max((abstaende[i:bisect_right(abstaende, x[0] + breite, key=lambda y: y[0])] for i, x in enumerate(abstaende)), key=len)
            n, mitte = min(len({x[k] for x in dichteste}) for k in (1, 2)), median(x[0] for x in dichteste)
            weit = lambda l, r: abs(r[0] - l[0] - mitte)
            if n >= 2 and n >= teil * min(len(app), len(dort)):
                zeit += _paare(app, dort, lambda l, r: weit(l, r) + knapp(l, r) if abs(l[1] - r[1]) <= GLEICH and weit(l, r) <= breite else None)
                break
    for l, r in list(zeit):                                                    # zwei gleiche Mengen kurz nacheinander, über Kreuz zugeordnet: Getauscht passen beide auf 10 Minuten
        if q := next((q for q in genau if selbe(NAH)(l, q[1]) is not None and selbe(NAH)(q[0], r) is not None), None):
            zeit.remove((l, r)); genau.remove(q); genau += [(l, q[1]), (q[0], r)]
    _tausche(genau, zeit, app, dort, selbe(ANDERE_ZEIT + spanne))
    _geteilt(app, dort, genau, zeit, lambda g, t: (g, t)); _geteilt(dort, app, genau, zeit, lambda g, t: (t, g))
    menge = _paare(app, dort, lambda l, r: ab(l, r) if ab(l, r) <= NAH else None)
    als_pen = _paare(pen, dort, selbe(NAH + spanne))
    if fast_nichts := all(len(l) + len(menge) >= VERSATZ_BOLI and 2 * (len(l) + len(menge)) >= n for l, n in ((app, alle_app), (dort, alle_dort))):      # passt kaum etwas zusammen, liegt es nicht an vergessenen Einträgen, und was zufällig zur selben Zeit steht, ist keine andere Menge
        app, dort, menge = app + [l for l, _ in menge], dort + [r for _, r in menge], []
    unklar = _unklar(app, dort, menge, ANDERE_UHR if fast_nichts else ANDERE_ZEIT + spanne)
    if paare:                                                                  # wer zu wem gehört, ist entschieden. Ab hier zählt die Uhrzeit, die dasteht
        echt = lambda l: [(a, b and (b[3], *b[1:])) for a, b in l]
        beide, menge, als_pen, unklar, dort = echt(genau + zeit), echt(menge), echt(als_pen), echt(unklar), [b for _, b in echt([(None, r) for r in dort])]
        genau, zeit = ([p for p in beide if (ab(*p) <= NAH) == nah] for nah in (True, False))
    minuten = lambda l, r: round((r[0] - l[0]).total_seconds() / 60)
    if len(genau) + len(zeit) >= VERSATZ_BOLI:
        v.abstaende = sorted((r[0], minuten(l, r)) for l, r in [*genau, *zeit]); v.uhren = _uhrabschnitte(v.abstaende)
    alle = sorted([*genau, *zeit, *menge], key=lambda p: p[0][0])
    paar = lambda l, r: Paar(l[0], round(l[1], 2), round(r[1], 2), minuten(l, r), welt=l[3])
    def offen(l, r):
        if l and r:
            return replace(paar(l, r), welt=min(l[3], l[3] + (r[0] - l[0])))
        return Paar(l[0], round(l[1], 2), None, welt=l[3]) if l else Paar(r[0], None, round(r[1], 2), welt=zurueck(r[0]))
    v.gleich = sum(drin(l[0]) for l, _ in genau)
    v.unklar = sorted((offen(l, r) for l, r in unklar if drin((l or r)[0])), key=lambda p: p.ort)
    v.zeit = [replace(paar(l, r), welt=min(l[3], l[3] + (r[0] - l[0])), stoert=abs(minuten(l, r)) >= STOERT_AB) for l, r in sorted(zeit, key=lambda p: p[0][0]) if drin(l[0])]
    v.menge = [paar(l, r) for l, r in menge if drin(l[0])]
    v.als_pen = [paar(l, r) for l, r in als_pen if drin(l[0])]                 # keine Störung, Loop kannte die Menge
    v.verzoegert = [paar(l, r) for l, r in alle if drin(l[0]) and r[4] and not l[4]]      # nur diese Richtung: Im Export kann die Spalte fehlen
    nur = [(lokal(e.bolus.zeit), e.bolus.gramm) for e in d.eintraege if e.bolus.gramm > 0 and not e.bolus.einheiten and not e.gegen]
    getrennt = lambda l, r: any(abs(t - l[0]) <= timedelta(hours=4) and abs(l[2] + g - r[2]) < 1 for t, g in nur)      # Essen als „Nur Essen“ und Insulin als „Korrektur“, so verlangt es die App, wenn das Essen länger her ist
    anders = [l for l, r in alle + unklar if l and abs(l[2] - (r[2] if r else 0.0)) >= 1]
    def daneben(l, r):
        """Stehen die Gramm in der App beim Nachbarn, der sie an der Pumpe nicht hat? Dann sind zwei gleiche Mengen vertauscht, oder das Essen ist auf zwei Boli verteilt."""
        return any(a is not l and abs(a[0] - l[0]) <= ANDERE_ZEIT + spanne and (abs(a[2] - r[2]) < 1 or abs(l[2] + a[2] - r[2]) < 1) for a in anders)
    v.essen = [Paar(l[0], l[2], r[2], welt=l[3]) for l, r in alle if drin(l[0]) and r[2] > 0 and abs(l[2] - r[2]) >= 1 and not getrennt(l, r) and not daneben(l, r)]
    v.fehlt_app = [Paar(r[0], None, round(r[1], 2), welt=zurueck(r[0])) for r in dort if drin(r[0])]
    erst = von + timedelta(hours=1) if von > lokal(d.beginn) else von           # beginnt der Export mitten im Test, kann der Bolus kurz davor gewesen und danach eingetragen sein
    v.fehlt_pumpe = [Paar(l[0], round(l[1], 2), None, welt=l[3]) for l in app if erst <= l[0] <= bis]
    v.unvollstaendig = sorted({p.ort.date() for p in v.fehlt_app})
    if pumpe.basal:                                                            # ohne Basaldaten im Export lässt sich nichts sagen
        _basal(v, d, pumpe, lokal, zurueck, drin, falsch)
    return v


def _grenzen(a, b) -> list:
    """Ab wann Loop mit falschem Insulin rechnete: Beginn und Ende, dazwischen alle 8 Stunden. Sonst fiele bei einem Unterschied über Tage mittendrin nichts auf."""
    return [a + timedelta(hours=h) for h in range(0, math.ceil((b - a).total_seconds() / 3600), 8)] + [b]


def _im_export(pumpe) -> list:
    """Pausen und geänderte Raten an der Pumpe: (was, von, bis, None, floss gar nichts)."""
    dort = []
    for b in sorted((b for b in pumpe.basal if b.art != "geplant"), key=lambda b: b.zeit):
        was, ende = "Pause" if b.art == "pause" else "geänderte Basalrate", b.zeit + timedelta(minutes=b.minuten)
        if dort and dort[-1][0] == was and b.zeit - dort[-1][2] <= timedelta(minutes=2):
            dort[-1] = (was, dort[-1][1], max(ende, dort[-1][2]), None, dort[-1][4] and b.rate == 0)        # in mehrere Zeilen geteilt
        else:
            dort.append((was, b.zeit, ende, None, b.rate == 0))
    return dort


def _basal(v, d, pumpe, lokal, zurueck, drin, falsch, mit_rate=True):
    """Pausen und geänderte Raten: (was, von, bis, Änderung in der App). Gleich heißt: Beginn, Ende und Rate passen."""
    ende_app = lokal(_welt(d.erstellt))
    hier = [("Pause" if p.pause else "geänderte Basalrate", lokal(p.beginn), lokal(p.ende) if p.ende else ende_app, p, 0 in (p.rate, p.prozent)) for p in d.pumpe if not p.geloescht]      # zuletzt, ob gar nichts floss: Eine frühere Pause trägt sie als „Weniger Basal“ um 100 % ein, so verlangt es die App
    dort = _im_export(pumpe)
    offen = [("Pause" if art == "pause" else "geänderte Basalrate", t) for t, art in pumpe.ohne_dauer]      # im Export fehlt die Dauer: Dann zählt nur der Beginn
    beginnt = lambda x, y: (x[0] == y[0] or x[0] == "Pause" and y[4]) and abs(x[1] - y[1]) <= NAH
    for x in offen:
        if drin(x[1]) and not any(beginnt(x, y) for y in hier):
            v.basal_fehlt_app.append(Paar(x[1], was=x[0])); v.basal_ab.append(zurueck(x[1]))
    lang = lambda x: round((x[2] - x[1]).total_seconds() / 60)
    schluss = lambda x: min(x[2], v.bis)                                       # nach dem Ende des Exports lässt sich nichts vergleichen
    anfang = lambda x: max(x[1], v.von)                                        # davor ebenso, er kann mitten in einer Rate beginnen
    trifft = lambda x, y: (x[0] == y[0] or x[4] and y[4]) and x[1] <= y[2] + NAH and y[1] <= x[2] + NAH
    zaehlt = lambda x: lang(x) >= PAUSE_AB and drin(x[1])
    def zusammen(x):
        """Die Einträge der App, die zusammen genau `x` ergeben, oder []. Im Export ist es eine Zeile, auch wenn sie zwei Raten direkt hintereinander gestellt hat."""
        g, passt = sorted((y for y in hier if trifft(x, y)), key=lambda y: y[1]), []
        for i, a in enumerate(g):
            for j in range(i, len(g)):
                daneben = abs(anfang(a) - anfang(x)), abs(schluss(g[j]) - schluss(x))
                if max(daneben) <= NAH and all(q[1] - p[2] <= NAH for p, q in zip(g[i:j], g[i + 1:j + 1])):
                    passt.append((sum(daneben, timedelta()), i, j))
        if not passt:
            return []
        _, i, j = min(passt)
        return g[i:j + 1]
    paare = [(x, zusammen(x)) for x in dort]
    grenzen = lambda x: _grenzen(zurueck(x[1]), zurueck(schluss(x)))
    ohne_app, ohne_pumpe = [], []                                              # ohne Gegenstück
    for x in filter(zaehlt, dort):
        passend = [y for y in hier if trifft(x, y)]
        if not passend:
            ohne_app.append(x)
        elif not zusammen(x):
            v.basal_anders.append(Paar(x[1], max(map(lang, passend)), lang(x), was=x[0], ab_app=min(y[1] for y in passend)))
        else:
            continue
        v.basal_ab += grenzen(x)
    vorher = lambda y: y[1] < v.von < y[2]                                     # begann vor dem Export und reicht hinein
    for y in (y for y in hier if zaehlt(y) or vorher(y)):
        passend, raten = [x for x in dort if trifft(x, y)], None
        if not passend and any(beginnt(x, y) for x in offen):
            continue
        eins, teile = next(((x, g) for x, g in paare if any(q is y for q in g)), (None, []))
        if vorher(y) and not eins:                                             # ob der Export so eine Rate überhaupt zeigt, ist nicht belegt. Andere Zeiten meldet schon die Schleife oben
            continue
        a, b = y[1], schluss(y)
        if eins:                                                               # nur die Zeit, in der sie in beiden läuft: Ein paar Minuten Versatz sind keine andere Rate
            a, b = max(a, eins[1]), min(b, schluss(eins))
            a, b = a + NAH * (y is not teile[0]), b - NAH * (y is not teile[-1])      # wo eine Rate in die nächste übergeht, ebenso
        if mit_rate and y[0] != "Pause" and b > a:
            v.nur_prozent += any(x.rate is None and x.art != "geplant" and x.zeit < b and x.zeit + timedelta(minutes=x.minuten) > a for x in pumpe.basal)
            raten = _rate_app(d, replace(y[3], beginn=zurueck(a) + falsch(a)), zurueck(b) + falsch(a)), _rate_pumpe([z for z in pumpe.basal if not eins or z.art != "geplant"], a, b)      # Prozent vom Plan nach der richtigen Uhr der Pumpe
            rand = 2 * max(raten) / ((b - a).total_seconds() / 60) if None not in raten else 0      # der Export kennt nur ganze Minuten, also darf vorne und hinten je eine zur Nachbarrate gehören
            raten = None if None in raten or abs(raten[0] - raten[1]) <= RATE_GLEICH + rand else raten
        if not passend:
            ohne_pumpe.append(y)
            if y[0] == "Pause" or raten:                                       # bei einer Rate nur, wenn der Export wirklich eine andere nennt
                v.basal_ab += grenzen(y)
        elif not eins:
            v.basal_ab += grenzen(y)
        elif raten:
            v.basal_rate.append(Paar(anfang(y), *raten, was=y[0])); v.basal_ab += grenzen(y)
    for x, y in _paare(ohne_app, ohne_pumpe, lambda x, y: abs(x[1] - y[1]) if (x[0] == y[0] or x[4] and y[4]) and abs(lang(x) - lang(y)) <= PAUSE_AB and abs(x[1] - y[1]) <= ANDERE_ZEIT else None):
        v.basal_anders.append(Paar(x[1], lang(y), lang(x), was=x[0], ab_app=y[1]))      # gleich lang und bis 2 Stunden daneben: Sie fehlt nicht, sie steht zu einer anderen Zeit da
    v.basal_anders.sort(key=lambda p: p.ort)
    v.basal_fehlt_app += [Paar(x[1], minuten=lang(x), was=x[0]) for x in ohne_app]; v.basal_fehlt_pumpe += [Paar(y[1], minuten=lang(y), was=y[0]) for y in ohne_pumpe]


def _basalplan(v, d, zeilen, weg):
    """Ist der normale Plan an der Pumpe derselbe wie in der App? Je halbe Stunde nach der Uhr der Pumpe, ohne Pausen und geänderte Raten. `weg`: ihre Uhr -> die Uhr, wie sie in der App steht.

    Die Pumpe schreibt einen Wechsel erst beim nächsten Abruf auf, bis zu 29 Minuten nach der halben Stunde, zu der er gilt. Darum zählt die Rate in der letzten Minute jeder halben Stunde."""
    import app_daten
    lokal, r = _uhr(d), app_daten.Rechner(d)
    ende = lambda x: x.zeit + timedelta(minutes=x.minuten)
    geplant = sorted((x for x in zeilen if x.art == "geplant" and x.rate is not None), key=lambda x: x.zeit)
    stoert = [(weg(x.zeit), weg(ende(x))) for x in zeilen if x.art != "geplant"] + [(lokal(p.beginn) - NAH, (lokal(p.ende) if p.ende else v.bis) + NAH) for p in d.pumpe if not p.geloescht]
    staende = sorted({ab for _, ab, name, _ in d.werte if name == "Basalrate"})
    plaene = [(ab, r.stand(ab)["Basalrate"]) for ab in staende]
    t = min(x.zeit for x in zeilen).replace(minute=0)
    i, moeglich, geprueft, zellen = 0, 0, 0, []                                # zellen: (Zeit an der Pumpe, Pumpe, App), App leer heißt gleich
    while weg(t) < v.bis:
        a, b, zuletzt = weg(t), weg(t) + HALBE, t + timedelta(minutes=29)
        while i + 1 < len(geplant) and geplant[i + 1].zeit <= zuletzt:
            i += 1
        if a >= v.von and b <= v.bis and not any(x < b and y > a for x, y in stoert):
            moeglich += 1
            if geplant and geplant[i].zeit <= zuletzt <= ende(geplant[i]) + timedelta(minutes=1):
                geprueft += 1
                welt = weg(zuletzt) - (lokal(weg(zuletzt)) - weg(zuletzt))     # auch in der App zählt, was am Ende der halben Stunde gilt
                plan = [w for ab, w in plaene if ab <= welt] or [plaene[0][1]]
                soll = [z[1] for z in plan[-1] if z[0] <= t.hour * 60 + t.minute + 29][-1]
                zellen.append((t, geplant[i].rate, soll if abs(geplant[i].rate - soll) > PLAN_GLEICH else None))
        t += HALBE
    v.basalplan_geprueft = round(100 * geprueft / moeglich) if moeglich else 0
    zeiten, muster = [], {}                                                    # zeiten: (halbe Stunden mit Unterschied, muster). muster: halbe Stunde am Tag -> (Pumpe, App)
    wechsel = [lokal(ab) for ab in staende]
    for j, (t, pumpe, app) in enumerate(zellen):
        if app is not None and not muster and any(weg(t) <= w < weg(t) + 2 * HALBE for w in wechsel) and not (j + 1 < len(zellen) and zellen[j + 1][0] - t == HALBE and zellen[j + 1][2] is not None):
            continue                                                           # eine halbe Stunde beim Umstellen, an der Pumpe ein paar Minuten früher oder später als in der App: Sonst beginnt mit ihr ein späterer echter Unterschied
        k = t.hour * 60 + t.minute
        if k in muster and muster[k] != (pumpe, app):                          # behoben oder noch einmal umgestellt
            muster = {}
        if app is not None:
            if not muster:
                zeiten.append(([], muster))
            muster[k] = pumpe, app
            zeiten[-1][0].append(t)
    for da, stunden in zeiten:
        if len(da) < 2:                                                        # einmal eine halbe Stunde macht nichts aus
            continue
        teile = []
        for k in sorted(stunden):
            if teile and teile[-1][1] == k and tuple(teile[-1][2:]) == stunden[k]:
                teile[-1][1] = k + 30
            else:
                teile.append([k, k + 30, *stunden[k]])
        v.basalplan.append(Plan(da[0], da[-1], stunden is muster, [tuple(x) for x in teile]))
        beginn = da[0]
        for x, y in zip(da, [*da[1:], None]):
            if y is None or y - x > HALBE:                                     # ein Stück ohne Unterbrechung
                a, b = weg(beginn), weg(x) + HALBE
                v.basal_ab += _grenzen(a - (lokal(a) - a), b - (lokal(b) - b)); beginn = y


def _rate_pumpe(zeilen, von, bis):
    """Mittlere Basalrate laut Export, oder None, wenn er für diese Zeit keine nennt."""
    menge = dauer = 0.0
    for b in zeilen:
        h = (min(bis, b.zeit + timedelta(minutes=b.minuten)) - max(von, b.zeit)).total_seconds() / 3600
        if h > 0:
            if b.rate is None:
                return None
            menge, dauer = menge + b.rate * h, dauer + h
    ganz = (bis - von).total_seconds() / 3600
    return menge / dauer if ganz > 0 and dauer >= 0.8 * ganz else None


def _rate_app(d, p, bis):
    """Mittlere Basalrate laut App, in Prozent nach dem Plan vom Beginn."""
    if p.rate is not None or bis <= p.beginn:
        return p.rate
    import app_daten
    r = app_daten.Rechner(d)
    a = r.auswerter(r.stand(p.beginn))
    (_, teile), = a._basalabweichungen([replace(p, ende=bis).zeile(bis)])
    return sum(x.einheiten for x in teile) / ((bis - p.beginn).total_seconds() / 3600)


@dataclass
class Treffer:
    ort: datetime
    eigene: float
    loop: float
    spaeter: float                                 # was dazukam, oder die neue Menge
    minuten: int
    wie: str                                       # dazu | geändert | nur an der Pumpe


def nachkorrigiert(d, vergleich=None) -> list:
    """Hat sie, nachdem sie Loops Zahl gesehen hatte, so nachkorrigiert, dass es Loops Zahl entspricht? Nach dem Konzept ist dann Schluss mit dem Test."""
    aus = []
    for e in d.eintraege:
        loop, gesehen = e.gezeigt                                              # nach geänderten Gramm steht Loops Zahl nur noch im alten Stand
        if loop is None or e.bolus.einheiten <= 0:
            continue
        trifft = lambda menge: abs(menge - loop) <= GETROFFEN + 1e-9
        anders = lambda menge: abs(loop - menge) > max(0.3, 0.1 * menge) + 1e-6                # dieselbe Grenze wie „etwa gleich“
        dosis, bald = e.bolus.einheiten, lambda t: gesehen - timedelta(minutes=1) <= t <= gesehen + NACHHER
        dazu = lambda menge, um, wie, eigene=dosis: aus.append(Treffer(e.ort, eigene, loop, round(menge, 2), round((um - gesehen).total_seconds() / 60), wie))
        vorher = next((b.einheiten for _, b in e.staende if b), dosis)
        if anders(vorher) and abs(vorher - dosis) > GLEICH and trifft(dosis):
            ab = next(ab for ab, b in e.staende if b and abs(b.einheiten - dosis) <= 1e-9)
            if bald(ab):                                                       # später ist es ein berichtigter Tippfehler
                dazu(dosis, ab, "geändert", vorher)
            continue
        if not anders(dosis):
            continue
        summe, danach = dosis, [x for x in d.eintraege if x.id != e.id and x.bolus.einheiten > 0 and x.bolus.gramm == 0 and bald(x.bolus.zeit) and x.bolus.zeit > e.bolus.zeit]
        for x in sorted(danach, key=lambda x: x.bolus.zeit):
            summe += x.bolus.einheiten
            if loop > dosis and trifft(summe):
                dazu(summe - dosis, x.bolus.zeit, "dazu")
                break
        else:
            v = vergleich or Vergleich()
            fehlt = [p for p in v.fehlt_app + [p for p in v.unklar if p.app is None] if bald(p.welt) and loop > dosis and trifft(dosis + p.pumpe)]
            statt = [p for p in v.menge + [p for p in v.unklar if None not in (p.app, p.pumpe)] if abs(p.welt - e.bolus.zeit) < timedelta(seconds=1) and trifft(p.pumpe)]
            for p in (fehlt or statt)[:1]:
                dazu(p.pumpe, p.welt, "nur an der Pumpe")
    return aus


def nachkorrigiert_hinweis(treffer):
    zahl = lambda v: f"{v:g}".replace(".", ",")
    text = {"dazu": lambda t: f"{t.minuten} Minuten später noch {zahl(t.spaeter)} E", "geändert": lambda t: f"danach auf {zahl(t.spaeter)} E geändert", "nur an der Pumpe": lambda t: f"an der Pumpe {zahl(t.spaeter)} E, die so nicht in der App stehen"}
    return ("Nachdem sie Loops Zahl gesehen hatte, kam ihre Dosis hier auf dieselbe Zahl: " + ", ".join(f"{t.ort:%d.%m. %H:%M} (eigene {zahl(t.eigene)} E, Loop {zahl(t.loop)} E, {text[t.wie](t)})" for t in treffer)
            + ". Nach der Regel im Konzept ist dann Schluss mit dem Test. Bitte zuerst nachfragen, es kann Zufall sein.")
