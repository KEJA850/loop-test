"""Dieselben Zufallsaufträge an den echten Kern und an modell_kern.py. Danach müssen beide dasselbe gespeichert und geschickt haben.

Aufruf in Ubuntu, im Ordner kern, nach `anschluss.py bauen`:
  taskset -c 0-3 nice -n 19 python3 -B -X utf8 zufall.py [von] [bis] [Schritte]
  ... zufall.py aufzeichnen      schreibt Tests/KernTests/Folgen/folgen.json: dieselben Folgen fürs Modell allein. `swift test` spielt sie nach,
                                 ohne Python. Ändert sich das Modell, neu aufzeichnen.

Verglichen wird nach jedem Schritt alles: jede Nachricht an die Seite Feld für Feld, das Protokoll, die Dateien daneben und Loops Werte.
Sieben Abweichungen des Modells vom Vertrag sind hier nachgebessert und stehen bei `Vorbild`.
"""
import copy
import collections
import json
import math
import os
import random
import sys

sys.dont_write_bytecode = True
import anschluss as an  # noqa: E402
import modell_kern as m  # noqa: E402
import ablaeufe as a  # noqa: E402  für `lage`

MIN, STUNDE = m.MIN, m.STUNDE
LAGEN = ("normal", "pause", "reise", "sommerzeit", "erster_tag", "abgeloest", "abbruch_mit_sekunden", "gekuerzt_mit_sekunden", "abgeloest_mit_sekunden", "einrichtung", "einrichtung_voll", "zwei_reisen",
         "neuseeland", "uhr_beantwortet", "uhr_zweiter_hinweis", "nachmittag", "zwei_zonen_passen", "zahl_nicht_gespeichert", "aenderung_fehlt")
NOTEN = ("zu wenig", "passend", "zu viel")
ARTEN = ("sport", "krank", "auswaerts", "periode", "stress", "alkohol", "schwer", "pod", "eigene")
EINGABE = json.load(open(an.BEISPIELE + "/gut/sicherung-datei.json", encoding="utf-8"))["inhalt"]


Modell_ab_werk = {"format": 1, "lieblingsessen": [], "arten_weg": [], "aussehen": {"design": "klar", "modus": "auto", "aussen": True, "bild": None}}


class Vorbild(m.Kern):
    """Das Modell, wie es der Vertrag verlangt: Notiz und Fingertest verlangen keinen Abgleich (3.4 nennt keinen, 4.1: „Notiz … ändern daran nichts“)."""

    def _loesche(self, p, liste, kennung):
        davor = list(self.nach)
        x = super()._loesche(p, liste, kennung)
        if liste in ("notizen", "fingertests"):
            self.nach = davor
        return x

    def _kevin_bestaetigt(self):
        """Ins Protokoll schreibt dieser Auftrag nichts, also kommt eine neue Zeitzone wie sonst für sich (2.3)."""
        x = super()._kevin_bestaetigt()
        if x.get("geschrieben"):
            self.pruefe_zeitzone()
        return x

    def _form(self, a):
        """Ein Auftrag ohne bekannten Namen bucht auch nichts, also kommt eine neue Zeitzone wie sonst für sich (2.3). Das Modell schreibt sie nur bei den Namen, die es kennt. Die Seite schickt so etwas nie."""
        try:
            return super()._form(a)
        except m.Abgelehnt:
            if a.get("auftrag") not in m.SCHEMA["x-auftraege"] and not self.unlesbar:
                self.pruefe_zeitzone()
            raise

    # Hielt iOS die App lange an, sind mehrere Fristen auf einmal um, und eine Zahl kommt vor dem Wecker. Der Vertrag (5) sagt dann „keiner“ für jede,
    # die über 10 Sekunden rechnet oder über 30 wartet. Das Modell prüft nur in `pruefe_fristen` und lässt die zweite danach noch rechnen, mit dem Zucker von jetzt.

    def _zone_fuer(self, id):
        """Gibt es nichts mehr einzutragen, hat auch dieser Auftrag nichts geschrieben: Die Zeitzone kommt für sich."""
        e = next(e for e in self.p["eintraege"] if e["id"] == id)
        if e["geloescht"] is not None or e["vergleich"] != "rechnet":
            self.pruefe_zeitzone()

    def _um(self, id):
        laeuft = self.laeuft and self.laeuft.get("id") == id
        return self.u.jetzt - (self.laeuft["beginn"] if laeuft else self.seit[id]) > (10_000 if laeuft else 30_000)

    def _beende(self):
        """Alle abgelaufenen auf einmal, danach ein Abgleich und eine Nachricht."""
        um = [(id, nr) for id, nr in list(self.rechnungen.items()) if self._um(id)]
        if um and not getattr(self, "beendet_gerade", False):
            self.beendet_gerade, arbeite = True, self.arbeite
            self.arbeite = lambda: None
            try:
                for id, nr in um:
                    self._zone_fuer(id)
                    super().zahl_eintragen({"id": id, "rechnung": nr, "ergebnis": {"art": "keine", "grund": "unklar", "fehler": "zu lange gerechnet"}})
            finally:
                self.beendet_gerade = False
                del self.arbeite

    def _schreibe(self, neu, gleich=None):
        """„Eine neue Zeitzone steht im selben Schreiben“ (2.3), egal was der Kern gerade bucht, auch bei Loops Zahl."""
        return super()._schreibe(self._mit_zeitzone(neu), gleich)

    def pruefe_fristen(self):
        self.arbeite()
        super().pruefe_fristen()

    def zahl_eintragen(self, x):
        self._beende()
        if x["rechnung"] != self.rechnungen.get(x["id"]):
            self.arbeite()
            return False
        self._zone_fuer(x["id"])
        return super().zahl_eintragen(x)

    def arbeite(self):
        self._beende()
        super().arbeite()

    def stand(self, anlass, antwort=None, ereignis=None):
        """Legt der Kern beim Laden die Eingabe weg, schreibt er dabei. Das Modell nennt in dieser Antwort noch die alte Standnummer."""
        n = super().stand(anlass, antwort, ereignis)
        if self.unlesbar:
            return n
        n = {**n, "stand": self.p["stand"]}
        if n["wirkt"]:
            # 4.1, Nachtrag vom 26.12.: Gerundet wird nur im Kern, das Modell gibt Loops Zahlen so weiter
            rund = lambda x, stufen: (math.floor(abs(x) * stufen + .5) / stufen * (-1 if x < 0 else 1)) or 0
            w = n["wirkt"]
            n["wirkt"] = {**w, "insulin": rund(w["insulin"], 10), "essen": rund(w["essen"], 1), **{k: [rund(x, 100) for x in w[k]] for k in ("insulin_kurve", "essen_kurve")}}
        if not self.p["einrichtung"]:
            # Entscheidung 39: „Bitte Daten senden“ rechnet der Kern selbst, drei Tage nach dem letzten Senden, vorher drei Tage nach Testbeginn. Im Modell kommt es noch von außen
            seit = (self._gesendet()["zuletzt"] or {}).get("um") or self.p["test_beginn"]
            gilt = {l for l in n["lagen"] if l != "senden"} | ({"senden"} if self.u.jetzt - m.ms(seit) >= 3 * 24 * 60 * MIN else set())
            n["lagen"] = [l for l in [*self.LAGEN, "lernt"] if l in gilt]
            n["hinweis"] = next((l for l in self.LAGEN if l in gilt), None)
        return n

    def _sicherung(self):
        s = super()._sicherung()
        self.blatt = (s["inhalt"] or {}).get("blatt")
        return s

    def _schon_gespeichert(self, b):
        """Entscheidung 29: Ein eingetragenes Ende zählt nur in der Uhrzeitwahl. Wer die Umstellung bloß ansah, sieht sie nach dem Neuladen wieder."""
        if b["art"] == "pumpe" and self.blatt != "zeit":
            return any(x["id"] == b["id"] and x["geloescht"] is not None for x in self.p["pumpe"])
        return super()._schon_gespeichert(b)

    def _sicherung_fuer_seite(self):
        """Dieselbe Nummer noch einmal ist kein neuer Versuch (6.3 Nr. 1). Das Modell legt dabei `start.json` mit 1 an, auch wenn schon gezeichnet ist."""
        gab_es = "start.json" in self.platte.dateien
        aus = super()._sicherung_fuer_seite()
        if not self.unlesbar and not self.neuer_versuch and not gab_es:
            self.platte.dateien.pop("start.json", None)
        return aus


