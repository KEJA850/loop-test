"""Kleines Modell der Seite: nur, wann sie was schickt und was sie mit einer Antwort tut.

Bildschirme und Regeln der Vorlage sind hier auf das Nötigste gekürzt. Es prüft den Vertrag, nicht die Vorlage.
"""
import copy
import json
import random

import modell_kern as m


class SeiteWeg(BaseException):
    """iOS hat die Webansicht weggeworfen."""


zufall = random.Random(1)
# Nur diese schickt sie bei der Rückkehr noch einmal. Alles andere täte ein zweites Mal etwas, zum Beispiel die Fotowahl öffnen
SPEICHERT = {n for n, x in m.SCHEMA["x-auftraege"].items() if x["bucht"]} | {"aussehen_setzen", "foto_entfernen", "lieblingsessen_setzen", "lieblingsessen_loeschen", "notizart_zeigen"}
# Diese Rückfragen rechnet das Modell neu, sobald ein Stand kommt
RECHNET_NEU = ("dosis", "aendern", "laeuft")


def kennung():
    h = f"{zufall.getrandbits(128):032X}"
    return f"{h[:8]}-{h[8:12]}-4{h[13:16]}-{'89AB'[int(h[16], 16) % 4]}{h[17:20]}-{h[20:]}"


def start(**mehr):
    return {"ansicht": "heute", "blatt": None, "teile": {}, "bezug": None, "frage": None, "zeiten": {}, "felder": {}, "meldung": "", **mehr}


