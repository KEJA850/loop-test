import Foundation

/// Wo ein JSON nicht passt, geschrieben wie in der Bruecke: `inhalt.zeilen[0][1]`.
struct Formfehler: Error, Equatable {
    let stelle: String
}

/// Liest und schreibt JSON so, wie es in der Datei und in der Bruecke steht.
///
/// In der Datei heissen Felder `test_beginn`, in Swift `testBeginn`. Uebersetzt wird nur hier.
enum Form {
    /// Streng: Jedes Feld muss da sein, und keines darf uebrig bleiben. Swift uebergeht fremde Felder sonst still,
    /// und beim naechsten Schreiben waeren sie weg.
    static func lies<Inhalt: Codable>(_ art: Inhalt.Type, aus daten: Data) throws(Formfehler) -> Inhalt {
        let leser = JSONDecoder()
        leser.keyDecodingStrategy = .convertFromSnakeCase
        do {
            let gelesen = try leser.decode(art, from: daten)
            let zurueck = try schreibe(gelesen)
            // Was der Kern selbst geschrieben hat, ist Zeichen fuer Zeichen gleich. Das geht am schnellsten.
            if zurueck == daten {
                return gelesen
            }
            guard let vorher = JSONLeser.lies(daten), let nachher = JSONLeser.lies(zurueck) else {
                throw Formfehler(stelle: "")
            }
            if let fremd = vorher.abweichung(von: nachher) {
                throw Formfehler(stelle: ohnePunkt(fremd))
            }
            return gelesen
        } catch let fehler as Formfehler {
            throw fehler
        } catch {
            throw Formfehler(stelle: stelle(error))
        }
    }

    static func schreibe(_ inhalt: some Encodable) throws -> Data {
        let schreiber = JSONEncoder()
        schreiber.keyEncodingStrategy = .convertToSnakeCase
        // Feste Reihenfolge: Derselbe Stand gibt immer dieselbe Datei.
        schreiber.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try schreiber.encode(inhalt)
    }

    private static func stelle(_ fehler: any Error) -> String {
        let pfad: [any CodingKey]
        switch fehler as? DecodingError {
        case .keyNotFound(let feld, let ort):
            pfad = ort.codingPath + [feld]
        case .typeMismatch(_, let ort), .valueNotFound(_, let ort), .dataCorrupted(let ort):
            pfad = ort.codingPath
        default:
            pfad = []
        }
        let teile = pfad.map { teil in
            teil.intValue.map { "[\($0)]" } ?? "." + mitUnterstrich(teil.stringValue)
        }
        return ohnePunkt(teile.joined())
    }

    /// Aus `dauerH` wird wieder `dauer_h`.
    private static func mitUnterstrich(_ name: String) -> String {
        name.map { $0.isUppercase ? "_" + $0.lowercased() : String($0) }.joined()
    }

    private static func ohnePunkt(_ stelle: String) -> String {
        String(stelle.drop { $0 == "." })
    }
}

extension JSONWert {
    /// Die erste Stelle, an der sich zwei JSON unterscheiden, oder `nil`. `4` und `4.0` sind gleich.
    func abweichung(von anderer: JSONWert) -> String? {
        switch (self, anderer) {
        case (.felder(let links), .felder(let rechts)):
            for name in Set(links.keys).union(rechts.keys).sorted() {
                guard let links = links[name], let rechts = rechts[name] else {
                    return "." + name
                }
                if let innen = links.abweichung(von: rechts) {
                    return "." + name + innen
                }
            }
            return nil
        case (.liste(let links), .liste(let rechts)):
            guard links.count == rechts.count else {
                return ""
            }
            for (nummer, paar) in zip(links, rechts).enumerated() {
                if let innen = paar.0.abweichung(von: paar.1) {
                    return "[\(nummer)]" + innen
                }
            }
            return nil
        default:
            return self == anderer ? nil : ""
        }
    }
}