def glatt(x):
    """Wie JavaScript: 12.0 heißt 12."""
    if isinstance(x, dict):
        return {k: glatt(v) for k, v in x.items()}
    if isinstance(x, list):
        return [glatt(v) for v in x]
    return int(x) if isinstance(x, float) and x == int(x) else x


def text(x):
    return json.dumps(glatt(x), ensure_ascii=False)


# „Ganze Zahlen ohne Komma“ (2.3). Das Modell schreibt gerechnete Zahlen als 2.0 in den Text, über den der Abdruck geht.
abdruck_des_modells = m.abdruck
m.abdruck = lambda auftrag, inhalt: abdruck_des_modells(auftrag, glatt(inhalt))


class Zufall:
    def __init__(self, r, name, nur_modell=False):
        l = a.lage(name)
        self.r, self.u, self.name = r, m.umgebung_aus(l["umgebung"]), name
        dateien = {"protokoll.json": json.dumps(l["protokoll"])}
        self.platten = [m.Platte(dict(dateien)), m.Platte(dict(dateien))]
        self.post, self.folge, self.zaehler = ([], []), l["protokoll"]["rest"]["folge"], collections.Counter()
        self.verlauf, self.alte, self.nur_modell = [], [], nur_modell
        self.starte()

    def starte(self):
        self.kerne = [K(p, self.u, x.append) for K, p, x in zip((Vorbild,) if self.nur_modell else (Vorbild, an.SwiftKern), self.platten, self.post)]
        for k in self.kerne:
            k.an_seite = self.post[self.kerne.index(k)].append

    @property
    def p(self):
        return self.kerne[0].p

    # ---- Bausteine

    def kennung(self):
        return "{:08X}-{:04X}-4{:03X}-{}{:03X}-{:012X}".format(self.r.getrandbits(32), self.r.getrandbits(16), self.r.getrandbits(12), self.r.choice("89AB"), self.r.getrandbits(12), self.r.getrandbits(48))

    def zeiten(self):
        """Alle Zeitpunkte, die irgendwo im Protokoll stehen. In ihrer Nähe liegen die Grenzen."""
        aus = []

        def geh(x):
            if isinstance(x, dict):
                for v in x.values():
                    geh(v)
            elif isinstance(x, list):
                for v in x:
                    geh(v)
            elif isinstance(x, str) and len(x) == 29 and x[10] == "T":
                aus.append(m.ms(x))
        for k in ("eintraege", "pumpe", "fingertests", "werte", "insulin", "pumpenuhr", "umstaende", "notizen"):
            geh(self.p[k])
        return aus

    def zeit(self, nahe=None):
        r, jetzt = self.r, self.u.jetzt
        x = r.random()
        if nahe is not None and x < .75 or x < .25 and self.zeiten():
            t = nahe if nahe is not None and x < .75 else r.choice(self.zeiten())
            t += r.choice([0, 0, 1, -1, 999, 30_000, -30_000]) + MIN * r.choice([0, 0, 0, 1, -1, 4, -4, 5, -5, 6, -6, 15, -15, 16, -16, 20, 30, 60, 90, 120, 180, 360, -360, -361, 480, 481, -480, -481])
        elif x < .85:
            t = jetzt - r.choice([0, 1000, 5 * MIN, 14 * MIN, 15 * MIN, 16 * MIN, r.randrange(0, 3 * STUNDE), r.randrange(0, 40 * STUNDE)])
        elif x < .9:
            t = jetzt + r.choice([1, 30_000, 60_000, 60_001, 90_000])
        else:
            t = jetzt - 36 * STUNDE + r.choice([-1, 0, 1, MIN, -MIN])
        if r.random() < .6:
            t = t // MIN * MIN
        if t > jetzt + 2 * MIN:
            t = jetzt
        zonen = [self.u.zone] + [z["zone"] for z in self.p["zeitzonen"]]
        abstand = self.u.versatz(t, r.choice(zonen))
        if r.random() < .02:
            abstand += 30
        return m.zp(t, abstand)

    def nah(self, grenzen, schritt=1):
        """Meist innen, manchmal genau an der Grenze."""
        von, bis = grenzen
        x = self.r.choice([von, bis, self.r.uniform(von, bis), self.r.uniform(von, bis), self.r.uniform(von, bis)])
        return int(round(x / schritt)) if schritt == 1 else round(round(x / schritt) * schritt, 2)

    def dosis(self):
        return self.nah((.05, 12), .05)

    def eine(self, liste):
        """Meist eine, die es gibt, manchmal eine gelöschte oder unbekannte."""
        da = [x["id"] for x in self.p[liste] if x["geloescht"] is None]
        alle = [x["id"] for x in self.p[liste]]
        if da and self.r.random() < .93:
            return self.r.choice(da[-6:] if self.r.random() < .6 else da)
        return self.r.choice(alle) if alle and self.r.random() < .6 else self.kennung()

    def zeilen(self, name):
        r = self.r
        n = 1 if name in ("Sicherheitsgrenze", "Maximaler Bolus", "Maximale Basalrate") else r.randrange(1, 4)
        zeiten = ["00:00"] + sorted(r.sample([f"{h:02d}:{q}" for h in range(24) for q in ("00", "30")][1:], n - 1))
        if n > 1 and r.random() < .04:
            zeiten.reverse()
        def zeile(t):
            if name == "Korrekturbereich":
                x = sorted([r.randrange(87, 181), r.randrange(87, 181)], reverse=r.random() < .03)
                return [t, *x]
            von, bis, schritt = {"Basalrate": (0, 3, .05), "Kohlenhydrate zu Insulin": (2, 30, .1), "Korrekturfaktor": (10, 90, 1), "Sicherheitsgrenze": (67, 110, 1), "Maximaler Bolus": (.05, 20, .05), "Maximale Basalrate": (.05, 5, .05)}[name]
            return [t, self.nah((von, bis), schritt)]
        return [zeile(t) for t in zeiten]

    # ---- Aufträge

    def eintrag_anlegen(self):
        r, art = self.r, self.r.choice(["mahlzeit", "mahlzeit", "korrektur", "nur_essen"])
        dosis = None if art == "nur_essen" else self.dosis()
        verz = {"spaeter": self.nah((.05, min(12, dosis + .1)), .05), "dauer_h": r.choice([.5, 1, 2, 3, 8])} if dosis and r.random() < .3 else None
        return {"id": self.kennung() if r.random() < .97 else self.eine("notizen"), "art": art, "zeit": self.zeit(self.u.jetzt if r.random() < .5 else None), "gramm": None if art == "korrektur" else self.nah((1, 250)), "tempo": None if art == "korrektur" else r.choice(["schnell", "normal", "langsam"]),
                "essen_abstand": 5 * r.randrange(-12, 13) if art == "mahlzeit" else None, "gegen_unterzucker": art == "nur_essen" and r.random() < .3, "dosis": dosis, "womit": None if art == "nur_essen" else r.choice(["pumpe", "pumpe", "pen"]), "verzoegert": verz}

    def offen(self, id):
        e = next((e for e in self.p["eintraege"] if e["id"] == id), None)
        return {"alte_staende": len(e["frueher"]) + (self.r.random() < .03) if e else 0}, e

    def eintrag_aendern(self):
        r, id = self.r, self.eine("eintraege")
        offen, e = self.offen(id)
        neu = {}
        if e:
            wahl = {"art": lambda: r.choice(["korrektur", "nur_essen"]), "zeit": lambda: self.zeit(m.ms(e["zeit"])), "gramm": lambda: self.nah((1, 250)), "tempo": lambda: r.choice(["schnell", "normal", "langsam"]), "essen_abstand": lambda: 5 * r.randrange(-12, 13),
                    "gegen_unterzucker": lambda: r.random() < .5, "dosis": self.dosis, "verzoegert": lambda: None if r.random() < .4 else {"spaeter": self.nah((.05, 6), .05), "dauer_h": r.choice([.5, 1, 2, 8])}}
            geht = {"mahlzeit": ("art", "zeit", "gramm", "tempo", "essen_abstand", "dosis", "verzoegert"), "korrektur": ("zeit", "dosis", "verzoegert"), "nur_essen": ("zeit", "gramm", "tempo", "gegen_unterzucker")}[e["art"]]
            for k in r.sample(geht, r.randrange(1, 3)) if r.random() < .94 else [r.choice(list(wahl))]:
                neu[k] = wahl[k]()
            if neu.get("art") == "nur_essen" and "zeit" not in neu and r.random() < .7:
                neu["zeit"] = e["essen_zeit"] or e["zeit"]
        neu = neu or {"dosis": self.dosis()}
        return {"id": id, "beim_oeffnen": offen, "neu": neu, "angekuendigt": {"vergleich_weg": r.random() < .5}}

    def eintrag_abbrechen(self):
        r = self.r
        verz = [e for e in self.p["eintraege"] if e["verzoegert"] and e["geloescht"] is None]
        id = r.choice(verz)["id"] if verz and r.random() < .95 else self.eine("eintraege")
        offen, e = self.offen(id)
        menge, zeit = self.dosis(), self.zeit()
        if e and e["verzoegert"]:
            g = e["verzoegert"]["geplant"] or {"dosis": e["dosis"], "dauer_h": e["verzoegert"]["dauer_h"]}
            menge = g["dosis"] if r.random() < .35 else self.nah((.05, g["dosis"]), .05)
            zeit = self.zeit(m.ms(e["zeit"]) + r.choice([0, round(g["dauer_h"] * STUNDE), round(g["dauer_h"] * STUNDE * r.random())]))
        return {"id": id, "beim_oeffnen": offen, "abgebrochen": zeit, "menge": menge}

    def eintrag_loeschen(self):
        return {"id": self.eine("eintraege")}

    def bewerten(self):
        mit = [e["id"] for e in self.p["eintraege"] if e["vergleich"] == "da" and e["geloescht"] is None]
        return {"id": self.r.choice(mit) if mit and self.r.random() < .9 else self.eine("eintraege"), "note": self.r.choice([*NOTEN, None])}

    def pumpe_anlegen(self):
        r, art = self.r, self.r.choice(["pausiert", "weniger", "mehr"])
        prozent = r.random() < .5
        return {"id": self.kennung(), "art": art, "beginn": self.zeit(self.u.jetzt - r.choice([0, 0, 2, 5, 10]) * STUNDE), "dauer_h": None if art == "pausiert" else r.choice([.5, 1, 1.5, 2, 5, 12]),
                "rate": None if art == "pausiert" or prozent else self.nah((.05, 3), .05), "prozent": 5 * r.randrange(1, 20) if art != "pausiert" and prozent else None}

    def pumpe_beenden(self):
        id = self.eine("pumpe")
        x = next((x for x in self.p["pumpe"] if x["id"] == id), None)
        return {"id": id, "ende": self.zeit(m.ms(self.r.choice([x["beginn"], x["ende"] or x["beginn"]])) if x and self.r.random() < .6 else self.u.jetzt)}

    def pumpe_loeschen(self):
        return {"id": self.eine("pumpe")}

    def fingertest_anlegen(self):
        return {"id": self.kennung(), "zeit": self.zeit(self.u.jetzt), "wert": self.nah((10, 600))}

    def fingertest_loeschen(self):
        id = self.eine("fingertests")
        trifft = [e["id"] for e in self.p["eintraege"] if e["geloescht"] is None and e["vergleich"] == "da" and e["loop"]["fingertest_id"] == id]
        return {"id": id, "angekuendigt": {"vergleich_weg": trifft if self.r.random() < .95 else [self.kennung()]}}

    def ab(self, liste):
        r = self.r
        return self.p["test_beginn"] if r.random() < .15 else self.zeit(m.ms(r.choice(liste)["ab"]) if liste and r.random() < .5 else None)

    def wert_setzen(self):
        name = self.r.choice(m.Kern.WERTE if self.r.random() < .5 else ["Basalrate", "Maximale Basalrate"])
        l = [copy.deepcopy(x) for x in self.p["werte"] if x["name"] == name]
        zeilen, ab = (l[-1]["zeilen"] if self.r.random() < .5 else self.r.choice(l)["zeilen"] if self.r.random() < .3 else self.zeilen(name)), self.ab(l)
        try:      # was die Rückfrage ankündigt
            k = self.kerne[0]
            wann = k._ab(self.p, ab)
            wieder = [{"ab": x["ab"], "zeilen": x["zeilen"]} for x in m.neuer_stand(l, "zeilen", zeilen, wann, self.u.jetzt_text())[:-1]]
        except m.Abgelehnt:
            wieder = []
        if self.r.random() < .03:
            wieder = wieder[1:] if wieder else [{"ab": ab, "zeilen": zeilen}]
        return {"name": name, "ab": ab, "zeilen": zeilen, "angekuendigt": {"gilt_wieder": wieder}}

    def insulin_setzen(self):
        return {"name": self.r.choice(["NovoRapid", "Fiasp", self.p["insulin"][-1]["name"]]), "ab": self.ab(self.p["insulin"])}

    def pumpenuhr_setzen(self):
        r, iphone = self.r, self.u.versatz(self.u.jetzt)
        abstand = r.choice([iphone, self.p["pumpenuhr"][-1]["abstand"], iphone + 5 * r.randrange(-20, 21), iphone + 720, iphone - 721, r.choice(self.p["pumpenuhr"])["abstand"]])
        return {"abstand": abstand, "ab": None if r.random() < .4 else self.ab(self.p["pumpenuhr"]), "beantwortet": self.zeit(self.u.jetzt), "weg": r.choice(["einstellungen", "hinweis"])}

    def besonderer_tag(self):
        t = m.dt.date.fromisoformat(self.u.jetzt_text()[:10]) - m.dt.timedelta(days=self.r.randrange(-1, 8))
        return {"datum": t.isoformat(), "besonders": self.r.random() < .6}

    def umstand(self, beginn=None):
        if self.r.random() < .3:
            return None
        nahe = m.ms(beginn) + self.r.choice([4, 5, 6, 60]) * MIN if beginn else None
        return {"id": self.kennung(), "art": self.r.choice(ARTEN), "ende": None if self.r.random() < .5 else self.zeit(nahe)}

    def notiz_anlegen(self):
        zeit = self.zeit(self.u.jetzt if self.r.random() < .4 else None)
        return {"id": self.kennung(), "zeit": zeit, "seite": "Heute", "text": self.r.choice(["", "  ", "Laufen ", "Text\nzwei"]), "umstand": self.umstand(zeit)}

    def notiz_aendern(self):
        r, id = self.r, self.eine("notizen")
        n = next((n for n in self.p["notizen"] if n["id"] == id), None)
        u = n and next((u for u in self.p["umstaende"] if u["id"] == n["umstand"]), None)
        offen = {"text": n["text"] if r.random() < .97 else "anders", "art": u and u["art"], "beginn": n["zeit"], "ende": u and u["ende"]} if n else {"text": "", "art": None, "beginn": self.zeit(), "ende": None}
        neu = {}
        if r.random() < .5:
            neu["text"] = r.choice(["", "neu", offen["text"]])
        if r.random() < .4:
            neu["zeit"] = self.zeit(m.ms(offen["beginn"]))
        if "zeit" in neu or r.random() < .6 or not neu:
            neu["umstand"] = self.umstand(neu.get("zeit", offen["beginn"]))
            if neu["umstand"] and u and r.random() < .6:
                neu["umstand"]["art"] = u["art"]
                if r.random() < .3:
                    neu["umstand"]["ende"] = u["ende"]
        return {"id": id, "beim_oeffnen": offen, "neu": neu}

    def notiz_loeschen(self):
        return {"id": self.eine("notizen")}

    def hinweis_weg(self):
        return {"hinweis": self.r.choice(["aenderung_fehlt", "zucker_steigt"])}

    def kevin_bestaetigt(self):
        return {}

    def einrichtung_setzen(self):
        r, name = self.r, self.r.choice(m.Kern.WERTE)
        iphone = self.u.versatz(self.u.jetzt)
        return r.choice([{"schritt": r.randrange(1, 5)}, {"insulin": r.choice(["Fiasp", "Lyumjev", None])}, {"wert": {"name": name, "zeilen": self.zeilen(name)}}, {"wert": {"name": name, "zeilen": self.zeilen(name)}}, {"pumpenuhr": iphone + r.choice([0, 60, -720, 721])}])

    def einrichtung_fertig(self):
        return {}

    BUCHEN = {**{n: 6 for n in ("eintrag_anlegen", "eintrag_aendern", "pumpe_anlegen", "pumpe_beenden", "notiz_aendern", "wert_setzen")}, **{n: 3 for n in ("eintrag_abbrechen", "eintrag_loeschen", "bewerten", "pumpe_loeschen", "fingertest_anlegen", "fingertest_loeschen", "insulin_setzen", "pumpenuhr_setzen", "notiz_anlegen", "besonderer_tag")},
              **{n: 1 for n in ("notiz_loeschen", "hinweis_weg", "kevin_bestaetigt", "einrichtung_fertig")}}

    def buchen(self):
        r = self.r
        name = r.choices(list(self.BUCHEN), list(self.BUCHEN.values()))[0]
        if self.p["einrichtung"] and r.random() < .97:
            name = r.choice(["einrichtung_setzen"] * 9 + ["einrichtung_fertig"])
        elif self.p["einrichtung"]:
            name = "hinweis_weg"
        if r.random() < .03 and self.alte:
            return r.choice(self.alte[-5:])      # dieselbe Nummer noch einmal
        inhalt = getattr(self, name)()
        self.folge += r.choice([1, 1, 1, 2, 0, -3])
        jetzt = self.u.jetzt + (r.choice([-3 * MIN, 3 * MIN, 3 * MIN + 1, -3 * MIN - 1, -20 * STUNDE]) if r.random() < .04 else 0)
        d = {"bruecke": 1, "auftrag": name, "nummer": self.kennung(), "jetzt": m.zp(jetzt, self.u.versatz(self.u.jetzt)), "basis": self.p["stand"] - (r.random() < .02 and self.p["stand"] > 1),
             "danach": {"folge": max(0, self.folge), "inhalt": copy.deepcopy(EINGABE) if r.random() < .3 else None}, "inhalt": inhalt}
        if r.random() < .02:
            self.verdirb(d)
        self.alte.append(d)
        return d

    def verdirb(self, d):
        """Ein Feld weg, eines zu viel oder ein falscher Wert."""
        x = self.r.choice([d, d["inhalt"], d["inhalt"]])
        if x and self.r.random() < .4:
            x.pop(self.r.choice([k for k in x if k != "nummer"] or [None]), None)
        elif self.r.random() < .5:
            x[self.r.choice(["loop", "eingabe", "unbekannt"])] = 1
        elif x:
            x[self.r.choice([k for k in x if k not in ("nummer", "auftrag")] or ["x"])] = self.r.choice([None, "x", -1, 1e6, []])

    def neben(self):
        r = self.r
        name, inhalt = r.choice([
            ("laden", {"seite": "1"}), ("stand_holen", {"warum": "alt"}), ("gezeichnet", {"laufend": 3, "ok": r.random() < .8, "zeichen": 10}), ("fehler_melden", {"ort": "x", "text": "y"}), ("sensor_suchen", {}),
            ("teilen_abbrechen", {}), ("einstellungen_oeffnen", {}), ("foto_waehlen", {}), ("foto_entfernen", {}), ("aussehen_setzen", r.choice([{"design": "zitrone"}, {"modus": "hell"}, {"aussen": r.random() < .5}])),
            ("lieblingsessen_setzen", {"id": r.choice([self.kennung(), "00000001-7A52-4C0B-9A57-0D1E5B7C2A11"]), "name": "Brot", "gramm": self.nah((1, 250)), "tempo": "normal"}), ("lieblingsessen_loeschen", {"id": "00000001-7A52-4C0B-9A57-0D1E5B7C2A11"}),
            ("notizart_zeigen", {"art": r.choice(ARTEN[:8]), "zeigen": r.random() < .5}), ("sicherung_verwerfen", {"folge": max(0, self.folge), "warum": "feld"}), ("sichern", None), ("sichern", None), ("sichern", None)])
        if name == "sichern":
            self.folge += r.choice([1, 1, 2, 0, -1])
            i = None if r.random() < .3 else copy.deepcopy(EINGABE)
            if i:
                i["teile"] = [{"teil": t, "nummer": self.r.choice([self.kennung()] + [g["nummer"] for g in self.p["gebucht"]][-2:]), "id": self.r.choice([None, self.kennung()] + [e["id"] for e in self.p["eintraege"]][-2:])} for t in ("haupt", "pumpe")[:r.randrange(0, 3)]]
                i["bezug"] = self.bezug()
                i["blatt"] = r.choice(["zeit", "eintrag", i["blatt"]])
            inhalt = {"folge": max(0, self.folge), "inhalt": i}
        d = {"bruecke": 1, "auftrag": name, "nummer": self.kennung(), "jetzt": self.u.jetzt_text(), "inhalt": inhalt}
        if name == "laden" and r.random() < .3 and getattr(self, "geladen", None):
            d["nummer"] = self.geladen
        if name == "laden":
            self.geladen = d["nummer"]
        return d

    def bezug(self):
        r, p = self.r, self.p
        art = r.choice([None, "eintrag", "pumpe", "fingertest", "notiz", "wert", "insulin", "pumpenuhr"])
        beendet = [x["id"] for x in p["pumpe"] if x["ende_eingabe"] is not None]
        if beendet and r.random() < .3:      # kommt sonst zu selten vor, und dort hängt es vom Blatt ab (Entscheidung 29)
            return {"art": "pumpe", "id": r.choice(beendet), "beim_oeffnen": None}
        if art is None or p["einrichtung"]:
            return None
        liste = {"eintrag": "eintraege", "pumpe": "pumpe", "fingertest": "fingertests", "notiz": "notizen"}.get(art)
        if liste:
            id = self.eine(liste)
            if art == "eintrag":
                return {"art": art, "id": id, "beim_oeffnen": None if r.random() < .2 else self.offen(id)[0]}
            if art == "notiz":
                n = next((n for n in p["notizen"] if n["id"] == id), None)
                u = n and next((u for u in p["umstaende"] if u["id"] == n["umstand"]), None)
                return {"art": art, "id": id, "beim_oeffnen": {"text": n["text"], "art": u and u["art"], "beginn": n["zeit"], "ende": u and u["ende"]} if n else {"text": "", "art": None, "beginn": self.u.jetzt_text(), "ende": None}}
            return {"art": art, "id": id, "beim_oeffnen": None}
        name = r.choice(m.Kern.WERTE)
        zahl = len([w for w in p["werte"] if w["name"] == name]) if art == "wert" else len(p[art])
        return {"art": art, **({"name": name} if art == "wert" else {}), "beim_oeffnen": {"staende": zahl + (r.random() < .2)}}

    # ---- Ein Schritt

    def beide(self, was, *arg):
        self.verlauf.append((was, copy.deepcopy(arg), self.u.jetzt_text()))
        aus = [getattr(k, was)(*copy.deepcopy(arg)) for k in self.kerne]
        self.schreibe_mit(was, arg)
        return aus

    def schreibe_mit(self, was, arg):
        """Für `aufzeichnen`: was geschickt wurde und was dabei herauskam."""
        if not self.nur_modell:
            return
        k, u = self.kerne[0], self.u
        post = [n for n in (self.glatt(t) for t in self.post[0]) if not (n["zustand"] == "einrichtung" and n["anlass"] == "eigene")]
        self.post[0].clear()
        umgebung = {"jetzt": u.jetzt_text(), "zone": u.zone, "zucker": u.zucker, "uhr_falsch": u.uhr_falsch, "lagen": u.lagen, "sensor_da": bool(u.sensor_da), "suche_seit": None if u.suche_seit is None else u.zp(u.suche_seit)}
        self.mitschrift.append({"tu": was, "mit": list(arg), "u": umgebung, "post": [{"anlass": n["anlass"], "antwort": n["antwort"], "abdruck": m.abdruck("stand", n)} for n in post], "protokoll": m.abdruck("protokoll", k.p)})

    def schritt(self):
        r, u = self.r, self.u
        self.mitschrift = []
        u.jetzt += r.choice([0, 700, 5000, 61_000, 4 * MIN, r.randrange(0, 40 * MIN), r.randrange(0, 5 * STUNDE) if r.random() < .3 else 0])
        x = r.random()
        if x < .08:
            u.zucker = r.choice([{"zustand": "wert", "wert": r.randrange(40, 401), "pfeil": "→", "wort": r.choice(["stabil", "sinkt", ""])}, {"zustand": "tief"}, {"zustand": "hoch"}, {"zustand": "waermt"}, {"zustand": "alt", "letzter": {"art": "wert", "wert": 100, "zeit": u.jetzt_text()}}, {"zustand": "alt"}])
            u.sensor_da = r.random() < .8
            u.suche_seit = r.choice([None, u.jetzt - 5 * MIN, u.jetzt - 15 * MIN, u.jetzt - 15 * MIN - 1])
            u.uhr_falsch = r.random() < .1
            u.lagen = r.sample(["bluetooth_aus", "bluetooth_verboten", "laeuft_bald_ab", "zucker_steigt", "senden", "update", "mitteilungen_aus"], r.randrange(0, 3))
            self.beide("schicke", "eigene")
        elif x < .11:
            u.zone = r.choice(list(u.zonen))
            self.beide("kehre_zurueck") if r.random() < .5 else None
        elif x < .15:
            self.verlauf.append(("App-Start", u.jetzt_text()))
            self.starte()
            self.schreibe_mit("neu", ())
        elif x < .19:
            self.beide(r.choice(["minute", "kehre_zurueck"]))
        elif x < .27:
            self.beide("pruefe_fristen")
        elif x < .36 and self.kerne[0].rechnet_gerade():
            id, nr = self.kerne[0].rechnet_gerade()
            finger = [f["id"] for f in self.p["fingertests"]]
            e = {"art": "keine", "grund": r.choice(["alt", "unklar"]), "fehler": r.choice([None, "x"])} if r.random() < .2 else {
                "art": "zahl", "ie_genau": r.choice([0, .04, .05, .1499999999, 3.4137, r.uniform(0, 12)]), "begrenzt": r.random() < .1, "null_grund": r.choice([None, "tief", "bereich"]), "berechnet": u.jetzt_text(), "zucker": 122,
                "zucker_zeit": None, "insulin_aktiv": 1.3, "essen_aktiv": 18, "fingertest_id": r.choice(finger[-2:]) if finger and r.random() < .5 else None}
            if r.random() < .1:
                self.scheitere(1)
            self.beide("zahl_eintragen", {"id": id, "rechnung": nr, "ergebnis": e})
        elif x < .38 and not self.p["einrichtung"]:
            self.beide("gesendet", r.choice(["AirDrop", "Nachrichten"]), r.random() < .5)
        elif x < .55:
            d = self.neben()
            self.beide("empfange", text(d))
            if d["auftrag"] == "sichern" and d["inhalt"]["inhalt"] and r.random() < .5:      # Die Seite lädt neu, gerade als etwas offen war
                self.vergleiche()
                self.geladen = self.kennung()
                self.beide("empfange", text({**d, "auftrag": "laden", "nummer": self.geladen, "inhalt": {"seite": "1"}}))
        else:
            if r.random() < .04:
                self.scheitere(r.choice([1, 1, 2]))
            d = self.buchen()
            self.beide("empfange", text(d))
            antwort = self.mitschrift[-1]["post"][0]["antwort"] if self.nur_modell and self.mitschrift[-1]["post"] else next((json.loads(t)["antwort"] for t in self.post[0] if json.loads(t)["antwort"]), None)
            self.zaehler[d.get("auftrag") if isinstance(d.get("auftrag"), str) else "?", (antwort or {}).get("grund") or ("schon" if antwort and antwort["schon_gebucht"] else "gebucht" if antwort and antwort["geschrieben"] else "nichts")] += 1
            if antwort and antwort["grund"] == "ankuendigung" and d["auftrag"] == "eintrag_aendern":      # jetzt mit der richtigen Rückfrage
                self.vergleiche()
                d = {**d, "nummer": self.kennung(), "inhalt": {**d["inhalt"], "angekuendigt": {"vergleich_weg": not d["inhalt"]["angekuendigt"]["vergleich_weg"]}}}
                self.beide("empfange", text(d))
                self.zaehler["eintrag_aendern", "zweiter Versuch"] += 1
        for q in self.platten:
            q.scheitert = {}
        self.vergleiche()

    def scheitere(self, mal):
        if self.nur_modell:
            return      # Gescheitertes Schreiben spielen die Tests in Swift selbst, dort an jeder einzelnen Stelle
        self.verlauf.append(("Platte scheitert", mal))
        for q in self.platten:
            q.scheitert = {"protokoll.json": mal}

    # ---- Vergleich

    @staticmethod
    def glatt(text):
        d = json.loads(text)
        if d["antwort"] and d["antwort"]["auftrag"] in ("None", "?"):
            d["antwort"]["auftrag"] = "?"      # Der Auftrag hatte keinen Namen
        d.pop("laufend")      # Das Modell schickt in der Einrichtung mehr, siehe unten
        for z in d["uhr"]["zonen"]:
            z["abstaende"][0].pop("ab")      # Das Modell nennt den Beginn des Abstands, der Kern den Anfang des Fensters. Gebraucht wird davor nichts
        return d

    def vergleiche(self):
        if self.nur_modell:
            return
        links, rechts = [[self.glatt(t) for t in p] for p in self.post]
        # In der Einrichtung gibt es keine Dosis und kein „Wirkt noch“. Das Modell gleicht trotzdem ab und schickt danach einen Stand, in dem nichts neu ist.
        links = [n for n in links if not (n["zustand"] == "einrichtung" and n["anlass"] == "eigene")]
        rechts = [n for n in rechts if not (n["zustand"] == "einrichtung" and n["anlass"] == "eigene")]
        for p in self.post:
            p.clear()
        for x, y in zip(links, rechts):      # Sind zwei Felder falsch, nennt das Modell das erste im Auftrag, der Kern das erste seiner Liste
            if x["antwort"] and y["antwort"] and x["antwort"]["grund"] == y["antwort"]["grund"] == "passt_nicht" and {str(x["antwort"]["was"])[:4], str(y["antwort"]["was"])[:4]} == {"neu."}:
                y["antwort"]["was"] = x["antwort"]["was"]
        self.gleich("Nachrichten", links, rechts)
        k, s = self.kerne
        if k.p and s.p:      # Scheitert das Schreiben, merkt sich der Kern trotzdem, wann das iPhone die Zone wechselte. Das Modell nimmt dann die Zeit des Schreibens
            assert all(m.ms(y["ab"]) <= m.ms(x["ab"]) for x, y in zip(k.p["zeitzonen"], s.p["zeitzonen"])), "Die Zeitzone gilt zu spät"
        ohne_ab = lambda p: p and {**p, "zeitzonen": [z["zone"] for z in p["zeitzonen"]]}
        self.gleich("Protokoll", ohne_ab(k.p), ohne_ab(s.p))
        self.gleich("Loops Werte", k.loop_werte, s.loop_werte)
        self.gleich("Rechnungen", list(k.rechnungen), list(s.rechnungen))
        self.gleich("eigenes.json", *[json.loads(p.dateien["eigenes.json"]) if "eigenes.json" in p.dateien else Modell_ab_werk for p in self.platten])      # der Kern schreibt nicht, wenn sich nichts ändert
        for name in ("sicherung.json", "gesendet.json", "start.json"):
            self.gleich(name, *[json.loads(p.dateien[name]) if name in p.dateien else None for p in self.platten])
        if not s.rechnungen and s.soll:
            self.gleich("Loops Speicher", s.loop, s._soll())

    def gleich(self, was, links, rechts):
        stelle = unterschied(links, rechts)
        if stelle:
            raise AssertionError(f"{was}{stelle}")


