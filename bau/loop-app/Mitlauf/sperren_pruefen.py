"""Tor 1, die Sperren (T6): Bricht ab, sobald eine Sperre fehlt, umgedreht oder auskommentiert ist. Aufruf in ws: sperren_pruefen.py, nach den Patches.
Dieselbe Liste und dieselben Regeln wie im Entwurf sperren-pruefen.sh, nur in Python: dreizehn.py braucht damit Sekunden statt Minuten.
Ohne Schalter muss Loops Original herauskommen, das prüft wortgleich.py. Ob dieses Tor selbst dicht ist, prüft dreizehn.py."""
import os, re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from wortgleich import aufgeloest
# Nummer | Datei | Zeichenfolge, die im Testzweig direkt danach stehen muss. Jede Stelle im Code hat ihre eigene Nummer.
# PFLICHT-<Patch>-<Nummer>: Zeilen, deren Fehlen man der App nicht ansieht. Zählt, sobald der Patch in PATCHES steht, ohne PATCHES immer. Woher die Zeilen kommen: bau/loop/rechnung/fuer-die-tore.txt und bau/loop/betrieb/pflichtzeilen.txt
LISTE = """
SPERRE-01|Loop/Plugins/PluginManager.swift|return nil
SPERRE-02|Loop/Managers/DeviceDataManager.swift|return []
SPERRE-03|Loop/Managers/DeviceDataManager.swift|pumpManager = nil
SPERRE-04|Loop/Managers/DeviceDataManager.swift|pumpManager = nil
SPERRE-05|Loop/Managers/DeviceDataManager.swift|completion(LoopError
SPERRE-06|Loop/Managers/DeviceDataManager.swift|completion(nil)
SPERRE-07|Loop/Managers/LoopAppManager.swift|return false
SPERRE-08|Loop/Managers/LoopDataManager.swift|dosingEnabled = false
SPERRE-09|Loop/Managers/ServicesManager.swift|throw BolusActionError
SPERRE-10|Loop/Managers/WatchDataManager.swift|return nil
SPERRE-11|Loop/Managers/DeeplinkManager.swift|return false
SPERRE-12|Loop Widget Extension/LoopWidgets.swift|SystemStatusWidget()
SPERRE-13|Loop/Managers/ExtensionDataManager.swift|context.predictedGlucose
SPERRE-14|Loop/Managers/LoopDataManager.swift|overrideIntentObserver = nil
SPERRE-15|Loop/Managers/LoopAppManager.swift|return false
SPERRE-16|Loop/Managers/DeviceDataManager.swift|return nil
SPERRE-17|Loop/Managers/LoopAppManager.swift|break
SPERRE-18|Loop/Managers/LoopDataManager.swift|settings.scheduleOverride = nil
SPERRE-18|Loop/Managers/LoopDataManager.swift|settings.preMealOverride = nil
SPERRE-19|Loop/Managers/WatchDataManager.swift|watchSession = nil
SPERRE-20|Loop/Managers/DeeplinkManager.swift|return false
PFLICHT-02-1|Loop/Managers/DeviceDataManager.swift|Mitlaufdurchgang.fordereAn(self.loopManager)
PFLICHT-02-2|Loop/Managers/LoopDataManager.swift|insulinCounteractionEffects = []
PFLICHT-02-2|Loop/Managers/LoopDataManager.swift|clearCachedInsulinEffects()
PFLICHT-03-1|Loop/AppDelegate.swift|Startprotokoll.appGestartet(zustand: application.applicationState)
PFLICHT-03-2|Loop/SceneDelegate.swift|Startprotokoll.fensterDa()
PFLICHT-03-3|Loop/SceneDelegate.swift|Startprotokoll.geoeffnet()
PFLICHT-03-4|Loop/Managers/LoopAppManager.swift|Datenbankpruefung.vorDemStart()
PFLICHT-03-5|Loop/Managers/LoopAppManager.swift|rootViewController = Teststart.baueFenster(
PFLICHT-03-6|Loop/Managers/LoopAppManager.swift|Liveschalter.vorDemStart()
PFLICHT-03-7|Loop/Managers/OnboardingManager.swift|complete()
PFLICHT-03-8|Loop/Managers/LoopAppManager.swift|defaultSupportedInterfaceOrientations = UIInterfaceOrientationMask.portrait
PFLICHT-04-1|Loop/Managers/DeviceDataManager.swift|self.glucoseStore = GlucoseStore(
PFLICHT-04-1|Loop/Managers/DeviceDataManager.swift|cacheLength: .days(120)
PFLICHT-04-2|Loop/Managers/DeviceDataManager.swift|deviceLog.purgeLogEntries(before:
PFLICHT-05-1|Loop/Managers/Alerts/AlertManager.swift|Loopmeldung.kommt(alert.identifier)
PFLICHT-05-2|Loop/Managers/Alerts/AlertManager.swift|return
PFLICHT-05-3|Loop/Managers/Alerts/AlertManager.swift|return
PFLICHT-05-4|Loop/Managers/NotificationManager.swift|return
PFLICHT-05-5|Loop/Managers/NotificationManager.swift|return
PFLICHT-05-6|Loop/Managers/NotificationManager.swift|return
PFLICHT-05-7|Loop/Managers/NotificationManager.swift|return
PFLICHT-05-8|Loop/Managers/NotificationManager.swift|return
PFLICHT-05-9|Loop/Managers/NotificationManager.swift|Loopmeldung.zuckerSteigt()
PFLICHT-05-10|Loop/Managers/AppExpirationAlerter.swift|return
PFLICHT-05-11|Loop/Managers/Alerts/AlertManager.swift|Loopmeldung.geht(identifier)
PFLICHT-05-12|Loop/Managers/Alerts/UserNotificationAlertScheduler.swift|return
PFLICHT-05-13|Loop/Managers/LoopAppManager.swift|log.default("Kein Fenster von Loop
PFLICHT-05-14|Loop/Managers/DeviceDataManager.swift|Loopmeldung.sensorZustandNeu()
PFLICHT-06-1|Loop Widget Extension/Live Activity/GlucoseLiveActivityConfiguration.swift|Zuckersperrbild(context: context)
PFLICHT-06-1|Loop Widget Extension/Live Activity/GlucoseLiveActivityConfiguration.swift|Zuckerinsel.baue(context)
PFLICHT-06-2|Loop/Managers/Live Activity/LiveActivityManager.swift|let statusContext: StatusExtensionContext? = nil
"""
# Gezählt wird je Fassung, was der Compiler dort sieht: In #if und #else darf derselbe Aufruf je einmal stehen (F8). In der Testfassung ist es einer weniger, den Bolus von Hand ersetzt dort Sperre 05
AUFRUFE = {"Testfassung": ({"TESTFASSUNG"}, 4), "Prüfbau": ({"TESTFASSUNG", "PRUEFBAU"}, 4), "fertig": ({"VOLLFASSUNG", "AUTOMATIK_GESPERRT"}, 5), "fertig-automatik": ({"VOLLFASSUNG"}, 5)}                                                       # DeviceDataManager.swift:847, DoseEnactor.swift:30, :48, StatusTableViewController.swift:1298, :1326
def kopf(nr):
    if nr in ("SPERRE-12", "SPERRE-13"): return f"#if !TESTFASSUNG // {nr}"
    if nr in ("SPERRE-07", "SPERRE-08"): return f"#if TESTFASSUNG || AUTOMATIK_GESPERRT // {nr}"
    return f"#if TESTFASSUNG // {nr}"
