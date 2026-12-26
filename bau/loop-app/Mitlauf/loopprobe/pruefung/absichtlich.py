"""Baut absichtliche Fehler in unsere Dateien und in das Stueck am Ende von LoopDataManager.swift ein. Jeder muss auffallen.
In Ubuntu, nach lauf.sh: absichtlich.py <loop-auswertung> [von] [bis]. Arbeitet an einer Kopie von /root/loop1-bau."""
import os, re, subprocess, sys
from pathlib import Path

HIER, PC = Path(__file__).resolve().parent, sys.argv[1]
VON, BIS = int(sys.argv[2]) if len(sys.argv) > 2 else 0, int(sys.argv[3]) if len(sys.argv) > 3 else 999
Z = Path(f"/root/loop1-mut-{VON}")
M, L = "Sources/Loop/Mitlauf/", "Sources/Loop/LoopDataManager.swift"
MD, DU = M + "MitschriftDurchgang.swift", M + "Durchgang.swift"
FEHLER = [
    ("Geloeschtes bleibt in Loop", M + "Abgleichplan.swift", "dosenWeg = istDosen.filter { !gewollt.contains($0.key) || $0.value.count > 1 }", "dosenWeg = istDosen.filter { $0.value.count > 1 }"),
    ("Fremdes wird geloescht", M + "Abgleichplan.swift", "Dictionary(grouping: dosen.filter { $0.kennung.hasPrefix(eigeneKennung) }", "Dictionary(grouping: dosen"),
    ("Geloeschtes Essen bleibt", M + "Abgleichplan.swift", "essenWeg = istEssen.filter { !gewolltesEssen.contains($0.key) }", "essenWeg = istEssen.filter { _ in false }"),
    ("Pause ohne Dauer", M + "Abgleichplan.swift", "ende >= beginn : ende > beginn", "ende >= beginn : ende >= beginn"),
    ("anderes Insulin faellt nicht auf", M + "Abgleichplan.swift", " && insulin == andere.insulin", ""),
    ("neue Planrate faellt nicht auf", M + "Abgleichplan.swift", " && Nahe.menge(planrate, andere.planrate)", ""),
    ("lange Pause gilt als kleine Aenderung", M + "Abgleichplan.swift", "hoechstensLaenger: TimeInterval = 600", "hoechstensLaenger: TimeInterval = 600_000"),
    ("Dosis ohne Sorte", M + "TestAbgleichLoop.swift", "insulinType: insulin?.typ", "insulinType: nil"),
    ("Loop rundet die Menge", M + "TestAbgleichLoop.swift", "deliveredUnits: menge", "deliveredUnits: nil"),
    ("Umstellung ohne Planrate", M + "TestAbgleichLoop.swift", "scheduledBasalRate: planrate.map { HKQuantity(unit: DoseEntry.unitsPerHour, doubleValue: $0) }", "scheduledBasalRate: nil"),
    ("spaeterer Teil ohne Ende", M + "TestAbgleichLoop.swift", "endDate: ende,", "endDate: beginn,"),
    ("ohne frischen Stempel", M + "TestVorschlag.swift", "            stempleFrisch()\n", ""),
    ("Loop behaelt alte Zwischenwerte", M + "TestVorschlag.swift", "rechner.mitlaufStand(alles: true)", "rechner.mitlaufStand(alles: false)"),
    ("ohne Trend und Rueckschau", M + "TestVorschlag.swift", "consideringPotentialCarbEntry: essen.map { NewCarbEntry($0, jetzt) },\n                    replacingCarbEntry: nil,\n                    considerPositiveVelocityAndRC: FeatureFlags.usePositiveMomentumAndRCForManualBoluses\n                )\n            case .fingertest", "consideringPotentialCarbEntry: essen.map { NewCarbEntry($0, jetzt) },\n                    replacingCarbEntry: nil,\n                    considerPositiveVelocityAndRC: false\n                )\n            case .fingertest"),
    ("Tempo vom Essen fehlt", M + "TestVorschlag.swift", "absorptionTime: essen.tempo.dauer", "absorptionTime: nil"),
    ("Essen gilt ab jetzt", M + "TestVorschlag.swift", "startDate: essen.zeit.datum", "startDate: jetzt"),
    ("Gruende vertauscht", M + "TestVorschlag.swift", "case .predictedGlucoseInRange: return .bereich", "case .predictedGlucoseInRange: return .unterBereich"),
    ("Fingertest auch bei frischem Sensor", M + "Vorschlagsregeln.swift", "jetzt.timeIntervalSince(sensor) <= frist", "jetzt.timeIntervalSince(sensor) <= 60"),
    ("Mit Fingertest stoert nichts mehr", M + "Vorschlagsregeln.swift", ", hindernis == .keinZucker || hindernis == .zuckerZuAlt {", " {"),
    ("Sorte fuer den Vorschlag fehlt", M + "Loopspeicher.swift", "        rechner.pumpInsulinType = plaene.insulin.typ\n", ""),
    ("laufende Rate fehlt", M + "Loopspeicher.swift", "soll.laufendeRate.map { .tempBasal(DoseEntry($0)) }", "nil"),
    ("laufende Rate gilt als automatisch", M + "Loopspeicher.swift", "            automatic: false,\n", ""),
    ("rechnet mit alten Werten weiter", M + "Loopspeicher.swift", "schloss.withLock { gesetzt > 0 && gesetzt == geschickt }\n    }\n\n    /// Alle Werte", "true\n    }\n\n    /// Alle Werte"),
    ("Uhr des iPhones statt der Pumpe", M + "Loopspeicher.swift", "dailyItems: eintraege(plaene.kohlenhydrate), timeZone: plaene.zone)", "dailyItems: eintraege(plaene.kohlenhydrate))"),
    ("Korrekturbereich vertauscht", M + "Loopspeicher.swift", "minValue: $0.von, maxValue: $0.bis", "minValue: $0.von, maxValue: $0.von"),
    ("nach einer Aenderung nicht neu gerechnet", M + "Loopspeicher.swift", "let alles = schloss.withLock { mussNeuRechnen }", "let alles = false"),
    ("zwei Arbeiten zugleich", M + "Arbeitsreihe.swift", "        guard laufend == nil else {\n            return\n        }\n", ""),
    ("Verfallenes laeuft trotzdem", M + "Arbeitsreihe.swift", "if auftrag.verfaellt, auftrag.lauf.istVorbei {", "if false {"),
    ("zwei Antworten", M + "Arbeitsreihe.swift", "                defer { vorbei = true }\n                return !vorbei", "                vorbei = true\n                return true"),
    ("Durchgang, bevor Loop alles weiss", M + "Mitlaufdurchgang.swift", "            guard speicher.istBereit else {\n                return\n            }\n", ""),
    ("Durchgang vor dem Abgleich", M + "Mitlaufdurchgang.swift", "        kern.wennFertig {\n", "        kern.wennFertig {}\n        do {\n"),
    ("Durchgang doppelt", M + "Mitlaufdurchgang.swift", "defer { zustand.faellig = nil }", ""),
    ("Durchgang ohne Stempel", M + "Mitlaufdurchgang.swift", "            speicher.bereiteDurchgangVor()\n", ""),
    ("Gegenwirkung bleibt stehen", L, "            insulinCounteractionEffects = []\n        }\n        clearCachedInsulinEffects()\n    }\n}\n#endif", "        }\n        clearCachedInsulinEffects()\n    }\n}\n#endif"),
    ("Insulinwirkung bleibt stehen", L, "            insulinCounteractionEffects = []\n        }\n        clearCachedInsulinEffects()\n    }\n}\n#endif", "            insulinCounteractionEffects = []\n        }\n    }\n}\n#endif"),
    ("Sperre 08 fehlt", L, "            settings.dosingEnabled = false\n", ""),
    ("Sperre 18 fehlt", L, "            settings.scheduleOverride = nil\n", ""),
    ("Bereich der Kurve", M + "Wirkungskurve.swift", "static let schritt: TimeInterval = 15 * 60", "static let schritt: TimeInterval = 10 * 60"),
    ("Werte ohne Mitternacht", M + "Loopplaene.swift", "return aus[0].ab == 0 ? aus : nil", "return aus"),
    # T10, ab hier Nr. 39
    ("Mitschrift haelt Loop auf", MD, "        schlange.async { [weak self] in\n            self?.hole(", "        schlange.sync { [weak self] in\n            self?.hole("),
    ("schreibt nach jeder Meldung", MD, "if art == LoopDataManager.LoopUpdateContext.loopFinished.rawValue {", "if art != nil {"),
    ("Nummer gemerkt, obwohl nichts dasteht", MD, "            tagePruefen = true\n            beende()\n            return\n", "            gemerkt = neuer\n            tagePruefen = true\n            beende()\n            return\n"),
    ("auch andere Rechnungen von Loop", MD, ".filter { $0.reason == \"loop\" }", ""),
    ("Zeitzone vom Abholen", MD, "guard let zeit = Zeitpunkt(datum: d.date, zone: d.controllerTimeZone)", "guard let zeit = Zeitpunkt(datum: d.date, zone: NSTimeZone.default)"),
    ("Doppelte Zeilen", MD, ".filter { !da.contains($0) }", ""),
    ("neue Datenbank faellt nicht auf", MD, "if leere == 2 {", "if leere == 99 {"),
    ("jedes Mal wieder von vorn", MD, "if leere == 2 {", "if leere >= 2 {"),
    ("Neuanfang ohne Neuanfang gemeldet", MD, "letzte < bisher {", "letzte <= bisher {"),
    ("Neuanfang nicht gemeldet", MD, "        if !vonVorn {\n", "        if true {\n"),
    ("fehlender Tag faellt nicht auf", MD, "vonVorn = vonVorn || fehltEinTag", "_ = fehltEinTag"),
    ("nachgeholte Tage nicht gemerkt", MD, "            gemerkteTage = lauf?.tage ?? []\n", ""),
    ("gesperrt gilt als weg", MD, "in: $0) } ?? false", "in: $0) } ?? true"),
    ("nur die ersten 20", MD, "        frage(ab: neuer)\n", "        beende()\n"),
    ("alles auf einmal", MD, "hoechstens = 20", "hoechstens = 500"),
    ("Fehler ohne Einzelheit", MD, "return fehler.id + \":\" + einzelheit", "return fehler.id"),
    ("alte Vorhersage nach einem Fehler", MD, "if grund == nil || grund == bolusLaeuft {", "do {"),
    ("alte Empfehlung nach einem Fehler", MD, "if grund == nil, let automatik", "if let automatik"),
    ("Dauer in Sekunden", MD, "automatik.duration / 60", "automatik.duration"),
    ("Rate ohne Dauer", DU, "umstellung.contains(Self.leer) ? [Self.leer, Self.leer] : umstellung", "umstellung"),
    ("abgeschnitten statt gerundet", DU, "(zahl * faktor).rounded() / faktor", "(zahl * faktor).rounded(.towardZero) / faktor"),
    ("Unsinn gilt als Durchgang", DU, "zeilen.contains { $0.hasPrefix(\"[\\\"\\(tag.text)T\") && $0.hasSuffix(\"]\") }", "!zeilen.isEmpty"),
    ("unlesbare Datei bleibt im Weg", M + "MitschriftAblage.swift", "if anzahl < 0, errno != EINTR {\n                return true", "if anzahl < 0, errno != EINTR {\n                return false"),
    ("Wartet auf das Schreiben", MD, "                self?.stosseAn(nachDurchgang: true)\n", "                self?.stosseAn(nachDurchgang: true)\n                self?.schlange.sync {}\n"),
]