def unterschied(a, b, ort=""):
    if isinstance(a, dict) and isinstance(b, dict):
        for k in sorted({*a, *b}):
            if k not in a or k not in b:
                return f"{ort}.{k}: nur beim {'Modell' if k in a else 'Kern'}, {str(a.get(k, b.get(k)))[:200]}"
            f = unterschied(a[k], b[k], f"{ort}.{k}")
            if f:
                return f
        return None
    if isinstance(a, list) and isinstance(b, list):
        for i, (x, y) in enumerate(zip(a, b)):
            f = unterschied(x, y, f"{ort}[{i}]")
            if f:
                return f
        return None if len(a) == len(b) else f"{ort}: Modell {len(a)}, Kern {len(b)}: {str((a, b)[len(b) > len(a)][min(len(a), len(b))])[:300]}"
    if isinstance(a, bool) != isinstance(b, bool) or a != b:
        return f"{ort}: Modell {a!r}, Kern {b!r}"
    return None


def aufzeichnen(folgen=len(LAGEN) * 2, schritte=36):
    """Je Schritt der Befehl, die Umgebung und was das Modell daraus macht: jede Nachricht und das Protokoll als Abdruck, die Antwort im Klartext."""
    aus = []
    for saat in range(folgen):
        z = Zufall(random.Random(7000 + saat), LAGEN[saat % len(LAGEN)], nur_modell=True)
        m.GEPRUEFT.clear()
        z.post[0].clear()
        folge = []
        for _ in range(schritte):
            z.schritt()
            folge += z.mitschrift
        aus.append({"lage": z.name, "saat": 7000 + saat, "schritte": folge})
    ziel = os.path.join(an.HIER, "Tests", "KernTests", "Folgen")
    os.makedirs(ziel, exist_ok=True)
    with open(os.path.join(ziel, "folgen.json"), "w", encoding="utf-8", newline="\n") as f:
        f.write("[\n" + ",\n".join(json.dumps(glatt(x), ensure_ascii=False, separators=(",", ":")) for x in aus) + "\n]\n")
    print(f"{len(aus)} Folgen, {sum(len(x['schritte']) for x in aus)} Schritte")


