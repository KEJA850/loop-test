"""Spielt Abläufe durch und beendet dabei an jeder Stelle die App, wirft die Seite weg oder verschluckt die Antwort.

Aufruf: python -B -X utf8 ablaeufe.py [--tabelle] [--doppelt] [--teil=1/4]
Hier kommt jede Antwort sofort. Verspätete, doppelte und verlorene Nachrichten spielt warteschlangen.py.
--doppelt stört zweimal kurz hintereinander, dafür mit --teil in Stücken laufen lassen.
Nach jeder Störung macht die Nutzerin mit dem weiter, was gerade auf dem Bildschirm steht. Am Ende muss alles genau einmal dastehen.
"""
import collections
import copy
import json
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0] if "/" in __file__.replace("\\", "/") else ".")
import modell_kern as m  # noqa: E402
import modell_seite as ms_  # noqa: E402
from modell_seite import Seite, SeiteWeg, kennung  # noqa: E402

T = "2027-02-03T{}+01:00"


def lage(name="normal"):
    return json.load(open(f"{m.ORDNER}/lage/{name}.json", encoding="utf-8"))


class Welt:
    def __init__(self, stoerung=None, stelle=0, name="normal", nochmal=0):
        l = lage(name)
        u = l["umgebung"]
        self.platte = m.Platte({"protokoll.json": json.dumps(l["protokoll"]), "sicherung.json": json.dumps({"format": 1, "folge": 118, "inhalt": None})})
        self.u = m.umgebung_aus(u)
        self.darf_falsch_sein, self.haengt, self.gezeichnet, self.neu_gebaut = False, False, 0, 0
        self.stau, self.aufgehoben, self.einstellungen, self.laden_verloren = None, [], 0, 0
        self.stoerung, self.stelle, self.zaehler, self.wo, self.nochmal = stoerung, stelle, 0, None, nochmal
        self.stumm = self.im_hintergrund = self.seite_tot = False
        self.rechnen, self.loop_zahl, self.nach_neustart, self.pause = True, 3.4137, 40 * m.MIN, 7000
        self.bilder, self.seite, self.gesehen, self.erlaubte_zeiten = [], None, [], set()
        self.neuer_kern()
        self.vorher = copy.deepcopy(self.kern.p)

    def neuer_kern(self):
        self.kern = m.Kern(self.platte, self.u, lambda text: None, self.punkt)
        self.kern.an_seite = self.zur_seite
        self.kern.huelle = self.ios

    def ios(self, name):
        self.einstellungen += 1
        self.im_hintergrund = True

    # ---- Störungen

    def punkt(self, name):
        if self.seite is None:
            return
        self.zaehler += 1
        if self.stoerung and self.zaehler == self.stelle:
            self.wo = name
            if self.stoerung == "app":
                raise m.AppEnde
            if self.stoerung == "seite":
                self.seite_tot = True
            if self.stoerung == "antwort":
                self.stumm = True

    def zum_kern(self, text):
        self.punkt("vor dem Schicken " + json.loads(text)["auftrag"])
        if self.seite_tot:
            raise SeiteWeg
        if json.loads(text)["auftrag"] == "gezeichnet":
            self.gezeichnet = json.loads(text)["inhalt"]["laufend"]
        if '"basis"' in text:
            self.letzter = text
        if self.stau is not None:
            self.stau.append(text)      # iOS hat die App angehalten, die Nachricht liegt in der Reihe
            return
        self.kern.empfange(text)

    def stau_weg(self):
        """Der Reihe nach. Was die Seite inzwischen antwortet, zum Beispiel ein `sichern`, stellt sich hinten an."""
        try:
            while self.stau:
                self.kern.empfange(self.stau.pop(0))
        finally:
            self.stau = None

    def zur_seite(self, text):
        if self.kern.p and json.loads(text)["wirkt"]:
            assert self.kern.loop == self.kern._soll(), "„Wirkt noch“ ist gefüllt, obwohl Loop die letzte Änderung nicht kennt"
        if self.haengt:
            return      # die Seite lebt noch, tut aber nichts mehr
        if self.seite_tot or self.im_hintergrund:
            return
        if self.laden_verloren and json.loads(text)["anlass"] == "laden":
            self.laden_verloren -= 1
            return
        if self.stumm and json.loads(text)["anlass"] == "antwort":
            self.stumm = False
            return
        if self.seite:
            self.seite.vom_kern(text)

    def neue_seite(self):
        self.laden_verloren, self.haengt = 0, False
        if self.stau is not None:
            self.stau_weg()      # was in der Reihe lag, bucht der Kern auch ohne Seite
        for _ in range(4):      # auch beim Laden kann iOS sie wegwerfen
            self.seite_tot, self.seite = False, Seite(self)
            try:
                self.seite.lade()
            except SeiteWeg:
                pass
            if not self.seite_tot:
                break
            self._naechste_stoerung()
        self.bilder.append(self.bild())

    def app_weg(self):
        """Neustart nach 40 Minuten. Was nur im Arbeitsspeicher war, ist weg."""
        self._naechste_stoerung()
        eingabe = json.loads(self.platte.dateien["sicherung.json"]) if self.platte.dateien.get("sicherung.json", "").startswith('{"format') else {"inhalt": None}
        if self.kern.p and not eingabe["inhalt"] and not self.neue(auch_geloescht=True):
            self.erlaubte_zeiten |= {self.u.zp(self.u.jetzt + self.nach_neustart + i * m.MIN)[:16] for i in range(3)}      # noch nichts gesichert: Sie tippt 40 Minuten später neu
        self.seite, self.seite_tot, self.im_hintergrund = None, False, False
        self.u.jetzt += self.nach_neustart
        self.stau, self.aufgehoben = None, []      # nur im Arbeitsspeicher
        self.neuer_kern()
        self.neue_seite()
        if self.seite.W and self.seite.W["zustand"] == "bereit" and self.bild() == "Heute mit Satz":      # dreimal geladen, nie gezeichnet: Die Eingabe ist weg, und es steht da. Sie tippt neu
            self.erlaubte_zeiten |= {self.u.zp(self.u.jetzt + i * m.MIN)[:16] for i in range(3)}

    def _naechste_stoerung(self):
        """Einmal oder zweimal kurz hintereinander, danach läuft es ungestört."""
        if self.nochmal and self.stoerung:
            self.stelle, self.nochmal = self.zaehler + self.nochmal, 0
        else:
            self.stoerung = None

    def seite_neu(self, warten=0):
        self._naechste_stoerung()
        self.im_hintergrund = False
        self.u.jetzt += warten
        self.neue_seite()

    def verlassen(self):
        self.im_hintergrund = True

    def zurueck(self, nach=20 * m.MIN, kurz=False):
        self.u.jetzt += nach
        self.im_hintergrund = False
        davor = self.kern.laufend
        self.kern.kehre_zurueck()
        if self.seite and self.gezeichnet <= davor and not self.seite_tot and not kurz and self.stau is None:
            self.neu_gebaut += 1
            self.u.jetzt += 5000      # kein `gezeichnet` nach der Rückkehr: Die Hülle baut die Webansicht neu
            self.neue_seite()
        for e in self.aufgehoben:
            self.kern.schicke("ereignis", ereignis=e)      # was im Hintergrund zu Ende ging, gleich nach dem Stand
        self.aufgehoben = []

    def ereignis(self, e):
        """Ende von etwas Langem. Im Hintergrund hebt die Hülle es auf."""
        if self.im_hintergrund:
            self.aufgehoben.append(e)
        else:
            self.kern.schicke("ereignis", ereignis=e)

    def loop_fertig(self):
        if self.kern.rechnet_gerade():
            id, nr = self.kern.rechnet_gerade()
            self.punkt("Loop rechnet")
            f = {"art": "zahl", "ie_genau": self.loop_zahl, "begrenzt": False, "null_grund": None, "berechnet": self.u.jetzt_text(), "zucker": 122, "zucker_zeit": self.u.zp(self.u.jetzt - 90_000), "insulin_aktiv": 1.3, "essen_aktiv": 18, "fingertest_id": None}
            self.kern.zahl_eintragen({"id": id, "rechnung": nr, "ergebnis": f})

    def nach_dem_tipp(self):
        self.u.jetzt += self.pause
        if self.rechnen:
            self.loop_fertig()
        if self.seite_tot:
            raise SeiteWeg
        if self.seite.wartet and not self.im_hintergrund:
            self.seite_neu(15_000)      # nach 15 Sekunden ohne Antwort lädt die Seite neu
        self.pruefe_immer()

    # ---- was immer gelten muss

    def pruefe_immer(self):
        s, p = self.seite, self.kern.p
        if s is None or s.W is None:
            return
        platte = json.loads(self.platte.dateien["protokoll.json"])
        assert platte == p, "Der Kern hält etwas für wahr, das nicht auf der Platte steht"
        for e in s.W["protokoll"]["eintraege"] if s.W["protokoll"] else []:
            auf = next(x for x in platte["eintraege"] if x["id"] == e["id"])
            assert e["loop"] is None or auf["loop"] and auf["loop"]["ie"] == e["loop"]["ie"], "Zahl gezeigt, die nicht auf der Platte steht"
        if not self.kern.rechnungen:      # solange Loop rechnet, wartet der Abgleich dahinter
            assert self.kern.loop == self.kern._soll(), "Loops Speicher passt nicht"
        assert self.kern.loop_werte == self.kern._geltende_werte(), "Loop rechnet noch mit alten Werten"
        neu = {e["id"]: e for e in p["eintraege"]}
        for e in self.vorher["eintraege"]:
            n = neu.get(e["id"])
            assert n, "Ein Eintrag ist verschwunden"
            assert len(n["frueher"]) >= len(e["frueher"]) and len(n["bewertungen"]) >= len(e["bewertungen"]), "Eine Liste ist kürzer geworden"
            assert n["eingabe"] == e["eingabe"], "Die Zeit des ersten Eintragens hat sich geändert"
        assert all(t in p["tage"] for t in self.vorher["tage"]), "Ein besonderer Tag ist verschwunden"

    def neue(self, liste="eintraege", auch_geloescht=False):
        alt = {x["id"] for x in self.vorher[liste]}
        return [x for x in self.kern.p[liste] if x["id"] not in alt and (auch_geloescht or x["geloescht"] is None)]

    def bild(self):
        if self.kern.unlesbar:
            return "Nicht lesbar"
        S = self.seite.S
        f = S["frage"]
        t = "Nicht gespeichert" if f and f["nicht_gespeichert"] else "Fenster" if f and f["tu"] == "nichts" else "Rückfrage" if f else S["blatt"] or ("Einrichtung" if self.kern.p["einrichtung"] else "Heute")
        if self.kern.p["merker"]["aenderung_fehlt"]:
            t += " mit Satz"
        return t


# ---------------------------------------------------------------- Was die Nutzerin tut: immer das Nächste, das dasteht

def ist(e, g=None, d=None):
    return (g is None or e["gramm"] == g) and (d is None or e["dosis"] == d)


def frage_beantworten(w):
    s = w.seite
    if s.S["frage"]:
        s.ja("pumpe" if s.S["frage"]["tu"] == "dosis" else None)
        return True
    return False


def mahlzeit(w, kh="45", dosis="4"):
    """Eine Mahlzeit eintragen, bis sie einmal dasteht. Gibt True zurück, wenn nichts mehr zu tun ist."""
    s = w.seite
    if frage_beantworten(w):
        return False
    if s.S["blatt"] == "vergleich":
        s.fertig()
        return True
    if s.S["blatt"] == "eintragen" and not s.S["bezug"]:
        for feld, wert in (("kh", kh), ("dosis", dosis)):
            if s.S["felder"].get(feld) != wert:
                s.tippe(feld, wert)
                return False
        s.fragen("dosis")
        return False
    if any(ist(e, int(kh), float(dosis)) and e["id"] not in [x["id"] for x in w.vorher["eintraege"]] for e in s.eintraege()):
        return True      # sie sieht auf „Heute“, dass es schon dasteht
    s.oeffne("eintragen")
    return False


