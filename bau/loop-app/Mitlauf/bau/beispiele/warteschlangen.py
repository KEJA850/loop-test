"""Zufall mit echten Warteschlangen in beide Richtungen. In ablaeufe.py kommt jede Antwort sofort, hier nicht.

Aufruf: python -B -X utf8 warteschlangen.py [von] [bis] [-v]

Nachrichten bleiben liegen, kommen doppelt oder gar nicht an. Die App schläft, lädt neu oder endet, die Platte scheitert, Loop ist langsam.
Die Testperson trägt drei Mahlzeiten ein und tippt dabei auch dann, wenn die Seite gerade auf eine Antwort wartet. Die Gramm tippt sie Ziffer für Ziffer, ohne hinzusehen.
Am Ende steht jede Mahlzeit genau einmal da, mit der zuletzt bestätigten Dosis. Die Idee stammt aus dem Angriff auf Fassung 1.
"""
import collections
import json
import random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0] if "/" in __file__.replace("\\", "/") else ".")
import ablaeufe as a  # noqa: E402
import modell_kern as m  # noqa: E402
import modell_seite as ms_  # noqa: E402
from modell_seite import Seite  # noqa: E402

SOLL = [(40, 2), (41, 3), (42, 4)]


class Welt:
    def __init__(self, zufall):
        l = a.lage("normal")
        u = l["umgebung"]
        self.r = zufall
        self.platte = m.Platte({"protokoll.json": json.dumps(l["protokoll"]), "sicherung.json": json.dumps({"format": 1, "folge": 118, "inhalt": None})})
        self.u = m.umgebung_aus(u)
        self.hin, self.her = collections.deque(), collections.deque()      # zum Kern, zur Seite
        self.vorne, self.seite, self.log, self.gewartet = True, None, [], 0
        self.unterwegs = None      # der Auftrag, auf den die Seite noch keine Antwort hat, von außen gesehen
        self.neuer_kern()
        self.alt = {e["id"] for e in self.kern.p["eintraege"]}
        self.lade()

    def neuer_kern(self):
        self.kern = m.Kern(self.platte, self.u)
        self.kern.an_seite, self.kern.langsam = self.zur_seite, True      # auch der Abgleich dauert, währenddessen kommt neue Post
        self.kern.huelle = lambda name: self.auf.append(self.u.jetzt)
        self.auf = []

    def sagt(self, text):
        self.log.append(f"{self.u.jetzt_text()[11:23]} {text}")

    # ---- Post

    def zum_kern(self, text):
        d = json.loads(text)
        if "basis" in d:
            assert self.unterwegs in (None, d["nummer"]), "Ein zweiter Auftrag geht hinaus, bevor der erste beantwortet ist"
            self.unterwegs = d["nummer"]
        self.hin.append(text)

    def zur_seite(self, text):
        if self.kern.p and json.loads(text)["wirkt"]:
            assert self.kern.loop == self.kern._soll(), "„Wirkt noch“ ist gefüllt, obwohl Loop die letzte Änderung nicht kennt"
        if self.vorne:
            self.her.append(text)      # im Hintergrund schickt die Hülle nichts

    def kern_nimmt(self):
        if self.hin:
            text = self.hin.popleft()
            d = json.loads(text)
            self.sagt(f"Kern  <- {d['auftrag']} {d['nummer'][:4]} basis {d.get('basis')} {d['inhalt'].get('dosis') or ''}")
            self.kern.empfange(text)

    def seite_nimmt(self):
        if self.her and self.vorne:
            text = self.her.popleft()
            d = json.loads(text)
            x = d["antwort"]
            self.sagt(f"Seite <- {d['laufend']} {d['anlass']} {x and (x['nummer'][:4], x['ok'], x['grund'], x['was'])}")
            if x and x["nummer"] == self.unterwegs and d["laufend"] > self.seite.laufend and self.seite.W is not None:
                self.unterwegs = None
            s = self.seite
            getippt = json.dumps(s.S["felder"]) if s.W is not None and (not s.wartet or s.wartet["name"] == "stand_holen") and s.S["blatt"] == "eintragen" and s.S["felder"].get("kh") else None
            s.vom_kern(text)
            fertig = x and x["ok"] and s.S["blatt"] == "vergleich"      # ein spätes `ok` zu „Nicht gespeichert“
            assert getippt is None or fertig or json.dumps(s.S["felder"]) == getippt, "Ein neuer Stand nimmt weg, was sie getippt hat"

    def ruhe(self):
        while self.hin or self.her or self.kern.laeuft:
            self.kern_nimmt()
            self.loop()
            self.seite_nimmt()

    # ---- was von außen kommt

    def lade(self):
        self.seite, self.gewartet, self.unterwegs = Seite(self), 0, None
        if hasattr(self, "person"):
            self.person.neu, self.person.rest = True, None
        self.seite.lade()

    def zurueck(self):
        self.vorne = True
        self.sagt("Rückkehr")
        if self.r.random() < .5:
            self.sagt("der Zeitgeber der Seite feuert vor `rueckkehr`")
            self.seite.wecker()
        self.kern.kehre_zurueck()

    def app_endet(self):
        self.sagt("App endet")
        self.hin.clear()
        self.her.clear()
        self.u.jetzt += self.r.choice([2000, 40 * m.MIN])
        self.vorne = True
        self.neuer_kern()
        self.lade()

    def loop(self):
        """Eines nach dem anderen: ein Abgleich oder eine Rechnung wird fertig."""
        if self.kern.laeuft and self.kern.laeuft["was"] == "abgleich":
            self.sagt("Abgleich fertig")
            self.kern.abgleich_fertig()
            self.kern.arbeite()
        elif self.kern.rechnet_gerade():
            id, nr = self.kern.rechnet_gerade()
            self.sagt("Loop ist fertig")
            f = {"art": "zahl", "ie_genau": 3.41, "begrenzt": False, "null_grund": None, "berechnet": self.u.jetzt_text(), "zucker": 122, "zucker_zeit": None, "insulin_aktiv": 1.3, "essen_aktiv": 18, "fingertest_id": None}
            self.kern.zahl_eintragen({"id": id, "rechnung": nr, "ergebnis": f})