def lauf(*a, **k): return subprocess.run(a, cwd=Z, capture_output=True, text=True, **k)


subprocess.run(["rsync", "-a", "--delete", "--exclude", ".build", "/root/loop1-bau/", f"{Z}/"], check=True)
gruen = []
auswahl = list(enumerate(FEHLER))[VON:BIS]
for nr, (name, datei, alt, neu) in [(-1, ("ohne Fehler", None, "", ""))] + auswahl:
    p = Z / datei if datei else None
    if p:
        echt = p.read_text(encoding="utf-8")
        if echt.count(alt) != 1: sys.exit(f"{name}: Stelle {echt.count(alt)} mal gefunden")
        p.write_text(echt.replace(alt, neu), encoding="utf-8")
    try:
        b = lauf("nice", "-n", "19", "swift", "build", "--build-tests")
        if b.returncode:
            wie = "uebersetzt nicht: " + next((z for z in (b.stdout + b.stderr).split("\n") if "error:" in z), "")[-200:]
            gruen.append(name)
        else:
            t = lauf("nice", "-n", "19", "timeout", "300", "swift", "test", "--skip-build", *(("--filter", "MitschriftTests") if datei in (MD, DU, M + "MitschriftAblage.swift") else ("--skip", "SperrenTests", "--skip", "VergleichTests", "--skip", "LoopKitTests")), "--skip", "testNeunzigTage", "--skip", "testNachholenBremstLoopKaum")
            wer = sorted(set(re.findall(r"error: (\w+\.\w+) :", t.stdout + t.stderr)))      # keiner heisst: abgestuerzt oder zu lange
            wie = f"rot: {', '.join(wer) or 'Absturz oder Zeitgrenze'}" if t.returncode else ""
            if not wie and datei not in (MD, DU, M + "MitschriftAblage.swift"):
                e = dict(os.environ, LOOP_VERGLEICH=f"/tmp/mut-{VON}.txt", LOOP_SAAT="7", LOOP_ANZAHL="60", PYTHONDONTWRITEBYTECODE="1")
                t = lauf("nice", "-n", "19", "timeout", "120", "swift", "test", "--skip-build", "--filter", "VergleichTests", env=e)
                v = lauf("python3", str(HIER / "vergleiche.py"), f"/tmp/mut-{VON}.txt", PC, env=e)
                wie = "Vergleich mit dem PC rot" if t.returncode or v.returncode else ""
            if not wie and p: gruen.append(name)
        print(f"{nr:3} {name}: {wie or 'GRUEN'}", flush=True)
        if not p and wie: sys.exit("schon ohne Fehler rot")
    finally:
        if p: p.write_text(echt, encoding="utf-8")
print(f"{len(auswahl)} absichtliche Fehler, {len(auswahl) - len(gruen)} aufgefallen, nicht aufgefallen: {gruen}")
sys.exit(bool(gruen))
