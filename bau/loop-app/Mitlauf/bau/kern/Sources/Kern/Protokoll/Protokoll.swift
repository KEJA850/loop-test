import Foundation

/// Alles, was sie eintraegt, dazu Einrichtung, Merker und die zuletzt gebuchten Auftraege.
///
/// Die Feldliste steht in `bau/bruecke.md` („protokoll“). In der Datei heissen die Felder wie hier,
/// nur mit Unterstrich: `testBeginn` wird `test_beginn`.
public struct Protokoll: Codable, Equatable, Sendable {
    /// Steigt mit jedem Schreiben. Nie gibt es zwei verschiedene Inhalte mit derselben Nummer.
    public var stand: Int
    public var geschrieben: Zeitpunkt
    @OderNull public var testBeginn: Zeitpunkt?
    /// Leer, sobald die Einrichtung fertig ist.
    @OderNull public var einrichtung: Einrichtung?
    /// In der Reihenfolge des Eintragens. Bei gleicher Zeit zaehlt der weiter vorne als schon bekannt.
    public var eintraege: [Eintrag]
    public var pumpe: [Pumpenaenderung]
    public var fingertests: [Fingertest]
    public var werte: [Wertstand]
    public var insulin: [Insulinstand]
    public var pumpenuhr: [Pumpenuhrstand]
    public var umstaende: [Umstand]
    public var notizen: [Notiz]
    public var tage: [BesondererTag]
    public var zeitzonen: Zeitzonenliste
    public var merker: Merker
    /// Die juengsten Auftraege, damit derselbe nie zweimal zaehlt, auch nicht nach einem Neustart.
    public var gebucht: [GebuchterAuftrag]
    public var rest: Rest

    /// Ganz am Anfang: Schritt 1 der Einrichtung, noch nichts eingetragen.
    static func leer(jetzt: Zeitpunkt, zeitzonen: Zeitzonenliste) -> Protokoll {
        Protokoll(
            stand: 1,
            geschrieben: jetzt,
            testBeginn: nil,
            einrichtung: Einrichtung(schritt: 1, insulin: nil, werte: [], pumpenuhr: nil),
            eintraege: [],
            pumpe: [],
            fingertests: [],
            werte: [],
            insulin: [],
            pumpenuhr: [],
            umstaende: [],
            notizen: [],
            tage: [],
            zeitzonen: zeitzonen,
            merker: Merker(uhrAntwort: nil, aenderungFehlt: nil),
            gebucht: [],
            rest: Rest(folge: 0, inhalt: nil)
        )
    }

    /// Alle Kennungen, geloeschte auch. Jede gibt es im ganzen Protokoll nur einmal.
    var kennungen: [UUID] {
        eintraege.map(\.jetzt.id) + pumpe.map(\.id) + fingertests.map(\.id) + umstaende.map(\.id) + notizen.map(\.id)
    }
}

extension Protokoll: Speicherbar {
    public static let format = 1

    /// Kommt Format 2, steht hier unter `1`, was sich aendert. Wie das geht, zeigt `FormatTests`.
    static let umrechnungen: [Int: Umrechnung] = [:]

    public init(daten: Data, felder alte: [String: JSONWert], format: Int) throws {
        let gelesen = try Umschlag<Protokoll>.lies(alte, format: format, regel: "protokoll", Self.umrechnungen, daten: daten)
        if let mangel = gelesen.mangel {
            throw Formfehler(stelle: mangel)
        }
        self = gelesen
    }

    public func daten() throws -> Data {
        try Umschlag(self).daten()
    }

    /// Was in keinem Stand vorkommen darf. Gilt beim Lesen und, weil jeder Stand vor dem Schreiben
    /// zur Probe gelesen wird, auch beim Schreiben.
    private var mangel: String? {
        // Die obere Grenze ist weit weg. Ohne sie stuerzte die App bei einer kaputten Zahl beim Weiterzaehlen ab.
        guard (1...1_000_000_000).contains(stand) else {
            return "Standnummer"
        }
        guard Rest.erlaubteFolge.contains(rest.folge) else {
            return "Folge"
        }
        guard !zeitzonen.staende.isEmpty else {
            return "keine Zeitzone"
        }
        guard Set(kennungen).count == kennungen.count else {
            return "Kennung doppelt"
        }
        guard Set(gebucht.map(\.nummer)).count == gebucht.count else {
            return "Auftragsnummer doppelt"
        }
        guard Set(tage.map(\.datum)).count == tage.count else {
            return "Tag doppelt"
        }
        return nil
    }
}
