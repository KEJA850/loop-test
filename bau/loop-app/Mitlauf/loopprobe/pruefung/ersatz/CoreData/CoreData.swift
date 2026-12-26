// Ersatz fuer Core Data, nur im Arbeitsspeicher, nur fuer die Pruefung in Ubuntu. Loops Speicher laufen darauf mit ihrem eigenen Code.
@_exported import Foundation

/// Ein Suchausdruck in genau den Schreibweisen, die LoopKit benutzt.
open class KDPredicate {
    let passt: (NSManagedObject) -> Bool
    init(_ p: @escaping (NSManagedObject) -> Bool) { passt = p }
    public convenience init(format: String, _ args: Any?...) {
        var rest = args[...]
        let teile = format.replacingOccurrences(of: " AND ", with: "&&").components(separatedBy: "&&").map { teil -> (NSManagedObject) -> Bool in
            let w = teil.split(separator: " ").map(String.init)
            precondition(w.count == 3, "Suchausdruck im Ersatz nicht bekannt: \(format)")
            let (feld, art) = (w[0], w[1])
            let soll: Any?
            switch w[2] {
            case "NIL", "nil": soll = nil
            case "YES", "true": soll = true
            case "NO", "false": soll = false
            default: soll = rest.popFirst() ?? nil
            }
            return { o in KDPredicate.vergleiche(o.lies(feld), art, soll) }
        }
        self.init { o in teile.allSatisfy { $0(o) } }
    }
    static func roh(_ x: Any?) -> Any? {
        guard let x else { return nil }
        let m = Mirror(reflecting: x)
        if m.displayStyle == .optional { return m.children.first.flatMap { roh($0.value) } }
        switch x {
        case let d as Date: return d.timeIntervalSinceReferenceDate
        case let d as NSDate: return d.timeIntervalSinceReferenceDate
        case let b as Bool: return b ? 1.0 : 0.0
        case let n as NSNumber: return n.doubleValue
        case let i as any BinaryInteger: return Double(i)
        case let d as Double: return d
        case let u as UUID: return u.uuidString
        case let u as NSUUID: return u.uuidString
        case let s as String: return s
        case let r as any RawRepresentable: return roh(r.rawValue)
        default: return "\(x)"
        }
    }
    static func vergleiche(_ ist: Any?, _ art: String, _ soll: Any?) -> Bool {
        let a = roh(ist)
        if art == "IN" { return (soll as! [Any?]).contains { gleich(a, roh($0)) } }
        let b = roh(soll)
        switch art {
        case "==", "=": return gleich(a, b)
        case "!=": return !gleich(a, b)
        default:
            // Wie in SQLite: Ein leerer Wert ist nie groesser oder kleiner.
            guard let x = a as? Double, let y = b as? Double else { return false }
            switch art {
            case ">=": return x >= y
            case "<=": return x <= y
            case ">": return x > y
            case "<": return x < y
            default: fatalError("Vergleich im Ersatz nicht bekannt: \(art)")
            }
        }
    }
    static func gleich(_ a: Any?, _ b: Any?) -> Bool {
        if a == nil || b == nil { return a == nil && b == nil }
        if let x = a as? Double, let y = b as? Double { return x == y }
        return (a as? String) == (b as? String) && a is String
    }
}
public final class KDCompoundPredicate: KDPredicate {
    public convenience init(andPredicateWithSubpredicates p: [KDPredicate]) { self.init { o in p.allSatisfy { $0.passt(o) } } }
    public convenience init(orPredicateWithSubpredicates p: [KDPredicate]) { self.init { o in p.contains { $0.passt(o) } } }
}
public struct KDSortDescriptor { let key: String; let ascending: Bool; public init(key: String, ascending: Bool) { self.key = key; self.ascending = ascending } }

