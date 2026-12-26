"""Sucht in Loops ganzem Quelltext jede Stelle, die eine Pumpe anlegt, verbindet oder etwas abgeben kann, unabhaengig vom Bauplan.
Aufruf: abgabewege.py <Loops Original> [--zeigen]. Rot, wenn eine Stelle keinem Weg in WEGE zugeordnet ist oder ein Weg keine Stelle mehr hat.
Damit faellt nach einem Loop-Update jede neue Stelle auf."""
import re, sys
from pathlib import Path

Q = Path(sys.argv[1])
# Uhr-App, Siri-Erweiterung und Loops altes Widget sind in der Testfassung nicht dabei (T4). Gesucht wird trotzdem ueberall, wo Swift liegt.
ORTE = ["Loop", "Common", "LoopCore", "LoopUI", "Loop Widget Extension", "Loop Intent Extension", "Loop Status Extension", "WatchApp Extension"]
MUSTER = {
    "Befehl": r"\.\s*(?:enactBolus|enactTempBasal|suspendDelivery|resumeDelivery|cancelBolus|syncBasalRateSchedule|syncDeliveryLimits|prepareForDeactivation|deliverBolus|deliverRemoteBolus)\s*[({]|\benactBolus\s*\(",
    "Pumpe anlegen": r"(?<!let )\bpumpManager\s*=(?!=)|\brawPumpManager\s*=(?!=)|getPumpManagerTypeByIdentifier\(|pumpManagerTypeByIdentifier\(|pumpManagerTypeFromRawValue\(|pumpManagerFromRawValue\(|staticPumpManagersByIdentifier|setupPumpManager(?:UI)?\(|MockPumpManager\b|availableStaticPumpManagers|availablePumpManagers",
    "Automatik": r"\bdosingEnabled\s*=(?!=)|\.dosingEnabled\b.*=|automaticDosingEnabled, on:|enactRecommendedAutomaticDose\(|cancelActiveTempBasal\(for|\.enact\(recommendation|didRecommend:",
    "Voreinstellung": r"(?<!charts\.)(?<!statusCharts\.)\b(?:settings|loopSettings)\.(?:scheduleOverride|preMealOverride)\s*=(?!=)|enactOverride\(|enactRemoteOverride\(|cancelRemoteOverride\(|cancelCurrentOverride\(|intentExtensionOverrideToSet\s*=(?!=)|\.intentExtensionOverrideToSet,|enablePreMealOverride\(|enableLegacyWorkoutOverride\(",
    "Zugang": r"WCSession\.default|\.navigate\(to:|deeplinkManager\.handle|restoreUserActivityState\(|remoteNotificationWasReceived\(|handleRemoteNotification\(|Action\.retryBolus|SystemStatusWidget\(\)",
}
# Datei (Ende des Pfads) | Muster in der Zeile | womit es zu ist. Die erste passende Zeile gilt.
WEGE = [z.split(" | ") for z in """
PluginManager.swift | getPumpManagerTypeByIdentifier | 01
PluginManager.swift | availablePumpManagers | 02 (Liste) und kein Modul
Common/Models/PumpManager.swift | . | 02 und 16, die gespielte Pumpe ist nicht mehr zu erreichen
Common/Models/PumpManagerUI.swift | . | baut nur eine Anzeige, legt keine Pumpe an
UIAlertController.swift | . | Auswahlliste, 02 leer
OnboardingManager.swift | dosingEnabled | 07, 08
OnboardingManager.swift | . | 02, 16, dazu 03 beim Zuweisen
DeviceDataManager.swift | \\bpumpManager = nil | setzt nur auf leer
DeviceDataManager.swift | \\bpumpManager = pumpManagerFromRawValue | 04
DeviceDataManager.swift | rawPumpManager = | 03 (nie eine Pumpe, also immer leer)
DeviceDataManager.swift | self\\.pumpManager = pumpManager | 03
DeviceDataManager.swift | availablePumpManagers|availableStaticPumpManagers | 02
DeviceDataManager.swift | setupPumpManager|pumpManagerTypeByIdentifier|pumpManagerTypeFromRawValue|pumpManagerFromRawValue|staticPumpManagers|getPumpManagerType | 16
DeviceDataManager.swift | syncBasalRateSchedule|syncDeliveryLimits | kein Pumpen-Objekt (01 bis 04, 16)
DeviceDataManager.swift | doseEnactor\\.enact|didRecommend | 06
DeviceDataManager.swift | enactBolus | 05
DeviceDataManager+SimpleBolusViewModelDelegate.swift | enactBolus | 05
DoseEnactor.swift | . | 06, einziger Aufrufer ist DeviceDataManager
LoopAppManager.swift | retryBolus|enactBolus | 05, Mitteilung entsteht nie (T23)
LoopAppManager.swift | automaticDosingEnabled | 07
LoopAppManager.swift | restoreUserActivityState | 15 und 17
LoopAppManager.swift | deeplinkManager | 11
LoopAppManager.swift | handleRemoteNotification | REMOTE_COMMANDS_DISABLED, 09, 18
AppDelegate.swift | handleRemoteNotification | REMOTE_COMMANDS_DISABLED, 09, 18
NotificationManager.swift | retryBolus | 05, der Knopf gehoert zu einer Mitteilung, die nie entsteht
LoopDataManager.swift | dosingEnabled | 08
LoopDataManager.swift | cancelActiveTempBasal|enactRecommendedAutomaticDose|didRecommend | 06
LoopDataManager.swift | intentExtensionOverrideToSet | 14
LoopDataManager.swift | Override | 18
ServicesManager.swift | deliverRemoteBolus|deliverBolus | 09
ServicesManager.swift | Override|remoteNotification|handleRemoteNotification | REMOTE_COMMANDS_DISABLED, kein Dienst-Modul, 18
RemoteDataServicesManager.swift | remoteNotificationWasReceived | REMOTE_COMMANDS_DISABLED, kein Dienst-Modul
WatchDataManager.swift | WCSession.default | 10 und 19
WatchDataManager.swift | enactBolus | 10, 19 und 05
WatchDataManager.swift | Override | 10, 19 und 18
ResetLoopManager.swift | prepareForDeactivation | kein Pumpen-Objekt (01 bis 04, 16)
TestingScenariosManager.swift | . | SCENARIOS_ENABLED nicht gesetzt, dazu 03 und 16
StatusTableViewController.swift | resumeDelivery|cancelBolus | Loops Startseite entsteht nicht (T19), kein Pumpen-Objekt
StatusTableViewController.swift | dosingEnabled | 08, Loops Startseite entsteht nicht (T19)
StatusTableViewController.swift | Override|restoreUserActivityState | 18, Loops Startseite entsteht nicht (T19)
StatusTableViewController.swift | [pP]umpManager | 02, 03, 16, Loops Startseite entsteht nicht (T19)
BolusEntryViewModel.swift | enactBolus | 05, Bildschirm entsteht nicht (T19)
SimpleBolusViewModel.swift | enactBolus | 05, Bildschirm entsteht nicht (T19)
SimpleBolusView.swift | enactBolus | nur Vorschau fuer Xcode
CarbEntryViewModel.swift | restoreUserActivityState | Bildschirm entsteht nicht (T19)
SimpleBolusViewModel.swift | restoreUserActivityState | Bildschirm entsteht nicht (T19)
DeliveryUncertaintyAlertManager.swift | . | merkt sich nur die uebergebene, entsteht nur mit Pumpe
RootNavigationController.swift | . | Loops Fenster entsteht nicht (T19), 11, 15, 17, 20
DeeplinkManager.swift | navigate | 11 und 20
SceneDelegate.swift | restoreUserActivityState | 15, unser Fenster reagiert nicht darauf
LoopWidgets.swift | . | 12
LoopSettings.swift | . | nur gespeicherte Werte, 08 und 18 setzen sie bei jeder Aenderung zurueck
OverrideIntentHandler.swift | . | Siri-Erweiterung fehlt in der App (T4), 14
WatchApp Extension/ | . | keine Uhr-App in der Datei (T4), 10 und 19
""".strip().split("\n")]