def aendern(w, id, **neu):
    s = w.seite
    e = s.eintrag(id)
    if frage_beantworten(w):
        return False
    if all(e[{"kh": "gramm", "dosis": "dosis"}[k]] == float(v) for k, v in neu.items()):
        return True
    if s.S["blatt"] != "eintragen" or not s.S["bezug"]:
        s.oeffne_aendern(id)
        return False
    for k, v in neu.items():
        if s.S["felder"].get(k) != v:
            s.S["felder"][k] = v
            s.sichere()
            return False
    s.fragen("aendern")
    return False


def loeschen(w, id):
    s = w.seite
    if frage_beantworten(w):
        return False
    if not s.eintrag(id):
        return True
    s.S = ms_.start(blatt="eintrag", bezug={"art": "eintrag", "id": id, "beim_oeffnen": None}, teile={"haupt": {"nummer": kennung(), "id": None}})
    s.S["frage"] = {"tu": "loeschen", "womit": None, "nicht_gespeichert": False, "tun": None, "titel": None, "text": None}
    s.sichere()
    return False


def sofort(w, fertig, name, inhalt, danach=None):
    """Eine Aktion ohne Rückfrage, bis sie wirkt."""
    s = w.seite
    if frage_beantworten(w):
        return False
    if s.S["blatt"] or fertig(s.W["protokoll"]):
        if s.S["blatt"]:
            s.S = ms_.start()
            s.sichere()
        return fertig(s.W["protokoll"])
    s.sofort(name, inhalt() if callable(inhalt) else inhalt, danach)
    return False


MAHL = "00000100-7A52-4C0B-9A57-0D1E5B7C2A11"        # 45 g und 4 IE um 10:42, mit Loops Zahl
LETZTE = "00000105-7A52-4C0B-9A57-0D1E5B7C2A11"      # Korrektur um 08:02, mit Loops Zahl, die auf einem Fingertest beruht
BEWERTET = "00000102-7A52-4C0B-9A57-0D1E5B7C2A11"    # 38 g, „zu viel“
VERZ = "00000106-7A52-4C0B-9A57-0D1E5B7C2A11"        # verzögert, läuft noch


def einmal(g, d, w, uhrzeit=True):
    l = w.neue()
    assert len([e for e in l if ist(e, g, d)]) == 1 == len(l), f"erwartet einmal {g} g und {d} IE, da sind {[(e['gramm'], e['dosis']) for e in l]}"
    if uhrzeit:
        assert l[0]["zeit"][:16] in w.erlaubte_zeiten, f"Die Uhrzeit ist gerutscht: {l[0]['zeit']}"
    return l[0]


class Ablauf:
    def __init__(self, name, schritt, pruefe, vorher=None, lage="normal", welt=None):
        self.name, self.schritt, self.pruefe, self.vorher, self.lage, self.welt = name, schritt, pruefe, vorher, lage, welt or {}


def folge(*teile):
    """Mehrere Vorhaben hintereinander. Ist eines fertig, kommt das nächste."""
    def schritt(w):
        i = getattr(w, "teil", 0)
        if i >= len(teile):
            return True
        if teile[i](w):
            w.teil = i + 1
        return getattr(w, "teil", 0) >= len(teile)
    return schritt


def nur_einmal(tu):
    """Etwas, das genau einmal passiert, zum Beispiel iPhone sperren."""
    def schritt(w):
        if tu.__name__ + str(id(tu)) in w.gesehen:
            return True
        w.gesehen.append(tu.__name__ + str(id(tu)))
        tu(w)
        return True
    return schritt


def pause_dann_mahlzeit(w):
    s = w.seite
    pausiert = any(p["ende"] is None for p in s.W["protokoll"]["pumpe"])
    if s.S["frage"]:
        return frage_beantworten(w) and False
    if s.S["blatt"] == "vergleich":
        return mahlzeit(w)
    if s.S["blatt"] == "eintragen" and not pausiert:
        for feld, wert in (("kh", "45"), ("dosis", "4"), ("umstellung", "Pausiert")):
            if s.S["felder"].get(feld) != wert:
                s.tippe(feld, wert)
                return False
        s.fragen("pumpe")
        return False
    if s.S["blatt"] == "eintragen":
        w.offen_gesehen = (s.S["felder"].get("kh"), s.S["felder"].get("dosis"))
        assert w.offen_gesehen == ("45", "4"), f"Die Pause ist notiert, die Mahlzeit aber weg: {w.offen_gesehen}"
    return mahlzeit(w)


def pruefe_pause(w):
    assert len(w.neue("pumpe")) == 1, "Die Pause steht nicht genau einmal da"
    einmal(45, 4, w)
    assert w.offen_gesehen == ("45", "4") or w.neue()


def sperren(w):
    w.verlassen()


def entsperren(w):
    if w.im_hintergrund:
        w.zurueck()


def dreifach(w):
    w.platte.scheitert = {"protokoll.json": 3}


def alte_rueckfrage_merken(w):
    """Die Seite sichert die alte Rückfrage durch einen Fehler nach dem Buchen noch einmal, mit höherer Folge."""
    s = w.seite
    if s.S["frage"] and s.S["frage"]["tu"] == "dosis":
        w.alt = s.umschlag(s.S)
    fertig = mahlzeit(w)
    if fertig and getattr(w, "alt", None) and "nochmal gesichert" not in w.gesehen:
        w.gesehen.append("nochmal gesichert")
        w.platte.schreibe("sicherung.json", {"format": 1, "folge": s.folge + 5, "inhalt": w.alt})
        w.app_weg()
        assert not w.seite.S["frage"], "Die alte Rückfrage steht wieder da"
    return fertig


def alles_voll(w):
    """Voller Speicher: Auch die angefangene Eingabe lässt sich nicht mehr sichern."""
    w.platte.scheitert = {"protokoll.json": 4, "sicherung.json": 9}


def luege(w):
    w.platte.meldet_falsch = {"protokoll.json": 1}


def doppeltipp(w):
    s = w.seite
    if s.S["frage"]:
        s.ja("pumpe")
        w.kern.empfange(w.letzter)      # der zweite Tipp kam vor der Antwort durch
        return False
    return mahlzeit(w)


def ja_und_sperren(w):
    """„Ja“ tippen, und im selben Moment geht das iPhone zu: Die Antwort kommt nie an."""
    s = w.seite
    if s.S["frage"] and s.S["frage"]["tu"] == "dosis" and "gesperrt" not in w.gesehen:
        w.gesehen.append("gesperrt")
        w.verlassen()
        s.ja("pumpe")
        w.loop_fertig()
        w.zurueck()
        assert w.seite_tot or w.seite.wartet or not w.seite.S["frage"], "Die alte Rückfrage steht wieder da"
        return False
    return mahlzeit(w)


def kern_schreibt(w):
    """Der Kern speichert von selbst etwas, während die Rückfrage offen ist, und die Nachricht geht verloren."""
    if w.seite.S["frage"] and "eigen" not in w.gesehen:
        w.gesehen.append("eigen")
        neu = copy.deepcopy(w.kern.p)
        neu["zeitzonen"].append({"ab": w.u.jetzt_text(), "zone": "Europe/London"})
        w.kern._schreibe(neu)
    return mahlzeit(w)


def anderes_geaendert(w):
    """Während die Rückfrage offen ist, ändert sich etwas, das darin steht."""
    if w.seite.S["frage"] and "anders" not in w.gesehen:
        w.gesehen.append("anders")
        neu = copy.deepcopy(w.kern.p)
        neu["pumpe"].append({"id": kennung(), "art": "pausiert", "beginn": w.u.zp(w.u.jetzt - 5 * m.MIN), "ende": None, "ende_eingabe": None, "geplant": None, "rate": None, "prozent": None, "eingabe": w.u.jetzt_text(), "geloescht": None})
        w.kern._schreibe(neu)
        w.seite.ja("pumpe")
        assert not w.neue(), "Still gebucht, obwohl die Rückfrage nicht mehr stimmte"
        assert w.seite.wartet or w.seite_tot or "Pause ['2027" in w.seite.S["frage"]["text"], "Die neue Rückfrage steht nicht da"
        return False
    return mahlzeit(w)


def mitternacht(w):
    w.verlassen()
    w.zurueck(11 * m.STUNDE)


def zone(w):
    """Reise: Das iPhone springt um 6 Stunden, die Seite erfährt es nicht."""
    s = w.seite
    if s.S["frage"] and "zone" not in w.gesehen:
        w.gesehen.append("zone")
        alt = s.S["zeiten"]["zeit"]
        w.erwartet = alt
        w.u.zone = "America/New_York"
        s.ja("pumpe")
        return False
    return mahlzeit(w)


def pruefe_zone(w):
    e = einmal(45, 4, w, uhrzeit=False)
    if getattr(w, "erwartet", None):
        assert e["zeit"] == w.erwartet, "Die Uhrzeit vom Eintragen hat sich mit der Zeitzone verschoben"


def falsche_seite(w):
    """Ein Fehler in der Seite schickt dieselbe Nummer mit anderem Inhalt."""
    s = w.seite
    if s.S["frage"] and "falsch" not in w.gesehen:
        w.gesehen.append("falsch")
        alt = copy.deepcopy(s.S)
        s.ja("pumpe")
        s.S = alt
        s.S["felder"]["dosis"] = "5"
        s.ja("pumpe")
        assert s.wartet or w.seite_tot or s.S["blatt"] == "eintrag" and s.S["meldung"] == "S3", s.S
        s.S = ms_.start()
        return False
    return mahlzeit(w)


def lieblingsessen(w):
    s = w.seite
    da = s.W["eigenes"]["lieblingsessen"]
    if s.S["blatt"] == "eintragen" or s.S["blatt"] == "fav":
        if s.S["blatt"] == "fav" and s.S["felder"].get("favname") and not any(f["id"] == s.S["teile"]["lieblingsessen"]["id"] for f in da):
            t = s.S["teile"]["lieblingsessen"]
            danach = copy.deepcopy(s.S)
            danach["teile"].pop("lieblingsessen")
            danach["blatt"], danach["felder"]["favname"] = "eintragen", ""
            s.bitte("lieblingsessen_setzen", {"id": t["id"], "name": s.S["felder"]["favname"], "gramm": 80, "tempo": "langsam"}, danach)
            if not s.wartet:
                s.sichere()
            return False
        if s.S["blatt"] == "eintragen" and not da:
            s.S["blatt"] = "fav"
            s.S["teile"]["lieblingsessen"] = {"nummer": kennung(), "id": kennung()}
            s.tippe("favname", "Pizza")
            return False
    return mahlzeit(w)


def pruefe_fav(w):
    f = w.seite.W["eigenes"]["lieblingsessen"]
    assert len(f) == 1, f"Lieblingsessen steht {len(f)}-mal da"
    einmal(45, 4, w, uhrzeit=False)


def notiz_mit_fenster(w):
    s = w.seite
    if s.S["frage"] and s.S["frage"]["tu"] == "nichts":
        w.fenster = True
        s.S = ms_.start()
        s.sichere()
        return True
    if s.S["frage"]:
        return frage_beantworten(w) and False
    if any(u["art"] == "pod" for u in s.W["protokoll"]["umstaende"]):
        return True
    s.sofort("notiz_anlegen", {"id": kennung(), "zeit": s.jetzt(), "seite": "Heute", "text": "", "umstand": {"id": kennung(), "art": "pod", "ende": None}})
    return False


def pruefe_notiz(w):
    assert len(w.neue("notizen")) == 1 == len(w.neue("umstaende")), "Notiz oder Umstand steht nicht genau einmal da"
    assert getattr(w, "fenster", False), "Das Fenster „Pod gewechselt notiert“ hat sie nie gesehen"


def leeres_blatt(w):
    s = w.seite
    if "leer" not in w.gesehen:
        w.gesehen.append("leer")
        s.oeffne("eintragen")
        w.verlassen()
        w.zurueck()
        assert w.seite.S["blatt"] is None, "Das leere Blatt ist noch offen"
        return False
    return mahlzeit(w)


def pruefe_abbruch(w):
    e = next(e for e in w.kern.p["eintraege"] if e["id"] == VERZ)
    assert (e["dosis"], e["verzoegert"]["spaeter"], len(e["frueher"])) == (3.5, 0.5, 1), "Der Abbruch steht falsch da"


