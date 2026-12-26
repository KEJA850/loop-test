// Nur damit SperrenTests.swift und Loopspeicher(geraete:) hier uebersetzen. Laufen koennen sie erst am Mac.
// Hinter `// =` steht, wo die Zeile in Loop wortgleich steht. Das prueft attrappen_pruefen.py.
import Foundation
import HealthKit
import LoopKit
import LoopCore
import LoopKitUI
import MockKit
import UIKit
import os

extension PumpManager {
    typealias RawValue = [String: Any] // = Loop/Common/Models/PumpManager.swift
}
typealias RawPumpe = [String: Any]
/// Was wir von einer Pumpe brauchen. Im Original ist es `PumpManagerUI`, die gespielte erfuellt es.
protocol Pumpenersatz: AnyObject { var rawValue: [String: Any] { get } }
extension MockPumpManager: Pumpenersatz { var rawValue: [String: Any] { [:] } }

public protocol AlertPresenter: AnyObject {
    func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)?) // = Loop/Loop/Managers/LoopAppManager.swift
    func dismissTopMost(animated: Bool, completion: (() -> Void)?) // = Loop/Loop/Managers/LoopAppManager.swift
    func dismissAlert(_ alertToDismiss: UIAlertController, animated: Bool, completion: (() -> Void)?) // = Loop/Loop/Managers/LoopAppManager.swift
}
protocol UserNotificationCenter {}
extension UNUserNotificationCenter: UserNotificationCenter {}
class UserNotificationAlertScheduler {
    init(userNotificationCenter: UserNotificationCenter) {} // = Loop/Loop/Managers/Alerts/UserNotificationAlertScheduler.swift
}
class InAppModalAlertScheduler {}
class AlertStore {}
final class AlertMuter {}
final class AlertManager {
    let alertMuter = AlertMuter()
    init(alertPresenter: AlertPresenter, modalAlertScheduler: InAppModalAlertScheduler? = nil, userNotificationAlertScheduler: UserNotificationAlertScheduler, fileManager: FileManager = FileManager.default, alertStore: AlertStore? = nil, expireAfter: TimeInterval = 24 /* hours */ * 60 /* minutes */ * 60 /* seconds */, bluetoothProvider: BluetoothProvider, analyticsServicesManager: AnalyticsServicesManager, preventIssuanceBeforePlayback: Bool = true) {} // = Loop/Loop/Managers/Alerts/AlertManager.swift
}
final class LoggingServicesManager {
    init() {} // = Loop/Loop/Managers/LoggingServicesManager.swift
}
final class TrustedTimeChecker {
    init(alertManager: AlertManager? = nil) {} // = Loop/Loop/Managers/TrustedTimeChecker.swift
}
extension SettingsManager {
    convenience init(cacheStore: PersistenceController, expireAfter: TimeInterval, alertMuter: AlertMuter) { self.init() } // = Loop/Loop/Managers/SettingsManager.swift
}
final class PluginManager {
    public init(pluginsURL: URL? = nil) {}
    func getPumpManagerTypeByIdentifier(_ identifier: String) -> PumpManagerUI.Type? { nil } // = Loop/Loop/Plugins/PluginManager.swift
}
final class WatchDataManager {}
class ServicesManager {
    func deliverRemoteBolus(amountInUnits: Double) async throws { throw BolusActionError.invalidBolus } // = Loop/Loop/Managers/ServicesManager.swift
    enum BolusActionError: LocalizedError { // = Loop/Loop/Managers/ServicesManager.swift
        case invalidBolus // = Loop/Loop/Managers/ServicesManager.swift
        case missingMaxBolus
    }
}
final class DeviceDataManager {
    let pluginManager: PluginManager // = Loop/Loop/Managers/DeviceDataManager.swift
    var pumpManager: Pumpenersatz? { didSet { pumpManager = nil } }
    var rawPumpManager: RawPumpe?
    let carbStore: CarbStore // = Loop/Loop/Managers/DeviceDataManager.swift
    let doseStore: DoseStore // = Loop/Loop/Managers/DeviceDataManager.swift
    let glucoseStore: GlucoseStore // = Loop/Loop/Managers/DeviceDataManager.swift
    private(set) var servicesManager: ServicesManager! // = Loop/Loop/Managers/DeviceDataManager.swift
    private(set) var loopManager: LoopDataManager! // = Loop/Loop/Managers/DeviceDataManager.swift
    init(pluginManager: PluginManager, alertManager: AlertManager, settingsManager: SettingsManager, loggingServicesManager: LoggingServicesManager, analyticsServicesManager: AnalyticsServicesManager, bluetoothProvider: BluetoothProvider, alertPresenter: AlertPresenter, automaticDosingStatus: AutomaticDosingStatus, cacheStore: PersistenceController, localCacheDuration: TimeInterval, overrideHistory: TemporaryScheduleOverrideHistory, trustedTimeChecker: TrustedTimeChecker) { fatalError() } // = Loop/Loop/Managers/DeviceDataManager.swift
    var availablePumpManagers: [PumpManagerDescriptor] { [] } // = Loop/Loop/Managers/DeviceDataManager.swift
    public func pumpManagerTypeByIdentifier(_ identifier: String) -> PumpManagerUI.Type? { nil } // = Loop/Loop/Managers/DeviceDataManager.swift
    func pumpManagerFromRawValue(_ rawValue: [String: Any]) -> PumpManagerUI? { nil } // = Loop/Loop/Managers/DeviceDataManager.swift
    func setupPumpManagerUI(withIdentifier identifier: String, initialSettings settings: PumpManagerSetupSettings, prefersToSkipUserInteraction: Bool = false) -> Swift.Result<SetupUIResult<PumpManagerViewController, PumpManagerUI>, Error> { fatalError() } // = Loop/Loop/Managers/DeviceDataManager.swift
    func pumpManagerOnboarding(didCreatePumpManager pumpManager: Pumpenersatz) {}
    func enactBolus(units: Double, activationType: BolusActivationType, completion: @escaping (_ error: Error?) -> Void = { _ in }) {} // = Loop/Loop/Managers/DeviceDataManager.swift
    func enactBolus(units: Double, activationType: BolusActivationType) async throws {} // = Loop/Loop/Managers/DeviceDataManager.swift
    func deliverBolus(amountInUnits: Double) async throws {} // = Loop/Loop/Managers/DeviceDataManager.swift
    func loopDataManager(_ manager: LoopDataManager, didRecommend automaticDose: (recommendation: AutomaticDoseRecommendation, date: Date), completion: @escaping (LoopError?) -> Void) {} // = Loop/Loop/Managers/DeviceDataManager.swift
    var automaticDosingEnabled: Bool { false } // = Loop/Loop/Managers/DeviceDataManager.swift
}
enum Deeplink: String, CaseIterable { // = Loop/Loop/Managers/DeeplinkManager.swift
    case carbEntry = "carb-entry" // = Loop/Loop/Managers/DeeplinkManager.swift
}
class RootNavigationController: UIViewController {}
class DeeplinkManager {
    init(rootViewController: UIViewController?) {} // = Loop/Loop/Managers/DeeplinkManager.swift
    func handle(_ url: URL) -> Bool { false } // = Loop/Loop/Managers/DeeplinkManager.swift
    func handle(_ deeplink: Deeplink) -> Bool { false } // = Loop/Loop/Managers/DeeplinkManager.swift
}
final class AppDelegate: UIApplicationDelegate {
    let loopAppManager = LoopAppManager() // = Loop/Loop/AppDelegate.swift
}
class LoopAppManager: NSObject {
    private var trustedTimeChecker: TrustedTimeChecker! // = Loop/Loop/Managers/LoopAppManager.swift
    func userActivity(_ userActivity: NSUserActivity, restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool { false } // = Loop/Loop/Managers/LoopAppManager.swift
}
