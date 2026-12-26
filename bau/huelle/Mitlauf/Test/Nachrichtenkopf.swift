import Foundation

// Die Huelle reicht Nachrichten ungelesen weiter. Nur diese wenigen Felder braucht sie selbst.

/// Aus einem Auftrag der Seite.
struct Auftragskopf: Decodable, Equatable, Sendable {
    struct Inhalt: Decodable, Equatable, Sendable {
        let laufend: Int?
        let ok: Bool?
        let zeichen: Int?
        let ausEnde: Bool?
    }

    let auftrag: String
    let nummer: UUID
    let inhalt: Inhalt

    /// `nil`: Damit kann die Huelle nichts anfangen. Der Kern bekommt den Text trotzdem und entscheidet.
    init?(_ text: String) {
        let leser = JSONDecoder()
        leser.keyDecodingStrategy = .convertFromSnakeCase
        guard let gelesen = try? leser.decode(Self.self, from: Data(text.utf8)) else {
            return nil
        }
        self = gelesen
    }
}

/// Aus einem Stand des Kerns.
struct Standkopf: Decodable, Equatable, Sendable {
    struct Antwort: Decodable, Equatable, Sendable {
        let nummer: UUID
        let auftrag: String
        let ok: Bool
        let grund: String?
    }

    enum Modus: String, Decodable, Equatable, Sendable {
        case auto
        case hell
        case dunkel
    }

    private struct Eigenes: Decodable, Equatable, Sendable {
        struct Aussehen: Decodable, Equatable, Sendable {
            let modus: Modus?
        }

        let aussehen: Aussehen
    }

    let laufend: Int
    let anlass: String
    let antwort: Antwort?
    let zustand: String
    private let eigenes: Eigenes?

    var modus: Modus? {
        eigenes?.aussehen.modus
    }

    var istUnlesbar: Bool {
        zustand == "unlesbar"
    }

    init?(_ text: String) {
        guard let gelesen = try? JSONDecoder().decode(Self.self, from: Data(text.utf8)) else {
            return nil
        }
        self = gelesen
    }
}
