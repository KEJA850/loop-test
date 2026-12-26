"""Statt der App: ein Kern für die echte Seite am PC. Liest Befehle zeilenweise als JSON und antwortet je Befehl mit einer Zeile.

Dahinter steckt das Modell aus bau/beispiele, mit `--swift` der echte Kern (`SwiftKern` aus bau/kern/anschluss.py, nur in Ubuntu). LIESMICH.md in diesem Ordner.
"""
import copy
import json
import os
import sys

ORDNER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "beispiele")
sys.path.insert(0, ORDNER)
sys.dont_write_bytecode = True
import modell_kern as m      # noqa: E402
Modell = m.Kern

SWIFT = "--swift" in sys.argv
if SWIFT:
    sys.path.insert(0, os.path.join(ORDNER, "..", "kern"))
    import anschluss      # noqa: E402
    for wort in sys.argv:
        if wort.startswith("--bau="):      # eigener Ordner fürs gebaute Programm, damit niemand dem Swift-Helfer seines überschreibt
            anschluss.BAU = wort[len("--bau="):]
    if "--bauen" in sys.argv:
        anschluss.baue()
        sys.exit()
Grundkern = anschluss.SwiftKern if SWIFT else m.Kern

KERNELFEHLER = (AssertionError, KeyError, TypeError, ValueError, StopIteration, IndexError)


class PCKern(Grundkern):
    """Der Kern in der Welt der Vorlage am PC: Zucker, Kurve und „Wirkt noch“ sind dort gespielt. Alles, was sie eingibt, rechnet weiter das Modell."""

    zusatz = None

    def stand(self, anlass, antwort=None, ereignis=None):
        n = super().stand(anlass, antwort, ereignis)
        x = self.zusatz
        if not x or n["zustand"] != "bereit":
            return n
        n["zucker"], n["kurve"] = x["zucker"], x["kurve"]
        n["sensor"] = {"verbunden": x["sensor"], "suche": False, "nicht_gefunden": False, "erster_wert_gegen": x["erster"]}
        n["app"]["laeuft_ab"] = x["laeuft_ab"]
        n["daten"].update(tage_im_test=x["tage"], zuckerwerte=x["zuckerwerte"])
        neu = [e for e in self.p["eintraege"] if e["geloescht"] is None and int(e["eingabe"][0:4]) and e["id"] not in x["alt"] and m.minute(m.ms(e["zeit"])) > m.minute(self.u.jetzt) - 240]
        if "zucker_steigt" in n["lagen"] and any(e["gramm"] or e["dosis"] for e in self.p["eintraege"] if e["geloescht"] is None and e["id"] not in x["alt"]):
            n["lagen"].remove("zucker_steigt")
        n["lagen"] = [l for l in [*self.LAGEN, "lernt"] if l in (x if l == "senden" else n)["lagen"]]      # „Bitte Daten senden“ bestimmt am PC die gespielte Lage, nicht der Kern
        n["hinweis"] = next((l for l in self.LAGEN if l in n["lagen"]), None)
        if n["wirkt"] and x["wirkt"]:
            insulin, essen = 2.1 + sum(e["dosis"] or 0 for e in neu), 18 + sum(e["gramm"] or 0 for e in neu)
            n["wirkt"].update(insulin=insulin, essen=essen, insulin_kurve=[insulin * max(0, 1 - i / 4 / 6) ** 2 for i in range(25)], essen_kurve=[essen * max(0, 1 - i / 4 / 3) for i in range(25)])
        elif x["wirkt_fest"] and n["wirkt"]:
            n["wirkt"].update(x["wirkt_fest"])
        else:
            n["wirkt"] = None
        return n


