"""Lässt den echten Kern hinter dem Modell der Seite laufen und vergleicht ihn mit dem Modell des Kerns.

Aufruf in Ubuntu, im Ordner kern:
  taskset -c 0-3 nice -n 19 python3 -B -X utf8 anschluss.py bauen
  ... anschluss.py ablaeufe [--teil=1/8] [--doppelt]      die 67 Abläufe aus ablaeufe.py, mit Störungen an jeder Stelle
  ... anschluss.py warteschlangen [von] [bis]              Zufall mit Warteschlangen in beide Richtungen
  ... anschluss.py beispiele                               pruefen.py mit dem echten Kern
  ... anschluss.py zufall [von] [bis] [Schritte]           dieselben Aufträge an Kern und Modell, danach dasselbe Protokoll und derselbe Stand

`SwiftKern` hat dieselben Namen wie `Kern` in modell_kern.py. Die Platte bleibt in Python, der Kern fragt bei jedem Zugriff nach.
So kann die App vor jedem einzelnen Zugriff enden, nicht nur an den Stellen, die das Modell kennt.
"""
import copy
import json
import os
import random
import subprocess
import sys

sys.dont_write_bytecode = True
HIER = os.path.dirname(os.path.abspath(__file__))
BEISPIELE = os.path.join(HIER, "..", "beispiele")
BAU = "/root/kern-bau/anschluss"
sys.path.insert(0, BEISPIELE)
import modell_kern as m  # noqa: E402

GESPERRT, FEHLER, GIBT_ES, FEHLT = 1, 5, 17, 2
Modellkern = m.Kern      # `m.Kern` wird unten durch den echten ersetzt


def baue():
    os.makedirs(BAU, exist_ok=True)
    quellen = sorted(os.path.join(w, d) for w, _, ds in os.walk(os.path.join(HIER, "Sources")) for d in ds if d.endswith(".swift"))
    subprocess.run(["swiftc", "-swift-version", "5", "-O", "-wmo", "-j", "2", "-suppress-warnings", *quellen, os.path.join(HIER, "anschluss", "main.swift"), "-o", os.path.join(BAU, "kern")], check=True)


class Rohr:
    """Ein laufendes Programm für alle Kerne nacheinander. Zu starten braucht es nur einmal."""
    lauf = None

    @classmethod
    def hol(cls):
        if cls.lauf is None or cls.lauf.poll() is not None:
            cls.lauf = subprocess.Popen([os.path.join(BAU, "kern")], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, encoding="utf-8")
        return cls.lauf

    @classmethod
    def sage(cls, d):
        p = cls.hol()
        p.stdin.write(json.dumps(d, ensure_ascii=False) + "\n")
        p.stdin.flush()

    @classmethod
    def hoer(cls):
        zeile = cls.hol().stdout.readline()
        if not zeile:
            raise SystemExit(f"Der Kern ist abgestürzt, Ende mit {cls.lauf.wait()}")
        return json.loads(zeile)


