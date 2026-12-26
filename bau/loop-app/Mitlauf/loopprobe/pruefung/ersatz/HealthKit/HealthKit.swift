// Ersatz fuer Apples HealthKit, nur fuer die Pruefung in Ubuntu. Einheiten und Mengen rechnen, Datenbankabfragen tun nichts.
@_exported import Foundation

public enum HKMetricPrefix: Double { case milli = 1e-3, centi = 1e-2, deci = 1e-1, none = 1, kilo = 1e3 }
public let HKUnitMolarMassBloodGlucose = 180.15588000005408

public final class HKUnit: NSObject, @unchecked Sendable {
    let faktor: Double
    let mass: [String: Int]
    public let unitString: String
    init(_ faktor: Double, _ mass: [String: Int], _ name: String) { self.faktor = faktor; self.mass = mass.filter { $0.value != 0 }; unitString = name }
    public static func gram() -> HKUnit { HKUnit(1, ["g": 1], "g") }
    public static func gramUnit(with p: HKMetricPrefix) -> HKUnit { HKUnit(p.rawValue, ["g": 1], p == .milli ? "mg" : "g") }
    public static func liter() -> HKUnit { HKUnit(1, ["l": 1], "L") }
    public static func literUnit(with p: HKMetricPrefix) -> HKUnit { HKUnit(p.rawValue, ["l": 1], p == .deci ? "dL" : "L") }
    public static func moleUnit(with p: HKMetricPrefix, molarMass: Double) -> HKUnit { HKUnit(p.rawValue * molarMass, ["g": 1], "mmol<\(molarMass)>") }
    public static func internationalUnit() -> HKUnit { HKUnit(1, ["IE": 1], "IU") }
    public static func second() -> HKUnit { HKUnit(1, ["s": 1], "s") }
    public static func minute() -> HKUnit { HKUnit(60, ["s": 1], "min") }
    public static func hour() -> HKUnit { HKUnit(3600, ["s": 1], "hr") }
    public static func count() -> HKUnit { HKUnit(1, [:], "count") }
    public static func percent() -> HKUnit { HKUnit(0.01, [:], "%") }
    public convenience init(from text: String) {
        let bekannt: [String: HKUnit] = ["g": .gram(), "mg/dL": .gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci)), "IU": .internationalUnit(),
                                         "IU/hr": .internationalUnit().unitDivided(by: .hour()), "g/IU": .gram().unitDivided(by: .internationalUnit()),
                                         "mg/min·dL": .gramUnit(with: .milli).unitDivided(by: .minute()).unitDivided(by: .literUnit(with: .deci))]
        guard let u = bekannt[text] else { fatalError("Einheit im Ersatz nicht bekannt: \(text)") }
        self.init(u.faktor, u.mass, text)
    }
    public func unitDivided(by a: HKUnit) -> HKUnit { HKUnit(faktor / a.faktor, mass.merging(a.mass.mapValues(-)) { $0 + $1 }, unitString + "/" + a.unitString) }
    public func unitMultiplied(by a: HKUnit) -> HKUnit { HKUnit(faktor * a.faktor, mass.merging(a.mass) { $0 + $1 }, unitString + "·" + a.unitString) }
    public override func isEqual(_ o: Any?) -> Bool { (o as? HKUnit).map { $0.mass == mass && abs($0.faktor / faktor - 1) < 1e-12 } ?? false }
    public override var hash: Int { mass.hashValue }
    public override var description: String { unitString }
}

public final class HKQuantity: NSObject, @unchecked Sendable {
    let einheit: HKUnit
    let wert: Double
    public init(unit: HKUnit, doubleValue: Double) { einheit = unit; wert = doubleValue }
    public func `is`(compatibleWith unit: HKUnit) -> Bool { unit.mass == einheit.mass }
    public func doubleValue(for unit: HKUnit) -> Double {
        precondition(unit.mass == einheit.mass, "Einheiten passen nicht: \(einheit) und \(unit)")
        return unit.faktor == einheit.faktor ? wert : wert * einheit.faktor / unit.faktor
    }
    public func compare(_ a: HKQuantity) -> ComparisonResult {
        let b = a.doubleValue(for: einheit)
        return wert < b ? .orderedAscending : wert > b ? .orderedDescending : .orderedSame
    }
    public override func isEqual(_ o: Any?) -> Bool { (o as? HKQuantity).map { $0.is(compatibleWith: einheit) && $0.doubleValue(for: einheit) == wert } ?? false }
    public override var hash: Int { (wert * einheit.faktor).hashValue }
    public override var description: String { "\(wert) \(einheit)" }
}