def nur_diese(w, id, **soll):
    e = next(e for e in w.kern.p["eintraege"] if e["id"] == id)
    a = next(e for e in w.vorher["eintraege"] if e["id"] == id)
    for k, v in soll.items():
        assert e[k] == v, f"{k} ist {e[k]}, soll {v}"
    assert len(e["frueher"]) == len(a["frueher"]) + 1, f"{len(e['frueher'])} alte Stände"
    assert not w.neue(), "Es kam ein Eintrag dazu"
    return e


def neueste_kaputt(w):
    """Zwei Dosen, dann ist die neueste Datei unlesbar, die App startet neu. Die zweite fehlt, sie trägt sie nach."""
    w.platte.dateien["protokoll.json"] = "kaputt"
    w.app_weg()
    assert w.kern.p["merker"]["aenderung_fehlt"] and w.seite.W["hinweis"] == "aenderung_fehlt", "Der Satz dazu fehlt"


def eingabe_kaputt(w):
    w.platte.dateien["sicherung.json"] = "{halb"
    w.app_weg()
    assert w.bild() == "Heute mit Satz", w.bild()


def gesicherte_eingabe(w):
    d = json.loads(w.platte.dateien.get("sicherung.json", "{}"))
    return d if d.get("inhalt") else None


def eingabe_andere_version(w):
    d = gesicherte_eingabe(w)
    if not d:
        return
    d["inhalt"]["version"] = 2
    w.platte.dateien["sicherung.json"] = json.dumps(d)
    w.app_weg()
    assert w.bild() == "Heute mit Satz", w.bild()


def eingabe_ohne_ziel(w):
    d = gesicherte_eingabe(w)
    if not d:
        return
    d["inhalt"]["bezug"] = {"art": "eintrag", "id": kennung(), "beim_oeffnen": {"alte_staende": 0}}
    w.platte.dateien["sicherung.json"] = json.dumps(d)
    w.app_weg()
    assert w.bild() == "Heute mit Satz", w.bild()


def zeichnen_scheitert(w):
    """Die Seite stürzt mit dieser Eingabe jedes Mal ab, bevor sie „gezeichnet“ melden kann."""
    w.platte.dateien["start.json"] = json.dumps({"versuche": 2})
    w.app_weg()
    assert w.bild() == "Heute mit Satz", w.bild()


def tippe_nur(w):
    s = w.seite
    if s.S["felder"].get("dosis") == "4":
        return True
    if not s.S["blatt"]:
        s.oeffne("eintragen")
    elif s.S["felder"].get("kh") != "45":
        s.tippe("kh", "45")
    else:
        s.tippe("dosis", "4")
    return s.S["felder"].get("dosis") == "4"


def zwei_tage_spaeter(w):
    """Die offene Mahlzeit ist inzwischen 48 Stunden her. Sie kommt nicht mehr hinein, und das steht auch da."""
    s = w.seite
    if "lange weg" not in w.gesehen:
        w.gesehen.append("lange weg")
        w.nach_neustart = 48 * m.STUNDE
        w.app_weg()
        return False
    if s.S["meldung"].startswith("S4"):
        w.gesagt = s.S["meldung"]
        s.S = ms_.start()
        s.sichere()
        return True
    if s.S["frage"]:
        return frage_beantworten(w) and False
    if s.S["blatt"] == "eintragen" and s.S["felder"].get("dosis"):
        s.fragen("dosis")
        return False
    return getattr(w, "gesagt", None) is not None


def doppelt_und_alt(w):
    """Dieselbe Nachricht kommt zweimal, danach eine von vorher."""
    alt = json.dumps(w.kern.stand("minute"))
    davor = copy.deepcopy((w.seite.S, w.seite.laufend))
    w.seite.vom_kern(alt)
    w.seite.vom_kern(json.dumps({**json.loads(alt), "laufend": 1}))
    assert (w.seite.S, w.seite.laufend) == davor


def zu_spaet(w):
    """Die Rechnung ist abgelaufen, die Zahl kommt trotzdem noch."""
    for id, nr in list(w.kern.rechnungen.items()):
        w.kern.zahl_eintragen({"id": id, "rechnung": nr, "ergebnis": {"art": "keine", "grund": "unklar", "fehler": "zu lange gerechnet"}})
        assert not w.kern.zahl_eintragen({"id": id, "rechnung": nr, "ergebnis": {"art": "zahl", "ie_genau": 9.9, "begrenzt": False, "null_grund": None, "berechnet": w.u.jetzt_text(), "zucker": 122, "zucker_zeit": None, "insulin_aktiv": 1, "essen_aktiv": 1, "fingertest_id": None}})
    w.rechnen = True


def zahl_nicht_speicherbar(w):
    """Die Dosis steht auf der Platte, Loops Zahl passt nicht mehr darauf."""
    w.rechnen = True
    if w.kern.rechnungen:
        w.platte.scheitert = {"protokoll.json": 1}


def pruefe_keine_zahl(w):
    e = einmal(45, 4, w)
    assert w.seite.eintrag(e["id"])["vergleich"] in ("keiner", "da"), "Die Seite glaubt, Loop rechnet noch"
    assert w.wo or w.seite.eintrag(e["id"])["vergleich"] == "keiner", "Gezeigt wird eine Zahl, die nicht gespeichert ist"


def pruefe_geloescht(w):
    alle = w.neue(auch_geloescht=True)
    assert len(alle) == 1 and alle[0]["geloescht"], "Der gelöschte Eintrag steht nicht genau einmal da"
    assert w.wo or alle[0]["loop"] is None, "Loops Zahl kam noch zu einem gelöschten Eintrag"


def ohne_rechnen(w):
    """Loop braucht eine Weile. Sie tippt dabei schnell, sonst wären die 10 Sekunden vorbei, bevor sie fertig ist."""
    w.rechnen, w.pause = False, 500


def mit_rechnen(w):
    w.rechnen = True


def waehrend_rechnet(tu):
    def schritt(w):
        l = w.neue()
        return tu(w, l[0]["id"]) if l else True
    return schritt


def pruefe_berichtigt(w):
    e = einmal(45, 5, w)
    assert w.wo or e["vergleich"] == "da" and len(e["frueher"]) == 1, "Nur die Dosis berichtigt, und Loops Zahl fehlt"


def pruefe_zwei_an_loop(w):
    pruefe_zwei(w)
    assert w.wo or "erste fertig" in w.gesehen and all(e["vergleich"] == "da" for e in w.neue()), "Die beiden Rechnungen liefen nicht hintereinander"


def eine(id_oder_none, g, d):
    return lambda w: einmal(g, d, w)


def einrichten(w):
    s = w.seite
    if s.W["zustand"] == "bereit":
        return True
    ei, werte = s.W["einrichtung"], dict(zip(m.Kern.WERTE, [[["00:00", 0.8]], [["00:00", 10]], [["00:00", 45]], [["00:00", 100, 110]], [["00:00", 80]], [["00:00", 10]], [["00:00", 3]]]))
    fehlt = [n for n in werte if n not in [x["name"] for x in ei["werte"]]]
    if s.S["frage"]:
        return frage_beantworten(w) and False
    if fehlt:
        s.sofort("einrichtung_setzen", {"wert": {"name": fehlt[0], "zeilen": werte[fehlt[0]]}})
    elif ei["pumpenuhr"] is None:
        s.sofort("einrichtung_setzen", {"pumpenuhr": 60})
    elif ei["schritt"] < 4:
        s.sofort("einrichtung_setzen", {"schritt": 4})
    else:
        s.sofort("einrichtung_fertig", {})
    return False


def pruefe_einrichtung(w):
    p = w.kern.p
    assert p["einrichtung"] is None and len(p["werte"]) == 7 and p["insulin"][0]["name"] == "Lyumjev" and p["pumpenuhr"][0]["abstand"] == 60 and all(x["ab"] == p["test_beginn"] for x in p["werte"])


KEINE = lambda w: None
fertig_tag = lambda p: "2027-02-02" in p["tage"]
fertig_note = lambda p: next(e for e in p["eintraege"] if e["id"] == LETZTE)["note"] == "passend"
fertig_wert = lambda p: any(x["name"] == "Kohlenhydrate zu Insulin" and x["zeilen"] == [["00:00", 8]] for x in p["werte"])
fertig_abbruch = lambda p: next(e for e in p["eintraege"] if e["id"] == VERZ)["verzoegert"]["abgebrochen"] is not None


def pruefe_note(w):
    b = next(e for e in w.kern.p["eintraege"] if e["id"] == LETZTE)["bewertungen"]
    assert [x["note"] for x in b] == ["passend"], b


def pruefe_wert(w):
    assert len(w.kern.p["werte"]) == len(w.vorher["werte"]) + 1


def pruefe_zwei(w):
    l = w.neue()
    assert sorted((e["gramm"], e["dosis"]) for e in l) == [(30, 3), (45, 4)], l


# ---------------------------------------------------------------- Abläufe aus dem Angriff (Fassung 2)

PAUSE = "00000202-7A52-4C0B-9A57-0D1E5B7C2A11"


def laeuft_wieder(w):
    """„Läuft wieder“, „Übernehmen“, drei Minuten stehen lassen, sperren, 37 Minuten später „Ja, läuft“."""
    s = w.seite
    p = next(p for p in s.W["protokoll"]["pumpe"] if p["id"] == PAUSE)
    if p["ende"] is not None:
        return True
    if s.S["frage"] and "liegen lassen" not in w.gesehen:
        w.gesehen.append("liegen lassen")
        text = s.S["frage"]["text"]
        for _ in range(3):
            w.u.jetzt += m.MIN
            w.kern.minute()
        w.verlassen()
        w.zurueck(37 * m.MIN)
        assert w.seite_tot or s.S["frage"]["text"] == text and s.S["meldung"] != "S5", f"Die Rückfrage hat sich von selbst geändert: {s.S['frage']['text']} statt {text}"
        return False
    if s.S["frage"]:
        s.ja()
    elif s.S["blatt"] == "zeit":
        w.getippt = s.jetzt()
        s.uebernehmen()
    else:
        s.oeffne_laeuft(PAUSE)
    return False


def pruefe_laeuft(w):
    p = next(p for p in w.kern.p["pumpe"] if p["id"] == PAUSE)
    assert p["ende"] == w.getippt, f"Ende {p['ende']}, getippt hat sie um {w.getippt}"


def gramm_nach_schreibfehler(w):
    """Loops Zahl ging nicht auf die Platte. Gramm ändern muss trotzdem gleich gehen, nicht erst nach dem nächsten App-Start."""
    l = w.neue()
    if not l:
        return True
    fertig = aendern(w, l[0]["id"], kh="50")
    assert not w.seite.S["meldung"].startswith("S4"), "Abgelehnt, obwohl an den Angaben nichts falsch ist"
    return fertig


def update(w):
    """Neue Fassung über TestFlight: Alles Gesicherte stammt aus einer anderen Version, in der Datei und in jedem `rest`."""
    offen = w.kern._sicherung()["inhalt"] is not None
    for name in list(w.platte.dateien):
        d = json.loads(w.platte.dateien[name]) if name.startswith(("protokoll", "sicherung")) else None
        if d:
            teil = d["rest"] if "rest" in d else d
            if teil["inhalt"]:
                teil["inhalt"].update(version=0, von_frueher=True)
            w.platte.dateien[name] = json.dumps(d)
    w.app_weg()
    assert not w.kern.unlesbar, "Das ganze Protokoll gilt als unlesbar"
    assert w.bild() == ("Heute mit Satz" if offen else "Heute"), f"{w.bild()}, offen war {offen}"
    w.offen_beim_update = offen


def bis_vergleich(w):
    """Mahlzeit speichern, „Fertig“ aber nicht tippen."""
    return w.seite.S["blatt"] == "vergleich" or (mahlzeit(w) and False) or bool(w.neue() and not w.seite.S["blatt"])


def einstellungen_auf(w):
    s = w.seite
    vorher = w.einstellungen
    s.bitte("einstellungen_oeffnen", {})
    for _ in range(4):
        w.zurueck(30_000)
        w.im_hintergrund = False
    assert w.seite_tot or w.einstellungen == vorher + 1, f"Einmal getippt, die Einstellungen gingen {w.einstellungen - vorher}-mal auf"
    assert w.seite_tot or not s.wartet, "Die Seite ist nach der Rückkehr noch gesperrt"