def code(t):
    return re.sub(r"/\*.*?\*/|(?<![:\"])//[^\n]*", lambda m: "\n" * m[0].count("\n"), t, flags=re.S)


treffer, benutzt, offen = [], set(), []
for ort in ORTE:
    for p in sorted((Q / ort).rglob("*.swift")):
        d = p.relative_to(Q).as_posix()
        for n, z in enumerate(code(p.read_bytes().decode("utf-8").replace("\r\n", "\n")).split("\n"), 1):
            art = next((a for a, m in MUSTER.items() if re.search(m, z)), None)
            if not art: continue
            w = next((i for i, (datei, muster, _) in enumerate(WEGE) if (datei in d if datei.endswith("/") else d.endswith("/" + datei) or d == datei or d.endswith(datei) and "/" in datei) and re.search(muster, z)), None)
            treffer.append((art, d, n, z.strip()[:110], w))
            if w is None: offen.append(f"{d}:{n} ({art}): {z.strip()[:140]}")
            else: benutzt.add(w)
if "--zeigen" in sys.argv:
    for art, d, n, z, w in treffer: print(f"{art:15} {d}:{n}  [{WEGE[w][2] if w is not None else 'OFFEN'}]  {z}")
for o in offen: print("::error:: keinem Weg zugeordnet:", o)
leer = [" | ".join(w) for i, w in enumerate(WEGE) if i not in benutzt]
for w in leer: print("::error:: keine Stelle mehr dazu:", w)
print(f"{len(treffer)} Stellen gefunden, {len(offen)} offen, {len(WEGE)} Wege, {len(leer)} davon ohne Stelle")
sys.exit(bool(offen or leer))
