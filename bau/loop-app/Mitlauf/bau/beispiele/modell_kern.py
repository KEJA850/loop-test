"""Kleines Modell des Kerns, nur zum Prüfen des Vertrags in bruecke.md.

Der Swift-Kern wird nicht von hier abgeschrieben. Er muss bei denselben Beispielen dieselbe Antwort geben.
Loops Rechnung, Sensor und Platte sind hier gespielt.
"""
import copy
import datetime as dt
import json
import math
import os
import re

ORDNER = os.path.dirname(os.path.abspath(__file__))
FAST = 4                 # bis 4 Minuten gilt als dasselbe Ereignis (T14)
MIN = 60_000
STUNDE = 60 * MIN
SENDEN_NACH = 72 * STUNDE      # so lange nach dem letzten Senden steht „Bitte Daten an Kevin senden“ da (T23, 4.1)
ZURUECK = 36 * STUNDE    # so weit reicht der Abgleich (T13), davor nimmt der Kern nichts Neues an
SCHEMA = json.load(open(os.path.join(ORDNER, "bruecke.schema.json"), encoding="utf-8"))
NUR_KERN = {"loop", "ie", "vergleich", "ohne_vergleich", "eingabe", "frueher", "bewertungen", "stand", "ende_eingabe", "geplant", "nur"}


# ---------------------------------------------------------------- Beschreibung prüfen

def _typ(wert, name):
    zahl = isinstance(wert, (int, float)) and not isinstance(wert, bool)
    return {"object": isinstance(wert, dict), "array": isinstance(wert, list), "string": isinstance(wert, str), "boolean": isinstance(wert, bool),
            "null": wert is None, "number": zahl, "integer": zahl and float(wert).is_integer()}[name]


GEPRUEFT = set()      # was schon einmal gestimmt hat, muss man nicht jedes Mal wieder ganz durchgehen


def schema_fehler(s, w, ort=""):
    """Erste Abweichung als (Art, Ort) oder None. Art ist „feld“ (Form) oder „grenze“ (Wert)."""
    if "$ref" in s:
        name = s["$ref"].split("/")[-1]
        schluessel = (name, json.dumps(w)) if isinstance(w, dict) else None
        if schluessel in GEPRUEFT:
            return None
        f = schema_fehler(SCHEMA["$defs"][name], w, ort)
        if f is None and schluessel:
            GEPRUEFT.add(schluessel)
        return f
    if "x-nach" in s:
        nach = s["x-nach"]
        if not isinstance(w, dict):
            return "feld", ort
        for x in s["oneOf"]:
            if schema_fehler(x["properties"].get(nach, {"type": "null"}), w.get(nach)) is None and nach in w:
                return schema_fehler(x, w, ort)
        return "feld", f"{ort}.{nach}"
    if "anyOf" in s:
        fehler = [schema_fehler(x, w, ort) for x in s["anyOf"]]
        if None in fehler:
            return None
        return next((f for f in fehler if w is not None and f[1] != ort), next((f for f in fehler if f[0] == "grenze"), fehler[0]))
    if "const" in s and (w != s["const"] or isinstance(w, bool) != isinstance(s["const"], bool)):
        return "feld", ort
    if "enum" in s and w not in s["enum"]:
        return "feld", ort
    if "type" in s and not _typ(w, s["type"]):
        return "feld", ort
    if isinstance(w, str):
        n = len(w.encode("utf-16-le")) // 2      # so zählt auch das Textfeld der Seite
        if n < s.get("minLength", 0) or n > s.get("maxLength", 10**9):
            return "grenze", ort
        if "pattern" in s and not re.search(s["pattern"], w):
            return "feld", ort
    if isinstance(w, (int, float)) and not isinstance(w, bool):
        if w < s.get("minimum", -1e18) or w > s.get("maximum", 1e18):
            return "grenze", ort
        if "multipleOf" in s and abs(w / s["multipleOf"] - round(w / s["multipleOf"])) > 1e-6:
            return "grenze", ort
    if isinstance(w, list):
        if len(w) < s.get("minItems", 0) or len(w) > s.get("maxItems", 10**9):
            return "feld", ort
        for i, x in enumerate(w):
            regel = s["prefixItems"][i] if "prefixItems" in s else s.get("items", {})
            f = schema_fehler(regel, x, f"{ort}[{i}]")
            if f:
                return f
    if isinstance(w, dict) and "properties" in s:
        for k in s.get("required", []):
            if k not in w:
                return "feld", f"{ort}.{k}"
        if s.get("additionalProperties") is False:
            for k in w:
                if k not in s["properties"]:
                    return "feld", f"{ort}.{k}"
        if not s.get("minProperties", 0) <= len(w) <= s.get("maxProperties", 10**9):
            return "feld", ort
        for k, x in w.items():
            f = schema_fehler(s["properties"][k], x, f"{ort}.{k}")
            if f:
                return f
    return None


# ---------------------------------------------------------------- Zeiten

NULL_ZEIT = dt.datetime(1970, 1, 1, tzinfo=dt.timezone.utc)


def ms(text):
    return (dt.datetime.fromisoformat(text) - NULL_ZEIT) // dt.timedelta(milliseconds=1)


