import Foundation

public enum Pumpenart: String, Codable, Sendable {
    case pausiert
    case weniger
    case mehr
}

public struct Pumpenaenderung: Codable, Equatable, Sendable {
    public var id: UUID
    public var art: Pumpenart
    public var beginn: Zeitpunkt
    /// Leer nur bei einer offenen Pause.
    @OderNull public var ende: Zeitpunkt?
    @OderNull public var endeEingabe: Zeitpunkt?
    @OderNull public var geplant: Zeitpunkt?
    @OderNull public var rate: Double?
    @OderNull public var prozent: Int?
    public var eingabe: Zeitpunkt
    @OderNull public var geloescht: Zeitpunkt?
}

public struct Fingertest: Codable, Equatable, Sendable {
    public var id: UUID
    public var zeit: Zeitpunkt
    /// mg/dL
    public var wert: Int
    public var eingabe: Zeitpunkt
    @OderNull public var geloescht: Zeitpunkt?
}

public enum Wertname: String, Codable, Sendable {
    case basalrate = "Basalrate"
    case kohlenhydrate = "Kohlenhydrate zu Insulin"
    case korrekturfaktor = "Korrekturfaktor"
    case korrekturbereich = "Korrekturbereich"
    case sicherheitsgrenze = "Sicherheitsgrenze"
    case maximalerBolus = "Maximaler Bolus"
    case maximaleBasalrate = "Maximale Basalrate"
}

/// Eine Zeile wie `["06:00", 0.95]`, beim Korrekturbereich `["06:00", von, bis]`.
public struct Wertzeile: Equatable, Sendable {
    /// Uhrzeit an der Pumpe.
    public var ab: String
    public var zahlen: [Double]
}

extension Wertzeile: Codable {
    public init(from decoder: Decoder) throws {
        var liste = try decoder.unkeyedContainer()
        ab = try liste.decode(String.self)
        zahlen = []
        while !liste.isAtEnd {
            zahlen.append(try liste.decode(Double.self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var liste = encoder.unkeyedContainer()
        try liste.encode(ab)
        for zahl in zahlen {
            try liste.encode(zahl)
        }
    }
}

/// Jede Aenderung ist ein neuer Stand. `nur`: zurueckgenommen oder nur durch Berichtigen entstanden (T12).
public struct Wertstand: Codable, Equatable, Sendable {
    public var name: Wertname
    public var ab: Zeitpunkt
    public var eingabe: Zeitpunkt
    public var zeilen: [Wertzeile]
    public var nur: Bool
}

public enum Insulinname: String, Codable, Sendable {
    case novoRapid = "NovoRapid"
    case humalog = "Humalog"
    case apidra = "Apidra"
    case fiasp = "Fiasp"
    case lyumjev = "Lyumjev"
}

public struct Insulinstand: Codable, Equatable, Sendable {
    public var name: Insulinname
    public var ab: Zeitpunkt
    public var eingabe: Zeitpunkt
    public var nur: Bool
}

public struct Pumpenuhrstand: Codable, Equatable, Sendable {
    /// Uhr der Pumpe minus Weltzeit, in Minuten.
    public var abstand: Int
    public var ab: Zeitpunkt
    public var eingabe: Zeitpunkt
    public var nur: Bool
}

public enum Umstandsart: String, Codable, Sendable {
    case sport
    case krank
    case auswaerts
    case periode
    case stress
    case alkohol
    case schwer
    case pod
    case eigene
}

public struct Umstand: Codable, Equatable, Sendable {
    public var id: UUID
    public var art: Umstandsart
    public var beginn: Zeitpunkt
    @OderNull public var ende: Zeitpunkt?
    public var eingabe: Zeitpunkt
    @OderNull public var geloescht: Zeitpunkt?
}

public struct Notiz: Codable, Equatable, Sendable {
    public var id: UUID
    public var zeit: Zeitpunkt
    public var seite: String
    public var text: String
    public var zucker: String
    @OderNull public var umstand: UUID?
    public var eingabe: Zeitpunkt
    @OderNull public var geaendert: Zeitpunkt?
    @OderNull public var geloescht: Zeitpunkt?
}

public struct BesondererTag: Codable, Equatable, Sendable {
    public var datum: Tag
    public var besonders: Bool
}

/// Was in der Einrichtung schon beantwortet ist. Danach leer.
public struct Einrichtung: Codable, Equatable, Sendable {
    public struct Wert: Codable, Equatable, Sendable {
        public var name: Wertname
        public var zeilen: [Wertzeile]
    }

    public struct Uhr: Codable, Equatable, Sendable {
        /// Uhr der Pumpe minus Weltzeit, in Minuten.
        public var abstand: Int
        /// Wann sie geantwortet hat.
        public var um: Zeitpunkt
    }

    public var schritt: Int
    @OderNull public var insulin: Insulinname?
    public var werte: [Wert]
    @OderNull public var pumpenuhr: Uhr?
}

/// Kleine Dinge, die nur die App braucht. Sie kommen nie in die Datendatei.
public struct Merker: Codable, Equatable, Sendable {
    public struct UhrAntwort: Codable, Equatable, Sendable {
        public var um: Zeitpunkt
        public var iphoneAbstand: Int
        public var vomHinweis: Bool
        public var nachgefragt: Bool
    }

    @OderNull public var uhrAntwort: UhrAntwort?
    /// Seit wann „Deine letzte Aenderung fehlt vielleicht“ dasteht. Leer nach „Verstanden“.
    @OderNull public var aenderungFehlt: Zeitpunkt?
}

/// Ein erledigter Auftrag. Kommt dieselbe Nummer noch einmal, wird nichts ein zweites Mal gebucht.
public struct GebuchterAuftrag: Codable, Equatable, Sendable {
    public var nummer: UUID
    /// 16 Zeichen aus dem Inhalt des Auftrags.
    public var abdruck: String
    public var auftrag: String
    @OderNull public var id: UUID?
    public var um: Zeitpunkt
}

/// Was nach der Buchung noch offen im Blatt steht. Der Inhalt gehoert der Seite, der Kern reicht ihn nur durch.
public struct Rest: Codable, Equatable, Sendable {
    public var folge: Int
    @OderNull public var inhalt: [String: JSONWert]?

    /// Mehr Tipper gibt es nie. Ohne Grenze liefe das Weiterzaehlen bei einer kaputten Zahl ueber.
    static let erlaubteFolge = 0...1_000_000_000
}