def main():
    if sys.argv[1:] == ["aufzeichnen"]:
        return aufzeichnen()
    zahlen = [int(x) for x in sys.argv[1:] if x.isdigit()] + [1, 20, 150][len([x for x in sys.argv[1:] if x.isdigit()]):]
    von, bis, schritte = zahlen[:3]
    fehler, alles = 0, collections.Counter()
    for saat in range(von, bis + 1):
        r = random.Random(saat)
        z = Zufall(r, LAGEN[saat % len(LAGEN)])
        m.GEPRUEFT.clear()
        for i in range(schritte):
            try:
                z.schritt()
            except AssertionError as x:
                fehler += 1
                print(f"FEHLER Saat {saat} ({z.name}), Schritt {i}: {x}\n   zuletzt: {json.dumps(z.verlauf[-2:], ensure_ascii=False)[:1500]}")
                break
        alles += z.zaehler
    if "-v" in sys.argv:
        for (name, grund), n in sorted(alles.items()):
            print(f"  {name:22} {grund:16} {n}")
    gebucht = sum(n for (_, g), n in alles.items() if g == "gebucht")
    print(f"{bis - von + 1} Zufallsfolgen, {sum(alles.values())} Aufträge, davon {gebucht} gebucht: {'überall dasselbe' if not fehler else f'{fehler} Unterschiede'}")
    return 1 if fehler else 0


if __name__ == "__main__":
    sys.exit(main())