class SwiftKern:
    WERTE, LAGEN = m.Kern.WERTE, m.Kern.LAGEN

    def __init__(self, platte, umgebung, an_seite=lambda text: None, punkt=lambda name: None):
        self.platte, self.u, self.an_seite, self.punkt = platte, umgebung, an_seite, punkt
        self.huelle = lambda name: None
        self.p, self.unlesbar, self.laufend, self.rechnungen, self.startzeilen = None, True, 0, {}, []
        self.langsam, self.loop, self.loop_werte, self.soll, self.rechnung = False, None, None, None, None
        self.eingabe, self.wuensche, self.verlauf = None, [], []
        self.laeuft = None
        self.tot = self.beschaeftigt = False
        self.puffer, self.gerade = [], None
        if not hasattr(platte, "roh"):
            platte.roh = {}
        self._tu("neu")

    # ---- Befehle

    def _u(self):
        u = self.u
        return {"jetzt": u.jetzt_text(), "zone": u.zone, "zucker": u.zucker, "uhr_falsch": u.uhr_falsch, "sensor_da": bool(u.sensor_da), "lagen": u.lagen,
                "suche_seit": None if u.suche_seit is None else u.zp(u.suche_seit)}

    def _tu(self, was, **mehr):
        """Ein Befehl nach dem anderen. Was mitten in einem kommt, zum Beispiel ein `sichern` als Antwort auf den Stand, stellt sich hinten an."""
        if self.tot:
            raise m.AppEnde
        if self.beschaeftigt:
            self.puffer.append((was, mehr))
            return None
        self.beschaeftigt, ergebnis, spaeter = True, None, []
        try:
            ergebnis = self._einer(was, mehr, spaeter)
            while self.puffer and not self.tot:
                w, x = self.puffer.pop(0)
                self._einer(w, x, spaeter)
        finally:
            self.beschaeftigt = False
        if spaeter:
            raise spaeter[0]
        return ergebnis

    def _einer(self, was, mehr, spaeter):
        self.befehl = was
        Rohr.sage({"tu": was, "u": self._u(), **mehr})
        while True:
            d = Rohr.hoer()
            if "fertig" in d:
                break
            try:
                antwort = self._rueckruf(d)
            except m.AppEnde as x:
                self.tot, self.puffer = True, []
                antwort = {"ende": True}
                spaeter.insert(0, x)      # das Ende der App geht vor
            except BaseException as x:      # noqa: B036  Die Seite ist weg oder ein Test ist rot. Der Kern merkt davon nichts und macht fertig
                antwort = {"weiter": True}
                spaeter.append(x)
            Rohr.sage(antwort)
        if not self.tot:
            self._merke(d)
        return d["fertig"]

    def _merke(self, d):
        if "laufend" in d:
            self.laufend, self.p, self.unlesbar = d["laufend"], d.get("p"), "p" not in d
            self.rechnungen, self.eingabe = {id: int(n) for id, n in d["rechnungen"]}, d.get("eingabe")
            gerade = d["rechnet"]
            self.rechnung = gerade and (gerade, self.rechnungen[gerade])
            if self.rechnung:
                self.laeuft = {"was": "rechnung", "id": gerade}
            elif self.laeuft and self.laeuft["was"] == "rechnung":
                self.laeuft = None

    # ---- Was der Kern unterwegs will

    def _rueckruf(self, d):
        if "platte" in d:
            return self._platte(d)
        if "seite" in d:
            n = json.loads(d["seite"])
            if n["antwort"]:
                self._punkt("vor der Antwort")      # nur hier rechnen die Abläufe damit, dass sie verloren geht
            self._merke(d)
            f = m.pruefe_stand(n)
            if f:
                raise AssertionError(f"Der Kern schickt einen falschen Stand: {f}")
            self.gerade = n
            try:
                n = self.stand(n["anlass"], n["antwort"], n["ereignis"])
            finally:
                self.gerade = None
            self.an_seite(json.dumps(n, ensure_ascii=False))
        elif "loop" in d:
            self._punkt("Loop: " + d["loop"])
            return self._loop(d)
        elif "zeile" in d:
            self.startzeilen.append(d["zeile"])
        elif "wunsch" in d:
            self.wuensche.append(d["wunsch"])
            if d["wunsch"] == "einstellungenOeffnen":
                self.huelle("einstellungen_oeffnen")
        return {"weiter": True}

    def _punkt(self, name):
        """Hier kann etwas dazwischenkommen. Nicht, während er sich „gesendet“ merkt: Endet die App da, gilt es als nicht gesendet, und die Testperson im Modell sendet nie ein zweites Mal."""
        if self.befehl != "gesendet":
            self.punkt(name)

    def _platte(self, d):
        p, name = self.platte, d.get("name")
        self._punkt(f"vor {d['platte']} {name}")
        if d["platte"] == "lies":
            if name not in p.dateien:
                return {"inhalt": None}
            if name in p.gesperrt:
                return {"fehler": GESPERRT}
            text, (gezeigt, roh) = p.dateien[name], p.roh.get(name, (None, None))
            return {"inhalt": roh if text == gezeigt else text}
        if d["platte"] == "schreibe":
            self._lege(name, d["inhalt"])
        elif d["platte"] == "ersetze":
            if p.scheitert.get(name, 0) > 0:
                p.scheitert[name] -= 1
                return {"fehler": FEHLER}
            if d["quelle"] not in p.dateien:
                return {"fehler": FEHLT}
            self._verschiebe(d["quelle"], name)
            if p.meldet_falsch.get(name, 0) > 0:
                p.meldet_falsch[name] -= 1
                return {"fehler": FEHLER}
        elif d["platte"] == "benenne_um":
            if d["neu"] in p.dateien:
                return {"fehler": GIBT_ES}
            self._verschiebe(name, d["neu"])
        elif d["platte"] == "entferne":
            p.dateien.pop(name, None)
        return {"weiter": True}

    def _lege(self, name, roh):
        """In `dateien` steht `format` vorne wie beim Modell, denn die Tests sehen dort nach. Der Kern bekommt seinen eigenen Text zurück."""
        try:
            x = json.loads(roh)
            gezeigt = json.dumps({**({"format": x["format"]} if "format" in x else {}), **x}, ensure_ascii=False)
        except ValueError:
            gezeigt = roh
        self.platte.dateien[name], self.platte.roh[name] = gezeigt, (gezeigt, roh)

    def _verschiebe(self, alt, neu):
        for d in (self.platte.dateien, self.platte.roh):
            if alt in d:
                d[neu] = d.pop(alt)

    def _loop(self, d):
        self.verlauf.append(d["loop"])
        if d["loop"] == "werte":
            self.loop_werte = {"werte": d["werte"], "insulin": d["insulin"], "abstand": int(d["abstand"])}
            return {"weiter": True}
        self.soll = {k: d[k] for k in ("ab", "dosen", "essen", "laufende_rate")}
        if d["loop"] == "rechne":
            self.loop = self._aus_soll(d)
            return {"weiter": True}
        if self.langsam:
            self.laeuft, self.kommt = {"was": "abgleich"}, self._aus_soll(d)
            return {"sofort": False}
        self.loop = self._aus_soll(d)
        return {"sofort": True}

    # ---- Loops Speicher, wie das Modell ihn darstellt

    def _aus_soll(self, d):
        je = {}
        for x in d["dosen"]:
            if x["art"] == "bolus":
                e = je.setdefault(x["kennung"][5:41], [0, None])
                e[0] = m.rund2(e[0] + x["menge"])
        for x in d["essen"]:
            je.setdefault(x["kennung"][5:41], [0, None])[1] = int(x["gramm"])
        return sorted((id, dosis or None, gramm) for id, (dosis, gramm) in je.items())

    def _soll(self):
        """Was nach dem Protokoll in Loops Speicher gehört, so weit der letzte Abgleich zurücksah."""
        ab = m.ms(self.soll["ab"]) if self.soll else 0

        aus = []
        for e in self.p["eintraege"]:
            if e["geloescht"] is not None or e["id"] in self.rechnungen:
                continue
            v, beginn, dosis = e["verzoegert"], m.ms(e["zeit"]), 0
            if e["dosis"]:
                spaeter = v["spaeter"] if v else 0
                ende = m.ms(v["abgebrochen"]) if v and v["abgebrochen"] else beginn + round(v["dauer_h"] * m.STUNDE) if v else beginn
                dosis = (e["dosis"] - spaeter if beginn >= ab else 0) + (spaeter if ende >= ab else 0)
            gramm = e["gramm"] if e["essen_zeit"] and m.ms(e["essen_zeit"]) >= ab else None
            if m.rund2(dosis) or gramm:
                aus.append((e["id"], m.rund2(dosis) or None, gramm))
        return sorted(aus)

    def _geltende_werte(self):
        return Modellkern._geltende_werte(self)

    def _uhr_neu(self):
        return Modellkern._uhr_neu(self)

    # ---- Dieselben Namen wie beim Modell

    def _buche(self, a):
        """Nur da, damit ein Ablauf es ersetzen kann."""

    def empfange(self, text):
        if '"basis"' in text:
            try:
                self._buche(json.loads(text))
            except m.Abgelehnt as x:
                assert (x.grund, x.was) == ("veraltet", "zeitzone")
                d = json.loads(text)
                d["jetzt"] = d["jetzt"][:23] + "+05:30"      # damit sagt der echte Kern wirklich „veraltet“
                text = json.dumps(d)
        self._tu("empfange", text=text)

    def kehre_zurueck(self):
        self._tu("rueckkehr")

    def minute(self):
        self._tu("minute")

    def schicke(self, anlass, antwort=None, ereignis=None):
        assert anlass in ("eigene", "ereignis")
        self._tu(anlass, **({"ereignis": ereignis} if ereignis else {}))

    def gesendet(self, mit, aus_ende):
        self._tu("gesendet", mit=mit, aus_ende=aus_ende)

    def pruefe_fristen(self):
        self._tu("fristen")

    def pruefe_zeitzone(self):
        self._tu("zeitzone")

    def arbeite(self):
        """Der echte Kern macht von selbst weiter."""

    def abgleich_fertig(self):
        self.loop, self.laeuft = self.kommt, None
        self._tu("abgleich_fertig")

    def rechnet_gerade(self):
        return self.rechnung

    def zahl_eintragen(self, x):
        return self._tu("zahl", id=x["id"], rechnung=x["rechnung"], ergebnis=x["ergebnis"])

    def stand(self, anlass, antwort=None, ereignis=None):
        return self.gerade if self.gerade else self._tu("stand")

    def _wirkt(self):
        return self.stand("minute")["wirkt"]

    def _sicherung(self):
        return self.eingabe or {"folge": 0, "inhalt": None}

    def _schreibe(self, neu):
        return self._tu("fremdes", p=neu)


