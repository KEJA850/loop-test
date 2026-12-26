"""Tor 1, letzter Teil (T6): was sich ohne Bau am Quelltext prüfen lässt. Aufruf: tor1.py [ws], nach allen Patches. Ausgang 1 = Fehler."""
import os, re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from sperren_pruefen import ohne_block
from wortgleich import aufgeloest
import seite_und_kern as sk
FERTIG = {"fertig": {"VOLLFASSUNG", "AUTOMATIK_GESPERRT"}, "fertig-automatik": {"VOLLFASSUNG"}}      # geprüft wird, was der Compiler in diesen zwei Fassungen sieht
ws = Path(sys.argv[1] if len(sys.argv) > 1 else "."); weg = []
# Nur diese Dateien dürfen die zwei letzten Patches anfassen. Kommt eine dazu, kommt sie hier dazu, mit dem Schritt aus dem Umbauplan.
# 07-beide gilt in beiden Apps und ist öffentlich, 07-fertig gibt es nur auf dem Zweig fertig (T0, T1). DeviceDataManager steht oben nur wegen der Einheit
ERLAUBT_BEIDE = {
    "Loop/Loop/Managers/Live Activity/LiveActivityManager.swift": "T20, T24, F19", "Loop/Loop/Managers/Live Activity/GlucoseActivityAttributes.swift": "T24, F19",
    "Loop/Loop Widget Extension/Live Activity/GlucoseLiveActivityConfiguration.swift": "T24, F19", "Loop/LoopCore/LiveActivitySettings.swift": "F19",
    "Loop/Loop Widget Extension/Timeline/StatusWidgetTimelineProvider.swift": "T20", "Loop/Loop/Managers/DeviceDataManager.swift": "T20", "Loop/Loop/Managers/ExtensionDataManager.swift": "F19",
}
# In 07-beide ändert keine Zeile etwas an der Pumpe oder am Bolus, und keine gilt nur in der fertigen App
NICHT_IN_BEIDEN = re.compile(r"enact|bolus|resumeDelivery|suspendDelivery|TempBasal|VOLLFASSUNG", re.I)
ERLAUBT = {
    "Loop/Loop/Managers/DeviceDataManager.swift": "F3, F7, F8, F9, F12, F13", "Loop/Loop/Managers/LoopAppManager.swift": "F3, F5, F8, F21, F23",
    "Loop/Loop/Extensions/DeviceDataManager+BolusEntryViewModelDelegate.swift": "F8", "Loop/Loop/Managers/LoopDataManager.swift": "F8, F11, F12", "Loop/Common/Models/PumpManager.swift": "F3", "Loop/Loop/Managers/CGMManager.swift": "F3",
    "LoopOnboarding/LoopOnboardingKitUI/Views/WelcomeView.swift": "F4", "Loop/Loop/View Controllers/StatusTableViewController.swift": "F5, F9, F11",
    "Loop/Loop/Views/BolusEntryView.swift": "F8", "Loop/Loop/Managers/NotificationManager.swift": "F8",
    "Loop/Loop/Managers/DeliveryUncertaintyAlertManager.swift": "F9", "Loop/Loop/Views/ManualEntryDoseView.swift": "F13",
    "Loop/Loop/View Controllers/InsulinDeliveryTableViewController.swift": "F13", "Loop/Loop/View Controllers/CarbAbsorptionViewController.swift": "F13",
    "Loop/Loop/Managers/Alerts/AlertManager.swift": "F11, F14", "Loop/Loop/Views/SettingsView.swift": "F10, F20",
    "Loop/Loop/Managers/AlertPermissionsChecker.swift": "F20",
    "Loop/Loop/Views/AlertManagementView.swift": "F20", "Loop/Loop/Views/NotificationsCriticalAlertPermissionsView.swift": "F20",
    "Loop/Loop/Localizable.xcstrings": "F7",
}
# Schutzzeilen aus 07-fertig, deren Fehlen man der App nicht ansieht: Kennung am Ende der Zeile -> was in dieser Zeile stehen muss.
# Sie kommen mit ihrem Schritt hinein: Sperre beim Speichern der Basalraten (F9), Frage und Zeitfenster vor der Automatik (F8, F10), die drei Stellen bei falscher Pause (F12), Logo (F4), Insulinsorte (F7).
# Hier und nicht in sperren_pruefen.py, denn das läuft auch schon vor 07-fertig und wäre dort immer rot.
PFLICHT_07 = {}
TESTSAETZE = ("kein Insulin ab", "nicht betroffen", "Testmodus", "Loop Test")
def testsaetze(t): return [s for s in TESTSAETZE if (re.search(s + r"(?![a-zäöüß])", t) if s == TESTSAETZE[0] else s in t)]      # „kein Insulin abgegeben“ ist erlaubt (F6, F8)
def lies(p): return p.read_text(encoding="utf-8", errors="replace")
def ohne_kommentar(t): return re.sub(r"/\*.*?\*/|(?<![:\"])//[^\n]*", "", t, flags=re.S)