def gesperrt_beim_laden(w):
    """Sie sperrt, während die Seite lädt, dreimal hintereinander. Jedes Mal geht die Antwort im Hintergrund verloren."""
    offen = w.kern._sicherung()["inhalt"] is not None
    w.verlassen()
    w.seite, w.laden_verloren = Seite(w), 2
    w.seite.lade()
    for i in range(3):
        w.zurueck(m.MIN, kurz=i < 2)      # gleich wieder gesperrt
    assert w.seite_tot or w.seite.W, "Nach der Rückkehr ist der Bildschirm leer"
    assert w.seite_tot or "start.json" not in w.platte.dateien
    assert w.stoerung or w.wo or w.neu_gebaut == 0, "Die Seite schickt ihr `laden` nicht noch einmal, erst die Hülle baut sie neu"
    assert w.seite_tot or not offen or w.seite.S["blatt"] == "eintragen" and not w.kern.p["merker"]["aenderung_fehlt"], "Dieselbe Seite zählt als neuer Versuch, die Eingabe ist weggelegt"


def zweimal_in_der_reihe(w):
    """Der Auftrag liegt noch in der Reihe, als sie sperrt. Bei der Rückkehr kommt er ein zweites Mal dazu, und der erste scheitert."""
    s = w.seite
    if s.S["frage"] and s.S["frage"]["tu"] == "dosis" and "stau" not in w.gesehen:
        w.gesehen.append("stau")
        w.stau = []
        s.ja("pumpe")
        w.verlassen()
        w.zurueck(m.MIN)      # nach mehr als 3 Minuten wäre die alte Nachricht `veraltet`
        w.platte.scheitert = {"protokoll.json": 1}
        w.stau_weg()
        assert w.seite_tot or w.stoerung or s.S["blatt"] == "vergleich" and not s.S["frage"], f"Gebucht ist es, da steht aber noch: {w.bild()}"
        return False
    return mahlzeit(w)


def dreimal_veraltet(w):
    """Der Kern sagt immer wieder „veraltet“, obwohl sich nichts geändert hat."""
    s = w.seite
    if s.S["frage"] and "veraltet" not in w.gesehen:
        w.gesehen.append("veraltet")
        echt, zahl = w.kern._buche, [0]

        def nie(a):
            zahl[0] += 1
            raise m.Abgelehnt("veraltet", "zeitzone")

        w.kern._buche = nie
        try:
            s.ja("pumpe")
        finally:
            w.kern._buche = echt
        assert zahl[0] <= 3, f"{zahl[0]}-mal geschickt"
        assert w.seite_tot or w.stoerung or w.wo or s.S["meldung"] == "S4, nicht nochmal Insulin abgeben" and not s.S["frage"] and s.S["felder"]["dosis"] == "4", s.S
        assert not w.neue()
        return False
    return mahlzeit(w)


def suche_im_hintergrund(w):
    w.u.zucker, w.u.sensor_da, w.u.suche_seit = {"zustand": "suche"}, False, w.u.jetzt - m.MIN
    w.kern.schicke("eigene")
    w.seite.S = ms_.start(blatt="verbinden")
    assert w.seite.suchblatt() == "Suche läuft"
    w.verlassen()
    w.ereignis({"art": "sensor", "ergebnis": "nicht_gefunden", "erst": True})
    w.zurueck(29 * m.MIN)
    assert w.seite_tot or w.seite.suchblatt() == "Kein Sensor gefunden" and w.seite.W["ereignis"]["ergebnis"] == "nicht_gefunden", "Im Blatt steht weiter „Suche läuft“"
    w.seite.S = ms_.start()


def senden_ueber(mit, aus_ende):
    def senden(w):
        w.kern.gesendet(mit, aus_ende)
    return nur_einmal(senden)


def kevin_sagt_ja(w):
    s = w.seite
    if s.W["daten"]["test_ende"] == 2:
        return True
    if s.S["frage"]:
        return frage_beantworten(w) and False
    s.sofort("kevin_bestaetigt", {})
    return False


def pruefe_test_ende(w):
    d = w.kern.stand("minute")["daten"]
    assert d["test_ende"] == 0, "„App löschen“ steht da, obwohl Kevin diese Datei nie bestätigt hat"
    assert d["neu_seitdem"] == {"alles": False, "eintraege": 0, "notizen": 0, "sonst": False}, d
    einmal(45, 4, w, uhrzeit=False)


def uhrzeit_auf_reisen(w):
    """In New York die Uhrzeit eines Eintrags aus Zürich um 5 Minuten zurückstellen, einmal zu weit und wieder vor."""
    s = w.seite
    if frage_beantworten(w):
        return False
    e = s.eintrag(MAHL)
    if e["alte_staende"]:
        return True
    if s.S["blatt"] != "eintragen":
        s.oeffne_aendern(MAHL)
        return False
    if s.S["zeiten"]["zeit"] == e["zeit"]:
        zone = s.zone_von(e["zeit"])
        z = [s.verstelle(e["zeit"], -65, zone)]
        z.append(s.verstelle(z[0], 60, zone))
        assert [x[11:16] for x in z] == ["09:37", "10:37"], f"Die Anzeige springt: {z}"
        s.S["zeiten"]["zeit"] = z[1]
        s.sichere()
        return False
    s.fragen("aendern")
    return False


def anders_hinter_dem_fehler(w):
    """„Nicht gespeichert“ steht da, und dahinter ändert sich die Rückfrage. „Nochmal speichern“ darf das nicht still buchen."""
    s = w.seite
    if s.S["frage"] and s.S["frage"]["nicht_gespeichert"] and "anders" not in w.gesehen:
        w.gesehen.append("anders")
        neu = copy.deepcopy(w.kern.p)
        neu["pumpe"].append({"id": kennung(), "art": "pausiert", "beginn": w.u.zp(w.u.jetzt - 5 * m.MIN), "ende": None, "ende_eingabe": None, "geplant": None, "rate": None, "prozent": None, "eingabe": w.u.jetzt_text(), "geloescht": None})
        w.platte.scheitert = {}
        w.kern._schreibe(neu)
        w.kern.schicke("eigene")
        s.ja()
        assert not w.neue(), "Still gebucht, obwohl die Rückfrage nicht mehr stimmte"
        assert w.seite_tot or s.wartet or s.S["meldung"] == "S5" and not s.S["frage"]["nicht_gespeichert"], s.S
        return False
    return mahlzeit(w)


# ---------------------------------------------------------------- Abläufe aus dem zweiten Angriff (Fassung 3)

def nichts_geaendert(w):
    """„Eintrag ändern“, nichts anders, „Speichern“: Es geht kein Auftrag hinaus."""
    s = w.seite
    if s.S["meldung"] == "Nichts geändert.":
        return True
    if s.S["frage"]:
        davor = getattr(w, "letzter", None)
        s.ja()
        assert getattr(w, "letzter", None) == davor, "Ein Auftrag ohne Änderung ging hinaus"
    elif s.S["blatt"] == "eintragen":
        s.fragen("aendern")
    else:
        s.oeffne_aendern(MAHL)
    return s.S["meldung"] == "Nichts geändert."


def neuer_tag_offen(w):
    """Mitternacht bei offener App, die Seite merkt es vor der Nachricht `mitternacht`."""
    s = w.seite
    w.u.jetzt = m.ms(T.format("23:59:50.000"))
    w.kern.minute()
    w.u.jetzt += 20_000
    s.wecker()
    assert w.seite_tot or w.wo or not s.wartet, "Die Antwort auf `stand_holen` kam, gesperrt ist sie trotzdem noch"
    assert w.seite_tot or w.wo or s.W["uhr"]["heute"] == "2027-02-04"


def ja_und_der_zeitgeber(w):
    """„Ja“, sofort gesperrt. 20 Minuten später feuert der Zeitgeber der Seite, bevor `rueckkehr` da ist."""
    s = w.seite
    if s.S["frage"] and s.S["frage"]["tu"] == "dosis" and "wecker" not in w.gesehen:
        w.gesehen.append("wecker")
        w.verlassen()
        s.ja("pumpe")
        w.loop_fertig()
        w.u.jetzt += 20 * m.MIN
        s.wecker()
        w.zurueck(0)
        assert w.seite_tot or w.stoerung or w.wo or s.S["blatt"] == "vergleich", f"Die alte Rückfrage steht wieder da: {w.bild()}"
        return False
    return mahlzeit(w)


def setze(name, inhalt, fertig):
    return lambda w: sofort(w, fertig, name, inhalt)


UHR_AN = {"abstand": 120, "ab": T.format("12:00:00.000"), "beantwortet": T.format("12:41:00.000"), "weg": "einstellungen"}
fertig_uhr = lambda p: p["pumpenuhr"][-1]["abstand"] == 120
fertig_basal = lambda p: any(x["name"] == "Basalrate" and x["zeilen"] == [["00:00", 1.1]] for x in p["werte"])
fertig_fiasp = lambda p: p["insulin"][-1]["name"] == "Fiasp"


def pruefe_loop_werte(w):
    einmal(45, 4, w, uhrzeit=False)
    l = w.kern.loop_werte
    assert (l["abstand"], l["werte"]["Basalrate"], l["insulin"]) == (120, [["00:00", 1.1]], "Fiasp"), l


HINWEIS_AN = "2027-03-28T10:00:12.000+02:00"


def hinweis_spaet_gespeichert(w):
    """Auf „Neue Uhrzeit“ geantwortet, das Schreiben scheitert. Erst 8 Stunden später „Nochmal speichern“."""
    s = w.seite
    if len(s.W["protokoll"]["pumpenuhr"]) > 1:
        return True
    if s.S["frage"]:
        if "liegen lassen" not in w.gesehen and s.S["frage"]["nicht_gespeichert"]:
            w.gesehen.append("liegen lassen")
            w.platte.scheitert = {}
            w.verlassen()
            w.zurueck(8 * m.STUNDE)
            return False
        s.ja()
        return False
    if "los" not in w.gesehen:
        w.gesehen.append("los")
        w.u.jetzt = m.ms("2027-03-28T10:00:14.000+02:00")
        w.kern.minute()
        w.platte.scheitert = {"protokoll.json": 1}
    s.sofort("pumpenuhr_setzen", {"abstand": 90, "ab": None, "beantwortet": HINWEIS_AN, "weg": "hinweis"})
    return False


def wert_nochmal(w):
    """Ein Wert mit derselben Zahl und derselben Zeit noch einmal bestätigt. `ok`, geschrieben wird nichts. Dann endet die App."""
    s = w.seite
    if "nochmal" in w.gesehen:
        return True
    if s.S["frage"]:
        w.gesehen.append("nochmal")
        w.offen = True
        s.ja()
        if not w.seite_tot and not s.wartet:
            w.app_weg()
            assert w.bild() == "Heute", f"Die erledigte Rückfrage steht wieder da: {w.bild()}"
        return True
    s.S = ms_.start(blatt="wert", bezug={"art": "wert", "name": "Sicherheitsgrenze", "beim_oeffnen": {"staende": 1}}, zeiten={"gilt_seit": T.format("12:00:00.000")}, teile={"haupt": {"nummer": kennung(), "id": None}})
    a = next(x for x in s.W["protokoll"]["werte"] if x["name"] == "Sicherheitsgrenze")
    s.S["frage"] = {"tu": "nochmal", "womit": None, "nicht_gespeichert": False, "tun": {"auftrag": "wert_setzen", "inhalt": {"name": a["name"], "ab": a["ab"], "zeilen": a["zeilen"], "angekuendigt": {"gilt_wieder": []}}}, "titel": "Sicherheitsgrenze ändern?", "text": "Neu: 80"}
    s.sichere()
    return False


