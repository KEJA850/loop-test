// Was LoopDataManager.swift aus dem Rest von Loop braucht und was mit der Rechnung nichts zu tun hat.
import Foundation
import HealthKit
import LoopKit
import LoopCore
import UIKit

final class DiagnosticLog {
    init(category: String) {}
    func debug(_ m: StaticString, _ a: Any...) {}
    func info(_ m: StaticString, _ a: Any...) {}
    func `default`(_ m: StaticString, _ a: Any...) {}
    func error(_ m: StaticString, _ a: Any...) {}
}
final class AnalyticsServicesManager {
    init() {}
    func loopDidSucceed(_ d: TimeInterval) {}
    func loopDidError(error: LoopError) {}
    func didChangeInsulinSensitivitySchedule() {}
    func didChangeBasalRateSchedule() {}
    func didChangeCarbRatioSchedule() {}
    func didChangeInsulinModel() {}
    func didChangeLoopSettings(from: LoopSettings, to: LoopSettings) {}
}
protocol LiveActivityManagerProxy { func update(loopSettings: LoopSettings) }
struct LiveActivityManager: LiveActivityManagerProxy {
    init(glucoseStore: GlucoseStoreProtocol, doseStore: DoseStoreProtocol, loopSettings: LoopSettings) {}
    func update(loopSettings: LoopSettings) {}
}
extension UIDevice { var controllerStatus: StoredDosingDecision.ControllerStatus { .init() } }
/// In Loop haelt er die gespeicherten Einstellungen. Hier reichen leere.
final class SettingsManager { var latestSettings = StoredSettings() }
import os
extension OSLog { convenience init(category: String) { self.init(subsystem: "com.loopkit.Loop", category: category) } }
/// Abgeschrieben aus ServicesManager.swift:238-242.
public protocol ServicesManagerDelegate: AnyObject {
    func enactOverride(name: String, duration: TemporaryScheduleOverride.Duration?, remoteAddress: String) async throws
    func cancelCurrentOverride() async throws
    func deliverCarbs(amountInGrams: Double, absorptionTime: TimeInterval?, foodType: String?, startDate: Date?) async throws
}
/// Sucht vergessenes Essen. Fuer den Vorschlag ohne Bedeutung.
final class MealDetectionManager {
    var carbRatioScheduleApplyingOverrideHistory: CarbRatioSchedule?
    var insulinSensitivityScheduleApplyingOverrideHistory: InsulinSensitivitySchedule?
    var maximumBolus: Double?
    init(carbRatioScheduleApplyingOverrideHistory: CarbRatioSchedule?, insulinSensitivityScheduleApplyingOverrideHistory: InsulinSensitivitySchedule?, maximumBolus: Double?) {}
    func generateMissedMealNotificationIfNeeded(glucoseSamples: [StoredGlucoseSample], insulinCounteractionEffects: [GlucoseEffectVelocity], carbEffects: [GlucoseEffect], pendingAutobolusUnits: Double?, bolusDurationEstimator: @escaping (Double) -> TimeInterval?) {}
    func generateDiagnosticReport(_ c: @escaping (String) -> Void) { c("") }
}
extension UserDefaults {
    // Loops zwei Versuchsschalter. Ab Werk sind beide aus.
    var glucoseBasedApplicationFactorEnabled: Bool { false }
    var integralRetrospectiveCorrectionEnabled: Bool { false }
    var intentExtensionOverrideToSet: String? { get { nil } set {} }
}
final class UNUserNotificationCenter: @unchecked Sendable { static func current() -> UNUserNotificationCenter { .init() }; func getPendingNotificationRequests(_ c: @escaping ([Any]) -> Void) { c([]) }; func generateDiagnosticReport(_ c: @escaping (String) -> Void) { c("") } }
extension GlucoseStore { func generateSimulatedHistoricalGlucoseObjects(completion: @escaping (Error?) -> Void) {}; func purgeHistoricalGlucoseObjects(completion: @escaping (Error?) -> Void) {} }
extension CarbStore { func generateSimulatedHistoricalCarbObjects(completion: @escaping (Error?) -> Void) {}; func purgeHistoricalCarbObjects(completion: @escaping (Error?) -> Void) {} }
extension DoseStore { func generateSimulatedHistoricalPumpEvents(completion: @escaping (Error?) -> Void) {}; func purgeHistoricalPumpEvents(completion: @escaping (Error?) -> Void) {} }
extension DosingDecisionStore { func generateSimulatedHistoricalDosingDecisionObjects(completion: @escaping (Error?) -> Void) {}; func purgeHistoricalDosingDecisionObjects(completion: @escaping (Error?) -> Void) {} }
extension UIDevice { func generateDiagnosticReport(_ c: @escaping (String) -> Void) { c("") } }