beide = ws / "patches/07-beide.patch"
if beide.exists():
    t = lies(beide)
    for d in re.findall(r"^diff --git a/(.+?) b/", t, re.M):
        if d not in ERLAUBT_BEIDE: weg.append(f"07-beide ändert {d}, die Datei steht nicht auf der Liste in tor1.py")
    for z in re.findall(r"^[+-](?!\+\+ |-- )(.*)$", t, re.M):
        if m := NICHT_IN_BEIDEN.search(z): weg.append(f"„{m[0]}“ in 07-beide, das gehört in 07-fertig: {z.strip()[:80]}")
    for z in re.findall(r"^\+(?!\+\+)(.*)$", t, re.M):
        for s in testsaetze(z): weg.append(f"Testsatz „{s}“ in 07-beide: {z.strip()[:80]}")
fertig = ws / "patches/07-fertig.patch"
if fertig.exists():
    t = lies(fertig)
    for d in re.findall(r"^diff --git a/(.+?) b/", t, re.M):
        if d not in ERLAUBT: weg.append(f"07-fertig ändert {d}, die Datei steht nicht auf der Liste in tor1.py")
    for z in re.findall(r"^\+(?!\+\+)(.*)$", t, re.M):
        for s in testsaetze(z): weg.append(f"Testsatz „{s}“ in 07-fertig: {z.strip()[:80]}")
    # „Wiederholen“ gibt nichts mehr ab (F8). Immer nachsehen, auch wenn 07-fertig den Teil dazu gar nicht enthält, denn genau dann fehlt er
    m = re.search(r"case NotificationManager\.Action\.retryBolus\.rawValue:(.*?)\n        case ", lies(ws / "Loop/Loop/Managers/LoopAppManager.swift"), re.S)
    if not m or "enactBolus" in ohne_kommentar(m[1]): weg.append("„Wiederholen“ ruft noch enactBolus auf (LoopAppManager.swift)")
    m = re.search(r"identifier: LoopNotificationCategory\.bolusFailure\.rawValue,\s*actions: \[(.*?)\]", lies(ws / "Loop/Loop/Managers/NotificationManager.swift"))
    if not m or m[1].strip(): weg.append("Die Mitteilung zum abgelehnten Bolus hat noch einen Knopf (NotificationManager.swift)")
    # Pflichtzeilen aus 07-fertig (T6): Jede Schutzzeile trägt im Code eine Kennung und steht hier. Fehlt eine Seite, ist es rot
    for f, s in FERTIG.items():
        da = {}
        for p in [ws / d for d in ERLAUBT if d.endswith(".swift")]:
            for z in aufgeloest(ohne_block(lies(p)), s).split("\n") if p.exists() else []:
                for k in re.findall(r"// (PFLICHT-07-\d+)\s*$", z): da.setdefault(k, []).append(ohne_kommentar(z))
        for k, soll in PFLICHT_07.items():
            if len(da.get(k, [])) != 1 or soll not in da[k][0]: weg.append(f"{k} fehlt, steht zweimal da oder ist verändert (Fassung {f}), verlangt ist: {soll}")
        for k in sorted(set(da) - set(PFLICHT_07)): weg.append(f"{k} steht im Code, aber nicht auf der Liste PFLICHT_07 in tor1.py (Fassung {f})")