def pod_zweimal_in_der_reihe(w):
    """„Pod gewechselt“ liegt zweimal in der Reihe, der erste scheitert, der zweite bucht. Dann endet die App: Das Fenster muss noch dastehen."""
    s = w.seite
    if s.S["frage"] and s.S["frage"]["tu"] == "nichts":
        if "app weg" not in w.gesehen:
            w.gesehen.append("app weg")
            w.app_weg()
            assert w.bild() == "Fenster", f"Das Fenster „Pod gewechselt notiert“ ist weg: {w.bild()}"
            return False
    elif not s.S["frage"] and "stau" not in w.gesehen and not w.neue("umstaende"):
        w.gesehen.append("stau")
        w.stau = []
        notiz_mit_fenster(w)
        w.verlassen()
        w.zurueck(m.MIN)
        w.platte.scheitert = {"protokoll.json": 1}
        w.stau_weg()
        return False
    return notiz_mit_fenster(w)


def zwei_dosen_an_loop(w):
    """Nach Schritt 4 der ersten Dosis kennt Loop die erste, die zweite noch nicht."""
    l = w.neue()
    if len(l) == 2 and len(w.kern.rechnungen) == 2 and "erste fertig" not in w.gesehen:
        w.gesehen.append("erste fertig")
        w.loop_fertig()
        da = [x[0] for x in w.kern.loop]
        assert w.seite_tot or l[0]["id"] in da and l[1]["id"] not in da, "Loop kennt die zweite Dosis vor ihrer eigenen Rechnung"
        assert w.seite_tot or w.kern.rechnet_gerade()[0] == l[1]["id"]
    return True


def datei_gesperrt(w):
    """Beim App-Start ist die neueste Datei gerade nicht zu öffnen. Ein früherer Stand darf dann nicht zum Zug kommen."""
    davor, offen = dict(w.platte.dateien), w.kern._sicherung()["inhalt"] is not None
    w.platte.gesperrt = {"protokoll.json"}
    w.app_weg()
    assert w.seite.W["zustand"] == "unlesbar" and all(w.platte.dateien.get(n) == t for n, t in davor.items() if n.startswith("protokoll")), "Bei gesperrter Datei wird nichts geschrieben"
    w.platte.gesperrt = set()
    w.verlassen()
    w.zurueck(m.MIN)
    assert w.seite_tot or w.seite.W["zustand"] == "bereit" and w.kern.p["stand"] >= json.loads(davor["protokoll.json"])["stand"] and not w.kern.p["merker"]["aenderung_fehlt"], "Ein früherer Stand wurde genommen"
    assert w.seite_tot or w.wo or not offen or w.seite.S["blatt"] == "eintragen", f"Die angefangene Eingabe fehlt: {w.bild()}"


def seite_haengt(w):
    """Nach der Rückkehr antwortet die Seite nicht mehr. Die Hülle baut nach 5 Sekunden eine neue."""
    alt = w.seite
    w.verlassen()
    w.haengt = True
    w.zurueck(9 * m.STUNDE)
    assert w.seite_tot or w.seite is not alt and w.seite.W, "Die weiße Seite steht noch da"
    gebaut = w.neu_gebaut
    w.verlassen()
    w.zurueck(m.MIN)
    assert w.seite_tot or w.stoerung or w.wo or w.neu_gebaut == gebaut, "Eine gesunde Seite wird bei der Rückkehr neu gebaut"


def stand_passt_nicht(beim_laden):
    def tu(w):
        """Ein einziger Stand ist kaputt, einmal irgendwann, einmal gleich beim Laden."""
        w.darf_falsch_sein, echt, zahl = True, w.kern.stand, [0]

        def einer_kaputt(anlass, antwort=None, ereignis=None):
            n = echt(anlass, antwort, ereignis)
            if not zahl[0] and (anlass == "laden") == beim_laden:
                zahl[0] = 1
                n = {**n, "uhr": {**n["uhr"], "heute": "2027-02-02"}}
            return n

        w.kern.stand = einer_kaputt
        try:
            if beim_laden:
                w.neue_seite()
            else:
                w.kern.minute()
        finally:
            w.kern.stand = echt
            w.darf_falsch_sein = False
        assert w.seite_tot or w.wo or w.seite.W and not w.seite.wartet and w.seite.W["uhr"]["heute"] == "2027-02-03", "Nach einem falschen Stand geht es nicht weiter"
        assert w.stoerung or w.wo or w.seite.laufend == w.kern.laufend, "Nach einem falschen Stand hat die Seite nicht nachgefragt"
    return tu


def eingabe_ohne_uhrzeit(w):
    d = gesicherte_eingabe(w)
    if not d:
        return
    d["inhalt"]["zeiten"].pop("zeit")
    d["inhalt"]["frage"] = None
    w.platte.dateien["sicherung.json"] = json.dumps(d)
    w.app_weg()
    assert w.bild() == "Heute mit Satz", f"Aus der fehlenden Uhrzeit wurde still „Jetzt“: {w.bild()}"


def gleicher_abstand(w):
    """Reise nach Tunis: andere Zeitzone, derselbe Abstand. Sie steht im selben Schreiben wie die Dosis."""
    s = w.seite
    if s.S["frage"] and "tunis" not in w.gesehen:
        w.gesehen.append("tunis")
        w.u.zone = "Africa/Tunis"
        davor = w.kern.p["stand"]
        s.ja("pumpe")
        if not w.seite_tot and w.neue() and not w.wo:
            p = json.loads(w.platte.dateien["protokoll-1.json"])
            assert w.kern.p["stand"] == davor + 1 and w.kern.p["zeitzonen"][-1]["zone"] == "Africa/Tunis" and len(p["zeitzonen"]) == 1, "Die Zeitzone kam einzeln"
        return False
    return mahlzeit(w)