# ---------------------------------------------------------------- Läufe

NUR_MODELL = ("pruefe_verstellen", "pruefe_waechter", "pruefe_fristen", "pruefe_fruehere_staende")      # greifen ins Innere des Modells, der Kern hat dafür eigene Tests


def ablaeufe(argumente):
    import ablaeufe as a
    m.Kern = SwiftKern
    for name in NUR_MODELL:
        setattr(a, name, lambda: None)
    sys.argv = ["ablaeufe.py", *argumente]
    return a.main()


def verstellen(zahl=3000):
    """Wie `pruefe_verstellen`: Kern und Seite nehmen für dieselbe Zeit dieselbe Zeitzone und kommen beim Verstellen gleich heraus."""
    import ablaeufe as a
    import modell_seite as ms_
    z, zonen = random.Random(5), a.lage("reise")["umgebung"]["zonen"]
    u = m.Umgebung("2027-03-29T12:00:00.000+02:00", "Europe/Zurich", zonen)
    k = SwiftKern(m.Platte({"protokoll.json": json.dumps(a.lage("reise")["protokoll"])}), u)
    for _ in range(zahl):
        reihe = z.sample(list(zonen), z.randrange(1, 4))
        s = ms_.Seite(None)
        s.W = {"uhr": {"zonen": [{"zone": n, "abstaende": [{"ab": m.zp(a_, v), "abstand": v} for a_, v in u.zonen[n]]} for n in reihe]}}
        t = m.ms("2027-03-27T00:00:00.000+01:00") + z.randrange(0, 60 * m.STUNDE)
        text, d = m.zp(t, u.versatz(t, z.choice(reihe))), 5 * z.randrange(-300, 300)
        u.zone = reihe[0]
        kern, seite = k._tu("zone", zeit=text, minuten=d, zonen=reihe), s.verstelle(text, d, s.zone_von(text))
        assert kern[:16] == seite[:16] and kern[23:] == seite[23:], (reihe, text, d, kern, seite)
    return zahl


def beispiele(_):
    import pruefen
    m.Kern = SwiftKern
    liste, schlecht = pruefen.lies("liste.json"), 0
    for b in liste:
        try:
            f = pruefen.pruefe_beispiel(b, False)
        except AssertionError as x:
            f = f"{type(x).__name__} {x}"
        if f:
            schlecht += 1
            print("FEHLER", b["datei"], f)
    print(f"{len(liste)} Beispiele, {schlecht} Fehler")
    return schlecht


def warteschlangen(argumente):
    import warteschlangen as w
    m.Kern = SwiftKern
    sys.argv = ["warteschlangen.py", *argumente]
    return w.main() if hasattr(w, "main") else None


if __name__ == "__main__":
    was, rest = sys.argv[1], sys.argv[2:]
    if was == "bauen":
        baue()
        sys.exit()
    if was == "verstellen":
        print(verstellen(), "mal verstellt, Kern und Seite gleich")
        sys.exit()
    sys.exit({"ablaeufe": ablaeufe, "beispiele": beispiele, "warteschlangen": warteschlangen}[was](rest))
