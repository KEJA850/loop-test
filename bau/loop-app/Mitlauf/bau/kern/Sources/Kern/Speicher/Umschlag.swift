import Foundation

/// Legt die Formatnummer neben die Felder, ohne dass sie jemand aendern kann.
struct Umschlag<Inhalt: Speicherbar & Codable>: Codable {
    private enum Feld: String, CodingKey {
        case format
    }

    private let format: Int
    private let inhalt: Inhalt

    init(_ inhalt: Inhalt) {
        format = Inhalt.format
        self.inhalt = inhalt
    }

    init(from decoder: Decoder) throws {
        format = try decoder.container(keyedBy: Feld.self).decode(Int.self, forKey: .format)
        inhalt = try Inhalt(from: decoder)
    }

    func encode(to encoder: Encoder) throws {
        try inhalt.encode(to: encoder)
        var behaelter = encoder.container(keyedBy: Feld.self)
        try behaelter.encode(format, forKey: .format)
    }

    func daten() throws -> Data {
        try Form.schreibe(self)
    }

    /// Rechnet ein altes Format um, prueft jedes Feld nach dem Vertrag und liest dann streng.
    static func lies(
        _ alte: [String: JSONWert], format: Int, regel: String, _ umrechnungen: [Int: Umrechnung], daten: Data? = nil
    ) throws -> Inhalt {
        let felder = try Umrechnungen.rechne(alte, von: format, bis: Inhalt.format, umrechnungen)
        if let verstoss = Vertrag.verstoss(gegen: regel, .felder(felder)) {
            throw Formfehler(stelle: verstoss.stelle)
        }
        // Steht schon das heutige Format da, ist der gelesene Text der schnellste Vergleich.
        let heutige = format == Inhalt.format ? daten : nil
        return try Form.lies(Self.self, aus: heutige ?? Data(JSONWert.felder(felder).festerText.utf8)).inhalt
    }
}
