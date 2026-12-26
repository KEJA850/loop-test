// Ersatz fuer Apples Combine, nur was LoopDataManager braucht.
@_exported import Foundation
public final class AnyCancellable: Hashable {
    let ende: () -> Void
    init(_ e: @escaping () -> Void) { ende = e }
    public func store(in s: inout Set<AnyCancellable>) { s.insert(self) }
    public static func == (a: AnyCancellable, b: AnyCancellable) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}
public struct Strom<T> {
    let abonniere: (@escaping (T) -> Void) -> Void
    public func sink(_ f: @escaping (T) -> Void) -> AnyCancellable { abonniere(f); return AnyCancellable {} }
    public func map<U>(_ f: @escaping (T) -> U) -> Strom<U> { Strom<U> { g in abonniere { g(f($0)) } } }
    public func dropFirst() -> Strom<T> { Strom { g in var n = 0; abonniere { if n > 0 { g($0) }; n += 1 } } }
    public func receive(on q: DispatchQueue) -> Strom<T> { Strom { g in abonniere { x in q.async { g(x) } } } }
    public func combineLatest<U>(_ a: Strom<U>) -> Strom<(T, U)> {
        Strom<(T, U)> { g in var x: T?, y: U?; let melde = { if let x, let y { g((x, y)) } }; abonniere { x = $0; melde() }; a.abonniere { y = $0; melde() } }
    }
    public func assign<R: AnyObject>(to p: ReferenceWritableKeyPath<R, T>, on o: R) -> AnyCancellable { sink { o[keyPath: p] = $0 } }
}
extension Strom where T: Equatable { public func removeDuplicates() -> Strom<T> { Strom { g in var l: T?; abonniere { if $0 != l { l = $0; g($0) } } } } }
public protocol ObservableObject: AnyObject {}
@propertyWrapper public final class Published<T> {
    private var hoerer: [(T) -> Void] = []
    public var wrappedValue: T { willSet { hoerer.forEach { $0(newValue) } } }
    public init(wrappedValue: T) { self.wrappedValue = wrappedValue }
    public var projectedValue: Strom<T> { Strom { [self] g in g(wrappedValue); hoerer.append(g) } }
}
