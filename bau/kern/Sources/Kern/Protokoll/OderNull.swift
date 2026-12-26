/// Ein Feld, das leer sein darf, aber immer in der Datei steht: leer als `null`.
///
/// Swift laesst leere Felder sonst einfach weg. Hier ist ein fehlendes Feld ein Fehler,
/// denn dann passt die Datei nicht zum Format.
@propertyWrapper
public struct OderNull<Inhalt: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    public var wrappedValue: Inhalt?

    public init(wrappedValue: Inhalt?) {
        self.wrappedValue = wrappedValue
    }

    public init(from decoder: Decoder) throws {
        let behaelter = try decoder.singleValueContainer()
        wrappedValue = behaelter.decodeNil() ? nil : try behaelter.decode(Inhalt.self)
    }

    public func encode(to encoder: Encoder) throws {
        var behaelter = encoder.singleValueContainer()
        if let wrappedValue {
            try behaelter.encode(wrappedValue)
        } else {
            try behaelter.encodeNil()
        }
    }
}
