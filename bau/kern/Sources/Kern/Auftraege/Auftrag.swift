import Foundation

/// Ein Auftrag der Seite, fertig gelesen. Was hier durchkommt, hat die richtige Form.
public struct Auftrag: Sendable {
    /// Die Fassung der Bruecke, die dieser Kern versteht.
    private static let bruecke = JSONWert.zahl(1)

    /// Diese Felder setzt nur der Kern. Schickt die Seite eines, ist etwas faul.
    private static let nurVomKern: Set<String> = [
        "loop", "ie", "vergleich", "ohne_vergleich", "eingabe", "frueher", "bewertungen", "stand", "ende_eingabe", "geplant", "nur",
    ]

    private static let nurVonDerSeite: Set<String> = ["laden", "sichern"]

    private static let nurAusDerApp: Set<String> = ["zahl_eintragen"]

    private struct Umschlag: Codable {
        let bruecke: Int
        let auftrag: String
        let nummer: UUID
        let jetzt: Zeitpunkt
        let basis: Int
        let danach: Rest
        let inhalt: JSONWert
    }

    public let nummer: UUID
    public let name: String
    /// Die Uhr der Seite, als sie ihn schickte.
    let jetzt: Zeitpunkt
    /// Die Standnummer, die sie dabei vor sich hatte.
    let basis: Int
    /// Was danach noch offen im Blatt steht. Es wird im selben Schreibvorgang gesichert.
    let danach: Rest
    let handlung: any Handlung
    let abdruck: String

    /// Die Form jedes Auftrags, in dieser Reihenfolge: bekannt, nichts vom Kern darin, jedes Feld da und keines zu viel.
    /// - Parameter kennt: ob es fuer diesen Namen ueberhaupt etwas zu tun gibt.
    static func geprueft(_ daten: Data, kennt: (String) -> Bool) throws(Ablehnung) -> [String: JSONWert] {
        guard case .felder(let felder)? = Self.roh(daten) else {
            throw Ablehnung(.feld)
        }
        let name = Self.name(daten)
        guard !Self.nurAusDerApp.contains(name) else {
            throw Ablehnung(.nurKern, "auftrag")
        }
        guard felder["bruecke"] == Self.bruecke else {
            throw Ablehnung(.unbekannt, "bruecke")
        }
        guard kennt(name) else {
            throw Ablehnung(.unbekannt, "auftrag")
        }
        // In einer Sicherung steht nur, was die Seite selbst getippt hat.
        if !Self.nurVonDerSeite.contains(name), let fremdes = Self.nurVomKern.sorted().first(where: { Self.steht($0, in: felder["inhalt"]) }) {
            throw Ablehnung(.nurKern, fremdes)
        }
        if let verstoss = Vertrag.verstoss(gegenAuftrag: name, .felder(felder)) {
            throw Ablehnung(verstoss.grund, verstoss.stelle)
        }
        return felder
    }

    /// Dieselbe Pruefung, dazu die Grenzen und alles, was nur beim Buchen zaehlt.
    public init(daten: Data, handlungen: Handlungen) throws(Ablehnung) {
        _ = try Self.geprueft(daten, kennt: { handlungen.art($0) != nil })
        name = Self.name(daten)
        guard let art = handlungen.art(name) else {
            throw Ablehnung(.unbekannt, "auftrag")
        }
        let umschlag = try Self.lies(Umschlag.self, aus: daten, ort: "")
        guard umschlag.basis >= 1 else {
            throw Ablehnung(.grenze, "basis")
        }
        guard Rest.erlaubteFolge.contains(umschlag.danach.folge) else {
            throw Ablehnung(.grenze, "danach.folge")
        }
        if let verstoss = Sicherung.verstoss(umschlag.danach.inhalt) {
            throw Ablehnung(verstoss.grund, "danach.inhalt." + verstoss.stelle)
        }
        guard case .felder = umschlag.inhalt, let inhalt = try? Form.schreibe(umschlag.inhalt) else {
            throw Ablehnung(.feld, "inhalt")
        }
        handlung = try Self.lies(art, aus: inhalt, ort: "inhalt.")

        nummer = umschlag.nummer
        jetzt = umschlag.jetzt
        basis = umschlag.basis
        danach = umschlag.danach
        abdruck = Abdruck.fnv1a(Data(JSONWert.liste([.text(name), umschlag.inhalt]).festerText.utf8))
    }

    private static func lies<Inhalt: Codable>(_ art: Inhalt.Type, aus daten: Data, ort: String) throws(Ablehnung) -> Inhalt {
        do throws(Formfehler) {
            return try Form.lies(art, aus: daten)
        } catch {
            throw Ablehnung(.feld, ort + error.stelle)
        }
    }

    /// Steht das Feld in `inhalt` oder in `inhalt.neu`?
    private static func steht(_ name: String, in inhalt: JSONWert?) -> Bool {
        guard case .felder(let felder)? = inhalt else {
            return false
        }
        return felder.keys.contains(name) || steht(name, in: felder["neu"])
    }

    private static func roh(_ daten: Data) -> JSONWert? {
        JSONLeser.lies(daten)
    }

    // MARK: Fuer die Antwort, auch wenn der Auftrag sonst nichts taugt

    /// `nil`, wenn sie nicht lesbar ist. Kleinbuchstaben gelten nicht, sonst faende die Seite ihre Nummer nicht wieder.
    static func nummer(_ daten: Data) -> UUID? {
        guard case .felder(let felder)? = roh(daten), case .text(let text)? = felder["nummer"] else {
            return nil
        }
        return UUID(uuidString: text).flatMap { $0.uuidString == text ? $0 : nil }
    }

    static func name(_ daten: Data) -> String {
        guard case .felder(let felder)? = roh(daten), case .text(let text)? = felder["auftrag"] else {
            return ""
        }
        return String(text.prefix(40))
    }
}