class Welt:
    def __init__(self):
        self.kern = self.u = self.platte = None
        self.post = []
        self.huelle = []

    def neu(self, lage=None, leer=False, umgebung=None, protokoll=None, eigenes=None, zusatz=None):
        l = json.load(open(os.path.join(ORDNER, "lage", f"{lage or 'normal'}.json"), encoding="utf-8"))
        u = {**l["umgebung"], **(umgebung or {})}
        p = protokoll or l["protokoll"]
        self.u = m.umgebung_aus(u)
        self.platte = m.Platte({} if leer else {"protokoll.json": json.dumps(p)})
        if eigenes:
            self.platte.dateien["eigenes.json"] = json.dumps(eigenes)
        self.zusatz = zusatz
        self.starte()
        if self.kern.unlesbar and protokoll:
            raise ValueError(f"Protokoll passt nicht: {m.schema_fehler({'$ref': '#/$defs/protokoll'}, p)}")
        if zusatz and (zusatz["geteilt"] or zusatz["ende"]):
            self.schon_gesendet(zusatz)

    def schon_gesendet(self, x):
        """Die Datei, die sie zuletzt gesendet hat: alles von jetzt, ohne die Notizen, die noch neu sind."""
        inhalt = Modell._dateistand(self.kern)      # braucht nur das Protokoll, geht darum auch mit dem Kern aus Swift
        ende = {"um": x["geteilt"] or self.u.jetzt_text(), "abdruck": m.abdruck("datei", inhalt), "bestaetigt": x["ende"] == 2} if x["ende"] else None
        inhalt["notizen"] = [{**n, "text": n["text"] + " (früher)"} if n["id"] in x["notizen_frueher"] else n for n in inhalt["notizen"] if n["id"] not in x["notizen_neu"]]
        self.platte.dateien["gesendet.json"] = json.dumps({"format": 1, "zuletzt": x["geteilt"] and {"um": x["geteilt"], "inhalt": inhalt}, "ende": ende})
        self.starte()      # der Kern aus Swift liest sie beim Start

    def starte(self):
        """App-Start mit dem, was auf der Platte liegt."""
        self.post = []
        PCKern.zusatz = getattr(self, "zusatz", None)
        self.kern = PCKern(self.platte, self.u, self.post.append)
        self.kern.huelle = self.huelle.append

    def befehl(self, b):
        tu = b["tu"]
        if tu == "neu":
            self.neu(**{k: v for k, v in b.items() if k != "tu"})
        elif tu == "neustart":
            self.starte()
        elif tu == "empfange":
            self.kern.empfange(b["text"])
            a = json.loads(b["text"])
            if a["auftrag"] == "hinweis_weg" and a["inhalt"]["hinweis"] in self.u.lagen:
                self.u.lagen.remove(a["inhalt"]["hinweis"])      # merkt sich in der App die Hülle (T23)
                self.kern.schicke("eigene")
        elif tu == "zeit":
            self.u.jetzt = b["ms"]
            self.kern.pruefe_fristen()
        elif tu == "zone":
            self.u.zone = b["zone"]
        elif tu == "minute":
            self.kern.minute()
        elif tu == "rueckkehr":
            self.kern.kehre_zurueck()
        elif tu == "schicke":
            self.kern.schicke(b["anlass"], ereignis=b.get("ereignis"))
        elif tu == "zucker":
            self.u.zucker = b["zucker"]
            self.kern.schicke("eigene" if SWIFT else "zucker")
        elif tu == "umgebung":
            for k, v in b["werte"].items():
                setattr(self.u, k, v)
        elif tu == "scheitert":
            self.platte.scheitert[b["datei"]] = b["mal"]
        elif tu == "gesperrt":
            self.platte.gesperrt = set(b["dateien"])
        elif tu == "loop":      # Loop ist fertig mit der Rechnung, die gerade läuft
            r = self.kern.rechnet_gerade()
            if r:
                self.kern.zahl_eintragen({"id": r[0], "rechnung": r[1], "ergebnis": b.get("ergebnis") or {
                    "art": "zahl", "ie_genau": b["ie"], "begrenzt": b.get("begrenzt", False), "null_grund": b.get("null_grund"), "berechnet": self.u.jetzt_text(), "zucker": 122, "zucker_zeit": self.u.zp(self.u.jetzt - 2 * m.MIN),
                    "insulin_aktiv": 0, "essen_aktiv": 0, "fingertest_id": b.get("fingertest_id")}})
            return {"lief": bool(r)}
        elif tu == "gesendet":
            self.kern.gesendet(b["mit"], b["aus_ende"])
        elif tu == "platte":
            return {"protokoll": self.platte.lies("protokoll.json"), "sicherung": self.platte.lies("sicherung.json"), "eigenes": self.platte.lies("eigenes.json"), "dateien": sorted(self.platte.dateien), "start": self.platte.lies("start.json")}
        elif tu == "startzeilen":
            return {"zeilen": self.kern.startzeilen}
        elif tu != "nichts":
            raise ValueError(tu)
        return {}


welt = Welt()
for zeile in sys.stdin:
    try:
        antwort = welt.befehl(json.loads(zeile))
    except KERNELFEHLER as fehler:
        antwort = {"fehler": f"{type(fehler).__name__}: {fehler}"}
    # Alles, was der Kern dabei an die Seite schickt, in seiner Reihenfolge
    antwort["an_seite"], antwort["huelle"] = copy.copy(welt.post), copy.copy(welt.huelle)
    welt.post.clear()
    welt.huelle.clear()
    print(json.dumps(antwort, ensure_ascii=False), flush=True)