class Testperson:
    """Tippt, was gerade auf dem Bildschirm steht. Ob die Seite wartet, sieht sie nicht immer."""

    def __init__(self, welt):
        self.w, self.k, self.gewollt, self.neu = welt, 0, {}, False
        self.rest = None      # Ziffern, die sie noch blind tippt. None: Sie schaut zuerst, was dasteht

    def tippe(self, blind=False):
        w, s = self.w, self.w.seite
        if s.W is None or not w.vorne:
            return
        wartete = w.unterwegs is not None
        davor, post, gewollt, neu, rest = json.dumps(s.S, sort_keys=True), len(w.hin), dict(self.gewollt), self.neu, self.rest
        self._tippe(s, blind)
        if wartete:
            self.gewollt, self.neu, self.rest = gewollt, neu, rest      # der Tipp zählte nicht
            assert json.dumps(s.S, sort_keys=True) == davor and len(w.hin) == post, "Die Seite nimmt einen Tipp an, bevor die Antwort auf den letzten da ist"

    def _tippe(self, s, blind):
        w, S, r = self.w, s.S, self.w.r
        if blind and r.random() < .3:
            w.sagt("tippt „Fertig“ oder „Abbrechen“ und „Verwerfen“")
            if S["blatt"] in ("vergleich", "eintrag"):
                s.fertig()
            return
        if S["frage"]:
            f = S["frage"]
            if f["tu"] != "dosis":
                s.ja()
                return
            if r.random() < .15:
                w.sagt("tippt „Zurück“ und eine andere Dosis")
                s.nein()
                s.tippe("dosis", str(r.choice([2, 3, 4, 5, 6])))
                return
            self.gewollt[int(S["felder"]["kh"])], self.neu = float(S["felder"]["dosis"]), False
            w.sagt(f"tippt „Ja“ für {S['felder']['kh']} g und {S['felder']['dosis']} IE")
            s.ja("pumpe")
        elif S["blatt"] in ("vergleich", "eintrag"):
            e = s.eintrag(S["bezug"]["id"])
            if (S["blatt"] == "eintrag" or self.neu) and e and e["gramm"] in self.gewollt:      # `neu`: „Vergleich“ steht nach einem Neuladen da, mit der Dosis, die wirklich gespeichert ist
                self.gewollt[e["gramm"]] = e["dosis"]      # „Das ist schon gespeichert“: Sie sieht, welche Dosis gilt
            w.sagt("tippt „Fertig“")
            s.fertig()
        elif S["blatt"] == "eintragen":
            f = S["felder"]
            if self.k >= len(SOLL) and not f.get("kh"):
                s.fertig()
                return
            soll = str(SOLL[min(self.k, len(SOLL) - 1)][0])
            if self.rest is None:
                assert soll.startswith(f.get("kh") or ""), f"Statt {soll} g steht {f['kh']} da"
                self.rest = soll[len(f.get("kh") or ""):]
            if self.rest:      # Ziffer für Ziffer, ohne hinzusehen. Eine verschluckte fällt erst am Ende auf
                w.sagt(f"tippt „{self.rest[0]}“")
                s.taste("kh", self.rest[0])
                self.rest = self.rest[1:]
                return
            assert f.get("kh") == soll, f"Eine Ziffer ging verloren: getippt {soll}, da steht {f.get('kh')}"
            if not f.get("dosis"):
                s.tippe("dosis", str(SOLL[self.k][1]))
            else:
                s.fragen("dosis")
        else:
            while self.k < len(SOLL) and any(e["gramm"] == SOLL[self.k][0] and e["id"] not in w.alt for e in s.eintraege()):
                self.k += 1
            if r.random() < .06:
                w.sagt("tippt „iPhone-Einstellungen öffnen“")
                s.bitte("einstellungen_oeffnen", {})
                self.offen = getattr(self, "offen", 0) + 1
            elif self.k < len(SOLL):
                w.sagt("öffnet „Eintragen“")
                self.rest = None
                s.oeffne("eintragen")