class Seite:
    def __init__(self, welt):
        self.welt, self.W, self.S, self.wartet, self.laufend, self.folge = welt, None, start(), None, 0, 0
        self.laden_text, self.gescheitert, self.zuletzt, self.schlecht = None, None, None, 0

    def lade(self):
        self.schicke("laden", {"seite": "Testfassung 1"})

    # ---- hinüber

    def jetzt(self):
        """Die eigene Uhr läuft weiter, den Abstand kennt die Seite aber nur aus dem letzten Stand."""
        return m.zp(self.welt.u.jetzt, m.abstand_von(self.W["uhr"]["jetzt"])) if self.W else self.welt.u.jetzt_text()

    def schicke(self, name, inhalt, nummer=None, **mehr):
        text = json.dumps({"bruecke": 1, "auftrag": name, "nummer": nummer or kennung(), "jetzt": self.jetzt(), **mehr, "inhalt": inhalt}, ensure_ascii=False)
        if name == "laden":
            self.laden_text = text
        if self.wartet and self.wartet["nummer"] == nummer:
            self.wartet["nachricht"] = text
        self.welt.zum_kern(text)

    def umschlag(self, S):
        """Was gesichert wird. Ein leeres Blatt ist nichts, mit offener Rückfrage ist es nie leer."""
        leer = S["blatt"] == "eintragen" and not any(S["felder"].get(k) for k in ("kh", "dosis", "umstellung", "favname")) or S["blatt"] == "zeit" and not S["felder"].get("verstellt") or S["blatt"] == "verbinden"
        if not S["frage"] and (not S["blatt"] or leer):
            return None
        felder = {k: v for k, v in S["felder"].items() if k != "verstellt"}
        return {"version": 1, "um": self.jetzt(), "ansicht": S["ansicht"], "blatt": S["blatt"], "teile": [{"teil": k, **t} for k, t in S["teile"].items()], "bezug": S["bezug"], "frage": S["frage"], "zeiten": S["zeiten"], "felder": felder}

    def sichere(self):
        self.folge += 1
        self.schicke("sichern", {"folge": self.folge, "inhalt": self.umschlag(self.S)})

    def gesperrt(self, ziffer=False):
        """Vom Tippen bis zur Antwort nimmt sie nichts an. Jeder Tipp fragt hier zuerst. Ist der Stand zu alt, holt sie erst einen, und der Tipp zählt nicht.

        Nur Ziffern, Komma und Löschtaste zählen immer, auch während sie einen Stand holt (4.3). Eine verschluckte machte aus „45“ „5“.
        """
        if self.W is None or self.wartet and not (ziffer and self.wartet["name"] == "stand_holen"):
            return True
        return not ziffer and self._hole_falls_alt()

    def _hole_falls_alt(self):
        tag = self.jetzt()[:10] != self.W["uhr"]["heute"]
        if not tag and abs(self.welt.u.jetzt - self.zuletzt) <= 3 * m.MIN:
            return False
        self._bitte("stand_holen", {"warum": "tag" if tag else "alt"})
        return True

    def buche(self, name, inhalt, nummer, danach):
        """Sperrt sofort. Der alte Bildschirm bleibt, bis die Antwort da ist."""
        self.folge += 1
        self.wartet = {"name": name, "inhalt": inhalt, "nummer": nummer, "danach": danach, "text": (self.S["frage"] or {}).get("text"), "versuch": 0}
        self._ab()

    def _ab(self):
        w = self.wartet
        self.schicke(w["name"], w["inhalt"], w["nummer"], basis=self.W["stand"], danach={"folge": self.folge, "inhalt": self.umschlag(w["danach"])})

    def bitte(self, name, inhalt, danach=None):
        """Auftrag ohne Buchung. Auch darauf wartet sie."""
        if not self.gesperrt():
            self._bitte(name, inhalt, danach)

    def _bitte(self, name, inhalt, danach=None):
        nummer = kennung()
        self.wartet = {"name": name, "inhalt": inhalt, "nummer": nummer, "danach": danach, "text": None, "versuch": 0}      # ohne `danach` bleibt alles, wie es dann gerade ist
        self.schicke(name, inhalt, nummer)

    # ---- herüber

    def vom_kern(self, text):
        n = json.loads(text)
        if n["laufend"] <= self.laufend:
            return      # doppelt oder zu spät
        erste = self.W is None
        if erste and not (n["anlass"] == "laden" and n["antwort"] and n["antwort"]["nummer"] == json.loads(self.laden_text)["nummer"]):
            # Nur die Antwort auf ihr eigenes `laden`. Eine auf das `laden` einer Seite davor ist älter als deren letzter Auftrag
            if n["anlass"] == "rueckkehr":
                self.welt.zum_kern(self.laden_text)      # die Antwort darauf ging vielleicht im Hintergrund verloren. Dieselbe Nachricht, dieselbe Nummer
            return
        f = m.pruefe_stand(n, self.laufend)
        if f:
            if not getattr(self.welt, "darf_falsch_sein", False):
                raise AssertionError(f"Die Seite bekommt einen Stand, den sie nicht zeichnen darf: {f}")
            return self._passt_nicht(erste)
        if not erste and self.W["zustand"] == "unlesbar" and n["zustand"] != "unlesbar":
            self.laufend, self.W, self.wartet = n["laufend"], None, None      # die Dateien sind wieder zu lesen: von vorn anfangen, dann kommt auch die angefangene Eingabe
            return self.lade()
        self.laufend, self.W, self.zuletzt, self.schlecht = n["laufend"], n, self.welt.u.jetzt, 0
        self.folge = max(self.folge, n["sicherung"]["folge"])
        a, w = n["antwort"], self.wartet
        if n["anlass"] == "laden" and erste:
            self._stelle_her(n["sicherung"])      # eine zweite Antwort auf `laden` ist nur ein Stand, sonst wäre weg, was sie dazwischen getippt hat
        elif w and a and a["nummer"] == w["nummer"]:
            self._antwort(a)
        elif w and n["anlass"] == "rueckkehr" and w["name"] in SPEICHERT:
            # Vielleicht ist er schon gebucht. Darum zuerst dieselbe Nachricht noch einmal, Wort für Wort:
            # Der Kern sieht die Nummer vor der Standnummer. Erst bei „veraltet“ wird die Rückfrage neu gerechnet
            self.welt.zum_kern(w["nachricht"])
        elif w and n["anlass"] == "rueckkehr":
            self.wartet = None      # nichts gespeichert, also nichts zu klären
        elif not w and a and a["ok"] and self.gescheitert and a["nummer"] == self.gescheitert["nummer"] and self.S["frage"] and self.S["frage"]["nicht_gespeichert"]:
            self.S, self.gescheitert = self.gescheitert["danach"], None      # er lag zweimal in der Reihe, der zweite hat gebucht
            self.sichere()      # inzwischen ist „Nicht gespeichert“ gesichert, mit höherer Folge
        elif not w and self.S["frage"] and self.S["frage"]["tu"] in RECHNET_NEU and not self.S["frage"]["nicht_gespeichert"]:
            self._frage_neu()      # hat sich geändert, was in der Rückfrage steht, steht jetzt die neue da
        if n["anlass"] == "rueckkehr" and not self.wartet and self.umschlag(self.S) is None and self.S["blatt"] != "verbinden":
            self.S = start()       # ein leeres Blatt ist nach dem Verlassen zu
        self.schicke("gezeichnet", {"laufend": self.laufend, "ok": True, "zeichen": 400})      # nach jedem Stand, daran merkt die Hülle, dass sie noch lebt

    def _passt_nicht(self, erste):
        """Nicht zeichnen, einmal nachfragen. Kommt noch einmal so einer, sagt sie es der Hülle."""
        self.schlecht += 1
        if self.schlecht > 1:
            self.schicke("gezeichnet", {"laufend": self.laufend, "ok": False, "zeichen": 0})
        elif erste:
            self.welt.zum_kern(self.laden_text)      # sie hat noch gar keinen Stand, also dasselbe `laden`
        elif not self.wartet:
            self._bitte("stand_holen", {"warum": "passt_nicht"})

    def wecker(self):
        """Der eigene Zeitgeber, jede halbe Minute. Nach dem Aufwachen läuft er oft vor `rueckkehr`."""
        if self.wartet or self.W is None:
            return      # es ist nie mehr als ein Auftrag unterwegs, und nichts ohne Tipp ersetzt dieses Warten
        self._hole_falls_alt()

    def _antwort(self, a):
        w, self.wartet, self.gescheitert = self.wartet, None, None
        if a["ok"]:
            if w["danach"] is not None:
                self.S = w["danach"]
            if w["name"] == "kevin_bestaetigt" or m.SCHEMA["x-auftraege"][w["name"]]["bucht"] and not a["geschrieben"] and not a["schon_gebucht"]:
                self.sichere()      # `danach` steht nicht auf der Platte, dort liegt noch die alte Rückfrage
        elif a["grund"] == "speichern" and a["was"]:
            self._s4(w)      # der Wächter: Noch einmal speichern hilft nicht
        elif a["grund"] == "veraltet":
            self.wartet = w
            self._wiederhole()
        elif a["grund"] == "speichern":
            self.gescheitert = w
            self.S["frage"] = {**(self.S["frage"] or {"tu": "nochmal", "tun": {"auftrag": w["name"], "inhalt": w["inhalt"]}, "titel": None, "text": None}), "nicht_gespeichert": True, "womit": w["inhalt"].get("womit")}
            self.sichere()
        elif a["grund"] in ("nummer_vergeben", "gibt_es_schon"):
            da = a["was"] if a["grund"] == "nummer_vergeben" else w["inhalt"]["id"]
            self.S = start(blatt="eintrag", bezug={"art": "eintrag", "id": da, "beim_oeffnen": None}, meldung="S3") if self.eintrag(da) else start(meldung="S3")
            self.sichere()
        elif a["grund"] in ("gibt_es_nicht", "passt_nicht"):
            self.S = start(ansicht=self.S["ansicht"], meldung="S5")      # Blatt zu, der neue Stand steht da
            self.sichere()
        elif a["grund"] == "ankuendigung" and w["text"] is not None and self.text_der_frage() != w["text"]:
            self.S["frage"]["text"], self.S["meldung"] = self.text_der_frage(), "S5"
            self.sichere()
        else:
            self._s4(w)
            self.S["meldung"] += ": " + a["grund"]

    def _s4(self, w):
        """Nicht gespeichert, das Blatt bleibt mit allem offen, die Rückfrage ist zu."""
        self.S["frage"] = None
        self.S["meldung"] = "S4" + (", nicht nochmal Insulin abgeben" if w["name"] == "eintrag_anlegen" and w["inhalt"].get("dosis") else "")
        self.sichere()

    def _wiederhole(self):
        """Gleiche Rückfrage, Wort für Wort: denselben Auftrag noch einmal. Sonst die neue Rückfrage zeigen."""
        w = self.wartet
        neu = self.text_der_frage() if w["text"] is not None else None
        w["versuch"] += 1
        if neu != w["text"]:
            self.wartet = None
            self.S["frage"]["text"] = neu
            self.S["meldung"] = "S5"
            self.sichere()
        elif w["versuch"] <= 2:
            self._ab()
        else:
            self.wartet = None      # nie S5, denn geändert hat sich nichts
            self._s4(w)
            self.schicke("fehler_melden", {"ort": w["name"], "text": "dreimal veraltet"})

    def _uhrzeit_fehlt(self, i):
        """Die Uhrzeit, die im Blatt zu sehen ist, muss dastehen, auch als null. Sonst würde daraus still „Jetzt“."""
        sichtbar = {"eintragen": "zeit", "zeit": "im_zeitblatt"}.get(i["blatt"])
        return bool(sichtbar) and sichtbar not in i["zeiten"] and i["felder"].get("zeit_ziel") != "andere"

    def _stelle_her(self, s):
        self.S, i = start(), s["inhalt"]
        if i and self._uhrzeit_fehlt(i):
            self._bitte("sicherung_verwerfen", {"folge": s["folge"], "warum": "feld"})
        elif i:
            self.S.update(ansicht=i["ansicht"], blatt=i["blatt"], bezug=i["bezug"], frage=i["frage"], zeiten=i["zeiten"], felder=i["felder"], teile={t["teil"]: {"nummer": t["nummer"], "id": t["id"]} for t in i["teile"]})
            if i["blatt"] == "zeit":
                self.S["felder"]["verstellt"] = True      # unverstellt wäre sie gar nicht gesichert
            if "pumpe" in s["erledigt"]:
                self.S["teile"]["pumpe"] = {"nummer": kennung(), "id": kennung()}
                self.S["felder"].update(art=self.S["felder"].get("art_unter_pumpe") or "Mahlzeit", umstellung=None)
                self.S["frage"] = None
            if "lieblingsessen" in s["erledigt"]:
                self.S["teile"].pop("lieblingsessen")
                self.S["blatt"], self.S["felder"]["favname"] = "eintragen", ""
            if self.S["frage"] and self.S["frage"]["tu"] in RECHNET_NEU and not self.S["frage"]["nicht_gespeichert"]:
                self._frage_neu()

    # ---- Regeln, stark gekürzt

    def eintraege(self):
        return self.W["protokoll"]["eintraege"]

    def eintrag(self, id):
        return next((e for e in self.eintraege() if e["id"] == id), None) if self.W["protokoll"] else None

    def text_der_frage(self):
        S, f = self.S, self.S["felder"]
        if S["frage"] and S["frage"]["tu"] == "laeuft":
            p = next((p for p in self.W["protokoll"]["pumpe"] if p["id"] == S["bezug"]["id"]), None)
            return f"Pumpe pausiert, {p and p['beginn'][11:16]} bis {(S['zeiten'].get('im_zeitblatt') or self.jetzt())[11:16]}, Ende {p and p['ende']}"
        zeit = S["zeiten"].get("zeit")
        nah = [f"{e['zeit'][:16]} {e['dosis']}" for e in self.eintraege() if e["dosis"] and zeit and abs(m.ms(e["zeit"]) - m.ms(zeit)) <= 30 * m.MIN and e["id"] != (S["bezug"] or {}).get("id")]
        pause = [p["beginn"] for p in self.W["protokoll"]["pumpe"] if p["art"] == "pausiert" and p["ende"] is None]
        weg = self.vergleich_faellt_weg() if S["bezug"] else ""
        return f"{f.get('dosis')} IE, {f.get('kh')} g, {zeit and zeit[:16]}, Tag {self.W['uhr']['heute']}, nah {nah}, Pause {pause}, Vergleich weg: {weg}"

    def _frage_neu(self):
        neu = self.text_der_frage()
        if neu != self.S["frage"]["text"]:
            self.S["frage"]["text"] = neu
            self.S["meldung"] = "S5"

    def geaendert(self):
        e, f, d = self.eintrag(self.S["bezug"]["id"]), self.S["felder"], {}
        if e["gramm"] is not None and float(f["kh"]) != e["gramm"]:
            d["gramm"] = int(f["kh"])
        if e["dosis"] is not None and float(f["dosis"]) != e["dosis"]:
            d["dosis"] = float(f["dosis"])
        if m.minute(m.ms(self.S["zeiten"]["zeit"])) != m.minute(m.ms(e["zeit"])):
            d["zeit"] = self.S["zeiten"]["zeit"]
        return d

    def vergleich_faellt_weg(self):
        e, d = self.eintrag(self.S["bezug"]["id"]), self.geaendert()
        return e["vergleich"] in ("da", "rechnet") and ("gramm" in d or abs(m.minute(m.ms(d.get("zeit", e["zeit"]))) - m.minute(m.ms(e["vergleich_zeit"]))) > 15)

    def zone_von(self, text):
        """Die erste Zeitzone der Liste, deren Abstand zu dieser Zeit passt. Bestimmt wird sie einmal, beim Öffnen der Uhrzeitwahl (4.1)."""
        t = m.ms(text)
        return next((z for z in self.W["uhr"]["zonen"] if self._versatz(z, t) == m.abstand_von(text)), self.W["uhr"]["zonen"][0])

    def _versatz(self, zone, t):
        l = [(m.ms(a["ab"]), a["abstand"]) for a in zone["abstaende"]]
        return next((v for a, v in reversed(l) if a <= t), l[0][1])

    def verstelle(self, text, minuten, zone):
        neu = (m.minute(m.ms(text)) + minuten) * m.MIN
        return m.zp(neu, self._versatz(zone, neu))

    def suchblatt(self):
        """Was im Blatt „Sensor suchen“ steht. Ein eigener Merker dafür bliebe stehen, wenn das Ende im Hintergrund kam."""
        x = self.W["sensor"]
        return "Suche läuft" if x["suche"] else "Kein Sensor gefunden" if x["nicht_gefunden"] else "verbunden"

    # ---- Tipps. Jeder fragt zuerst, ob gerade gesperrt ist

    def oeffne(self, blatt):
        if self.gesperrt():
            return
        self.S = start(blatt=blatt, teile={k: {"nummer": kennung(), "id": kennung()} for k in ("haupt", "pumpe")}, felder={"art": "Mahlzeit"}, zeiten={"zeit": None, "pumpe_zeit": None})

    def oeffne_aendern(self, id):
        if self.gesperrt():
            return
        e = self.eintrag(id)
        self.S = start(blatt="eintragen", teile={"haupt": {"nummer": kennung(), "id": None}}, bezug={"art": "eintrag", "id": id, "beim_oeffnen": {"alte_staende": e["alte_staende"]}}, felder={"art": "Mahlzeit", "kh": str(e["gramm"] or ""), "dosis": str(e["dosis"] or "")}, zeiten={"zeit": e["zeit"]})
        self.sichere()

    def oeffne_laeuft(self, id):
        """„Läuft wieder“: Die Uhrzeitwahl steht auf Jetzt und läuft mit, bis sie „Übernehmen“ tippt."""
        if self.gesperrt():
            return
        self.S = start(blatt="zeit", teile={"haupt": {"nummer": kennung(), "id": None}}, bezug={"art": "pumpe", "id": id, "beim_oeffnen": None}, zeiten={"im_zeitblatt": None}, felder={"zeit_ziel": "ende"})
        self.sichere()

    def uebernehmen(self):
        if self.gesperrt():
            return
        self.S["zeiten"]["im_zeitblatt"] = self.S["zeiten"]["im_zeitblatt"] or self.jetzt()      # ab hier steht sie fest, mit den Sekunden dieses Tipps
        self.fragen("laeuft")

    def taste(self, feld, zeichen):
        """Eine Ziffer, das Komma oder „weg“."""
        alt = self.S["felder"].get(feld) or ""
        self.tippe(feld, alt[:-1] if zeichen == "weg" else alt + zeichen)

    def tippe(self, feld, wert):
        """Ein ganzer Wert. Bei einer Zahl sind das nur Ziffern, Komma und Löschtaste."""
        if self.gesperrt(ziffer=feld in ("kh", "dosis")):
            return
        self.S["felder"][feld] = wert
        uhr = "pumpe_zeit" if feld == "umstellung" else "zeit"
        if not self.S["zeiten"].get(uhr):
            self.S["zeiten"][uhr] = self.jetzt()      # ab der ersten Eingabe steht die Uhrzeit fest, je Teil für sich
        self.sichere()

    def fragen(self, tu):
        if self.gesperrt():
            return
        self.S["frage"] = {"tu": tu, "womit": None, "nicht_gespeichert": False, "tun": None, "titel": None, "text": None}
        self.S["frage"]["text"] = self.text_der_frage()
        self.sichere()

    def nein(self):
        """„Zurück“. Was danach getippt wird, ist neu, die Nummer des Blatts bleibt."""
        if self.gesperrt():
            return
        self.S["frage"], self.gescheitert = None, None
        self.sichere()

    def fertig(self):
        if self.gesperrt():
            return
        self.S = start()
        self.sichere()

    def ja(self, womit=None):
        if self.gesperrt():
            return
        S, f, t = self.S, self.S["felder"], self.S["teile"]
        tu, womit = S["frage"]["tu"], womit or S["frage"]["womit"]
        if S["frage"]["nicht_gespeichert"] and tu in RECHNET_NEU and self.text_der_frage() != S["frage"]["text"]:
            S["frage"].update(nicht_gespeichert=False, text=self.text_der_frage())      # hinter „Nicht gespeichert“ steht inzwischen etwas anderes: erst zeigen
            S["meldung"] = "S5"
            self.sichere()
            return
        if tu == "dosis":
            i = {"id": t["haupt"]["id"], "art": "mahlzeit", "zeit": S["zeiten"]["zeit"], "gramm": int(f["kh"]), "tempo": "normal", "essen_abstand": 0, "gegen_unterzucker": False, "dosis": float(f["dosis"]), "womit": womit, "verzoegert": None}
            self.buche("eintrag_anlegen", i, t["haupt"]["nummer"], start(blatt="vergleich", bezug={"art": "eintrag", "id": i["id"], "beim_oeffnen": None}))
        elif tu == "aendern" and not self.geaendert():
            self.S = start(meldung="Nichts geändert.")      # es geht kein Auftrag hinaus (3.6)
            self.sichere()
        elif tu == "aendern":
            self.buche("eintrag_aendern", {"id": S["bezug"]["id"], "beim_oeffnen": S["bezug"]["beim_oeffnen"], "neu": self.geaendert(), "angekuendigt": {"vergleich_weg": self.vergleich_faellt_weg()}}, t["haupt"]["nummer"], start(meldung="Geändert."))
        elif tu == "loeschen":
            self.buche("eintrag_loeschen", {"id": S["bezug"]["id"]}, t["haupt"]["nummer"], start(meldung="Gelöscht."))
        elif tu == "laeuft":
            self.buche("pumpe_beenden", {"id": S["bezug"]["id"], "ende": S["zeiten"]["im_zeitblatt"]}, t["haupt"]["nummer"], start(meldung="Notiert."))
        elif tu == "pumpe":
            danach = copy.deepcopy(S)
            danach.update(frage=None, meldung="Pumpe notiert.")
            danach["teile"]["pumpe"] = {"nummer": kennung(), "id": kennung()}
            danach["felder"].update(art="Mahlzeit", umstellung=None)
            danach["zeiten"]["pumpe_zeit"] = None
            if not f.get("kh"):
                danach = start(meldung="Notiert.")
            self.buche("pumpe_anlegen", {"id": t["pumpe"]["id"], "art": "pausiert", "beginn": S["zeiten"]["pumpe_zeit"], "dauer_h": None, "rate": None, "prozent": None}, t["pumpe"]["nummer"], danach)
        elif tu == "nochmal":
            tun, self.S["frage"] = S["frage"]["tun"], None
            self.sofort(tun["auftrag"], tun["inhalt"])

    def sofort(self, name, inhalt, danach=None):
        """Aktionen ohne Rückfrage, im Blatt oder direkt auf der Seite. Ohne Blatt entsteht die Nummer beim Tippen."""
        if self.gesperrt():
            return
        self.S["teile"].setdefault("haupt", {"nummer": kennung(), "id": None})
        self.buche(name, inhalt, self.S["teile"]["haupt"]["nummer"], danach or self.danach_von(name, inhalt))

    def danach_von(self, name, inhalt):
        """Was nach dieser Aktion dasteht. Die echte Seite rechnet es mit `vorschau` aus, auch bei „Nochmal speichern“."""
        if name == "notiz_anlegen" and (inhalt["umstand"] or {}).get("art") == "pod":
            return start(frage={"tu": "nichts", "womit": None, "nicht_gespeichert": False, "tun": None, "titel": "Pod gewechselt notiert", "text": "Damit ist dein verzögerter Bolus von 12:01 abgebrochen."})
        return start(ansicht=self.S["ansicht"])
