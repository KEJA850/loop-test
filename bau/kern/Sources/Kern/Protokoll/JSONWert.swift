/// Irgendein JSON, das der Kern nicht verstehen muss.
public enum JSONWert: Equatable, Sendable {
    case null
    case wahrheit(Bool)
    case zahl(Double)
    case text(String)
    case liste([JSONWert])
    case felder([String: JSONWert])
}

extension JSONWert: Codable {
    public init(from decoder: Decoder) throws {
        let behaelter = try decoder.singleValueContainer()
        if behaelter.decodeNil() {
            self = .null
        } else if let wahrheit = try? behaelter.decode(Bool.self) {
            self = .wahrheit(wahrheit)
        } else if let zahl = try? behaelter.decode(Double.self) {
            self = .zahl(zahl)
        } else if let text = try? behaelter.decode(String.self) {
            self = .text(text)
        } else if let liste = try? behaelter.decode([JSONWert].self) {
            self = .liste(liste)
        } else {
            self = .felder(try behaelter.decode([String: JSONWert].self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var behaelter = encoder.singleValueContainer()
        switch self {
        case .null:
            try behaelter.encodeNil()
        case .wahrheit(let wahrheit):
            try behaelter.encode(wahrheit)
        case .zahl(let zahl):
            try behaelter.encode(zahl)
        case .text(let text):
            try behaelter.encode(text)
        case .liste(let liste):
            try behaelter.encode(liste)
        case .felder(let felder):
            try behaelter.encode(felder)
        }
    }
}
