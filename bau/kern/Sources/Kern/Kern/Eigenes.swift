import Foundation

public enum Design: String, Codable, Sendable {
    case klar
    case zitrone
    case tagebuch
    case kontrast
}

public enum Modus: String, Codable, Sendable {
    case auto
    case hell
    case dunkel
}

public struct Lieblingsessen: Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var gramm: Int
    public var tempo: Tempo
}

public struct Aussehen: Codable, Equatable, Sendable {
    public var design: Design
    public var modus: Modus
    /// Zucker auf dem Sperrbildschirm.
    public var aussen: Bool
    /// `seite://app/bild/<Kennung>.jpg`. Jedes Foto bekommt eine neue Kennung, sonst zeigt die Seite das alte.
    @OderNull public var bild: String?
}

/// `eigenes.json`: was nur die App betrifft und nie in die Datendatei kommt.
public struct Eigenes: Codable, Equatable, Sendable {
    public var lieblingsessen: [Lieblingsessen]
    /// Diese Arten stehen bei der Notiz nicht zur Wahl.
    public var artenWeg: [Umstandsart]
    public var aussehen: Aussehen

    static func abWerk(aussen: Bool) -> Eigenes {
        let aussehen = Aussehen(design: .klar, modus: .auto, aussen: aussen, bild: nil)
        return Eigenes(lieblingsessen: [], artenWeg: [], aussehen: aussehen)
    }

    // MARK: Aendern

    /// Gibt es die Kennung schon, bleibt es an seinem Platz.
    mutating func setze(_ neu: Lieblingsessen) {
        guard lieblingsessen.contains(where: { $0.id == neu.id }) else {
            lieblingsessen.append(neu)
            return
        }
        lieblingsessen = lieblingsessen.map { $0.id == neu.id ? neu : $0 }
    }

    mutating func zeige(_ art: Umstandsart, _ zeigen: Bool) {
        artenWeg = artenWeg.filter { $0 != art } + (zeigen ? [] : [art])
    }

    // MARK: Foto

    private static let vorne = "seite://app/bild/"
    private static let hinten = ".jpg"

    /// Die Kennung im Namen der Bilddatei.
    var bild: UUID? {
        get {
            aussehen.bild.flatMap { UUID(uuidString: String($0.dropFirst(Self.vorne.count).dropLast(Self.hinten.count))) }
        }
        set {
            aussehen.bild = newValue.map { Self.vorne + $0.uuidString + Self.hinten }
        }
    }
}

extension Eigenes: Speicherbar {
    public static let format = 1

    static let umrechnungen: [Int: Umrechnung] = [:]

    public init(daten: Data, felder alte: [String: JSONWert], format: Int) throws {
        self = try Umschlag<Eigenes>.lies(alte, format: format, regel: "eigenes", Self.umrechnungen)
    }

    public func daten() throws -> Data {
        try Umschlag(self).daten()
    }
}
