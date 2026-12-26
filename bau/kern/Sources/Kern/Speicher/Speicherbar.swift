import Foundation

/// Ein Inhalt, den eine `Ablage` sicher speichern kann. In der Datei steht oben immer `"format": <Zahl>`.
public protocol Speicherbar: Equatable, Sendable {
    /// Die Nummer, in der heute geschrieben wird.
    static var format: Int { get }

    /// `format` ist die Nummer aus der Datei, nie groesser als die eigene.
    /// Bei einer kleineren bekommen neue Felder einen festen Anfangswert. Passt sonst etwas nicht: werfen.
    /// `felder` ist derselbe Inhalt, schon gelesen, damit es nur einmal geschieht.
    init(daten: Data, felder: [String: JSONWert], format: Int) throws

    func daten() throws -> Data
}

/// Warum eine Datei nicht gilt.
public enum Lesegrund: Equatable, Sendable {
    case fehlt
    /// Laesst sich oeffnen, aber der Inhalt ist nicht zu lesen: halb, leer oder beschaedigt.
    case kaputt
    /// Lesbar, aber ohne Formatnummer, also nicht von uns.
    case keinFormat
    /// Von einer neueren App geschrieben.
    case neueresFormat(Int)
    /// Gesperrt oder ein Fehler der Platte. Die Datei ist vielleicht ganz in Ordnung.
    case nichtZuOeffnen(Plattenfehler)
}

/// Was in einer Datei steckt.
enum Befund<Inhalt: Speicherbar> {
    case lesbar(Inhalt, format: Int)
    case unlesbar(Lesegrund)

    init(_ daten: Data) {
        guard case .felder(let felder)? = JSONLeser.lies(daten) else {
            self = .unlesbar(.kaputt)
            return
        }
        guard case .zahl(let nummer)? = felder["format"], let format = Int(exactly: nummer), format >= 1 else {
            self = .unlesbar(.keinFormat)
            return
        }
        guard format <= Inhalt.format else {
            self = .unlesbar(.neueresFormat(format))
            return
        }
        guard let inhalt = try? Inhalt(daten: daten, felder: felder, format: format) else {
            self = .unlesbar(.kaputt)
            return
        }
        self = .lesbar(inhalt, format: format)
    }

    var istLesbar: Bool {
        switch self {
        case .lesbar: return true
        case .unlesbar: return false
        }
    }
}
