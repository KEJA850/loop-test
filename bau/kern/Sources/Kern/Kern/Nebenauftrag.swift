import Foundation

/// Ein Auftrag, der nichts ins Protokoll bucht (bruecke.md 3.5). Er hat weder `basis` noch `danach`.
enum Nebenauftrag: Equatable {
    struct NeuesAussehen: Codable, Equatable {
        let design: Design?
        let modus: Modus?
        let aussen: Bool?
    }

    struct Notizart: Codable, Equatable {
        let art: Umstandsart
        let zeigen: Bool
    }

    struct Teilen: Codable, Equatable {
        enum Was: String, Codable {
            case daten
            case rohdateien
        }

        let was: Was
        let ausEnde: Bool
    }

    struct Zeichen: Codable, Equatable {
        let laufend: Int
        let ok: Bool
        let zeichen: Int
    }

    struct Fehler: Codable, Equatable {
        let ort: String
        let text: String
    }

    private struct Kennung: Codable {
        let id: UUID
    }

    case laden
    case standHolen
    case sichern(Rest)
    case sicherungVerwerfen
    case gezeichnet(Zeichen)
    case fehlerMelden(Fehler)
    case sensorSuchen
    case teilen(Teilen)
    case teilenAbbrechen
    case einstellungenOeffnen
    case fotoWaehlen
    case fotoEntfernen
    case aussehenSetzen(NeuesAussehen)
    case lieblingsessenSetzen(Lieblingsessen)
    case lieblingsessenLoeschen(UUID)
    case notizartZeigen(Notizart)

    /// Auf diese drei kommt keine Antwort.
    var bekommtAntwort: Bool {
        switch self {
        case .sichern, .gezeichnet, .fehlerMelden:
            return false
        default:
            return true
        }
    }

    /// Ist das Protokoll unlesbar, geht nur, was zum Zeigen und zum Senden der Dateien noetig ist.
    var gehtOhneProtokoll: Bool {
        switch self {
        case .laden, .standHolen, .gezeichnet, .fehlerMelden, .teilen, .teilenAbbrechen, .einstellungenOeffnen:
            return true
        default:
            return false
        }
    }

    /// Welche Namen es hier gibt, steht im Vertrag.
    static func kennt(_ name: String) -> Bool {
        Vertrag.eingebaut?.auftraege[name] == false
    }

    init(_ daten: Data) throws(Ablehnung) {
        let felder = try Auftrag.geprueft(daten, kennt: Self.kennt)
        guard let inhalt = felder["inhalt"], let gelesen = try? Self.lies(Auftrag.name(daten), inhalt) else {
            throw Ablehnung(.feld, "inhalt")
        }
        self = gelesen
    }

    private static func lies(_ name: String, _ inhalt: JSONWert) throws -> Nebenauftrag? {
        func form<Inhalt: Codable>(_ art: Inhalt.Type) throws -> Inhalt {
            try Form.lies(art, aus: Data(inhalt.festerText.utf8))
        }
        switch name {
        case "laden": return .laden
        case "stand_holen": return .standHolen
        case "sichern": return .sichern(try form(Rest.self))
        case "sicherung_verwerfen": return .sicherungVerwerfen
        case "gezeichnet": return .gezeichnet(try form(Zeichen.self))
        case "fehler_melden": return .fehlerMelden(try form(Fehler.self))
        case "sensor_suchen": return .sensorSuchen
        case "teilen": return .teilen(try form(Teilen.self))
        case "teilen_abbrechen": return .teilenAbbrechen
        case "einstellungen_oeffnen": return .einstellungenOeffnen
        case "foto_waehlen": return .fotoWaehlen
        case "foto_entfernen": return .fotoEntfernen
        case "aussehen_setzen": return .aussehenSetzen(try form(NeuesAussehen.self))
        case "lieblingsessen_setzen": return .lieblingsessenSetzen(try form(Lieblingsessen.self))
        case "lieblingsessen_loeschen": return .lieblingsessenLoeschen(try form(Kennung.self).id)
        case "notizart_zeigen": return .notizartZeigen(try form(Notizart.self))
        default: return nil
        }
    }
}