ABLAEUFE = [
    Ablauf("Mahlzeit 45 g, 4 IE, „Ja, mit der Pumpe“", mahlzeit, eine(None, 45, 4)),
    Ablauf("Dieselbe, Speichern scheitert dreimal", folge(tippe_nur, nur_einmal(dreifach), mahlzeit), eine(None, 45, 4)),
    Ablauf("Dieselbe, voller Speicher: auch die Eingabe wird nicht gesichert", folge(tippe_nur, nur_einmal(alles_voll), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("Platte meldet einen Fehler, hat aber geschrieben", folge(tippe_nur, nur_einmal(luege), mahlzeit), eine(None, 45, 4)),
    Ablauf("Zweimal schnell auf „Ja“", doppeltipp, eine(None, 45, 4)),
    Ablauf("„Ja“ und im selben Moment gesperrt, Antwort verloren", ja_und_sperren, eine(None, 45, 4)),
    Ablauf("Gesperrt, während Loop rechnet, 20 Minuten später zurück", folge(nur_einmal(ohne_rechnen), mahlzeit, nur_einmal(sperren), nur_einmal(mit_rechnen), nur_einmal(entsperren)), eine(None, 45, 4)),
    Ablauf("Gespeichert, danach auf 5 IE berichtigt", folge(mahlzeit, waehrend_rechnet(lambda w, id: aendern(w, id, dosis="5"))), eine(None, 45, 5)),
    Ablauf("Pause zuerst notiert, 45 g und 4 IE noch offen", pause_dann_mahlzeit, pruefe_pause),
    Ablauf("Alte Rückfrage wird nach dem Buchen noch einmal gesichert", alte_rueckfrage_merken, eine(None, 45, 4)),
    Ablauf("Eintrag ändern, nur die Dosis", lambda w: aendern(w, LETZTE, dosis="5"), lambda w: nur_diese(w, LETZTE, dosis=5, vergleich="da")),
    Ablauf("Eintrag ändern, andere Gramm, Vergleich fällt weg", lambda w: aendern(w, BEWERTET, kh="50"), lambda w: nur_diese(w, BEWERTET, gramm=50, vergleich="keiner", ohne_vergleich="geaendert")),
    Ablauf("Ändern scheitert dreimal beim Speichern", folge(nur_einmal(dreifach), lambda w: aendern(w, LETZTE, dosis="5")), lambda w: nur_diese(w, LETZTE, dosis=5)),
    Ablauf("Eintrag löschen", lambda w: loeschen(w, LETZTE), lambda w: [e for e in w.kern.p["eintraege"] if e["id"] == LETZTE and e["geloescht"]][0]),
    Ablauf("Vorzeitig abgebrochen, 3,5 von 6 IE", lambda w: sofort(w, fertig_abbruch, "eintrag_abbrechen", {"id": VERZ, "beim_oeffnen": {"alte_staende": 0}, "abgebrochen": T.format("12:21:00.000"), "menge": 3.5}), pruefe_abbruch),
    Ablauf("Bewerten", lambda w: sofort(w, fertig_note, "bewerten", {"id": LETZTE, "note": "passend"}), pruefe_note),
    Ablauf("Bewerten, Speichern scheitert dreimal", folge(nur_einmal(dreifach), lambda w: sofort(w, fertig_note, "bewerten", {"id": LETZTE, "note": "passend"})), pruefe_note),
    Ablauf("Besonderer Tag, ein älterer steht schon da", lambda w: sofort(w, fertig_tag, "besonderer_tag", {"datum": "2027-02-02", "besonders": True}), lambda w: [t["datum"] for t in w.kern.p["tage"]] == ["2027-01-31", "2027-02-02"] or 1 / 0),
    Ablauf("Wert ändern: 8 g ab 12:00", lambda w: sofort(w, fertig_wert, "wert_setzen", {"name": "Kohlenhydrate zu Insulin", "ab": T.format("12:00:00.000"), "zeilen": [["00:00", 8]], "angekuendigt": {"gilt_wieder": []}}), pruefe_wert),
    Ablauf("Notiz „Pod gewechselt“ mit Fenster danach", notiz_mit_fenster, pruefe_notiz),
    Ablauf("Zwei Mahlzeiten schnell hintereinander", folge(mahlzeit, lambda w: mahlzeit(w, "30", "3")), pruefe_zwei),
    Ablauf("Dosis berichtigt, während Loop noch rechnet", folge(nur_einmal(ohne_rechnen), mahlzeit, waehrend_rechnet(lambda w, id: aendern(w, id, dosis="5")), nur_einmal(mit_rechnen)), pruefe_berichtigt),
    Ablauf("Gelöscht, während Loop noch rechnet", folge(nur_einmal(ohne_rechnen), mahlzeit, waehrend_rechnet(loeschen), nur_einmal(mit_rechnen)), pruefe_geloescht),
    Ablauf("Loops Zahl kommt nach Ablauf der 10 Sekunden", folge(nur_einmal(ohne_rechnen), mahlzeit, nur_einmal(zu_spaet)), lambda w: einmal(45, 4, w)["loop"] is None or 1 / 0),
    Ablauf("Dosis gespeichert, Loops Zahl lässt sich nicht speichern", folge(nur_einmal(ohne_rechnen), mahlzeit, nur_einmal(zahl_nicht_speicherbar)), pruefe_keine_zahl),
    Ablauf("Über Nacht im Hintergrund, dann den Eintrag von gestern ändern", folge(mahlzeit, nur_einmal(mitternacht), waehrend_rechnet(lambda w, id: aendern(w, id, dosis="3"))), eine(None, 45, 3)),
    Ablauf("Zeitzone wechselt bei offener Rückfrage", zone, pruefe_zone),
    Ablauf("Der Kern speichert selbst etwas, die Seite weiß es nicht", kern_schreibt, eine(None, 45, 4)),
    Ablauf("Was in der Rückfrage steht, ändert sich vor dem „Ja“", anderes_geaendert, eine(None, 45, 4)),
    Ablauf("Dieselbe Nummer mit 5 statt 4 IE", falsche_seite, eine(None, 45, 4)),
    Ablauf("Mahlzeit offen, erst zwei Tage später wieder geöffnet", folge(tippe_nur, zwei_tage_spaeter), lambda w: (w.gesagt == "S4, nicht nochmal Insulin abgeben: zu_alt" and not w.neue()) or 1 / 0),
    Ablauf("Nachricht doppelt und eine alte hinterher", folge(tippe_nur, nur_einmal(doppelt_und_alt), mahlzeit), eine(None, 45, 4)),
    Ablauf("Lieblingsessen anlegen, danach die Mahlzeit", lieblingsessen, pruefe_fav),
    Ablauf("Leeres Blatt, verlassen, zurück", leeres_blatt, lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("Einrichtung ab Schritt 3 bis „Verbinden“", einrichten, pruefe_einrichtung, lage="einrichtung"),
    Ablauf("Neuestes Protokoll beim Start unlesbar", folge(mahlzeit, lambda w: mahlzeit(w, "30", "3"), nur_einmal(neueste_kaputt), mahlzeit, lambda w: mahlzeit(w, "30", "3")), pruefe_zwei),
    Ablauf("Angefangene Eingabe unlesbar", folge(tippe_nur, nur_einmal(eingabe_kaputt), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("Eingabe aus einer anderen Version (TestFlight)", folge(tippe_nur, nur_einmal(eingabe_andere_version), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("Eingabe zeigt auf einen Eintrag, den es nicht gibt", folge(tippe_nur, nur_einmal(eingabe_ohne_ziel), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("Die Seite stürzt mit der Eingabe jedes Mal ab", folge(tippe_nur, nur_einmal(zeichnen_scheitert), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    # seit Fassung 2
    Ablauf("„Läuft wieder“, Rückfrage offen, 40 Minuten weg", laeuft_wieder, pruefe_laeuft, lage="pause"),
    Ablauf("Loops Zahl lässt sich nicht speichern, danach Gramm ändern", folge(nur_einmal(ohne_rechnen), mahlzeit, nur_einmal(zahl_nicht_speicherbar), gramm_nach_schreibfehler), lambda w: einmal(50, 4, w)),
    Ablauf("Update direkt nach einer Dosis, „Fertig“ getippt", folge(mahlzeit, nur_einmal(update)), eine(None, 45, 4)),
    Ablauf("Update direkt nach einer Dosis, „Vergleich“ noch offen", folge(bis_vergleich, nur_einmal(update)), eine(None, 45, 4)),
    Ablauf("iPhone-Einstellungen geöffnet, Antwort verloren, viermal zurück", folge(nur_einmal(einstellungen_auf), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("Gesperrt, während die Seite lädt", folge(tippe_nur, nur_einmal(gesperrt_beim_laden), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("Auftrag liegt zweimal in der Reihe, der erste scheitert", zweimal_in_der_reihe, eine(None, 45, 4)),
    Ablauf("Der Kern sagt immer wieder „veraltet“", dreimal_veraltet, eine(None, 45, 4)),
    Ablauf("Sensorsuche endet, während das iPhone gesperrt ist", folge(nur_einmal(suche_im_hintergrund), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("„Test beenden“, Kevins Ja, neuer Eintrag, gesendet über „Daten“", folge(senden_ueber("AirDrop", True), kevin_sagt_ja, mahlzeit, senden_ueber("Nachrichten", False)), pruefe_test_ende),
    Ablauf("In New York die Uhrzeit eines Eintrags aus Zürich verstellt", uhrzeit_auf_reisen, lambda w: nur_diese(w, MAHL, zeit="2027-02-03T10:37:00.000+01:00", vergleich="da"), lage="reise"),
    Ablauf("„Nicht gespeichert“ steht da, dahinter ändert sich die Rückfrage", folge(tippe_nur, nur_einmal(dreifach), anders_hinter_dem_fehler), eine(None, 45, 4)),
    # seit Fassung 3
    Ablauf("Eintrag ändern, aber nichts anders", nichts_geaendert, lambda w: w.kern.p["eintraege"] == w.vorher["eintraege"] or 1 / 0),
    Ablauf("Mitternacht bei offener App, die Seite merkt es zuerst", folge(nur_einmal(neuer_tag_offen), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("„Ja“, gesperrt, der Zeitgeber der Seite feuert vor `rueckkehr`", ja_und_der_zeitgeber, eine(None, 45, 4)),
    Ablauf("Uhr an der Pumpe, Basalrate und Insulin geändert, danach Mahlzeit", folge(setze("pumpenuhr_setzen", UHR_AN, fertig_uhr), setze("wert_setzen", {"name": "Basalrate", "ab": T.format("12:00:00.000"), "zeilen": [["00:00", 1.1]], "angekuendigt": {"gilt_wieder": []}}, fertig_basal),
                                                                                       setze("insulin_setzen", {"name": "Fiasp", "ab": T.format("12:00:00.000")}, fertig_fiasp), mahlzeit), pruefe_loop_werte),
    Ablauf("Auf „Neue Uhrzeit“ geantwortet, erst 8 Stunden später gespeichert", hinweis_spaet_gespeichert, lambda w: [x["ab"] for x in w.kern.p["pumpenuhr"][1:]] == [HINWEIS_AN] or 1 / 0, lage="sommerzeit"),
    Ablauf("Wert mit derselben Zeit noch einmal bestätigt, App endet", wert_nochmal, lambda w: len(w.kern.p["werte"]) == len(w.vorher["werte"]) or 1 / 0),
    Ablauf("„Pod gewechselt“ zweimal in der Reihe, der erste scheitert, App endet", pod_zweimal_in_der_reihe, pruefe_notiz),
    Ablauf("Zwei Dosen schnell hintereinander, Loop rechnet eine nach der anderen", folge(nur_einmal(ohne_rechnen), mahlzeit, lambda w: mahlzeit(w, "30", "3"), zwei_dosen_an_loop, nur_einmal(mit_rechnen)), pruefe_zwei_an_loop),
    Ablauf("Beim App-Start ist die neueste Datei gesperrt", folge(mahlzeit, nur_einmal(datei_gesperrt)), eine(None, 45, 4)),
    Ablauf("Dieselbe Datei gesperrt, 45 g und 4 IE noch offen", folge(tippe_nur, nur_einmal(datei_gesperrt), mahlzeit), eine(None, 45, 4)),
    Ablauf("Nach der Rückkehr antwortet die Seite nicht mehr", folge(tippe_nur, nur_einmal(seite_haengt), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("Ein Stand passt nicht, mitten im Betrieb", folge(tippe_nur, nur_einmal(stand_passt_nicht(False)), mahlzeit), eine(None, 45, 4)),
    Ablauf("Ein Stand passt nicht, gleich beim Laden", folge(tippe_nur, nur_einmal(stand_passt_nicht(True)), mahlzeit), eine(None, 45, 4)),
    Ablauf("In der angefangenen Eingabe fehlt die Uhrzeit", folge(tippe_nur, nur_einmal(eingabe_ohne_uhrzeit), mahlzeit), lambda w: einmal(45, 4, w, uhrzeit=False)),
    Ablauf("Andere Zeitzone mit demselben Abstand, dann „Ja“", gleicher_abstand, eine(None, 45, 4)),
]


# ---------------------------------------------------------------- Einzelne Regeln, ohne Störung

def pruefe_verstellen(zahl=3000):
    """Uhrzeitwahl auf Reisen: hin und zurück ergibt dieselbe Zeit, und ohne Zeitumstellung dazwischen springt die Anzeige um genau so viel."""
    z = ms_.random.Random(5)
    zonen = lage("reise")["umgebung"]["zonen"]
    u = m.Umgebung("2027-03-29T12:00:00.000+02:00", "Europe/Zurich", zonen)
    for _ in range(zahl):
        reihe = z.sample(list(zonen), z.randrange(1, 4))
        s = Seite(None)
        s.W = {"uhr": {"zonen": [{"zone": n, "abstaende": [{"ab": m.zp(a, v), "abstand": v} for a, v in u.zonen[n]]} for n in reihe]}}
        t = m.ms("2027-03-27T00:00:00.000+01:00") + z.randrange(0, 60 * m.STUNDE)
        text = m.zp(t, u.versatz(t, z.choice(reihe)))
        d = 5 * z.randrange(-300, 300)
        # Der Kern nimmt für dieselbe Zeit dieselbe Zeitzone, sonst zeigte die Seite eine andere Uhrzeit, als er speichert
        k = m.Kern.__new__(m.Kern)
        k.p, k.u = {"zeitzonen": [{"ab": m.zp(0, 0), "zone": n} for n in reversed(reihe)]}, m.Umgebung(u.jetzt, reihe[0], zonen)
        zone = s.zone_von(text)
        assert k._zone_zu(text) == zone["zone"], (reihe, text, k._zone_zu(text), zone["zone"])
        assert k._plus(text, d * m.MIN)[:16] == s.verstelle(text, d, zone)[:16], (reihe, text, d)
        neu = s.verstelle(text, d, zone)
        wand = lambda x: m.minute(m.ms(x)) + m.abstand_von(x)
        assert m.minute(m.ms(neu)) - m.minute(m.ms(text)) == d, (reihe, text, d, neu)
        assert m.abstand_von(neu) != m.abstand_von(text) or wand(neu) - wand(text) == d, (reihe, text, d, neu)
        zurueck = s.verstelle(neu, -d, zone)
        assert m.minute(m.ms(zurueck)) == m.minute(m.ms(text)) and zurueck[23:] == text[23:], (reihe, text, d, neu, zurueck)
    return zahl


def pruefe_waechter():
    """Hat ein Auftrag im Kern einen Fehler, wird nichts geschrieben. Hier werden sieben Fehler nacheinander eingebaut."""
    def weg(p, i):
        p["eintraege"].pop(0)

    def doppelt(p, i):
        p["eintraege"].append(copy.deepcopy(p["eintraege"][0]))

    def falsche_zeit(p, i):
        p["eintraege"][0]["zeit"] = T.format("10:00:00.000")

    def ohne_alten_stand(p, i):
        p["eintraege"][0]["dosis"] = 9

    def bewertung_weg(p, i):
        next(e for e in p["eintraege"] if e["bewertungen"])["bewertungen"] = []

    def alle_tage(p, i):
        p["tage"] = [{"datum": f"2027-02-0{k}", "besonders": True} for k in (1, 2, 3)]

    def neue_in_der_zukunft(p, i):
        p["pumpe"].append({**p["pumpe"][0], "id": kennung(), "beginn": T.format("14:00:00.000"), "eingabe": T.format("12:41:33.412")})

    fehler = (weg, doppelt, falsche_zeit, ohne_alten_stand, bewertung_weg, alle_tage, neue_in_der_zukunft)
    for f in fehler:
        w = Welt()
        w.neue_seite()
        davor, w.kern._bewerten = dict(w.platte.dateien), f
        w.seite.sofort("bewerten", {"id": MAHL, "note": "passend"})
        a = w.seite.W["antwort"]
        assert not a["ok"] and a["grund"] == "speichern" and a["was"].startswith("waechter") and w.seite.S["meldung"].startswith("S4"), f"{f.__name__}: {a}"
        assert w.platte.dateien["protokoll.json"] == davor["protokoll.json"], f"{f.__name__} steht auf der Platte"
    return len(fehler)


def pruefe_sensorlagen():
    """Jede Lage von Sensor, Suche, Bluetooth und letztem Wert: Der Stand passt immer, und es steht das Richtige da."""
    letzte = (None, {"art": "wert", "wert": 122, "zeit": T.format("12:18:00.000")}, {"art": "tief", "wert": None, "zeit": T.format("12:18:00.000")}, {"art": "hoch", "wert": None, "zeit": T.format("12:18:00.000")})
    zahl = 0
    for letzter in letzte:
        for da in (True, False):
            for seit in (None, 1, 14, 16, 400):
                for lagen in ([], ["bluetooth_aus"], ["bluetooth_verboten"]):
                    for jetzt in ({"zustand": "alt", "letzter": letzter}, {"zustand": "wert", "wert": 122, "pfeil": "→", "wort": "stabil"}, {"zustand": "tief"}, {"zustand": "hoch"}):
                        w = Welt()
                        w.u.zucker, w.u.sensor_da, w.u.suche_seit, w.u.lagen = dict(jetzt), da, seit and w.u.jetzt - seit * m.MIN, list(lagen)
                        n = w.kern.stand("minute")
                        f = m.pruefe_stand(n)
                        assert f is None, (letzter, da, seit, lagen, jetzt, f)
                        z, s = n["zucker"]["zustand"], n["sensor"]
                        frisch = jetzt["zustand"] != "alt"
                        sucht = seit is not None and seit <= 15 and not lagen and not frisch
                        assert z == (jetzt["zustand"] if frisch else "suche" if sucht else "alt" if letzter else "kein_sensor"), (letzter, da, seit, lagen, jetzt, z)
                        assert s["suche"] == sucht and s["nicht_gefunden"] == (seit is not None and not sucht and not frisch), (seit, lagen, jetzt, s)
                        zahl += 1
    return zahl


def pruefe_fristen():
    """Eine Reihe für alles: 10 Sekunden je Rechnung ab ihrem Beginn, 30 Sekunden bis sie dran ist, 5 Sekunden Abgleich."""
    def zwei():
        w = Welt()
        w.neue_seite()
        ohne_rechnen(w)
        for g, d in ((45, 4), (30, 3)):
            while w.seite.S["blatt"] != "vergleich":
                mahlzeit(w, str(g), str(d))
            w.seite.fertig()
        a, b = [e["id"] for e in w.kern.p["eintraege"][-2:]]
        assert list(w.kern.rechnungen) == [a, b] and w.kern.rechnet_gerade()[0] == a
        return w, a, b

    vergleich = lambda w, id: next(e for e in w.kern.p["eintraege"] if e["id"] == id)["vergleich"]
    w, a, b = zwei()
    w.u.jetzt += 9_900
    w.loop_fertig()
    assert vergleich(w, a) == "da" and w.kern.rechnet_gerade()[0] == b
    assert w.seite.eintrag(a)["vergleich"] == "da", "Die erste Zahl wartet auf die zweite Rechnung"
    w.u.jetzt += 9_900      # die zweite wartet seit 19,8 Sekunden, rechnet aber erst seit 9,9
    w.kern.pruefe_fristen()
    assert vergleich(w, b) == "rechnet", "Die Zeit in der Reihe zählt zur Rechnung"
    w.u.jetzt += 200
    w.kern.pruefe_fristen()
    assert vergleich(w, b) == "keiner" and not w.kern.rechnungen, "Nach 10 Sekunden ist Schluss"
    assert w.kern._wirkt(), "Nach der abgebrochenen Rechnung fehlt der Abgleich"
    w, a, b = zwei()
    w.kern.laeuft["beginn"] += 25_000      # die erste hängt an etwas vor ihr
    w.u.jetzt += 30_100
    w.kern.pruefe_fristen()
    assert vergleich(w, b) == "keiner", "Nach 30 Sekunden in der Reihe ist Schluss"
    w = Welt()
    w.neue_seite()
    w.kern.langsam = True
    gesehen = []
    echt, w.kern.an_seite = w.kern.an_seite, lambda t: (gesehen.append(json.loads(t)), echt(t))
    ohne_rechnen(w)
    while w.seite.S["blatt"] != "vergleich":
        mahlzeit(w, "45", "4")
    id, nr = w.kern.rechnet_gerade() if w.kern.rechnet_gerade() else (w.kern.p["eintraege"][-1]["id"], 1)
    gesehen.clear()
    w.kern.zahl_eintragen({"id": id, "rechnung": nr, "ergebnis": {"art": "keine", "grund": "unklar", "fehler": None}})
    assert not gesehen, "Die Zahl kommt vor dem Abgleich"
    w.u.jetzt += 5_100
    w.kern.pruefe_fristen()
    assert [(n["anlass"], n["wirkt"]) for n in gesehen] == [("zahl", None)], "Nach 5 Sekunden kommt die Zahl auch ohne Abgleich, „Wirkt noch“ ist leer"

    # iOS hält die App an, während beide warten: Danach ist jede Frist um. Keine rechnet noch, sonst nähme Loop für eine Dosis von vorhin den Zucker von jetzt
    for zahl_zuerst in (False, True):
        w, a, b = zwei()
        nr = w.kern.rechnungen[a]
        w.u.jetzt += 60_000
        if zahl_zuerst:
            assert not w.kern.zahl_eintragen({"id": a, "rechnung": nr, "ergebnis": {"art": "keine", "grund": "alt", "fehler": None}}), "Eine Zahl nach Ablauf der 10 Sekunden gilt"
        else:
            w.kern.pruefe_fristen()
        assert vergleich(w, a) == vergleich(w, b) == "keiner" and not w.kern.rechnungen and w.kern.laeuft is None, "Eine abgelaufene Rechnung fängt noch an"
        assert w.kern.loop == w.kern._soll() and w.kern._wirkt(), "Danach fehlt der Abgleich"
    # Loop meldet einen Fehler oder schweigt 20 Sekunden: „Wirkt noch“ bleibt leer, die nächste Minute versucht es wieder
    w = Welt()
    w.neue_seite()
    w.kern.langsam = True
    w.kern.minute()
    w.kern.abgleich_fertig(gelungen=False)
    assert w.kern.laeuft is None and w.kern._wirkt() is None, "Ein gescheiterter Abgleich zählt als gelungen"
    w.kern.langsam = False
    w.kern.minute()
    assert w.kern._wirkt() and w.seite.W["wirkt"]
    pruefe_rundung()      # von hier aus, denn wie das hier greift sie ins Innere des Modells. Der Kern aus Swift hat dafür eigene Tests


def pruefe_rundung():
    """„Wirkt noch“ wird nur im Kern gerundet, zur nächsten Stufe und nie auf „−0“ (4.1)."""
    k = nur_kern()[0]
    for insulin, essen, soll in ((1.3499, 23.47, (1.3, 23)), (1.35, 23.5, (1.4, 24)), (-0.04, 0.4, (0, 0)), (-0.26, 17.5, (-0.3, 18)), (2.1, 18, (2.1, 18))):
        k.wirkung = {"insulin": insulin, "essen": essen, "insulin_kurve": [insulin / 3] * 25, "essen_kurve": [essen / 3] * 25}
        n = k.stand("minute")["wirkt"]
        assert (n["insulin"], n["essen"]) == soll, n
        assert all(round(x, 2) == x and str(x) != "-0.0" for x in (n["insulin"], n["essen"], *n["insulin_kurve"], *n["essen_kurve"])), n


def nur_kern(name="normal", protokoll=None, jetzt=None, dateien=None):
    """Ein Kern ohne Seite, dazu alles, was er hinausschickt. Auch der aus Swift läuft hier (`bau/kern/anschluss.py`)."""
    l, post = lage(name), []
    u = m.umgebung_aus(l["umgebung"])
    u.jetzt = m.ms(jetzt) if jetzt else u.jetzt
    platte = m.Platte({"protokoll.json": json.dumps(protokoll or l["protokoll"]), **{k: json.dumps(v) for k, v in (dateien or {}).items()}})
    return m.Kern(platte, u, lambda t: post.append(json.loads(t))), u, platte, post


def auftrag(k, u, name, inhalt, nummer=None):
    """Schickt einen Auftrag ohne Seite, so wie sie es täte. Gibt die Nummer zurück."""
    nummer = nummer or kennung()
    a = {"bruecke": 1, "auftrag": name, "nummer": nummer, "jetzt": u.jetzt_text(), "inhalt": inhalt}
    if m.SCHEMA["x-auftraege"][name]["bucht"]:
        a.update(basis=k.p["stand"], danach={"folge": k._sicherung()["folge"] + 1, "inhalt": None})
    k.empfange(json.dumps(a))
    return nummer


def pruefe_senden():
    """„Bitte Daten an Kevin senden“ (4.1): genau 72 Stunden nach dem letzten Senden, vorher nach dem Testbeginn. Der Kern rechnet es selbst."""
    p = lage("sommerzeit")["protokoll"]
    beginn = "2027-03-27T12:00:00.000+01:00"      # dazwischen springt die Uhr vor: 72 Stunden sind hier 13 Uhr
    p.update(test_beginn=beginn, geschrieben=beginn)
    for l in ("werte", "insulin", "pumpenuhr"):
        p[l] = [{**x, "ab": beginn, "eingabe": beginn} for x in p[l]]
    p["merker"]["uhr_antwort"].update(um=beginn, iphone_abstand=120)
    um = m.ms("2027-03-30T13:00:00.000+02:00")

    def steht_da(k):
        n = k.stand("minute")
        assert m.pruefe_stand(n) is None, m.pruefe_stand(n)
        falsch = [l for l in n["lagen"] if l != "senden"] if "senden" in n["lagen"] else ["senden", *n["lagen"]]
        falsch = {**n, "lagen": falsch, "hinweis": next((l for l in m.Kern.LAGEN if l in falsch), None)}
        assert m.pruefe_stand(falsch) == ("passt_nicht", "lagen.senden"), "Ein Stand mit falschem `senden` fällt nicht auf"
        assert ("senden" in n["lagen"]) == (n["hinweis"] == "senden") or n["hinweis"] in m.Kern.LAGEN[:m.Kern.LAGEN.index("senden")], n["hinweis"]
        return "senden" in n["lagen"]

    k, u, platte, _ = nur_kern("sommerzeit", p, "2027-03-29T12:00:00.000+02:00")
    u.lagen = ["senden"]      # was die Hülle dazu sagt, zählt nicht
    assert not steht_da(k)
    u.lagen = []
    for jetzt, soll in ((um - 1, False), (um, True)):
        u.jetzt = jetzt
        assert steht_da(k) == soll, u.jetzt_text()
    u.lagen = ["bluetooth_aus"]
    assert steht_da(k) and k.stand("minute")["hinweis"] == "bluetooth_aus"
    u.lagen, platte.scheitert = [], {"gesendet.json": 1}
    k.gesendet("AirDrop", False)
    assert steht_da(k), "Das Senden ließ sich nicht aufschreiben, also gilt es als nicht gesendet"
    k.gesendet("AirDrop", False)
    assert not steht_da(k)
    for dazu, soll in ((72 * m.STUNDE - 1, False), (1, True)):
        u.jetzt += dazu
        assert steht_da(k) == soll, u.jetzt_text()
    k.gesendet("Nachrichten", True)
    platte.dateien["gesendet.json"] = "{"
    assert steht_da(m.Kern(platte, u)), "Ist gesendet.json kaputt, zählt der Testbeginn"
    k, *_ = nur_kern("einrichtung")
    assert k.stand("minute")["lagen"] == []


def pruefe_ansehen():
    """Eine Umstellung mit eingetragenem Ende (6.3 Nr. 5): Wer sie nur ansah, sieht sie nach dem Neuladen wieder. Die Uhrzeitwahl für das Ende geht zu."""
    vorlage = json.load(open(f"{m.ORDNER}/gut/sichern-laeuft-wieder-frage-offen.json", encoding="utf-8"))["inhalt"]
    id = vorlage["inhalt"]["bezug"]["id"]
    for blatt in ("eintrag", "zeit"):
        for wie in ("läuft noch", "beendet", "gelöscht", "nie dagewesen"):
            p = lage("pause")["protokoll"]
            x = next(x for x in p["pumpe"] if x["id"] == id)
            if wie == "beendet":
                x.update(ende=T.format("12:10:00.000"), ende_eingabe=T.format("12:11:00.000"))
            elif wie == "gelöscht":
                x.update(geloescht=T.format("12:11:00.000"))
            elif wie == "nie dagewesen":
                p["pumpe"].remove(x)
            s = {"format": 1, **copy.deepcopy(vorlage)}
            if blatt == "eintrag":
                s["inhalt"].update(blatt="eintrag", frage=None, zeiten={}, felder={})
            k, u, platte, post = nur_kern("pause", p, dateien={"sicherung.json": s})
            auftrag(k, u, "laden", {"seite": "Testfassung 1"})
            n = next(n for n in post if n["anlass"] == "laden")
            da = wie == "läuft noch" or wie == "beendet" and blatt == "eintrag"
            assert bool(n["sicherung"]["inhalt"]) == da, f"{blatt}, {wie}"
            assert ("aenderung_fehlt" in n["lagen"]) == (wie == "nie dagewesen"), f"{blatt}, {wie}: Satz „fehlt vielleicht“"
            assert n["stand"] == k.p["stand"], "Beim Weglegen schreibt er, dann gilt schon die neue Standnummer"


def pruefe_laden():
    """Dasselbe `laden` noch einmal ist dieselbe Seite und zählt nie als Versuch. Eine neue Nummer schon (3.5, 6.3 Nr. 1)."""
    s = {"format": 1, **json.load(open(f"{m.ORDNER}/gut/sichern-laeuft-wieder-frage-offen.json", encoding="utf-8"))["inhalt"]}
    k, u, platte, post = nur_kern("pause", dateien={"sicherung.json": s})
    seite = {"seite": "Testfassung 1"}

    def lade(nummer=None):
        post.clear()
        nummer = auftrag(k, u, "laden", seite, nummer)
        return nummer, next(n for n in post if n["anlass"] == "laden")["sicherung"]["inhalt"]

    nummer, da = lade()
    for _ in range(5):
        u.jetzt += 15_000
        assert lade(nummer)[1] == da and da, "Nach dem dritten Mal liegt die Eingabe weg, obwohl es dieselbe Seite war"
    assert json.loads(platte.dateien["start.json"]) == {"versuche": 1}
    auftrag(k, u, "gezeichnet", {"laufend": k.laufend, "ok": True, "zeichen": 400})
    assert "start.json" not in platte.dateien
    lade(nummer)
    assert "start.json" not in platte.dateien, "Ein spätes, gleiches `laden` zählt nach dem Zeichnen als neuer Versuch"
    assert lade()[1] and lade()[1] and not lade()[1], "Beim dritten neuen Versuch liegt die Eingabe weg"


def pruefe_zone_im_schreiben():
    """Eine neue Zeitzone steht im selben Schreiben wie das, was der Kern gerade bucht, auch bei Loops Zahl. Schreibt er im Protokoll nichts, kommt sie für sich (2.3)."""
    k, u, platte, post = nur_kern()

    def reise(zone, tu):
        davor, u.zone = k.p["stand"], zone
        tu()
        assert k.p["zeitzonen"][-1]["zone"] == zone and k.p["stand"] == davor + 1, f"{zone}: {k.p['stand'] - davor}-mal geschrieben"

    dosis = json.load(open(f"{m.ORDNER}/gut/eintrag_anlegen-mahlzeit.json", encoding="utf-8"))["inhalt"]
    auftrag(k, u, "eintrag_anlegen", dosis)
    id, nr = k.rechnet_gerade()
    reise("America/New_York", lambda: k.zahl_eintragen({"id": id, "rechnung": nr, "ergebnis": {"art": "keine", "grund": "unklar", "fehler": None}}))
    k.gesendet("AirDrop", True)
    reise("Europe/Zurich", lambda: auftrag(k, u, "kevin_bestaetigt", {}))
    assert post[-1]["antwort"]["geschrieben"] and post[-1]["daten"]["test_ende"] == 2
    reise("Europe/London", lambda: auftrag(k, u, "sicherung_verwerfen", {"folge": 1, "warum": "feld"}))
    reise("America/New_York", lambda: k.empfange(json.dumps({"bruecke": 1, "auftrag": "gibt_es_nicht", "nummer": kennung(), "jetzt": u.jetzt_text(), "inhalt": {}})))
    assert post[-1]["antwort"]["grund"] == "unbekannt"


def pruefe_abdruck():
    """4 und 4.0 sind dieselbe Zahl und geben denselben Abdruck (2.3). Sonst hieße dieselbe Nachricht beim zweiten Mal `nummer_vergeben`."""
    k, u, platte, post = nur_kern()
    i = json.load(open(f"{m.ORDNER}/gut/eintrag_anlegen-mahlzeit.json", encoding="utf-8"))["inhalt"]
    nummer = auftrag(k, u, "eintrag_anlegen", {**i, "dosis": 4})
    auftrag(k, u, "eintrag_anlegen", {**i, "dosis": 4.0}, nummer)
    assert post[-1]["antwort"]["schon_gebucht"], post[-1]["antwort"]


def pruefe_ziffern():
    """Ziffern, Komma und Löschtaste zählen auch bei altem Stand und während die Seite einen holt. Alles andere holt zuerst (4.3, Entscheidung 47)."""
    holt = lambda w: [json.loads(t)["auftrag"] for t in w.stau].count("stand_holen")
    for warum in ("alt", "tag"):
        for antwort_kommt in (True, False):
            w = Welt()
            w.neue_seite()
            s = w.seite
            if warum == "tag":
                w.u.jetzt = m.ms(T.format("23:59:50.000"))
                w.kern.minute()
            s.oeffne("eintragen")
            s.taste("kh", "4")
            zeit = s.S["zeiten"]["zeit"]
            w.u.jetzt += 20_000 if warum == "tag" else 4 * m.MIN
            w.stau = []      # der Kern lässt sich Zeit
            s.taste("kh", "5")
            assert s.S["felder"]["kh"] == "45" and not s.wartet, "Bei altem Stand geht eine Ziffer verloren"
            s.fragen("dosis")
            assert s.wartet["name"] == "stand_holen" and s.wartet["inhalt"]["warum"] == warum and not s.S["frage"], "Bei altem Stand rechnet sie die Rückfrage, statt zuerst zu holen"
            for zeichen in ("4", "1", "weg"):
                s.taste("dosis", zeichen)
            s.fragen("dosis")
            s.fertig()
            f = s.S["felder"]
            assert (f["kh"], f["dosis"], s.S["blatt"], s.S["frage"], holt(w)) == ("45", "4", "eintragen", None, 1), "Beim Holen zählt eine Ziffer nicht oder etwas anderes schon"
            if antwort_kommt:
                w.stau_weg()
                assert not s.wartet and s.W["uhr"]["heute"] == w.u.jetzt_text()[:10]
            else:
                w.seite_neu(15_000)      # keine Antwort: Sie fängt von vorn an, und was sie dabei getippt hat, ist gesichert
                s = w.seite
            f = s.S["felder"]
            assert (f["kh"], f["dosis"], s.S["zeiten"]["zeit"]) == ("45", "4", zeit), f"Nach dem Holen steht etwas anderes da: {f}"
            s.fragen("dosis")
            w.stau = []
            s.ja("pumpe")
            davor = json.dumps(s.S)
            s.taste("kh", "9")
            assert json.dumps(s.S) == davor, "Eine Ziffer zählt, während gebucht wird"
            w.stau_weg()
            e = w.neue()
            assert len(e) == 1 and (e[0]["gramm"], e[0]["dosis"], e[0]["zeit"]) == (45, 4, zeit), e


def pruefe_ohne_abgleich():
    """Notiz und Fingertest stehen nicht in Loops Speicher: „Wirkt noch“ bleibt auch beim Löschen stehen (3.4, 4.1)."""
    for name in ("notiz_loeschen", "fingertest_loeschen", "eintrag_loeschen"):
        k, u, platte, post = nur_kern()
        auftrag(k, u, name, json.load(open(f"{m.ORDNER}/gut/{name}.json", encoding="utf-8"))["inhalt"])
        n = next(n for n in post if n["antwort"])
        assert n["antwort"]["geschrieben"] and bool(n["wirkt"]) == (name != "eintrag_loeschen"), name


def pruefe_abstand_fuer_loop():
    """Loop bekommt immer eine Zeitzone, die es in iOS gibt, mit derselben Uhrzeit am Tag."""
    for a in (1495, 1500, 840, 841, 60, 0, -300, -840, -841, -1440):
        b = m.abstand_fuer_loop(a)
        assert abs(b) <= 1080 and (a - b) % 1440 == 0, (a, b)
    assert m.abstand_fuer_loop(1495) == 55 and m.abstand_fuer_loop(840) == 840


def pruefe_fruehere_staende():
    """Das letzte Ersetzen scheitert fünfmal hintereinander: Kein guter Stand fällt hinaus, und die Hauptdatei ist nie weg."""
    w = Welt()
    w.neue_seite()
    for i in range(4):
        neu = copy.deepcopy(w.kern.p)
        neu["merker"]["aenderung_fehlt"] = w.u.zp(w.u.jetzt + i)
        w.kern._schreibe(neu)
    namen = ("protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json")
    w.platte.scheitert = {"protokoll.json": 5}
    gesehen = []
    for _ in range(5):
        assert not w.kern._schreibe(copy.deepcopy(w.kern.p))
        gesehen.append([w.platte.dateien[n] for n in namen])
    assert all(g == gesehen[0] for g in gesehen) and len(set(gesehen[0])) == 3 and gesehen[0][0] == gesehen[0][1], "Mit jedem Versuch rückt ein Stand hinaus"
    return 5


def weg(w):
    try:
        w.app_weg()
    except m.AppEnde:
        weg(w)


def lauf(a, stoerung=None, stelle=0, nochmal=0):
    w = Welt(stoerung, stelle, a.lage, nochmal)
    w.erlaubte_zeiten |= {T.format("12:41:00.000")[:16], T.format("12:42:00.000")[:16]}
    for runde in range(150):
        try:
            if w.seite is None:
                w.neue_seite()
            if runde == 0:
                w.bilder.clear()
                continue
            fertig = a.schritt(w)
            w.nach_dem_tipp()
        except m.AppEnde:
            w.platte.gesperrt = set()      # beim nächsten Öffnen ist jede Datei frei
            weg(w)
            continue
        except SeiteWeg:
            try:
                w.seite_neu()
            except m.AppEnde:
                weg(w)
            continue
        if fertig:
            break
    else:
        raise AssertionError("kommt nie ans Ende")
    w.pruefe_immer()
    a.pruefe(w)
    return w


def einzelne():
    """Erst beim Aufruf nachgesehen: Für den Kern aus Swift ersetzt `anschluss.py` die vier, die ins Innere des Modells greifen."""
    return (pruefe_verstellen, pruefe_waechter, pruefe_abstand_fuer_loop, pruefe_sensorlagen, pruefe_fristen, pruefe_fruehere_staende, pruefe_senden, pruefe_ansehen, pruefe_laden, pruefe_zone_im_schreiben, pruefe_abdruck, pruefe_ohne_abgleich, pruefe_ziffern)


def main():
    doppelt = "--doppelt" in sys.argv
    teil = next((x.split("=")[1].split("/") for x in sys.argv if x.startswith("--teil=")), (1, 1))
    liste = ABLAEUFE[int(teil[0]) - 1::int(teil[1])]
    fehler, zahl, zeilen = [], 0, []
    if teil[0] in (1, "1"):
        for f in einzelne():
            try:
                f()
            except AssertionError as x:
                fehler.append(f"{f.__name__}: {x}")
    for a in liste:
        m.GEPRUEFT.clear()
        ms_.zufall.seed(7)
        try:
            stellen = lauf(a).zaehler
        except Exception as x:
            fehler.append(f"{a.name}, ohne Störung: {type(x).__name__} {x}")
            continue
        bilder = {}
        for art in () if doppelt else ("app", "seite", "antwort"):
            gesehen = collections.Counter()
            for stelle in range(1, stellen + 1):
                ms_.zufall.seed(7)
                zahl += 1
                try:
                    w = lauf(a, art, stelle)
                    if w.wo:
                        gesehen[w.bilder[0] if w.bilder else "nichts zu merken"] += 1
                except Exception as x:
                    fehler.append(f"{a.name}, {art} an Stelle {stelle}: {type(x).__name__} {x}")
            bilder[art] = gesehen
        for stelle in range(1, stellen + 1 if doppelt else 0):      # zweimal kurz hintereinander
            for abstand in (1, 2, 3, 5):
                for art in ("app", "seite"):
                    ms_.zufall.seed(7)
                    zahl += 1
                    try:
                        lauf(a, art, stelle, abstand)
                    except Exception as x:
                        fehler.append(f"{a.name}, {art} an Stelle {stelle} und {abstand} später: {type(x).__name__} {x}")
        zeilen.append((a.name, stellen, bilder))
    if "--tabelle" in sys.argv:
        namen = {"vergleich": "„Vergleich“", "eintragen": "„Eintragen“", "eintrag": "„Eintrag“", "fav": "„Lieblingsessen“", "Heute": "„Heute“", "Heute mit Satz": "„Heute“ mit dem Satz", "nichts zu merken": "unverändert"}
        for nr, (n, s, b) in enumerate(zeilen, 1):
            print(f"| {nr} | {n} | {s} | " + ", ".join(f"{namen.get(k, k)} {v}" for k, v in b["app"].most_common()) + " |")
    for f in fehler[:40]:
        print("FEHLER", f)
    print(f"{len(liste)} Abläufe, {zahl} {'doppelte ' if doppelt else ''}Störungen: {'alles genau einmal da' if not fehler else str(len(fehler)) + ' Fehler'}")
    return 1 if fehler else 0


if __name__ == "__main__":
    sys.exit(main())