for ordner in ("Gemeinsam", "Fertig", "Widget"):
    for p in sorted((ws / "Mitlauf" / ordner).rglob("*.swift")):
        t = lies(p)
        for s in testsaetze(t): weg.append(f"Testsatz „{s}“ in Mitlauf/{ordner}/{p.name}, er gehört nach Mitlauf/Test/TestTexte.swift")
# Eigene Aufrufe an die Pumpe: nur „Fortsetzen“ und „Abbrechen“ auf unserer Startseite (F5, F9), je einmal und nur in Mitlauf/Fertig
PUMPE = re.compile(r"\.(enactBolus|enactTempBasal|suspendDelivery|resumeDelivery|cancelBolus|syncBasalRateSchedule|syncDeliveryLimits|prepareForDeactivation)\s*[({]")
rufe = [(p, a) for p in sorted((ws / "Mitlauf").rglob("*.swift")) if "Tests" not in p.parts for a in PUMPE.findall(ohne_kommentar(lies(p)))]
for p, a in rufe:
    if "Fertig" not in p.parts or a not in ("resumeDelivery", "cancelBolus"): weg.append(f"{a} in {p.relative_to(ws).as_posix()}, erlaubt sind nur Fortsetzen und Abbrechen in Mitlauf/Fertig")
for a in ("resumeDelivery", "cancelBolus"):
    if sum(x == a for _, x in rufe) > 1: weg.append(f"{a} wird in Mitlauf/Fertig mehr als einmal aufgerufen")
# Die eigene Kopie für den Rückblick (F21, dazu Pod-Stelle F25 und Notizen F26) liest nur: Sie ändert nichts in Loop, wartet nie, lässt Loop nicht neu rechnen und stürzt nicht ab.
VERBOTEN = [(re.compile(r"\b(?:add(?!Observer\b)|delete|purge|store|enact|sync(?!Identifier\b)|setSync|replace(?!Subrange\b|Item)|reset|record|clear|cancel|deliver)[A-Z]\w*\s*[({]|\bmutateSettings\b"), "ändert etwas in Loop"),
    (re.compile(r"\.wait\s*\("), "wartet"), (re.compile(r"\b(?:getLoopState|withLoopState)\b|\.loop\s*\(\s*\)"), "lässt Loop neu rechnen"), (re.compile(r"\btry!|\bfatalError\b"), "kann die App beenden")]
kopie = [p for p in sorted((ws / "Mitlauf").rglob("Mitschrift*.swift")) if "Tests" not in p.relative_to(ws).parts]      # in Gemeinsam, Test und Fertig (T10, F21). Ein Test darf in Loops Speicher etwas anlegen
for p in kopie:
    for n, z in enumerate(re.sub(r"/\*.*?\*/", lambda m: "\n" * m[0].count("\n"), lies(p), flags=re.S).split("\n"), 1):
        for muster, was in VERBOTEN:
            m = muster.search(ohne_kommentar(z))
            if m: weg.append(f"{p.name}:{n}: „{m[0].strip(' ({')}“ {was}, die Mitschrift darf nur lesen (T10, F21)")
# Der frische Zeitstempel ohne Pumpe (T11) gehört nur in Mitlauf/Test und in den Testzweig von Loop.
# Loop selbst setzt ihn einmal beim App-Start, aber mit der echten Zeit der Pumpe (lastSync, DeviceDataManager.swift:367), das ist erlaubt.
STEMPEL = re.compile(r"addPumpEvents\(\s*\[\]\s*,\s*lastReconciliation:(?!\s*lastSync\b)")
for p in sorted((ws / "Mitlauf").rglob("*.swift")):
    if STEMPEL.search(ohne_kommentar(lies(p))) and "Test" not in p.relative_to(ws / "Mitlauf").parts: weg.append(f"Zeitstempel aus T11 in {p.name}, er gehört nur nach Mitlauf/Test")
for p in sorted((ws / "Loop/Loop").rglob("*.swift")):
    t = lies(p)
    if "addPumpEvents" not in t: continue
    test = []                                                                   # Stapel: steht die Zeile im Testzweig?
    for n, z in enumerate(t.split("\n"), 1):
        s = z.split("//")[0].strip()
        if s.startswith("#if"): test.append(True if s == "#if TESTFASSUNG" else None)
        elif s == "#else" and test: test[-1] = False if test[-1] else test[-1]
        elif s == "#endif" and test: test.pop()
        elif STEMPEL.search(s) and True not in test: weg.append(f"Zeitstempel aus T11 außerhalb des Testzweigs: {p.name}:{n}")
