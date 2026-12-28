"""Rechnet die Lagen aus VergleichTests.swift mit dem PC-Programm nach (Bauplan T18).
Aufruf: vergleiche.py <Datei aus dem Test> <loop-auswertung>. Rot bei mehr als 0,05 IE Unterschied, bei 0 IE auch, wenn der Grund nicht stimmt."""
import json, sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, sys.argv[2])
import app_daten, auswertung as aw, loop_algo as la

GRENZE, WIRKT_IE, WIRKT_G = 0.05, 0.001, 0.05


def felder(d):
    """Aus dem Protokoll wird die Datendatei: Was der Kern nur fuer sich fuehrt, faellt weg."""
    for e in d["eintraege"]:
        for n in ("vergleich", "loop_fehler", "vergleichszustand"): e.pop(n, None)
        if e.get("loop"): e["loop"].pop("fingertest_id", None)
    for n in ("werte", "insulin", "pumpenuhr"):
        for x in d[n]: x.pop("nur", None)
    d["zucker"] = [[z, w, a] for z, w, a in d["zucker"]]
    # Eine neue Umstellung loest die alte ab (DATENFORMAT.md, `pumpe`)
    p = sorted(d["pumpe"], key=lambda x: datetime.fromisoformat(x["beginn"]))
    for a, b in zip(p, p[1:]):
        if a["ende"] is None or datetime.fromisoformat(a["ende"]) > datetime.fromisoformat(b["beginn"]):
            a["ende"], a["ende_eingabe"] = b["beginn"], b["eingabe"]
    return d


def umbenannt(x):
    """Swift schreibt `essenZeit`, die Datei heisst `essen_zeit`."""
    if isinstance(x, dict): return {"".join("_" + c.lower() if c.isupper() else c for c in k): umbenannt(v) for k, v in x.items()}
    return [umbenannt(v) for v in x] if isinstance(x, list) else x


class Mithoerer:
    """Merkt sich, womit das PC-Programm rechnet: Dosen, Basalplan, Insulin und die Mahlzeiten ohne die neue."""
    def __init__(self):
        self.echt_b, self.echt_m, self.e, self.m = la.empfehle_bolus, la._mahlzeiten, None, []
        la.empfehle_bolus, la._mahlzeiten = self.bolus, self.mahlzeiten
    def bolus(self, e): self.e, self.m = e, []; return self.echt_b(e)
    def mahlzeiten(self, eintraege, *a):
        self.m.append(self.echt_m(sorted((k for k in eintraege if k is not self.e.neu), key=lambda k: k.zeit), *a))      # Loops Speicher gibt sie nach der Zeit heraus
        return self.echt_m(eintraege, *a)
    def insulin(self, zeit):
        """Wie InsulinMath.swift:20-52, an den zwei Rasterpunkten um diese Zeit, davon der groessere."""
        def rest(s, b, menge, z):
            t, dauer, summe, i = z - s, b - s, 0.0, 0.0
            if t < 0: return 0.0
            if dauer <= 1.05 * la.RASTER: return menge * self.e.modell.rest(t)
            while True:
                summe += max(0.0, min(i + la.RASTER, dauer) - i) / dauer * self.e.modell.rest(t - i)
                i += la.RASTER
                if i > min((t + self.e.modell.verzug) // la.RASTER * la.RASTER, dauer): return menge * summe
        netto = la._netto_dosen(self.e.dosen, self.e.basal)
        return max(sum(rest(s, b, m, z) for s, b, m in netto) for z in (la._ab(zeit), la._ab(zeit) + la.RASTER))
    def essen(self, zeit):
        """Der letzte Rasterpunkt davor. Loop zaehlt ein Essen schon bis 5 Minuten vor seinem Beginn mit (CarbStatus.swift, dynamicCarbsOnBoard)."""
        z = la._ab(zeit)
        def offen(m):
            # Solange beobachtet wird, zaehlt Loop beim aktiven Essen nur Abschnitte, die ganz vorbei sind (CarbStatus.swift:73-78). Fuer die Vorhersage zaehlt es den angefangenen anteilig mit (:107-128), so rechnet auch `aufgenommen`
            if m._linie is None or z > m._linie[-1][1]: return m.gramm - m.aufgenommen(z)
            return max(0.0, m.gramm - sum(g for _, ende, g in m._linie if ende <= z))
        return sum(offen(m) for m in self.m[0] if m.start - la.RASTER <= z and m.start <= zeit) if self.m else 0.0


def main():
    hoer, dosis_ab, essen_ab = Mithoerer(), 0.0, 0.0
    schlecht, groesste, nullen, mit, summe = [], 0.0, 0, 0, 0.0
    zeilen = Path(sys.argv[1]).read_text(encoding="utf-8").strip().split("\n")
    for z in zeilen:
        roh = umbenannt(json.loads(z))
        probe = roh.pop("probe")
        d = app_daten.lies(json.dumps(felder(roh)))
        e = next(x for x in d.eintraege if x.berechnet)
        r = app_daten.Rechner(d)
        a, eigen = r._lage(e)                                      # wie Rechner.vorschlag, nur vor dem Abrunden
        genau, grund = a.genau(eigen, aw._sek(e.berechnet), True)
        if genau is None:
            schlecht.append((probe["name"], "ausgelassen", str(grund)))
            continue
        unterschied = abs(genau - e.genau)
        groesste, summe, mit = max(groesste, unterschied), summe + unterschied, mit + 1
        nullen += e.loop == 0
        if unterschied > GRENZE: schlecht.append((probe["name"], f"Loop {e.genau:.4f}", f"PC {genau:.4f}"))
        elif e.loop == 0 and aw.gerundet(genau, grund)[1] != e.grund: schlecht.append((probe["name"], f"Grund Loop {e.grund}", f"PC {aw.gerundet(genau, grund)[1]}"))
        # Aktives Insulin und Essen, so wie es auch in der Datei steht
        ist, soll = roh["eintraege"][-1]["loop"], aw._sek(e.berechnet)
        # Laeuft gerade Weniger oder Mehr, kuerzt das PC-Programm es fuer die Vorhersage bis jetzt. Loop zaehlt beim aktiven Insulin den Rasterpunkt danach mit
        laeuft = any(q["art"] != "pausiert" and datetime.fromisoformat(q["ende"]) > datetime.fromisoformat(ist["berechnet"]) for q in roh["pumpe"])
        x, y = 0.0 if laeuft else abs(ist["insulin_aktiv"] - hoer.insulin(soll)), abs(ist["essen_aktiv"] - hoer.essen(soll))
        dosis_ab, essen_ab = max(dosis_ab, x), max(essen_ab, y)
        if x > WIRKT_IE: schlecht.append((probe["name"], f"aktives Insulin Loop {ist['insulin_aktiv']:.4f}", f"PC {hoer.insulin(soll):.4f}"))
        if y > WIRKT_G: schlecht.append((probe["name"], f"aktives Essen Loop {ist['essen_aktiv']:.3f}", f"PC {hoer.essen(soll):.3f}"))
        for h in d.hinweise if hasattr(d, "hinweise") else []:
            schlecht.append((probe["name"], "Hinweis", h))
    for s in schlecht[:30]: print("::error::", *s)
    print(f"{len(zeilen)} Lagen, {mit} gerechnet, {nullen} davon 0 IE, groesster Unterschied {groesste:.7f} IE, aktives Insulin {dosis_ab:.7f} IE, aktives Essen {essen_ab:.5f} g, schlecht {len(schlecht)}")
    sys.exit(bool(schlecht) or not mit)


main()