def abstand_von(text):
    return int(dt.datetime.fromisoformat(text).utcoffset().total_seconds() // 60)


def zp(zeit_ms, abstand):
    t = (NULL_ZEIT + dt.timedelta(milliseconds=zeit_ms, minutes=abstand)).strftime("%Y-%m-%dT%H:%M:%S.") + f"{zeit_ms % 1000:03d}"
    return t + ("-" if abstand < 0 else "+") + f"{abs(abstand) // 60:02d}:{abs(abstand) % 60:02d}"


def minute(zeit_ms):
    return zeit_ms // MIN      # Sekunden abschneiden, nicht runden (T14)


def rund2(x):
    return round(x + 1e-9, 2)


def gerundet(x, stufen):
    """„Wirkt noch“: zur nächsten Stufe, genau die Hälfte weg von 0, und nie „−0“."""
    return ohne_komma(math.copysign(math.floor(abs(x) * stufen + 0.5) / stufen, x))


def ohne_komma(x):
    """4.0 und 4 sind dieselbe Zahl. Python schriebe zwei verschiedene Texte."""
    if isinstance(x, dict):
        return {k: ohne_komma(v) for k, v in x.items()}
    if isinstance(x, list):
        return [ohne_komma(v) for v in x]
    return int(x) if isinstance(x, float) and x.is_integer() else x


def abdruck(auftrag, inhalt):
    """FNV-1a, 64 Bit, über den Text mit sortierten Schlüsseln. Nur der Kern rechnet ihn, die Seite nie."""
    h = 0xCBF29CE484222325
    for b in json.dumps(ohne_komma([auftrag, inhalt]), sort_keys=True, ensure_ascii=False, separators=(",", ":")).encode():
        h = ((h ^ b) * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
    return f"{h:016x}"


# ---------------------------------------------------------------- gespielte Welt

class PlatteScheitert(Exception):
    pass


class AppEnde(BaseException):
    """Die App ist weg, mitten in dem, was sie gerade tat."""


class Abgelehnt(Exception):
    def __init__(self, grund, was=None):
        super().__init__(grund, was)
        self.grund, self.was = grund, was


class Platte:
    """Jede Datei wird in einem Zug ersetzt. `scheitert` sagt je Datei, wie oft das Schreiben noch misslingt."""

    def __init__(self, dateien=None):
        self.dateien = dict(dateien or {})
        self.scheitert = {}
        self.meldet_falsch = {}      # je Datei: Fehler gemeldet, obwohl alles geschrieben ist
        self.gesperrt = set()        # gerade nicht zu öffnen, vielleicht ist es der jüngste Stand

    def schreibe(self, name, inhalt):
        if self.scheitert.get(name, 0) > 0:
            self.scheitert[name] -= 1
            raise PlatteScheitert(name)
        self.dateien[name] = json.dumps(inhalt, ensure_ascii=False)
        if self.meldet_falsch.get(name, 0) > 0:
            self.meldet_falsch[name] -= 1
            raise PlatteScheitert(name)

    def lies(self, name):
        return json.loads(self.dateien[name]) if name in self.dateien else None

    def lege_beiseite(self, name):
        self.dateien[name + "-kaputt"] = self.dateien.pop(name)


class Umgebung:
    """Was der Kern von iOS, Sensor und Loop erfährt."""

    def __init__(self, jetzt, zone, zonen, zucker=None, uhr_falsch=False, lagen=(), sensor_da=None, suche_seit=None):
        self.jetzt = ms(jetzt) if isinstance(jetzt, str) else jetzt
        self.zone = zone      # die das iPhone gerade hat
        self.zonen = {n: [(ms(a) if isinstance(a, str) else a, v) for a, v in l] for n, l in zonen.items()}
        self.zucker = zucker or {"zustand": "wert", "wert": 122, "pfeil": "→", "wort": "stabil"}
        self.uhr_falsch = uhr_falsch
        self.lagen = list(lagen)
        self.suche_seit = ms(suche_seit) if isinstance(suche_seit, str) else suche_seit      # Beginn der letzten Suche, überlebt den App-Start
        self.sensor_da = self.zucker["zustand"] not in ("kein_sensor", "suche") if sensor_da is None else sensor_da      # je einer gefunden, überlebt den App-Start

    def suche(self):
        """(Suche läuft, nicht gefunden), jedes Mal neu aus dem Beginn gerechnet. Ein später Wert macht beide falsch."""
        if self.suche_seit is None or self.zucker["zustand"] in ("wert", "tief", "hoch", "waermt"):
            return False, False
        aus = any(l in ("bluetooth_aus", "bluetooth_verboten") for l in self.lagen)
        um = self.jetzt - self.suche_seit > 15 * MIN
        return not um and not aus, um or aus

    def zustand_zucker(self):
        """`alt` gibt es nur mit einem letzten Wert, `suche` nur, solange gesucht wird."""
        z = self.zucker["zustand"]
        if z in ("wert", "tief", "hoch", "waermt"):
            return z
        return "suche" if self.suche()[0] else "alt" if self.zucker.get("letzter") else "kein_sensor"

    def abstaende(self, zone, von, bis):
        """Der Abstand, der bei `von` galt, und jede Umstellung danach bis `bis`."""
        l = [x for x in self.zonen[zone] if x[0] <= bis]
        davor = [x for x in l if x[0] <= von]
        return davor[-1:] + [x for x in l if x[0] > von] or self.zonen[zone][:1]

    def versatz(self, zeit_ms, zone=None):
        l = self.zonen[zone or self.zone]
        return next((v for a, v in reversed(l) if a <= zeit_ms), l[0][1])

    def zp(self, zeit_ms):
        return zp(zeit_ms, self.versatz(zeit_ms))

    def jetzt_text(self):
        return self.zp(self.jetzt)


def umgebung_aus(u):
    """Aus einer Datei in lage/."""
    return Umgebung(u["jetzt"], u["zone"], u["zonen"], dict(u["zucker"]), u["uhr_falsch"], u["lagen"], u.get("sensor_da"), u.get("suche_seit"))


# ---------------------------------------------------------------- Regeln, die der Kern selbst braucht

def umstellungen(p):
    """Neueste zuerst, bei gleichem Beginn die später eingetragene."""
    l = [(ms(x["beginn"]), i, x) for i, x in enumerate(p["pumpe"]) if x["geloescht"] is None]
    return [x for _, _, x in sorted(l, key=lambda t: (-t[0], -t[1]))]


def ende_von(p, x):
    l = umstellungen(p)
    i = next(i for i, y in enumerate(l) if y["id"] == x["id"])
    eigen = ms(x["ende"]) if x["ende"] else float("inf")
    return min(eigen, ms(l[i - 1]["beginn"]) if i else float("inf"))


def gilt(staende, zeit_ms):
    return next(x for x in reversed(staende) if ms(x["ab"]) <= zeit_ms)


def neuer_stand(staende, feld, neu, ab, eingabe):
    """`neuerStand` der Vorlage, an der Liste der Stände. Gibt nur die angehängten Stände zurück."""
    def stand(wert, wann, nur):
        kopf = {"name": staende[-1]["name"]} if "name" in staende[-1] and feld != "name" else {}
        staende.append({**kopf, feld: wert, "ab": wann, "eingabe": eingabe, "nur": nur})

    alt, letzter, falsch, ziel = len(staende), staende[-1], ms(staende[-1]["ab"]), ms(ab)
    if minute(falsch) == minute(ziel):
        ab, ziel = letzter["ab"], falsch      # dieselbe Minute wie bisher: dieselbe Zeit, mit ihren Sekunden
    if letzter[feld] == neu and falsch == ziel:
        return []
    if letzter[feld] == neu and ziel > falsch:
        echt = [x for x in staende if not x["nur"]]
        while echt and echt[-1][feld] == neu:
            x = echt.pop()
            if x is not staende[0]:
                x["nur"] = True
        if echt:
            beginn = ms(staende[0]["ab"])
            wann = {falsch: letzter["ab"], **{ms(x["ab"]): x["ab"] for x in echt if falsch < ms(x["ab"]) < ziel}}
            for a in sorted(wann):
                davor = [x for x in echt if ms(x["ab"]) <= a and (ms(x["ab"]) != falsch or ms(x["ab"]) == beginn)]
                if davor:
                    stand(davor[-1][feld], wann[a], True)
    stand(neu, ab, False)
    return staende[alt:]


def abstand_fuer_loop(abstand):
    """Für Loop zählt nur die Uhrzeit am Tag, und eine feste Zeitzone gibt es nur bis 18 Stunden. Wie am PC (DATENFORMAT.md)."""
    return abstand - 1440 if abstand > 840 else abstand + 1440 if abstand < -840 else abstand


def passt_nicht_mehr(alt, neu):
    """Trägt der Vergleich mit Loop nach dieser Änderung noch? (T17)"""
    if alt["vergleich"] not in ("da", "rechnet"):
        return False
    bezug = alt["frueher"][0]["stand"]["zeit"] if alt["frueher"] else alt["zeit"]
    essen = lambda e: None if e["essen_zeit"] is None else ms(e["essen_zeit"]) - ms(e["zeit"])
    return (neu["dosis"] is None or (neu["gramm"] is None) != (alt["gramm"] is None)
            or neu["gramm"] is not None and (neu["gramm"] != alt["gramm"] or neu["tempo"] != alt["tempo"] or essen(neu) != essen(alt))
            or abs(minute(ms(neu["zeit"])) - minute(ms(bezug))) > 15 or neu["verzoegert"] is not None)


class Kern:
    WERTE = [k.replace("zeilen.", "").replace("_", " ") for k in SCHEMA["$defs"] if k.startswith("zeilen.")]
    LAGEN = SCHEMA["x-lagen-reihenfolge"]

    def __init__(self, platte, umgebung, an_seite=lambda text: None, punkt=lambda name: None):
        self.platte, self.u, self.an_seite, self.punkt = platte, umgebung, an_seite, punkt
        self.laufend, self.rechnungen, self.nr, self.startzeilen = 0, {}, 0, []
        # Loops Speicher und die eine Reihe für Abgleich und Rechnung
        self.loop, self.loop_werte, self.wirkt_um = None, None, None
        self.reihe, self.laeuft, self.langsam, self.seit = [], None, False, {}
        self.noetig, self.abgeglichen_bis, self.zahl_seit = 0, -1, None      # `noetig` zählt, was einen Abgleich verlangt
        self.geladen_mit, self.neuer_versuch, self.nach, self.gleich = None, True, [], None
        self.huelle = lambda name: None      # was die Hülle dabei tut
        self.wirkung = {"insulin": 2.1, "essen": 18, "insulin_kurve": [2.1] * 25, "essen_kurve": [18] * 25}      # was Loop liefert, ungerundet
        self.p, self.unlesbar, self.vorlaeufig = None, False, False
        self._starte()

    def _noch_einmal(self):
        """War beim Start eine Datei gesperrt, versucht er es bei der nächsten Gelegenheit wieder."""
        if self.vorlaeufig:
            self.unlesbar = self.vorlaeufig = False
            self._starte()

    # ---- App-Start, vor allem anderen und ohne Seite

    def _starte(self):
        gefunden = [n for n in ("protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json") if n in self.platte.dateien]
        for i, name in enumerate(gefunden):
            if name in self.platte.gesperrt:
                self.unlesbar = self.vorlaeufig = True      # nichts nehmen und nichts schreiben, später noch einmal
                return
            try:
                p = self.platte.lies(name)
                if schema_fehler({"$ref": "#/$defs/protokoll"}, p):
                    raise ValueError
            except ValueError:
                continue
            if i or name != "protokoll.json":
                if "protokoll.json" in self.platte.dateien:
                    self.platte.lege_beiseite("protokoll.json")
                p["stand"] += 100      # nie zwei verschiedene Inhalte mit derselben Standnummer
                p["merker"]["aenderung_fehlt"] = self.u.jetzt_text()
                self.startzeilen.append("Protokoll war unlesbar")
                self.p = p
                self._schreibe(copy.deepcopy(p))      # gleich wieder eine lesbare neueste Datei
            self.p = self.p or p
            break
        else:
            if gefunden:
                self.unlesbar = True      # nichts schreiben, nichts umbenennen (T10)
                return
            self.p = self._leer()
        neu = copy.deepcopy(self.p)
        s = self._sicherung()
        if s["rest_weg"]:      # vor jedem anderen Schreiben, sonst wäre nicht mehr zu sehen, ob diese Eingabe gegolten hätte
            neu["rest"]["inhalt"] = None
            if s["rest_gilt"]:
                neu["merker"]["aenderung_fehlt"] = self.u.jetzt_text()
                self.startzeilen.append("Angefangene Eingabe aus einer anderen Version")
        self._ohne_haengende(neu)
        self._mit_zeitzone(neu)
        if neu != self.p:
            self._schreibe(neu)      # misslingt es, gilt trotzdem dasselbe: keine Rechnung, keine Eingabe
        self.punkt("App-Start vor dem Abgleich")
        self.werte_an_loop()
        self._stelle_an("abgleich")
        self.arbeite()

    def pruefe_zeitzone(self):
        """Bei jeder Rückkehr und wenn iOS eine neue meldet. Bucht ein Auftrag, kommt sie in dessen Schreiben mit."""
        neu = self._mit_zeitzone(copy.deepcopy(self.p))
        if neu != self.p:
            self._schreibe(neu)

    def _mit_zeitzone(self, p):
        if p["zeitzonen"][-1]["zone"] != self.u.zone:
            p["zeitzonen"].append({"ab": self.u.jetzt_text(), "zone": self.u.zone})
        return p

    def kehre_zurueck(self):
        """Die App kommt nach vorne. Der Stand geht sofort hinaus, abgeglichen wird danach."""
        self._noch_einmal()
        if self.unlesbar:
            return self.schicke("rueckkehr")
        self.pruefe_zeitzone()
        self.schicke("rueckkehr")
        self._stelle_an("abgleich")
        self.arbeite()

    def minute(self):
        self._noch_einmal()
        self.schicke("minute")
        if self.unlesbar:
            return
        self._stelle_an("abgleich")
        self.arbeite()

    def _leer(self):
        t = self.u.jetzt_text()
        return {"format": 1, "stand": 1, "geschrieben": t, "test_beginn": None, "einrichtung": {"schritt": 1, "insulin": None, "werte": [], "pumpenuhr": None},
                "eintraege": [], "pumpe": [], "fingertests": [], "werte": [], "insulin": [], "pumpenuhr": [], "umstaende": [], "notizen": [], "tage": [],
                "zeitzonen": [{"ab": t, "zone": self.u.zone}], "merker": {"uhr_antwort": None, "aenderung_fehlt": None}, "gebucht": [], "rest": {"folge": 0, "inhalt": None}}

    # ---- Schreiben

    def _haengt(self, e):
        """`rechnet` auf der Platte, aber niemand rechnet mehr: Die Zahl ließ sich nicht speichern."""
        return e["vergleich"] == "rechnet" and e["id"] not in self.rechnungen

    def _ohne_haengende(self, p, ausser=None):
        """Solche Einträge gelten überall wie `keiner` mit `unklar`."""
        for e in p["eintraege"]:
            if self._haengt(e) and e["id"] != ausser:
                e.update(vergleich="keiner", ohne_vergleich="unklar", loop=None)
        return p

    def _schreibe(self, neu, gleich=None):
        """Erst wenn es auf der Platte steht, gilt es. Im Zweifel zählt, was dort wirklich steht.

        `gleich` ist der Eintrag, dessen Rechnung gleich nach diesem Schreiben beginnt.
        """
        self._ohne_haengende(self._mit_zeitzone(neu), gleich)      # eine neue Zeitzone steht im selben Schreiben, egal was er gerade bucht (2.3)
        neu["stand"] = self.p["stand"] + 1
        neu["geschrieben"] = self.u.jetzt_text()
        f = schema_fehler({"$ref": "#/$defs/protokoll"}, neu)
        if f:
            raise AssertionError(f"Der Kern wollte Unlesbares schreiben: {f}")
        self.punkt("vor dem Schreiben")
        self._ruecke_weiter()
        try:
            self.platte.schreibe("protokoll.json", neu)
        except PlatteScheitert:
            if self.platte.lies("protokoll.json") != neu:
                return False
        self.p = neu
        self.punkt("nach dem Schreiben")
        return True

    def _ruecke_weiter(self):
        """Die früheren Stände. `protokoll-1` ist eine Kopie, die Hauptdatei bleibt immer liegen."""
        d = self.platte.dateien
        haupt = d.get("protokoll.json")
        if haupt is None or d.get("protokoll-1.json") == haupt:
            return      # beim zweiten Versuch schon geschehen, sonst fiele jedes Mal ein guter Stand hinaus
        for von, nach in (("protokoll-2.json", "protokoll-3.json"), ("protokoll-1.json", "protokoll-2.json")):
            if von in d:
                d[nach] = d[von]
        d["protokoll-1.json"] = haupt

    # ---- Annahme

    def empfange(self, text):
        self._noch_einmal()
        a = json.loads(text)
        name, nummer = a.get("auftrag"), a.get("nummer")
        if schema_fehler({"$ref": "#/$defs/kennung"}, nummer):      # ohne Nummer weiß die Seite nicht, worauf die Antwort zeigt
            self.startzeilen.append("Auftrag ohne Nummer")
            return self.schicke("eigene")
        kopf = {"nummer": nummer, "auftrag": str(name)[:40], "ok": True, "schon_gebucht": False, "geschrieben": False, "grund": None, "was": None, "id": None}
        try:
            self._form(a)
            tut = getattr(self, "_neben_" + name, None)
            if tut:
                if tut(a["inhalt"], a) is False:
                    return
            else:
                kopf.update(self._buche(a))
        except Abgelehnt as x:
            kopf.update(ok=False, grund=x.grund, was=x.was)
            self.nach = []
            if x.grund != "veraltet" and (x.grund != "speichern" or x.was):
                self.startzeilen.append(f"Auftrag {name} abgelehnt: {x.grund} {x.was or ''}")
        bucht = SCHEMA["x-auftraege"].get(name, {"bucht": True})["bucht"]      # einen ohne bekannten Namen behandelt er wie einen, der bucht
        if bucht and (not kopf["geschrieben"] or name == "kevin_bestaetigt") and not self.unlesbar:
            self.pruefe_zeitzone()      # im Protokoll ist nichts gebucht, also schreibt er eine neue Zeitzone für sich
        self.punkt("vor der Antwort")
        self.schicke("laden" if name == "laden" and kopf["ok"] else "antwort", kopf)      # jede Antwort trägt die Nummer des Auftrags
        self._danach()

    def _form(self, a):
        name = a.get("auftrag")
        if name == "zahl_eintragen":
            raise Abgelehnt("nur_kern", "auftrag")
        if a.get("bruecke") != 1 or name not in SCHEMA["x-auftraege"]:
            raise Abgelehnt("unbekannt", "bruecke" if a.get("bruecke") != 1 else "auftrag")
        inhalt = a.get("inhalt")
        if name not in ("sichern", "laden") and isinstance(inhalt, dict):
            fremd = [k for teil in (inhalt, inhalt.get("neu") or {}) if isinstance(teil, dict) for k in teil if k in NUR_KERN]
            if fremd:
                raise Abgelehnt("nur_kern", fremd[0])
        f = schema_fehler({"$ref": "#/$defs/auftrag." + name}, a)
        if f:
            raise Abgelehnt(f[0], f[1].lstrip("."))
        if self.unlesbar and name not in ("laden", "stand_holen", "gezeichnet", "fehler_melden", "teilen", "teilen_abbrechen", "einstellungen_oeffnen"):
            raise Abgelehnt("falsche_phase", "unlesbar")

    def _buche(self, a):
        name, inhalt, druck = a["auftrag"], a["inhalt"], abdruck(a["auftrag"], a["inhalt"])
        alt = next((g for g in self.p["gebucht"] if g["nummer"] == a["nummer"]), None)
        if alt:
            if alt["abdruck"] != druck:
                raise Abgelehnt("nummer_vergeben", alt["id"])
            return {"schon_gebucht": True, "id": alt["id"]}
        if a["basis"] != self.p["stand"]:
            raise Abgelehnt("veraltet", "stand")
        seite = ms(a["jetzt"])
        if a["jetzt"][:10] != self.u.jetzt_text()[:10]:
            raise Abgelehnt("veraltet", "tag")
        if abstand_von(a["jetzt"]) != self.u.versatz(self.u.jetzt):
            raise Abgelehnt("veraltet", "zeitzone")
        if abs(seite - self.u.jetzt) > 3 * MIN:
            raise Abgelehnt("veraltet", "uhr")
        einrichten = self.p["einrichtung"] is not None
        if einrichten != name.startswith("einrichtung_"):
            raise Abgelehnt("falsche_phase", "einrichtung" if einrichten else "fertig")
        if name == "kevin_bestaetigt":
            return self._kevin_bestaetigt()
        self.davor = self._ohne_haengende(self._mit_zeitzone(copy.deepcopy(self.p)))
        neu = copy.deepcopy(self.davor)
        self.nach, self.gleich = [], None
        kennung = getattr(self, "_" + name)(neu, inhalt)
        if json.dumps(neu, sort_keys=True) == json.dumps(self.davor, sort_keys=True):
            self.nach = []
            return {"id": kennung}      # allein wegen einer hängenden Rechnung schreibt er nicht
        verstoss = self._waechter(self.davor, neu)
        if verstoss:
            self.nach = []
            raise Abgelehnt("speichern", "waechter: " + verstoss)
        neu["gebucht"] = (neu["gebucht"] + [{"nummer": a["nummer"], "abdruck": druck, "auftrag": name, "id": kennung, "um": self.u.jetzt_text()}])[-50:]
        # Was offen bleibt, steht im selben Schreibvorgang. Es ist immer jünger als die Datei mit der alten Rückfrage
        neu["rest"] = {**a["danach"], "folge": max(a["danach"]["folge"], self._sicherung()["folge"])}
        if not self._schreibe(neu, self.gleich):
            self.nach = []
            raise Abgelehnt("speichern")
        if "rechnung" in self.nach:
            self.nr += 1
            self.rechnungen[self.gleich], self.seit[self.gleich] = self.nr, self.u.jetzt      # ab jetzt wartet sie, gerechnet wird nach der Antwort
        if self.nach:
            self.noetig += 1      # erst ein Abgleich, der das gelesen hat, macht „Wirkt noch“ wieder richtig
        return {"geschrieben": True, "id": kennung}

    def _danach(self):
        """3.2 Nr. 10, erst nach der Antwort: Werte an Loop, dann rechnen oder abgleichen."""
        nach, self.nach = self.nach, []
        if "werte" in nach:
            self.werte_an_loop()
        if "abgleich" in nach:
            self._stelle_an("abgleich")
        if "rechnung" in nach:
            self._stelle_an(self.gleich)
        self.arbeite()

    # ---- Der Wächter: Er kennt keinen Auftrag, nur was für jeden gilt

    def _waechter(self, alt, neu):
        """None heißt in Ordnung, sonst steht da, was nicht stimmt. Dann wird nichts geschrieben."""
        jetzt = self.u.jetzt_text()

        def zeit_stimmt(t):
            return ms(t) <= self.u.jetzt and self._zone_zu(t) is not None

        def ohne(x, *weg):
            return {k: v for k, v in x.items() if k not in weg}

        def erlaubt(liste, x, y, feld):
            if x["geloescht"] is not None or x["id"] != y["id"] or x["eingabe"] != y["eingabe"] or y["geloescht"] not in (None, jetzt):
                return False
            if x[feld] != y[feld] and not (liste in ("eintraege", "notizen") and zeit_stimmt(y[feld])):
                return False
            if liste == "eintraege":
                b = y["bewertungen"]
                if b[:len(x["bewertungen"])] != x["bewertungen"] or any(w["zeit"] != jetzt for w in b[len(x["bewertungen"]):]):
                    return False
                if y["frueher"] == x["frueher"]:      # ohne alten Stand darf nur dazukommen, was nichts überschreibt
                    frei = ("bewertungen", "geloescht") + (("vergleich", "loop", "ohne_vergleich", "loop_fehler") if x["vergleich"] == "rechnet" else ())
                    return ohne(x, *frei) == ohne(y, *frei)
                return y["frueher"] == x["frueher"] + [{"bis": jetzt, "stand": ohne(x, "frueher")}]
            if liste == "pumpe":
                frei = ("geloescht",) + (("ende", "ende_eingabe") if x["ende_eingabe"] is None and y["ende_eingabe"] == jetzt else ())
                return ohne(x, *frei) == ohne(y, *frei)
            if liste == "umstaende":
                frei = ("geloescht",) + (("ende",) if x["ende"] is None else ())
                return ohne(x, *frei) == ohne(y, *frei)
            return liste == "notizen" or ohne(x, "geloescht") == ohne(y, "geloescht")

        for liste, feld in (("eintraege", "zeit"), ("pumpe", "beginn"), ("fingertests", "zeit"), ("umstaende", "beginn"), ("notizen", "zeit")):
            a, n = alt[liste], neu[liste]
            if len(n) < len(a):
                return f"{liste}: etwas fehlt"
            if len(n) > len(a) + 1:
                return f"{liste}: mehr als eine neue Zeile"
            if len({x["id"] for x in n}) < len(n):
                return f"{liste}: doppelt"
            if any(x != y and not erlaubt(liste, x, y, feld) for x, y in zip(a, n)):
                return f"{liste}: unerlaubt geändert"
            if any(x["eingabe"] != jetzt or not zeit_stimmt(x[feld]) for x in n[len(a):]):
                return f"{liste}: neue Zeile mit falscher Zeit"
        for liste in ("werte", "insulin", "pumpenuhr"):
            a, n = alt[liste], neu[liste]
            if len(n) < len(a) or any(ohne(x, "nur") != ohne(y, "nur") or x["nur"] and not y["nur"] for x, y in zip(a, n)) or any(x["eingabe"] != jetzt or ms(x["ab"]) > self.u.jetzt for x in n[len(a):]):
                return liste
        if len({t["datum"] for t in alt["tage"]} ^ {t["datum"] for t in neu["tage"]}) > 1:
            return "tage: mehr als einer anders"
        if neu["zeitzonen"][:len(alt["zeitzonen"])] != alt["zeitzonen"]:
            return "zeitzonen"
        if alt["test_beginn"] not in (None, neu["test_beginn"]):
            return "test_beginn"
        return "einrichtung" if alt["einrichtung"] is None and neu["einrichtung"] is not None else None

    # ---- Bausteine

    def _finde(self, liste, kennung):
        x = next((x for x in liste if x["id"] == kennung and x["geloescht"] is None), None)
        if not x:
            raise Abgelehnt("gibt_es_nicht", "id")
        return x

    def _neu_id(self, p, kennung):
        if any(x["id"] == kennung for l in ("eintraege", "pumpe", "fingertests", "notizen", "umstaende") for x in p[l]):
            raise Abgelehnt("gibt_es_schon", "id")

    def _zeit(self, text, feld, frueh):
        z = ms(text)
        if self._zone_zu(text) is None:
            raise Abgelehnt("veraltet", "zeitzone")
        if z > self.u.jetzt:
            if z > self.u.jetzt + MIN:
                raise Abgelehnt("zukunft", feld)
            return self.u.jetzt_text()
        if z < frueh:
            raise Abgelehnt("zu_alt", feld)
        return text

    def _zone_zu(self, text):
        """Richtig ist jeder Abstand, den die jetzige Zeitzone oder eine andere aus `zeitzonen` zu dieser Zeit hatte.

        So nimmt er immer an, was er selbst gespeichert hat. Passen mehrere, zählt die Reihenfolge von `uhr.zonen`.
        """
        z = ms(text)
        reihe = [self.u.zone] + [x["zone"] for x in reversed(self.p["zeitzonen"])]
        return next((zone for zone in reihe if abstand_von(text) == self.u.versatz(z, zone)), None)

    def _plus(self, text, dauer_ms):
        """Eine abgeleitete Zeit bekommt den Abstand aus derselben Zeitzone wie die, aus der sie entsteht."""
        z, zone = ms(text) + dauer_ms, self._zone_zu(text)
        return zp(z, self.u.versatz(z, zone) if zone else abstand_von(text))

    def _alt_nach_frueher(self, e):
        e["frueher"].append({"bis": self.u.jetzt_text(), "stand": copy.deepcopy({k: v for k, v in e.items() if k != "frueher"})})

    def _ohne_vergleich(self, e, grund):
        """Vergleich und Bewertung entfallen, die Zahl bleibt nur im alten Stand."""
        if e["bewertungen"] and e["bewertungen"][-1]["note"] is not None:
            e["bewertungen"].append({"zeit": self.u.jetzt_text(), "note": None})
        e.update(vergleich="keiner", loop=None, ohne_vergleich=grund)

    def _grund_ohne_vergleich(self, p, e):
        jetzt = self.u.jetzt
        if e["verzoegert"]:
            return "verz"
        if minute(jetzt) - minute(ms(e["zeit"])) > 15:
            return "nachtrag"
        if self.u.zustand_zucker() not in ("wert", "tief", "hoch") and not any(f["geloescht"] is None and 0 <= minute(jetzt) - minute(ms(f["zeit"])) <= 15 for f in p["fingertests"]):
            return "alt" if self.u.sensor_da else "keinsensor"      # auch während der allerersten Suche war noch keiner da
        if jetzt < ms(p["test_beginn"]) + 24 * STUNDE:
            return "lernt"
        return "unklar" if self.u.uhr_falsch else None

    # ---- Aufträge, die buchen

    def _eintrag_anlegen(self, p, i):
        self._neu_id(p, i["id"])
        zeit = self._zeit(i["zeit"], "zeit", self.u.jetzt - ZURUECK)
        v = i["verzoegert"]
        if v and i["womit"] == "pen":
            raise Abgelehnt("passt_nicht", "womit")
        if v and v["spaeter"] > i["dosis"] + 1e-9:
            raise Abgelehnt("grenze", "verzoegert.spaeter")
        essen = None if i["gramm"] is None else self._plus(zeit, (i["essen_abstand"] or 0) * MIN)
        e = {"id": i["id"], "art": i["art"], "zeit": zeit, "eingabe": self.u.jetzt_text(), "gramm": i["gramm"], "essen_zeit": essen, "tempo": i["tempo"], "gegen_unterzucker": i["gegen_unterzucker"],
             "dosis": i["dosis"], "womit": i["womit"], "verzoegert": {**v, "abgebrochen": None, "geplant": None} if v else None, "vergleich": None, "loop": None, "ohne_vergleich": None,
             "loop_fehler": None, "bewertungen": [], "frueher": [], "geloescht": None}
        if e["dosis"] is not None:
            grund = self._grund_ohne_vergleich(p, e)
            e.update(vergleich="keiner" if grund else "rechnet", ohne_vergleich=grund or "unklar")
        p["eintraege"].append(e)
        self.gleich = e["id"]
        self.nach.append("rechnung" if e["vergleich"] == "rechnet" else "abgleich")
        return e["id"]

    def _eintrag_aendern(self, p, i):
        e, neu = self._finde(p["eintraege"], i["id"]), i["neu"]
        if len(e["frueher"]) != i["beim_oeffnen"]["alte_staende"]:
            raise Abgelehnt("passt_nicht", "beim_oeffnen")
        n = copy.deepcopy(e)
        abgebrochen = e["verzoegert"] and e["verzoegert"]["abgebrochen"]
        if "art" in neu:
            if e["art"] != "mahlzeit":
                raise Abgelehnt("passt_nicht", "neu.art")
            n["art"] = neu["art"]
        art = n["art"]
        erlaubt = {"art", "zeit"} | ({"gramm", "tempo"} if art != "korrektur" else set()) | ({"essen_abstand"} if art == "mahlzeit" else set()) | ({"gegen_unterzucker"} if art == "nur_essen" else set())
        if art != "nur_essen" and not abgebrochen:
            erlaubt |= {"dosis", "verzoegert"}
        for k in neu:
            if k not in erlaubt:
                raise Abgelehnt("passt_nicht", "neu." + k)
        davor = 0 if e["art"] != "mahlzeit" else (ms(e["essen_zeit"]) - ms(e["zeit"])) // MIN
        if art == "nur_essen" and e["art"] == "mahlzeit" and davor and "zeit" not in neu:
            raise Abgelehnt("feld", "neu.zeit")      # die Seite zeigt eine andere Uhrzeit an als die der Dosis
        if "zeit" in neu:
            n["zeit"] = self._zeit(neu["zeit"], "neu.zeit", min(self.u.jetzt - ZURUECK, (minute(ms(e["zeit"])) - 360) * MIN))      # ganze Minuten, wie auf dem Bildschirm
        for k in ("gramm", "tempo", "gegen_unterzucker", "dosis"):
            if k in neu:
                n[k] = neu[k]
        if art == "nur_essen":
            n.update(dosis=None, womit=None, verzoegert=None, essen_zeit=n["zeit"])
        elif art == "korrektur":
            n.update(gramm=None, tempo=None, essen_zeit=None)
        elif "zeit" in neu or "essen_abstand" in neu:      # sonst bleibt sie, wie sie war
            n["essen_zeit"] = self._plus(n["zeit"], neu.get("essen_abstand", davor) * MIN)
        if art != "nur_essen" and "verzoegert" in neu:
            v = neu["verzoegert"]
            if v and e["womit"] == "pen":
                raise Abgelehnt("passt_nicht", "neu.verzoegert")
            n["verzoegert"] = {**v, "abgebrochen": None, "geplant": None} if v else None
        v = n["verzoegert"]
        if v and v["spaeter"] > n["dosis"] + 1e-9:
            raise Abgelehnt("grenze", "neu.verzoegert.spaeter")
        if v and v["abgebrochen"]:
            dauer = ms(v["abgebrochen"]) - ms(n["zeit"])
            if dauer < 0 or minute(ms(v["abgebrochen"])) - minute(ms(n["zeit"])) > 480:
                raise Abgelehnt("reihenfolge", "neu.zeit")
            v["dauer_h"] = rund2(dauer / STUNDE)      # immer aus dem gespeicherten Zeitpunkt, nie aus der gerundeten Dauer
        if n == e:
            return e["id"]
        weg = passt_nicht_mehr(e, n)
        if weg != i["angekuendigt"]["vergleich_weg"]:
            raise Abgelehnt("ankuendigung", "vergleich_weg")
        self._alt_nach_frueher(e)
        n["frueher"] = e["frueher"]
        if art == "nur_essen":
            if weg:
                self._ohne_vergleich(n, None)
            n.update(vergleich=None, loop=None, ohne_vergleich=None)
        elif weg:
            self._ohne_vergleich(n, "verz" if v else "geaendert")
        elif n["ohne_vergleich"] == "verz" and not v:
            n["ohne_vergleich"] = "geaendert"
        e.clear()
        e.update(n)
        self.nach.append("abgleich")
        return e["id"]

    def _eintrag_abbrechen(self, p, i):
        e = self._finde(p["eintraege"], i["id"])
        v = e["verzoegert"]
        if not v:
            raise Abgelehnt("passt_nicht", "id")
        if len(e["frueher"]) != i["beim_oeffnen"]["alte_staende"]:
            raise Abgelehnt("passt_nicht", "beim_oeffnen")
        geplant = v["geplant"] or {"dosis": e["dosis"], "spaeter": v["spaeter"], "dauer_h": v["dauer_h"]}
        beginn, planende, menge = ms(e["zeit"]), ms(e["zeit"]) + round(geplant["dauer_h"] * STUNDE), i["menge"]
        text = self._zeit(i["abgebrochen"], "abgebrochen", -1)
        um, alles = ms(text), abs(menge - geplant["dosis"]) < 1e-9
        if alles and minute(um) >= minute(planende):      # mit der ganzen Menge gilt das geplante Ende, da war alles abgegeben
            um = min(planende, self.u.jetzt)
            text = self._plus(e["zeit"], planende - beginn) if um == planende else self.u.jetzt_text()
        if minute(um) == minute(beginn) and um < beginn:
            text, um = e["zeit"], beginn
        if minute(um) == minute(planende) and um > planende:
            text, um = self._plus(e["zeit"], planende - beginn), planende
        if um < beginn or um > planende:
            raise Abgelehnt("reihenfolge", "abgebrochen")
        if menge > geplant["dosis"] + 1e-9:
            raise Abgelehnt("grenze", "menge")
        if not alles and minute(um) >= minute(planende):
            raise Abgelehnt("reihenfolge", "abgebrochen")
        neu = {"spaeter": max(0, rund2(menge - (geplant["dosis"] - geplant["spaeter"]))), "dauer_h": rund2((um - beginn) / STUNDE), "abgebrochen": text, "geplant": geplant}
        if neu == v and menge == e["dosis"]:
            return e["id"]
        self._alt_nach_frueher(e)
        e["dosis"], e["verzoegert"] = menge, neu
        self.nach.append("abgleich")
        return e["id"]

    def _loesche(self, p, liste, kennung):
        x = next((x for x in p[liste] if x["id"] == kennung), None)
        if not x:
            raise Abgelehnt("gibt_es_nicht", "id")
        if x["geloescht"] is None:      # schon gelöscht heißt: nichts zu tun, kein Fehler
            x["geloescht"] = self.u.jetzt_text()
            if liste in ("eintraege", "pumpe"):      # Notiz und Fingertest stehen nicht in Loops Speicher (3.4)
                self.nach.append("abgleich")
        return x

    def _eintrag_loeschen(self, p, i):
        return self._loesche(p, "eintraege", i["id"])["id"]

    def _pumpe_loeschen(self, p, i):
        return self._loesche(p, "pumpe", i["id"])["id"]

    def _bewerten(self, p, i):
        e = self._finde(p["eintraege"], i["id"])
        if e["vergleich"] != "da" or e["loop"]["begrenzt"] or e["loop"]["ie"] == 0 and i["note"] == "zu viel":
            raise Abgelehnt("passt_nicht", "note")
        if (e["bewertungen"][-1]["note"] if e["bewertungen"] else None) != i["note"]:
            e["bewertungen"].append({"zeit": self.u.jetzt_text(), "note": i["note"]})
        return e["id"]

    def _pumpe_anlegen(self, p, i):
        self._neu_id(p, i["id"])
        if i["art"] != "pausiert" and (i["rate"] is None) == (i["prozent"] is None):
            raise Abgelehnt("feld", "rate")
        beginn = self._zeit(i["beginn"], "beginn", self.u.jetzt - ZURUECK)
        l = umstellungen(p)
        gleich = next((x for x in l if minute(ms(x["beginn"])) == minute(ms(beginn)) and ms(beginn) < ms(x["beginn"])), None)
        if gleich:
            beginn = gleich["beginn"]      # dieselbe Minute wie eine andere: deren Sekunden, dann löst die neue sie sofort ab
        von, dauer = ms(beginn), i["dauer_h"]
        bis = von + round(dauer * STUNDE) if dauer else float("inf")
        laeuft = next((x for x in l if ende_von(p, x) > self.u.jetzt), None)
        loest_ab = next((x for x in l if ms(x["beginn"]) <= von < ende_von(p, x) and (x["ende_eingabe"] is None or x is laeuft)), None)
        for x in l:      # eine Minute großzügiger als die Seite, sonst sagt bei Sekunden die eine ja und der andere nein
            if ms(x["beginn"]) > von:
                stoert = ms(x["beginn"]) < bis - (FAST + 1) * MIN
            else:
                stoert = x is not loest_ab and ende_von(p, x) > von + (FAST + 1) * MIN
            if stoert:
                raise Abgelehnt("ueberschneidet", x["id"])
        geplant = self._plus(beginn, bis - von) if dauer else None
        p["pumpe"].append({"id": i["id"], "art": i["art"], "beginn": beginn, "ende": geplant, "ende_eingabe": None, "geplant": geplant, "rate": i["rate"], "prozent": i["prozent"], "eingabe": self.u.jetzt_text(), "geloescht": None})
        self.nach.append("abgleich")
        return i["id"]

    def _pumpe_beenden(self, p, i):
        x = self._finde(p["pumpe"], i["id"])
        jetzt_ende = ende_von(p, x)
        beendbar = jetzt_ende == float("inf") if x["art"] == "pausiert" else x["ende_eingabe"] is None and minute(ms(x["ende"])) - minute(jetzt_ende) <= FAST
        if not beendbar:
            raise Abgelehnt("passt_nicht", "id")
        text = self._zeit(i["ende"], "ende", -1)
        beginn = ms(x["beginn"])
        if minute(ms(text)) == minute(beginn) and ms(text) < beginn:
            text = x["beginn"]
        if ms(text) < beginn or jetzt_ende != float("inf") and minute(ms(text)) >= minute(jetzt_ende):
            raise Abgelehnt("reihenfolge", "ende")
        x.update(ende=text, ende_eingabe=self.u.jetzt_text())
        self.nach.append("abgleich")
        return x["id"]

    def _fingertest_anlegen(self, p, i):
        self._neu_id(p, i["id"])
        p["fingertests"].append({"id": i["id"], "zeit": self._zeit(i["zeit"], "zeit", self.u.jetzt - ZURUECK), "wert": i["wert"], "eingabe": self.u.jetzt_text(), "geloescht": None})
        return i["id"]

    def _fingertest_loeschen(self, p, i):
        x = self._loesche(p, "fingertests", i["id"])
        trifft = [e for e in p["eintraege"] if e["geloescht"] is None and e["vergleich"] == "da" and e["loop"]["fingertest_id"] == x["id"]]
        if sorted(e["id"] for e in trifft) != sorted(i["angekuendigt"]["vergleich_weg"]):
            raise Abgelehnt("ankuendigung", "vergleich_weg")
        for e in trifft:
            self._alt_nach_frueher(e)
            self._ohne_vergleich(e, "finger")
        return x["id"]

    def _ab(self, p, text):
        text = self._zeit(text, "ab", minute(ms(p["test_beginn"])) * MIN)
        return p["test_beginn"] if ms(text) < ms(p["test_beginn"]) else text

    def _wert_setzen(self, p, i):
        self._plan_pruefen(i["name"], i["zeilen"])
        l = [x for x in p["werte"] if x["name"] == i["name"]]
        dazu = neuer_stand(l, "zeilen", i["zeilen"], self._ab(p, i["ab"]), self.u.jetzt_text())
        if [{"ab": x["ab"], "zeilen": x["zeilen"]} for x in dazu[:-1]] != i["angekuendigt"]["gilt_wieder"]:
            raise Abgelehnt("ankuendigung", "gilt_wieder")
        p["werte"] += dazu
        self.nach += ["werte", "abgleich"]

    def _plan_pruefen(self, name, zeilen):
        zeiten = [z[0] for z in zeilen]
        if zeiten[0] != "00:00" or zeiten != sorted(set(zeiten)):
            raise Abgelehnt("reihenfolge", "zeilen")
        if name == "Korrekturbereich" and any(z[1] > z[2] for z in zeilen) or name == "Maximaler Bolus" and zeilen[0][1] <= 0:
            raise Abgelehnt("grenze", "zeilen")

    def _insulin_setzen(self, p, i):
        neuer_stand(p["insulin"], "name", i["name"], self._ab(p, i["ab"]), self.u.jetzt_text())
        self.nach += ["werte", "abgleich"]

    def _pumpenuhr_setzen(self, p, i):
        iphone, jetzt = self.u.versatz(self.u.jetzt), self.u.jetzt_text()
        if abs(i["abstand"] - iphone) > 720:
            raise Abgelehnt("grenze", "abstand")
        self._zeit(i["beantwortet"], "beantwortet", -1)
        davor = p["pumpenuhr"][-1]["abstand"]
        ab = self._ab(p, i["beantwortet"] if i["ab"] is None else i["ab"])      # ab der Antwort, nicht ab dem Speichern
        stand_vorher, uhr_neu = len(p["pumpenuhr"]), self._uhr_neu()
        if i["weg"] == "einstellungen":
            neuer_stand(p["pumpenuhr"], "abstand", i["abstand"], ab, jetzt)
        elif i["abstand"] != p["pumpenuhr"][-1]["abstand"]:      # Antwort auf den Hinweis: nie eine Berichtigung (T12)
            p["pumpenuhr"].append({"abstand": i["abstand"], "ab": ab, "eingabe": jetzt, "nur": False})
        alt, hinweis = p["merker"]["uhr_antwort"], i["weg"] == "hinweis"
        damals = abstand_von(i["beantwortet"])      # nicht der beim Speichern: Sprang das iPhone dazwischen, muss der Hinweis wiederkommen
        if hinweis or not alt or alt["iphone_abstand"] != damals or i["abstand"] != davor or uhr_neu:
            p["merker"]["uhr_antwort"] = {"um": jetzt, "iphone_abstand": damals, "vom_hinweis": hinweis, "nachgefragt": hinweis and bool(alt) and alt["vom_hinweis"] and alt["iphone_abstand"] == damals}
        if len(p["pumpenuhr"]) > stand_vorher:
            self.nach += ["werte", "abgleich"]

    def _besonderer_tag(self, p, i):
        tage = [i2["zeit"][:10] for i2 in p["eintraege"]] + [x["beginn"][:10] for x in p["pumpe"]] + [self.u.jetzt_text()[:10]]
        if not min(tage + [p["test_beginn"][:10]]) <= i["datum"] <= max(tage):
            raise Abgelehnt("grenze", "datum")
        p["tage"] = sorted([t for t in p["tage"] if t["datum"] != i["datum"]] + ([{"datum": i["datum"], "besonders": True}] if i["besonders"] else []), key=lambda t: t["datum"])

    def _umstand(self, p, u, beginn):
        self._neu_id(p, u["id"])
        self._ende_pruefen(u, beginn)
        p["umstaende"].append({"id": u["id"], "art": u["art"], "beginn": beginn, "ende": u["ende"], "eingabe": self.u.jetzt_text(), "geloescht": None})

    def _ende_pruefen(self, u, beginn):
        if u["ende"] is None:
            return
        if u["art"] in ("schwer", "pod"):
            raise Abgelehnt("passt_nicht", "umstand.ende")
        self._zeit(u["ende"], "umstand.ende", -1)
        if minute(ms(u["ende"])) - minute(ms(beginn)) < 5:
            raise Abgelehnt("reihenfolge", "umstand.ende")

    def _text_noetig(self, text, art):
        if not text.strip() and art in (None, "eigene"):
            raise Abgelehnt("feld", "text")

    def _notiz_anlegen(self, p, i):
        self._neu_id(p, i["id"])
        u = i["umstand"]
        self._text_noetig(i["text"], u and u["art"])
        zeit = self._zeit(i["zeit"], "zeit", -1)      # keine Grenze nach hinten, Loop braucht Notizen nicht
        if u:
            self._umstand(p, u, zeit)
        p["notizen"].append({"id": i["id"], "zeit": zeit, "seite": i["seite"], "text": i["text"].strip(), "zucker": self._zucker_um(zeit), "umstand": u and u["id"], "eingabe": self.u.jetzt_text(), "geaendert": None, "geloescht": None})
        return i["id"]

    def _zucker_um(self, zeit):
        z = self.u.zucker
        lage = "" if z["zustand"] != "wert" else "tief" if z["wert"] < 70 else "hoch" if z["wert"] > 180 else ""      # wie `Z` der Vorlage
        text = {"wert": ", ".join(str(x) for x in (z.get("wert"), lage, z.get("wort")) if x), "tief": "TIEF", "hoch": "HOCH"}.get(z["zustand"], "kein Wert")
        return text if minute(ms(zeit)) == minute(self.u.jetzt) else "kein Wert"      # ältere Werte holt in echt Loops Speicher

    def _notiz_aendern(self, p, i):
        n, neu, o = self._finde(p["notizen"], i["id"]), i["neu"], i["beim_oeffnen"]
        u = next((x for x in p["umstaende"] if x["id"] == n["umstand"]), None)
        if (o["text"], o["art"], o["beginn"], o["ende"]) != (n["text"], u and u["art"], n["zeit"], u and u["ende"]):
            raise Abgelehnt("passt_nicht", "beim_oeffnen")
        neu_u = neu["umstand"] if "umstand" in neu else u
        if "zeit" in neu and (neu_u is None or "umstand" not in neu):
            raise Abgelehnt("feld", "neu.umstand")      # ohne Art gibt es keine Uhrzeit zu ändern, mit Art gehört der Umstand dazu
        text = neu.get("text", n["text"]).strip()
        self._text_noetig(text, neu_u and neu_u["art"])
        zeit = self._zeit(neu["zeit"], "neu.zeit", -1) if "zeit" in neu else n["zeit"]
        if "umstand" in neu:
            if u and neu_u and u["art"] == neu_u["art"] and u["beginn"] == zeit and u["ende"] in (None, neu_u["ende"]):
                self._ende_pruefen(neu_u, zeit)
                u["ende"] = neu_u["ende"]      # nur ein erstes Ende ergänzt die Zeile (T10)
            else:
                if u:
                    u["geloescht"] = self.u.jetzt_text()
                if neu_u:
                    self._umstand(p, neu_u, zeit)
                n["umstand"] = neu_u and neu_u["id"]
        if zeit != n["zeit"]:
            n["zucker"] = self._zucker_um(zeit)
        n.update(text=text, zeit=zeit)
        if json.dumps(p, sort_keys=True) != json.dumps(self.davor, sort_keys=True):
            n["geaendert"] = self.u.jetzt_text()
        return n["id"]

    def _notiz_loeschen(self, p, i):
        n = self._loesche(p, "notizen", i["id"])
        n["text"] = ""      # der Text ist wirklich weg, die leere Hülle bleibt
        for u in p["umstaende"]:
            if u["id"] == n["umstand"] and u["geloescht"] is None:
                u["geloescht"] = self.u.jetzt_text()
        return n["id"]

    def _hinweis_weg(self, p, i):
        if i["hinweis"] == "aenderung_fehlt":
            p["merker"]["aenderung_fehlt"] = None

    def _einrichtung_setzen(self, p, i):
        ei = p["einrichtung"]
        if "schritt" in i and i["schritt"] == 4 and self._fehlt(ei):
            raise Abgelehnt("unvollstaendig", self._fehlt(ei)[0])
        if "wert" in i:
            self._plan_pruefen(i["wert"]["name"], i["wert"]["zeilen"])
            ei["werte"] = [w for w in ei["werte"] if w["name"] != i["wert"]["name"]] + [i["wert"]]
        if "pumpenuhr" in i and abs(i["pumpenuhr"] - self.u.versatz(self.u.jetzt)) > 720:
            raise Abgelehnt("grenze", "pumpenuhr")
        ei.update({k: {"abstand": v, "um": self.u.jetzt_text()} if k == "pumpenuhr" else v for k, v in i.items() if k != "wert"})

    def _fehlt(self, ei):
        da = [w["name"] for w in ei["werte"]]
        return ([] if ei["insulin"] else ["Insulin"]) + [n for n in self.WERTE if n not in da] + ([] if ei["pumpenuhr"] is not None else ["Uhr an der Pumpe"])

    def _einrichtung_fertig(self, p, i):
        ei, t = p["einrichtung"], self.u.jetzt_text()
        if self._fehlt(ei):
            raise Abgelehnt("unvollstaendig", self._fehlt(ei)[0])
        p["test_beginn"] = t
        p["werte"] = [{"name": n, "ab": t, "eingabe": t, "zeilen": next(w["zeilen"] for w in ei["werte"] if w["name"] == n), "nur": False} for n in self.WERTE]
        p["insulin"] = [{"name": ei["insulin"], "ab": t, "eingabe": t, "nur": False}]
        p["pumpenuhr"] = [{"abstand": ei["pumpenuhr"]["abstand"], "ab": t, "eingabe": t, "nur": False}]
        um = ei["pumpenuhr"]["um"]      # wann sie es gesagt hat, nicht wann sie fertig wurde
        p["merker"]["uhr_antwort"] = {"um": um, "iphone_abstand": abstand_von(um), "vom_hinweis": False, "nachgefragt": False}
        p["einrichtung"] = None
        self.nach += ["werte", "abgleich"]

    # ---- Senden (T26)

    def _gesendet(self):
        d = None
        try:
            d = self.platte.lies("gesendet.json")
        except ValueError:
            pass
        return d if d and not schema_fehler({"$ref": "#/$defs/gesendet"}, d) else {"format": 1, "zuletzt": None, "ende": None}

    def _dateistand(self):
        """`inhalt` in gesendet.json: die Felder des Protokolls ohne alles aus 2.6, dazu die Notizen (2.2, Entscheidung 44)."""
        def ohne(x, *weg):
            return {k: v for k, v in x.items() if k not in weg}

        def eintrag(e):
            x = ohne(e, "vergleich", "loop_fehler", "frueher")
            return {**x, "loop": x["loop"] and ohne(x["loop"], "fingertest_id")}

        p = self.p
        return {"eintraege": [{**eintrag(e), "frueher": [{"bis": f["bis"], "stand": eintrag(f["stand"])} for f in e["frueher"]]} for e in p["eintraege"]],
                "zucker": [[f["zeit"], f["wert"], "f"] for f in p["fingertests"] if f["geloescht"] is None], "pumpe": p["pumpe"], "umstaende": p["umstaende"], "tage": p["tage"],
                **{l: [ohne(x, "nur") for x in p[l]] for l in ("werte", "insulin", "pumpenuhr")}, "notizen": [n for n in p["notizen"] if n["geloescht"] is None]}

    def gesendet(self, mit, aus_ende):
        """Meldet die Hülle, sobald AirDrop oder Nachrichten fertig ist. „In Dateien sichern“ zählt nicht."""
        d, jetzt, inhalt = self._gesendet(), self.u.jetzt_text(), self._dateistand()
        d["zuletzt"] = {"um": jetzt, "inhalt": inhalt}
        if aus_ende:
            d["ende"] = {"um": jetzt, "abdruck": abdruck("datei", inhalt), "bestaetigt": False}
        try:
            self.platte.schreibe("gesendet.json", d)
        except PlatteScheitert:
            pass      # gilt als nicht gesendet. Eine Datei zu viel schadet nicht
        self.schicke("ereignis", ereignis={"art": "teilen", "ergebnis": "gesendet", "mit": mit})

    def _test_ende(self):
        e = self._gesendet()["ende"]
        return 0 if not e or e["abdruck"] != abdruck("datei", self._dateistand()) else 2 if e["bestaetigt"] else 1

    def _kevin_bestaetigt(self):
        """Schreibt nur gesendet.json. Zweimal schadet nicht."""
        if self._test_ende() == 0:
            raise Abgelehnt("passt_nicht", "test_ende")
        d = self._gesendet()
        if d["ende"]["bestaetigt"]:
            return {}
        d["ende"]["bestaetigt"] = True
        try:
            self.platte.schreibe("gesendet.json", d)
        except PlatteScheitert:
            raise Abgelehnt("speichern")
        return {"geschrieben": True}

    def _neu_seitdem(self):
        z, jetzt = self._gesendet()["zuletzt"], self._dateistand()
        alt = z["inhalt"] if z else {k: [] for k in jetzt}
        anders = {k: [x for x in jetzt[k] if x not in alt.get(k, [])] for k in jetzt}
        eintraege, notizen = len([x for k in ("eintraege", "pumpe", "zucker") for x in anders[k] if not (isinstance(x, dict) and x["geloescht"])]), len(anders["notizen"])
        return {"alles": z is None, "eintraege": eintraege, "notizen": notizen, "sonst": bool(z) and not eintraege and not notizen and alt != jetzt}

    def _notiz_gesendet(self, n):
        z = self._gesendet()["zuletzt"]
        alt = next((x for x in z["inhalt"]["notizen"] if x["id"] == n["id"]), None) if z else None
        return "nein" if alt is None else "ja" if alt == n else "fruehere_fassung"

    # ---- Aufträge neben dem Protokoll

    def _neben_laden(self, i, a):
        """Dieselbe Nummer noch einmal heißt: dieselbe Seite, ihre erste Antwort ging im Hintergrund verloren. Kein neuer Versuch."""
        self.neuer_versuch, self.geladen_mit = a["nummer"] != self.geladen_mit, a["nummer"]

    def _neben_stand_holen(self, i, a):
        pass

    def _neben_sichern(self, i, a):
        gebucht = {g["nummer"] for g in self.p["gebucht"]}
        if i["inhalt"] and any(t["teil"] == "haupt" and t["nummer"] in gebucht for t in i["inhalt"]["teile"]):
            return False      # überholt: Dieses Blatt ist gebucht, und was danach offen ist, steht in `rest`
        if i["folge"] > self._sicherung()["folge"]:
            try:
                self.platte.schreibe("sicherung.json", {"format": 1, **i})
            except PlatteScheitert:
                pass
            self.punkt("Eingabe gesichert")
        return False

    def _neben_sicherung_verwerfen(self, i, a):
        self._lege_sicherung_weg()

    def _lege_sicherung_weg(self):
        folge = self._sicherung()["folge"]
        if "sicherung.json" in self.platte.dateien:
            self.platte.lege_beiseite("sicherung.json")
        neu = copy.deepcopy(self.p)
        neu["merker"]["aenderung_fehlt"] = self.u.jetzt_text()
        neu["rest"] = {"folge": folge + 1, "inhalt": None}
        self._schreibe(neu)
        self.startzeilen.append("Angefangene Eingabe passte nicht")

    def _neben_gezeichnet(self, i, a):
        if i["ok"]:
            self.platte.dateien.pop("start.json", None)
        return False

    def _neben_fehler_melden(self, i, a):
        self.startzeilen.append(f"Seite, {i['ort']}: {i['text']}")
        return False

    def _eigenes_lesen(self):
        return self.platte.lies("eigenes.json") or {"format": 1, "lieblingsessen": [], "arten_weg": [], "aussehen": {"design": "klar", "modus": "auto", "aussen": True, "bild": None}}

    def _eigenes(self, was, x):
        d = self._eigenes_lesen()
        was(d, x)
        try:
            self.platte.schreibe("eigenes.json", d)
        except PlatteScheitert:
            raise Abgelehnt("speichern")

    def _neben_lieblingsessen_setzen(self, i, a):
        def tu(d, x):
            alt = next((k for k, f in enumerate(d["lieblingsessen"]) if f["id"] == x["id"]), None)
            d["lieblingsessen"][alt if alt is not None else len(d["lieblingsessen"]):(alt + 1 if alt is not None else None)] = [x]
        self._eigenes(tu, i)

    def _neben_lieblingsessen_loeschen(self, i, a):
        self._eigenes(lambda d, x: d.update(lieblingsessen=[f for f in d["lieblingsessen"] if f["id"] != x["id"]]), i)

    def _neben_notizart_zeigen(self, i, a):
        self._eigenes(lambda d, x: d.update(arten_weg=[k for k in d["arten_weg"] if k != x["art"]] + ([] if x["zeigen"] else [x["art"]])), i)

    def _neben_aussehen_setzen(self, i, a):
        self._eigenes(lambda d, x: d["aussehen"].update(x), i)

    def _neben_foto_entfernen(self, i, a):
        self._eigenes(lambda d, x: d["aussehen"].update(bild=None), i)

    def _neben_teilen(self, i, a):
        if (i["was"] == "rohdateien") != self.unlesbar:
            raise Abgelehnt("falsche_phase", "was")

    def _neben_sensor_suchen(self, i, a):
        if self.p["einrichtung"]:
            raise Abgelehnt("falsche_phase", "einrichtung")

    _neben_teilen_abbrechen = _neben_foto_waehlen = _neben_stand_holen

    def _neben_einstellungen_oeffnen(self, i, a):
        self.huelle("einstellungen_oeffnen")      # schlechtester Fall: iOS wechselt schon, bevor die Antwort hinausgeht

    # ---- Loops Zahl

    def _stelle_an(self, was):
        """Eine Reihe für beides, immer nur eines zugleich. Wartet schon ein Abgleich, kommt kein zweiter dazu."""
        if was not in self.reihe:
            self.reihe.append(was)

    def arbeite(self):
        self._beende_abgelaufene()
        while self.laeuft is None and self.reihe:
            was = self.reihe.pop(0)
            if was == "abgleich":
                self.laeuft = {"was": was, "bis": self.noetig, "soll": self._soll()}      # liest das Protokoll erst, wenn er dran ist
                if self.langsam:
                    return
                self.abgleich_fertig()
            elif was in self.rechnungen:
                self.loop, self.abgeglichen_bis = self._soll(), self.noetig      # vor jeder Rechnung wird abgeglichen (T16)
                self.laeuft = {"was": "rechnung", "id": was, "beginn": self.u.jetzt}

    def _soll(self):
        """Loops Speicher aus dem Protokoll. Es fehlt, wofür eine Rechnung läuft oder noch wartet."""
        return sorted((e["id"], e["dosis"], e["gramm"]) for e in self.p["eintraege"] if e["geloescht"] is None and e["id"] not in self.rechnungen)

    def abgleich_fertig(self, gelungen=True):
        """`gelungen` nein: Loop hat einen Fehler gemeldet oder 20 Sekunden geschwiegen (5). Dann bleibt „Wirkt noch“ leer."""
        war_leer = self._wirkt() is None
        if gelungen:
            self.loop, self.abgeglichen_bis = self.laeuft["soll"], self.laeuft["bis"]
        self.wirkt_um, self.laeuft = self.u.jetzt if gelungen else None, None
        self.punkt("nach dem Abgleich")
        if self.zahl_seit is not None:
            self.zahl_seit = None
            self.schicke("zahl")
        elif war_leer and self._wirkt() is not None:
            self.schicke("eigene")

    def werte_an_loop(self):
        """Alle Werte, Insulin und Pumpenuhr in einem Zug (T12)."""
        self.loop_werte = self._geltende_werte()

    def _geltende_werte(self):
        p = self.p
        if p["einrichtung"] or not p["werte"]:
            return None
        abstand = gilt(p["pumpenuhr"], self.u.jetzt)["abstand"]
        return {"werte": {n: gilt([w for w in p["werte"] if w["name"] == n], self.u.jetzt)["zeilen"] for n in self.WERTE}, "insulin": gilt(p["insulin"], self.u.jetzt)["name"], "abstand": abstand_fuer_loop(abstand)}

    def _wirkt(self):
        """Gefüllt nur, wenn der letzte nötige Abgleich gelungen, höchstens 2 Minuten her und nichts zu rechnen ist."""
        if self.rechnungen or self.abgeglichen_bis < self.noetig or self.wirkt_um is None or self.u.jetzt - self.wirkt_um > 2 * MIN:
            return None
        w = self.wirkung      # gerundet wird nur hier (4.1)
        return {"um": self.u.zp(self.wirkt_um), "insulin": gerundet(w["insulin"], 10), "essen": gerundet(w["essen"], 1), **{k: [gerundet(x, 100) for x in w[k]] for k in ("insulin_kurve", "essen_kurve")}}

    def _abgelaufen(self, id):
        laeuft = self.laeuft and self.laeuft.get("id") == id
        return self.u.jetzt - (self.laeuft["beginn"] if laeuft else self.seit[id]) > (10_000 if laeuft else 30_000)

    def _beende_abgelaufene(self):
        """Hielt iOS die App an, sind vielleicht mehrere Fristen auf einmal um, und eine Zahl kommt vor dem Wecker. Keine davon gilt mehr."""
        for id, nr in list(self.rechnungen.items()):
            if self._abgelaufen(id):
                self._trage_ein({"id": id, "rechnung": nr, "ergebnis": {"art": "keine", "grund": "unklar", "fehler": "zu lange gerechnet"}})

    def pruefe_fristen(self):
        """10 Sekunden je Rechnung ab ihrem Beginn, 30 Sekunden bis sie dran ist, 5 Sekunden Abgleich."""
        self.arbeite()
        if self.zahl_seit is not None and self.u.jetzt - self.zahl_seit > 5000:
            self.zahl_seit = None
            self.schicke("zahl")      # ohne Abgleich, „Wirkt noch“ ist darin leer

    def rechnet_gerade(self):
        return (self.laeuft["id"], self.rechnungen[self.laeuft["id"]]) if self.laeuft and self.laeuft["was"] == "rechnung" else None

    def zahl_eintragen(self, x):
        """Kommt nur aus der Rechnung in der App. Zu spät oder nicht mehr gefragt: still verworfen."""
        self._beende_abgelaufene()
        gefragt = self.rechnungen.get(x["id"]) == x["rechnung"]
        if gefragt:
            self._trage_ein(x)
        self.arbeite()
        return gefragt

    def _trage_ein(self, x):
        neu = copy.deepcopy(self.p)
        e, r = next(e for e in neu["eintraege"] if e["id"] == x["id"]), x["ergebnis"]
        del self.rechnungen[x["id"]]
        if self.laeuft and self.laeuft.get("id") == x["id"]:
            self.laeuft = None
        if e["geloescht"] is None and e["vergleich"] == "rechnet":
            finger = next((f for f in neu["fingertests"] if r["art"] == "zahl" and f["id"] == r["fingertest_id"]), None)
            if r["art"] == "keine":
                e.update(vergleich="keiner", ohne_vergleich=r["grund"], loop_fehler=r["fehler"])
            elif finger and finger["geloescht"]:
                e.update(vergleich="keiner", ohne_vergleich="finger")
            else:
                ie = rund2(int(r["ie_genau"] / 0.05 + 1e-6) * 0.05)      # auf 0,05 abgerundet, wie angezeigt
                e.update(vergleich="da", ohne_vergleich=None, loop={"ie": ie, "ie_genau": r["ie_genau"], "begrenzt": r["begrenzt"], "null_grund": (r["null_grund"] or "klein") if ie == 0 else None,
                         **{k: r[k] for k in ("berechnet", "zucker", "zucker_zeit", "insulin_aktiv", "essen_aktiv", "fingertest_id")}, "fingertest": [finger["zeit"], finger["wert"]] if finger else None})
            self.punkt("vor dem Schreiben der Zahl")
            if not self._schreibe(neu):
                self.startzeilen.append("Loops Zahl nicht gespeichert, sie wird nie gezeigt")
        else:
            self.pruefe_zeitzone()      # nichts einzutragen, also schreibt er eine neue Zeitzone für sich
        self.noetig += 1      # auch wenn sich nichts schreiben ließ: Ab jetzt gehört die Dosis in Loops Speicher
        self.zahl_seit = self.u.jetzt
        self.reihe = ["abgleich"] + [x for x in self.reihe if x != "abgleich"]      # Schritt 4 kommt vor der nächsten Rechnung

    # ---- Angefangene Eingabe

    def _sicherung(self):
        """Die jüngere von Datei und Rest. Gleiche Folge heißt: beim Buchen geschrieben, also gilt der Rest.

        `kaputt`: Genau die, die gilt, passt nicht. Eine ältere kommt dann nie zum Zug. `rest_weg`: Der Inhalt von `rest` passt nicht.
        """
        rest, datei, folge = self.p["rest"], None, None
        rest_passt = rest["inhalt"] is None or schema_fehler({"$ref": "#/$defs/sicherung.inhalt"}, rest["inhalt"]) is None
        da = "sicherung.json" in self.platte.dateien
        try:
            datei = self.platte.lies("sicherung.json")
            folge = datei["folge"] if isinstance(datei, dict) and _typ(datei.get("folge"), "integer") else None
        except ValueError:
            pass
        datei_passt = datei is not None and schema_fehler({"$ref": "#/$defs/sicherung"}, datei) is None
        datei_gilt = da and (folge is None or folge > rest["folge"])      # lässt sich nicht einmal die Folge lesen, zählt sie als die jüngere
        kaputt = not datei_passt if datei_gilt else not rest_passt
        return {"folge": max(folge or 0, rest["folge"]), "inhalt": None if kaputt else datei["inhalt"] if datei_gilt else rest["inhalt"], "kaputt": kaputt,
                "rest_weg": not rest_passt, "rest_gilt": not datei_gilt, "datei_weg": da and not datei_passt}

    def _sicherung_fuer_seite(self):
        """Prüft vor dem Laden jeden Fall aus T13 und T17."""
        if self.unlesbar:
            return {"folge": 0, "inhalt": None, "erledigt": []}
        versuche = (self.platte.lies("start.json") or {"versuche": 0})["versuche"]
        if self.neuer_versuch:      # dasselbe `laden` noch einmal ändert hier nichts, auch nicht, wenn die Seite schon gezeichnet hat
            versuche += 1
            self.platte.dateien["start.json"] = json.dumps({"versuche": versuche})
        s = self._sicherung()
        if s["kaputt"] or s["inhalt"] and versuche > 2:      # zweimal geladen, nie „gezeichnet“ gehört: Es liegt vielleicht an ihr
            self._lege_sicherung_weg()
            s = self._sicherung()
        elif s["datei_weg"]:
            self.platte.lege_beiseite("sicherung.json")      # längst abgelöst, also ohne Satz
        i, erledigt, gebucht = s["inhalt"], [], {g["nummer"] for g in self.p["gebucht"]}
        if i:
            self.blatt = i["blatt"]
            da = {x["id"] for l in ("eintraege", "pumpe", "fingertests", "notizen", "umstaende") for x in self.p[l]}
            da |= {f["id"] for f in self._eigenes_lesen()["lieblingsessen"]}
            for t in i["teile"]:
                if t["nummer"] in gebucht or t["id"] in da and not (i["bezug"] and i["bezug"].get("id") == t["id"]):
                    erledigt.append(t["teil"])
            if "haupt" in erledigt or i["bezug"] and self._schon_gespeichert(i["bezug"]):
                i, erledigt = None, []
            elif i["bezug"] and "id" in i["bezug"] and i["bezug"]["id"] not in da:
                self._lege_sicherung_weg()      # zeigt auf etwas, das es nicht mehr gibt
                i, erledigt, s = None, [], self._sicherung()
        return {"folge": s["folge"], "inhalt": i, "erledigt": erledigt}

    def _schon_gespeichert(self, b):
        p, o = self.p, b["beim_oeffnen"]
        if b["art"] == "eintrag":
            e = next((e for e in p["eintraege"] if e["id"] == b["id"]), None)
            return bool(e) and (e["geloescht"] is not None or o is not None and len(e["frueher"]) != o["alte_staende"])
        if b["art"] == "notiz":
            n = next((n for n in p["notizen"] if n["id"] == b["id"]), None)
            u = n and next((u for u in p["umstaende"] if u["id"] == n["umstand"]), None)
            return bool(n) and (n["geloescht"] is not None or (o["text"], o["art"], o["beginn"], o["ende"]) != (n["text"], u and u["art"], n["zeit"], u and u["ende"]))
        if b["art"] == "wert":
            return len([w for w in p["werte"] if w["name"] == b["name"]]) != o["staende"]
        if b["art"] in ("insulin", "pumpenuhr"):
            return len(p[b["art"]]) != o["staende"]
        x = next((x for l in ("pumpe", "fingertests") for x in p[l] if x["id"] == b["id"]), None)
        # Ein eingetragenes Ende zählt nur in der Uhrzeitwahl. Wer die Umstellung bloß ansah, sieht sie nach dem Neuladen wieder (6.4)
        return bool(x) and (x["geloescht"] is not None or self.blatt == "zeit" and x.get("ende_eingabe") is not None)

    # ---- Die eine Nachricht an die Seite

    def schicke(self, anlass, antwort=None, ereignis=None):
        self.laufend += 1
        self.an_seite(json.dumps(self.stand(anlass, antwort, ereignis), ensure_ascii=False))

    def stand(self, anlass, antwort=None, ereignis=None):
        u, jetzt = self.u, self.u.jetzt_text()
        # Zuerst: Legt er dabei die Eingabe weg, schreibt er, und dann gilt schon die neue Standnummer
        sicherung = self._sicherung_fuer_seite() if anlass == "laden" else {"folge": 0 if self.unlesbar else self._sicherung()["folge"], "inhalt": None, "erledigt": []}
        n = {"bruecke": 1, "laufend": max(1, self.laufend), "anlass": anlass, "antwort": antwort, "ereignis": ereignis, "zustand": "unlesbar" if self.unlesbar else "einrichtung" if self.p["einrichtung"] else "bereit",
             "stand": None if self.unlesbar else self.p["stand"], "uhr": {"jetzt": jetzt, "heute": jetzt[:10], "zonen": self._zonen()}, "app": {"fassung": "Testfassung 1", "laeuft_ab": "2027-04-28"},
             "test_beginn": None, "protokoll": None, "einrichtung": None, "lagen": [], "hinweis": None, "zucker": None, "kurve": None, "sensor": None, "wirkt": None, "daten": None, "eigenes": None,
             "sicherung": sicherung}
        if self.unlesbar:
            return n
        p, z = self.p, {**u.zucker, "zustand": u.zustand_zucker()}
        zahl = z["zustand"] == "wert"
        n["zucker"] = {"zustand": z["zustand"], "wert": z["wert"] if zahl else None, "pfeil": z.get("pfeil") if zahl else None, "wort": z.get("wort") if zahl else None,
                       "zeit": u.zp(u.jetzt - 2 * MIN) if z["zustand"] in ("wert", "tief", "hoch") else None, "letzter": z.get("letzter") if z["zustand"] not in ("wert", "tief", "hoch") else None}
        n["kurve"] = [] if z["zustand"] == "kein_sensor" else [[u.zp(u.jetzt - (72 - i) * 5 * MIN), 122] for i in range(72)]
        n["sensor"] = {"verbunden": u.sensor_da, "suche": u.suche()[0], "nicht_gefunden": u.suche()[1], "erster_wert_gegen": None}
        n["eigenes"] = {k: v for k, v in self._eigenes_lesen().items() if k != "format"}
        if p["einrichtung"]:
            n["einrichtung"] = p["einrichtung"]
            return n
        n["test_beginn"] = p["test_beginn"]
        lebt = lambda l: [{k: v for k, v in x.items() if k not in ("geloescht", "geaendert")} for x in p[l] if x["geloescht"] is None]
        n["protokoll"] = {"eintraege": [self._fuer_seite(e) for e in p["eintraege"] if e["geloescht"] is None], "pumpe": lebt("pumpe"), "fingertests": lebt("fingertests"), "werte": p["werte"], "insulin": p["insulin"], "pumpenuhr": p["pumpenuhr"],
                          "umstaende": lebt("umstaende"), "notizen": [{**{k: v for k, v in x.items() if k not in ("eingabe", "geaendert", "geloescht")}, "gesendet": self._notiz_gesendet(x)} for x in p["notizen"] if x["geloescht"] is None], "tage": [t["datum"] for t in p["tage"]]}
        zuletzt = self._gesendet()["zuletzt"]
        seit = ms(zuletzt["um"] if zuletzt else p["test_beginn"])
        n["lagen"] = [l for l in self.LAGEN + ["lernt"] if l in u.lagen and l != "senden" or l == "senden" and u.jetzt - seit >= SENDEN_NACH or l == "uhr_falsch" and u.uhr_falsch or l == "aenderung_fehlt" and p["merker"]["aenderung_fehlt"] or l == "uhr_neu" and self._uhr_neu() or l == "lernt" and u.jetzt < ms(p["test_beginn"]) + 24 * STUNDE]
        n["hinweis"] = next((l for l in self.LAGEN if l in n["lagen"]), None)
        n["wirkt"] = self._wirkt()
        n["daten"] = {"zuletzt_gesendet": zuletzt and zuletzt["um"], "neu_seitdem": self._neu_seitdem(), "test_ende": self._test_ende(),
                      "tage_im_test": (dt.date.fromisoformat(jetzt[:10]) - dt.date.fromisoformat(p["test_beginn"][:10])).days + 1, "zuckerwerte": 1390}
        return n

    def _zonen(self):
        """Die jetzige Zeitzone, danach jede andere, die das iPhone im Test hatte, die jüngste zuerst."""
        u = self.u
        liste = [] if self.unlesbar else [x["zone"] for x in reversed(self.p["zeitzonen"])]
        von = u.jetzt if self.unlesbar or not self.p["test_beginn"] else ms(self.p["test_beginn"])
        return [{"zone": z, "abstaende": [{"ab": zp(a, v), "abstand": v} for a, v in u.abstaende(z, von - 24 * STUNDE, u.jetzt + 24 * STUNDE)]} for z in dict.fromkeys([u.zone, *liste])]

    def _uhr_neu(self):
        a, iphone = self.p["merker"]["uhr_antwort"], self.u.versatz(self.u.jetzt)
        if a["iphone_abstand"] != iphone:
            return True
        anders = abs(self.p["pumpenuhr"][-1]["abstand"] - iphone) >= 15
        return a["vom_hinweis"] and not a["nachgefragt"] and self.u.jetzt >= ms(a["um"]) + 24 * STUNDE and anders

    def _fuer_seite(self, e):
        rechnet = e["vergleich"] == "rechnet"
        if self._haengt(e):
            e, rechnet = {**e, "vergleich": "keiner", "ohne_vergleich": "unklar"}, False
        n = {k: e[k] for k in ("id", "art", "zeit", "eingabe", "gramm", "tempo", "gegen_unterzucker", "dosis", "womit", "verzoegert", "vergleich")}
        n["essen_abstand"] = (ms(e["essen_zeit"]) - ms(e["zeit"])) // MIN if e["art"] == "mahlzeit" else None
        n["loop"] = {k: e["loop"][k] for k in ("ie", "begrenzt", "null_grund", "fingertest_id")} if e["loop"] else None
        n["ohne_vergleich"] = None if rechnet else e["ohne_vergleich"]
        n["note"] = e["bewertungen"][-1]["note"] if e["bewertungen"] and e["vergleich"] == "da" else None
        n["alte_staende"] = len(e["frueher"])
        n["vergleich_zeit"] = e["frueher"][0]["stand"]["zeit"] if e["frueher"] else e["zeit"]
        return n


def pruefe_stand(n, laufend=0):
    """Was an jedem Stand stimmen muss. None heißt: passt. Einen anderen darf der Kern nie schicken. Was die Seite sonst tut, steht in 4.3 Nr. 2."""
    f = schema_fehler({"$ref": "#/$defs/stand"}, n)
    if f:
        return "feld", f[1].lstrip(".")
    if n["laufend"] <= laufend:
        return "alt", "laufend"
    if n["uhr"]["jetzt"][:10] != n["uhr"]["heute"]:
        return "passt_nicht", "uhr.heute"
    zonen = [[(ms(a["ab"]), a["abstand"]) for a in z["abstaende"]] for z in n["uhr"]["zonen"]]
    if any(l != sorted(l) for l in zonen) or len({z["zone"] for z in n["uhr"]["zonen"]}) < len(zonen) or next((v for a, v in reversed(zonen[0]) if a <= ms(n["uhr"]["jetzt"])), None) != abstand_von(n["uhr"]["jetzt"]):
        return "passt_nicht", "uhr.zonen"
    if n["zucker"] and n["zucker"]["zeit"] and ms(n["zucker"]["zeit"]) > ms(n["uhr"]["jetzt"]) + MIN:
        return "passt_nicht", "zucker.zeit"      # Uhr zurückgestellt: Wie alt der Wert ist, weiß niemand
    if n["sensor"] and n["sensor"]["nicht_gefunden"] and n["zucker"]["zustand"] in ("wert", "tief", "hoch", "waermt"):
        return "passt_nicht", "sensor.nicht_gefunden"      # Der Wert kam doch noch
    if n["sensor"] and n["sensor"]["suche"] != (n["zucker"]["zustand"] == "suche"):
        return "passt_nicht", "sensor.suche"
    if n["wirkt"] and not -2 * MIN <= ms(n["wirkt"]["um"]) - ms(n["uhr"]["jetzt"]) <= MIN:
        return "passt_nicht", "wirkt.um"
    if (n["antwort"] is not None) != (n["anlass"] in ("laden", "antwort")):
        return "passt_nicht", "antwort"
    if (n["ereignis"] is not None) != (n["anlass"] == "ereignis"):
        return "passt_nicht", "ereignis"
    oben = next((l for l in Kern.LAGEN if l in n["lagen"]), None)
    if n["zustand"] == "bereit" and n["hinweis"] != oben:
        return "passt_nicht", "hinweis"
    if n["zustand"] == "bereit" and ("senden" in n["lagen"]) != (ms(n["uhr"]["jetzt"]) - ms(n["daten"]["zuletzt_gesendet"] or n["test_beginn"]) >= SENDEN_NACH):
        return "passt_nicht", "lagen.senden"
    if n["protokoll"]:
        ids = [x["id"] for l in ("eintraege", "pumpe", "fingertests", "notizen", "umstaende") for x in n["protokoll"][l]]
        if len(ids) != len(set(ids)):
            return "passt_nicht", "id"
        for nn in n["protokoll"]["notizen"]:
            if nn["umstand"] and nn["umstand"] not in [x["id"] for x in n["protokoll"]["umstaende"]]:
                return "passt_nicht", "notizen.umstand"
        for name in Kern.WERTE:
            if not any(w["name"] == name for w in n["protokoll"]["werte"]):
                return "passt_nicht", "werte"
        if not n["protokoll"]["insulin"] or not n["protokoll"]["pumpenuhr"]:
            return "passt_nicht", "insulin"
        if n["wirkt"] and any(e["vergleich"] == "rechnet" for e in n["protokoll"]["eintraege"]):
            return "passt_nicht", "wirkt"
    return None