# Nach allen Patches ruft Loop die Pumpe an genau diesen fünf Stellen auf. Weniger heißt: Ein Bolus gälte als gelungen, und die Pumpe erführe nichts davon (F8 ändert enactBolus mit 07-fertig)
SOLL = {("DeviceDataManager.swift", "enactBolus"): 1, ("DoseEnactor.swift", "enactTempBasal"): 1, ("DoseEnactor.swift", "enactBolus"): 1, ("StatusTableViewController.swift", "resumeDelivery"): 1, ("StatusTableViewController.swift", "cancelBolus"): 1}
for f, s in FERTIG.items():
    ist = {}
    for p in sorted((ws / "Loop/Loop").rglob("*.swift")):
        for a in re.findall(r"pumpManager\??\.(enactBolus|enactTempBasal|suspendDelivery|resumeDelivery|cancelBolus)\s*[({]", ohne_kommentar(aufgeloest(lies(p), s))): ist[(p.name, a)] = ist.get((p.name, a), 0) + 1
    for k in sorted(set(SOLL) | set(ist)):
        if ist.get(k, 0) != SOLL.get(k, 0): weg.append(f"Aufruf der Pumpe {k[1]} in {k[0]}: {ist.get(k, 0)} mal, verlangt {SOLL.get(k, 0)} mal (Fassung {f})")
# 07-fertig gilt auch in der Testfassung, Mitlauf/Fertig wird dort aber nicht mitgebaut (T5). Jede neue Zeile, die etwas daraus benutzt, steht in #if VOLLFASSUNG
def angebot(t):
    """Was eine Datei nach außen anbietet: oberste Ebene und was in Erweiterungen steht"""
    aus, tiefe, erweitert = set(), 0, False
    for m in re.finditer(r'"(?:[^"\\\n]|\\.)*"|[{}]|\bextension\b|\b(?:func|struct|class|enum|protocol|typealias|let|var)\s+(\w+)', ohne_kommentar(t)):
        if m[0][0] == '"': continue
        if m[0] in "{}": tiefe += 1 if m[0] == "{" else -1; erweitert = erweitert and tiefe > 0
        elif m[0] == "extension": erweitert = tiefe == 0
        elif tiefe == 0 or tiefe == 1 and erweitert: aus.add(m[1])
    return aus
namen = set().union(*[angebot(lies(p)) for p in (ws / "Mitlauf/Fertig").rglob("*.swift")]) if fertig.exists() else set()
neue = {z.strip() for z in re.findall(r"^\+(?!\+\+)(.*)$", lies(fertig), re.M)} if namen else set()
for p in [ws / d for d in ERLAUBT if d.endswith(".swift")] if namen else []:
    stapel = []
    for n, z in enumerate(ohne_block(lies(p)).split("\n") if p.exists() else [], 1):
        s = ohne_kommentar(z).strip()
        if s.startswith("#if"): stapel.append(s == "#if VOLLFASSUNG")
        elif s.startswith("#else") and stapel: stapel[-1] = False
        elif s == "#endif" and stapel: stapel.pop()
        elif True not in stapel and z.strip() in neue:
            for w in sorted(namen & set(re.findall(r"\w+", s))): weg.append(f"{p.name}:{n}: {w} aus Mitlauf/Fertig steht nicht in #if VOLLFASSUNG, die Testfassung kennt es nicht")
# Die Kopfzeile von Sperre 07 und 08 gilt auch in der App, die sie bekommt. Hier nach allen Patches, in Loop und in Mitlauf, in jeder Schreibweise (R20 der fertigen App: bau-3). wortgleich.py sieht nur, was vor 07-fertig in Loop geändert ist
for p in [*sorted((ws / "Loop").rglob("*.swift")), *sorted((ws / "Mitlauf").rglob("*.swift"))]:
    for n, z in enumerate(lies(p).split("\n"), 1):
        if re.match(r"\s*#(if|elseif)\b", z) and {"TESTFASSUNG", "AUTOMATIK_GESPERRT"} <= set(re.findall(r"\w+", z.split("//")[0])) and not re.search(r"// SPERRE-0[78]\s*$", z): weg.append(f"{p.relative_to(ws).as_posix()}:{n}: diese Kopfzeile dürfen nur SPERRE-07 und 08 haben")