public final class NSManagedObjectID: NSObject, @unchecked Sendable { public func uriRepresentation() -> URL { URL(string: "x-coredata://\(ObjectIdentifier(self).hashValue)")! } }
public final class NSEntityDescription { public let name: String?; init(_ n: String) { name = n } }
public protocol NSFetchRequestResult {}
open class NSManagedObject: NSFetchRequestResult {
    public internal(set) var managedObjectContext: NSManagedObjectContext?
    public let objectID = NSManagedObjectID()
    public var isUpdated = false, isFault = false, isDeleted = false
    public required init(context: NSManagedObjectContext) { managedObjectContext = context; context.neu(self); awakeFromInsert() }
    open func awakeFromInsert() {}
    open func willSave() {}
    open func setPrimitiveValue(_ v: Any?, forKey k: String) {}
    public func willAccessValue(forKey k: String) {}
    public func didAccessValue(forKey k: String) {}
    public func willChangeValue(forKey k: String) { isUpdated = true }
    public func didChangeValue(forKey k: String) {}
    public func changedValues() -> [String: Any] { [:] }
    open class func fetchRequest() -> NSFetchRequest<NSFetchRequestResult> { NSFetchRequest(entityName: "\(self)") }
    public class func entity() -> NSEntityDescription { NSEntityDescription("\(self)") }
    /// `reason` steht als `primitiveReason` da.
    func lies(_ feld: String) -> Any? {
        let roh = "primitive" + feld.prefix(1).uppercased() + feld.dropFirst()
        for k in Mirror(reflecting: self).children where k.label == feld || k.label == roh { return k.value }
        fatalError("Feld im Ersatz nicht bekannt: \(feld) in \(type(of: self))")
    }
}
public final class NSFetchRequest<T> {
    public let entityName: String?
    public var predicate: KDPredicate?
    public var sortDescriptors: [KDSortDescriptor]?
    public var fetchLimit = 0, fetchBatchSize = 0, returnsObjectsAsFaults = true
    public init(entityName: String) { self.entityName = entityName }
}
public final class NSPersistentStore {}
public final class NSPersistentStoreCoordinator {
    public let persistentStores = [NSPersistentStore()]
    var angaben: [String: Any] = [:]
    public func metadata(for s: NSPersistentStore) -> [String: Any] { angaben }
    public func setMetadata(_ m: [String: Any]?, for s: NSPersistentStore) { angaben = m ?? [:] }
    public func managedObjectID(forURIRepresentation u: URL) -> NSManagedObjectID? { nil }
}
public struct ErsatzSpeicherfehler: Error {}
public final class NSManagedObjectContext: @unchecked Sendable {
    private let schlange = DispatchQueue(label: "ErsatzKontext")
    private static let hier = DispatchSpecificKey<ObjectIdentifier>()
    public let persistentStoreCoordinator: NSPersistentStoreCoordinator? = NSPersistentStoreCoordinator()
    var alle: [String: [NSManagedObject]] = [:]
    public private(set) var hasChanges = false
    /// Fuer Tests: So oft scheitert das Speichern noch.
    public var scheitertNoch = 0
    public init() { schlange.setSpecific(key: Self.hier, value: ObjectIdentifier(self)) }
    private var istHier: Bool { DispatchQueue.getSpecific(key: Self.hier) == ObjectIdentifier(self) }
    func neu(_ o: NSManagedObject) { alle["\(type(of: o))", default: []].append(o); hasChanges = true }
    public func performAndWait<R>(_ tu: () throws -> R) rethrows -> R { istHier ? try tu() : try schlange.sync(execute: tu) }
    public func perform(_ tu: @escaping () -> Void) { schlange.async(execute: tu) }
    private func suche<T>(_ r: NSFetchRequest<T>) -> [NSManagedObject] {
        var treffer = (alle[r.entityName!] ?? []).filter { r.predicate?.passt($0) ?? true }
        for s in (r.sortDescriptors ?? []).reversed() {
            let mit = treffer.enumerated().map { ($0.offset, KDPredicate.roh($0.element.lies(s.key)) as? Double ?? -.infinity, $0.element) }
            treffer = mit.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : s.ascending ? $0.1 < $1.1 : $0.1 > $1.1 }.map(\.2)
        }
        return r.fetchLimit > 0 ? Array(treffer.prefix(r.fetchLimit)) : treffer
    }
    public func fetch<T>(_ r: NSFetchRequest<T>) throws -> [T] { suche(r).map { $0 as! T } }
    public func count<T>(for r: NSFetchRequest<T>) throws -> Int { suche(r).count }
    public func delete(_ o: NSManagedObject) { alle["\(type(of: o))"]?.removeAll { $0 === o }; hasChanges = true }
    public func raeume<T: NSManagedObject>(_ t: T.Type, _ p: KDPredicate?) -> Int {
        let vorher = alle["\(t)"] ?? []
        alle["\(t)"] = vorher.filter { !(p?.passt($0) ?? true) }
        return vorher.count - (alle["\(t)"] ?? []).count
    }
    public func save() throws { if scheitertNoch > 0 { scheitertNoch -= 1; throw ErsatzSpeicherfehler() }; hasChanges = false }
    public func refreshAllObjects() {}
    public func existingObject(with i: NSManagedObjectID) throws -> NSManagedObject { throw ErsatzSpeicherfehler() }
    public func perform<R>(_ tu: @escaping () throws -> R) async throws -> R {
        try await withCheckedThrowingContinuation { k in schlange.async { k.resume(with: Result { try tu() }) } }
    }
    public func execute(_ r: NSBatchDeleteRequest) throws -> NSPersistentStoreResult {
        let weg = suche(r.suche)
        alle[r.suche.entityName!]?.removeAll { o in weg.contains { $0 === o } }
        return NSBatchDeleteResult(weg.map(\.objectID))
    }
    public static func mergeChanges(fromRemoteContextSave c: [String: Any], into k: [NSManagedObjectContext]) {}
}
public let NSDeletedObjectsKey = "deleted"
open class NSPersistentStoreResult {}
public final class NSBatchDeleteResult: NSPersistentStoreResult { public let result: Any?; init(_ r: [NSManagedObjectID]) { result = r } }
public final class NSBatchDeleteRequest {
    public enum ResultType { case resultTypeObjectIDs, resultTypeCount, resultTypeStatusOnly }
    let suche: NSFetchRequest<NSFetchRequestResult>
    public var resultType = ResultType.resultTypeStatusOnly
    public init(fetchRequest: NSFetchRequest<NSFetchRequestResult>) { suche = fetchRequest }
}
