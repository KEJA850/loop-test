/// Ein Feld, das in einem Auftrag fehlen darf. Fehlt es, heisst das etwas anderes als `null`:
/// Beim Aendern bleibt der alte Wert, bei `null` faellt er weg.
@propertyWrapper
public struct WennDa<Inhalt: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    /// Aussen `nil`: Das Feld fehlt. Innen `nil`: Es steht `null` da.
    public var wrappedValue: Inhalt??

    public init(wrappedValue: Inhalt??) {
        self.wrappedValue = wrappedValue
    }

    public init(from decoder: Decoder) throws {
        wrappedValue = .some(try OderNull<Inhalt>(from: decoder).wrappedValue)
    }

    public func encode(to encoder: Encoder) throws {
        try OderNull(wrappedValue: wrappedValue ?? nil).encode(to: encoder)
    }
}

// Swift nimmt diese beiden fuer jedes Feld mit `@WennDa`, denn sie passen genauer als die allgemeinen.
extension KeyedDecodingContainer {
    func decode<Inhalt>(_ art: WennDa<Inhalt>.Type, forKey feld: Key) throws -> WennDa<Inhalt> {
        contains(feld) ? try WennDa(from: superDecoder(forKey: feld)) : WennDa(wrappedValue: nil)
    }
}

extension KeyedEncodingContainer {
    mutating func encode<Inhalt>(_ wert: WennDa<Inhalt>, forKey feld: Key) throws {
        if let da = wert.wrappedValue {
            try encode(OderNull(wrappedValue: da), forKey: feld)
        }
    }
}