def lauf(saat, laenge=220):
    r = random.Random(saat)
    ms_.zufall.seed(saat)
    m.GEPRUEFT.clear()
    w = Welt(r)
    t = Testperson(w)
    w.person = t
    for _ in range(laenge):
        x, schritt = r.random(), r.choice([50, 200, 900, 4000])
        w.u.jetzt += schritt
        w.kern.pruefe_fristen()
        if r.random() < .02:
            w.kern.minute()
        if w.vorne and w.seite.W and r.random() < .03:
            w.sagt("der letzte Stand ist auf einmal alt")
            w.seite.zuletzt -= 4 * m.MIN
        if w.vorne and w.seite.W and r.random() < .03:
            w.seite.wecker()
        if w.vorne and w.seite.wartet:
            w.gewartet += schritt
            if w.gewartet > 15_000:
                w.sagt("15 Sekunden ohne Antwort, die Seite lädt neu")
                w.lade()
                continue
        elif w.vorne and w.seite.W is None:
            w.gewartet += schritt
            if w.gewartet > 15_000:
                w.sagt("15 Sekunden ohne Antwort auf `laden`, dieselbe Nachricht noch einmal")
                w.zum_kern(w.seite.laden_text)
                w.gewartet = 0
        else:
            w.gewartet = 0
        if x < .30:
            t.tippe(blind=True)
        elif x < .55:
            w.kern_nimmt()
        elif x < .78:
            w.seite_nimmt()
        elif x < .80 and w.her and w.vorne:
            w.sagt("dieselbe Nachricht kommt zweimal an")
            w.her.insert(1, w.her[0])
        elif x < .85:
            w.loop()
        elif x < .87 and w.vorne:
            w.vorne = False
            w.sagt("Hintergrund")
        elif x < .92 and not w.vorne:
            w.u.jetzt += r.choice([1000, 60_000, 20 * m.MIN])
            w.zurueck()
        elif x < .935 and w.vorne:
            w.sagt("iOS wirft die Seite weg")
            w.lade()
        elif x < .945:
            w.app_endet()
        elif x < .955:
            w.platte.scheitert = {"protokoll.json": r.choice([1, 2])}
        elif x < .96:
            w.platte.meldet_falsch = {"protokoll.json": 1}
        if not w.vorne and r.random() < .2:
            w.zurueck()
    # Zu Ende bringen, jetzt ungestört
    w.platte.scheitert = {}
    if not w.vorne:
        w.zurueck()
    for _ in range(200):
        w.ruhe()
        if w.seite.wartet or w.seite.W is None:
            w.lade()
            w.ruhe()
        w.u.jetzt += 3000
        t.tippe()
        w.ruhe()
        if t.k >= len(SOLL) and not w.seite.S["blatt"] and not w.seite.S["frage"]:
            break
    else:
        raise AssertionError("kommt nie ans Ende")
    w.kern.minute()
    w.ruhe()
    assert w.kern.loop == w.kern._soll() and w.kern._wirkt(), "In Loops Speicher fehlt am Ende etwas"
    neu = [e for e in w.kern.p["eintraege"] if e["id"] not in w.alt]
    zahl = collections.Counter(e["gramm"] for e in neu)
    assert zahl == collections.Counter({g: 1 for g, _ in SOLL}), f"Nicht genau einmal: {dict(zahl)}"
    falsch = {e["gramm"]: (e["dosis"], t.gewollt.get(e["gramm"])) for e in neu if e["dosis"] != t.gewollt.get(e["gramm"])}
    assert not falsch, f"Gespeichert und zuletzt bestätigt: {falsch}"
    assert len(w.auf) <= getattr(t, "offen", 0), "Die iPhone-Einstellungen gingen öfter auf als getippt"
    return w


def main():
    zahlen = [int(x) for x in sys.argv[1:] if x.lstrip("-").isdigit()]
    von, bis = (zahlen + [1, 300])[:2] if len(zahlen) != 1 else (1, zahlen[0])
    schlecht = []
    for saat in range(von, bis + 1):
        try:
            lauf(saat)
        except AssertionError as x:
            schlecht.append((saat, str(x)))
    for saat, x in schlecht[:8]:
        print("FEHLER", saat, x)
    print(f"{bis - von + 1} Zufallsläufe mit Warteschlangen, je drei Mahlzeiten: {'jede genau einmal da, mit der zuletzt bestätigten Dosis' if not schlecht else str(len(schlecht)) + ' Fehler'}")
    return 1 if schlecht else 0


if __name__ == "__main__":
    sys.exit(main())