public final class HKDevice: NSObject, NSSecureCoding, @unchecked Sendable {
    public static var supportsSecureCoding: Bool { true }
    public func encode(with c: NSCoder) {}
    public init?(coder: NSCoder) { nil }
    public let name, manufacturer, model, hardwareVersion, firmwareVersion, softwareVersion, localIdentifier, udiDeviceIdentifier: String?
    public init(name: String?, manufacturer: String?, model: String?, hardwareVersion: String?, firmwareVersion: String?, softwareVersion: String?, localIdentifier: String?, udiDeviceIdentifier: String?) {
        self.name = name; self.manufacturer = manufacturer; self.model = model; self.hardwareVersion = hardwareVersion; self.firmwareVersion = firmwareVersion
        self.softwareVersion = softwareVersion; self.localIdentifier = localIdentifier; self.udiDeviceIdentifier = udiDeviceIdentifier
    }
}

public struct HKQuantityTypeIdentifier: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let bloodGlucose = Self(rawValue: "bloodGlucose"), dietaryCarbohydrates = Self(rawValue: "dietaryCarbohydrates"), insulinDelivery = Self(rawValue: "insulinDelivery")
}
public class HKObjectType: NSObject, @unchecked Sendable {
    public let identifier: String
    init(_ n: String) { identifier = n }
}
public class HKSampleType: HKObjectType, @unchecked Sendable {}
public final class HKQuantityType: HKSampleType, @unchecked Sendable { public static func quantityType(forIdentifier i: HKQuantityTypeIdentifier) -> HKQuantityType? { HKQuantityType(i.rawValue) } }
public final class HKSource: NSObject, @unchecked Sendable {
    public let bundleIdentifier: String
    init(_ b: String) { bundleIdentifier = b }
    public static func `default`() -> HKSource { HKSource("com.test.looptest") }
}
public final class HKSourceRevision: NSObject, @unchecked Sendable { public let source: HKSource; init(_ s: HKSource) { source = s } }
public class HKObject: NSObject, @unchecked Sendable {
    public let uuid = UUID()
    public let metadata: [String: Any]?
    public let device: HKDevice?
    public let sourceRevision = HKSourceRevision(.default())
    init(_ m: [String: Any]?, _ d: HKDevice?) { metadata = m; device = d }
}
public class HKSample: HKObject, @unchecked Sendable {
    public let startDate, endDate: Date
    public let sampleType: HKSampleType
    init(_ t: HKSampleType, _ s: Date, _ e: Date, _ m: [String: Any]?, _ d: HKDevice?) { sampleType = t; startDate = s; endDate = e; super.init(m, d) }
}
public class HKQuantitySample: HKSample, @unchecked Sendable {
    public let quantityType: HKQuantityType
    public let quantity: HKQuantity
    public init(type: HKQuantityType, quantity: HKQuantity, start: Date, end: Date, device: HKDevice? = nil, metadata: [String: Any]? = nil) { quantityType = type; self.quantity = quantity; super.init(type, start, end, metadata, device) }
    public convenience init(type: HKQuantityType, quantity: HKQuantity, start: Date, end: Date, metadata: [String: Any]?) { self.init(type: type, quantity: quantity, start: start, end: end, device: nil, metadata: metadata) }
}
public final class HKDeletedObject: NSObject, @unchecked Sendable { public let uuid = UUID() }
public final class HKQueryAnchor: NSObject, @unchecked Sendable {}
public class HKQuery: NSObject, @unchecked Sendable {}
public final class HKAnchoredObjectQuery: HKQuery, @unchecked Sendable {}
public enum HKInsulinDeliveryReason: Int { case basal = 1, bolus = 2 }
public enum HKAuthorizationStatus: Int { case notDetermined, sharingDenied, sharingAuthorized }
public struct HKError: Error {}
public final class HKHealthStore: NSObject, @unchecked Sendable {}
public let HKMetadataKeySyncIdentifier = "HKMetadataKeySyncIdentifier", HKMetadataKeySyncVersion = "HKMetadataKeySyncVersion", HKMetadataKeyFoodType = "HKFoodType"
public let HKMetadataKeyInsulinDeliveryReason = "HKInsulinDeliveryReason", HKMetadataKeyWasUserEntered = "HKWasUserEntered"