# Die Seite (T6): nur bei test und pruef und erst ab Mitlauf/Test/Webansicht.swift (T5). Die Testsätze dürfen darin stehen
mitlauf = ws / "Mitlauf"
def seite_pruefen():
    """Hängt Mängel an weg und sagt, was geprüft ist"""
    if not sk.seite_ist_pflicht(mitlauf): return "Fehlt noch: die Seite (kommt mit Mitlauf/Test/Webansicht.swift, T19). Hier ist sie nicht geprüft"
    if os.environ.get("FASSUNG") in FERTIG: return f"Die Seite gehört nicht zu {os.environ['FASSUNG']}, hier ist sie nicht geprüft"
    namen, maengel = sk.seitendateien(mitlauf); weg.extend(maengel)
    quelle, app = mitlauf / "bau/seite", mitlauf / sk.APP
    inhalt = {n: lies(app / n).replace("\r\n", "\n") for n in namen if (app / n).is_file()}
    teil = {n: sk.lies(quelle / n).rstrip() if (quelle / n).is_file() else "" for n in ("regeln.js", "vor.js", "nach.js", sk.NUR_PC)}
    mal = sum(t.count(teil["regeln.js"]) for t in inhalt.values()) if teil["regeln.js"] else 0
    if mal != 1: weg.append(f"regeln.js aus bau/seite steckt {mal}-mal unverändert in der Seite, verlangt ist genau einmal. Zuerst node bauen.mjs, nie in bau/seite/app ändern")
    # gespielt.js ist nicht dabei, auch nicht mit einzelnen Zeilen. Kurze Zeilen sagen nichts, und was auch in den drei Teilen der Seite steht, gehört ihr
    if not teil[sk.NUR_PC]: weg.append(f"bau/seite/{sk.NUR_PC} fehlt oder ist leer. So lässt sich nicht nachsehen, ob etwas daraus in der Seite steckt")
    eigene = {z.strip() for n in ("regeln.js", "vor.js", "nach.js") for z in teil[n].split("\n")}
    gespielt = {z.strip() for z in teil[sk.NUR_PC].split("\n") if len(z.strip()) > 30 and not z.strip().startswith("//")} - eigene
    for n, t in inhalt.items():
        fremd = [z.strip() for z in t.split("\n") if z.strip() in gespielt]
        if fremd: weg.append(f"Aus {sk.NUR_PC} stecken {len(fremd)} Zeilen in {n}, zum Beispiel: {fremd[0][:80]}")
        for m in re.finditer(r"https?:", t, re.I): weg.append(f"Adresse mit http in der Seite: {n}:{t[:m.start()].count(chr(10)) + 1}")
    return f"Seite: {len(inhalt)} Dateien geprüft" + (", regeln.js unverändert" if mal == 1 else "")
seite = seite_pruefen()
# Grundlage kommt auch in die fertige App (T5), dort steht kein Testsatz
if "Grundlage" in sk.paket(mitlauf)[1]:
    ort = sk.ort_im_kern(mitlauf, "Grundlage"); grundlage = sorted((mitlauf / sk.KERNPAKET / ort).rglob("*.swift"))
    if not grundlage: weg.append(f"Grundlage steht in Package.swift, in Mitlauf/bau/kern/{ort} liegt aber nichts")
    for p in grundlage:
        for s in testsaetze(lies(p)): weg.append(f"Testsatz „{s}“ in {p.name} aus Grundlage, die bekommt auch die fertige App")
for w in weg: print(f"::error::{w}")
print(seite)
if not weg: print("Tor 1: Liste für 07-beide" + (" und 07-fertig" if fertig.exists() else "") + ", Testsätze, „Wiederholen“ und Zeitstempel stimmen. Geprüfte Dateien der Mitschrift:", len(kopie) or "noch keine")
sys.exit(bool(weg))
