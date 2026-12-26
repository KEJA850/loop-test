// Was in LoopKit an Apple haengt und nicht mit uebersetzt wird. Alles andere ist Loops eigener Code.
import Foundation
import HealthKit
import CoreData

public class UnfairLock {
    private let schloss = NSRecursiveLock()
    public init() {}
    public func withLock<R>(_ f: () throws -> R) rethrows -> R { schloss.lock(); defer { schloss.unlock() }; return try f() }
    public func withLockIfAvailable<R>(_ f: () throws -> R) rethrows -> R? { guard schloss.try() else { return nil }; defer { schloss.unlock() }; return try f() }
    public func assertOwned() {}
    public func assertNotOwned() {}
}
public struct HKQueryOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue } }
extension HKQuery {
    static func predicateForSamples(withStart s: Date?, end e: Date?, options o: HKQueryOptions = []) -> KDPredicate { KDPredicate(format: "a == nil") }
    static func predicateForObjects(withMetadataKey k: String, allowedValues: [Any]?) -> KDPredicate { KDPredicate(format: "a == nil") }
    static func predicateForObject(with u: UUID) -> KDPredicate { KDPredicate(format: "a == nil") }
}
public protocol HKHealthStoreProtocol {
    func save(_ o: [HKObject], withCompletion c: @escaping (Bool, Error?) -> Void)
    func save(_ o: HKObject, withCompletion c: @escaping (Bool, Error?) -> Void)
    func deleteObjects(of t: HKObjectType, predicate: KDPredicate, withCompletion c: @escaping (Bool, Int, Error?) -> Void)
}
public protocol HealthKitSampleStoreDelegate {
    func storeQueryAnchor(_ anchor: HKQueryAnchor)
    func processResults(from query: HKAnchoredObjectQuery, added: [HKSample], deleted: [HKDeletedObject], anchor: HKQueryAnchor, completion: @escaping (Bool) -> Void)
}
public class HealthKitSampleStore {
    public enum StoreError: Error { case authorizationDenied, healthKitError(HKError) }
    public static let carbType = HKQuantityType.quantityType(forIdentifier: .dietaryCarbohydrates)!
    public static let glucoseType = HKQuantityType.quantityType(forIdentifier: .bloodGlucose)!
    public static let insulinQuantityType = HKQuantityType.quantityType(forIdentifier: .insulinDelivery)!
    public let healthStore: HKHealthStoreProtocol
    public var delegate: HealthKitSampleStoreDelegate?
    public var sharingAuthorized: Bool { false }
    public init(healthStore: HKHealthStoreProtocol) { self.healthStore = healthStore }
    func setInitialQueryAnchor(_ a: HKQueryAnchor?) {}
    public func authorizationIsDetermined() {}
}
extension NSManagedObjectContext {
    public func purgeObjects<T: NSManagedObject>(of t: T.Type, matching p: KDPredicate? = nil) throws -> Int { raeume(t, p) }
    public func deleteObjects<T: NSManagedObject>(matching r: NSFetchRequest<T>) throws -> Int { let o = try fetch(r); o.forEach { delete($0) }; return o.count }
    public var anchorKey: Int64? { modificationCounter }
    public var modificationCounter: Int64? {
        let k = persistentStoreCoordinator!, s = k.persistentStores.first!
        var m = k.metadata(for: s); let n = (m["z"] as? Int64 ?? 0) + 1; m["z"] = n; k.setMetadata(m, for: s)
        return n
    }
}
public protocol PersistenceControllerDelegate: AnyObject {
    func persistenceControllerWillSave(_ controller: PersistenceController)
    func persistenceControllerDidSave(_ controller: PersistenceController, error: PersistenceController.PersistenceControllerError?)
}
public final class PersistenceController {
    public enum PersistenceControllerError: Error { case configurationError(String), coreDataError(NSError); public var recoverySuggestion: String? { nil } }
    public weak var delegate: PersistenceControllerDelegate?
    public let managedObjectContext = NSManagedObjectContext()
    public init(directoryURL: URL, isReadOnly: Bool = false) {}
    func onReady(_ c: @escaping (PersistenceControllerError?) -> Void) { DispatchQueue.global().async { c(nil) } }
    @discardableResult func save(_ c: ((PersistenceControllerError?) -> Void)? = nil) -> PersistenceControllerError? {
        var f: PersistenceControllerError?
        managedObjectContext.performAndWait { do { try managedObjectContext.save() } catch { f = .coreDataError(NSError(domain: "Ersatz", code: 13)) }; c?(f) }
        return f
    }
    func fetchAnchor(key: String, completion: @escaping (HKQueryAnchor?) -> Void) { completion(nil) }
    func storeAnchor(_ a: HKQueryAnchor?, key: String) {}
}
public enum UNAuthorizationStatus: Int { case notDetermined, denied, authorized, provisional, ephemeral }
public enum UNNotificationSetting: Int { case notSupported, disabled, enabled }
public enum UNAlertStyle: Int { case none, banner, alert }
public enum UNShowPreviewsSetting: Int { case always, whenAuthenticated, never }
extension HealthKitSampleStore: CustomDebugStringConvertible { public var debugDescription: String { "Ersatz" } }
open class KDMeasurementFormatter {
    public struct UnitOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let providedUnit = Self(rawValue: 1) }
    public var unitOptions = UnitOptions.providedUnit, numberFormatter: NumberFormatter! = NumberFormatter(), unitStyle = Formatter.UnitStyle.medium, locale: Locale! = .current
    public init() {}
    public func string(from u: Unit) -> String { u.symbol }
    public func string<U: Unit>(from m: Measurement<U>) -> String { "\(m.value) \(m.unit.symbol)" }
}
open class KDDateComponentsFormatter {
    public enum UnitsStyle { case full, abbreviated, short, positional }
    public var allowedUnits: NSCalendar.Unit = [], unitsStyle = UnitsStyle.full
    public init() {}
    public func string(from t: TimeInterval) -> String? { "\(Int(t / 60)) min" }
}
extension ISO8601DateFormatter { static func localTimeDate(timeZone: TimeZone = .currentFixed) -> ISO8601DateFormatter { let f = ISO8601DateFormatter(); f.formatOptions = .withInternetDateTime; f.formatOptions.subtract(.withTimeZone); f.timeZone = timeZone; return f } }
extension DateFormatter { static var descriptionFormatter: DateFormatter { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ssZZZZZ"; return f } }
extension HKUnit { static func massFormatterUnit(from u: HKUnit) -> MassFormatter.Unit { .gram } }