def ohne_block(t):
    """/* … */ weg, auch über mehrere Zeilen, die Zeilen bleiben, wo sie sind. Was hinter // steht, bleibt hier noch: Dort steht die Kennung."""
    return re.sub(r'/\*.*?\*/|(?<![:"])//[^\n]*', lambda m: m[0] if m[0].startswith("//") else "\n" * m[0].count("\n"), t, flags=re.S)
def fehler(ws, zaehlen=True):
    loop = Path(ws) / "Loop"; weg = []; gelesen = {}; patches = os.environ.get("PATCHES", "").split()
    for z in LISTE.strip().splitlines():
        nr, datei, soll = z.split("|")
        if nr.startswith("PFLICHT-") and patches and not any(p.startswith(nr[8:10] + "-") for p in patches): continue
        if datei not in gelesen: p = loop / datei; gelesen[datei] = [x.strip() for x in ohne_block(p.read_text(encoding="utf-8", errors="replace")).split("\n")] if p.exists() else []
        zeilen, block = gelesen[datei], []
        if kopf(nr) in zeilen:
            for x in zeilen[zeilen.index(kopf(nr)) + 1:]:
                if re.match(r"#(else|elseif|endif)", x): break
                block.append(re.sub(r'(?<![:"])//.*', "", x))       # was nur im Kommentar steht, zählt nicht, auch nicht hinter dem Code
        if not any(soll in x for x in block): weg.append(f"{nr} fehlt oder ist verändert: {datei}")
    # Neue Aufrufe an die Pumpe, zum Beispiel nach einem Loop-Update, fallen hier auf
    texte = [x for p in (loop / "Loop").rglob("*.swift") if "pumpManager" in (x := p.read_text(encoding="utf-8", errors="replace"))] if zaehlen else []
    ist = {f: sum(len(re.findall(r"pumpManager\??\.(?:enactBolus|enactTempBasal|suspendDelivery|resumeDelivery|cancelBolus)\s*[({]", aufgeloest(x, s))) for x in texte) for f, (s, _) in AUFRUFE.items()}
    weg += [f"{n} Pumpenaufrufe im Code, erwartet höchstens {AUFRUFE[f][1]} (Fassung {f})" for f, n in ist.items() if n > AUFRUFE[f][1]]
    return weg
if __name__ == "__main__":
    weg = fehler(sys.argv[1] if len(sys.argv) > 1 else ".")
    for w in weg: print(f"::error::{w}")
    if not weg: print("Sperren-Prüfung: alles da")
    sys.exit(bool(weg))
