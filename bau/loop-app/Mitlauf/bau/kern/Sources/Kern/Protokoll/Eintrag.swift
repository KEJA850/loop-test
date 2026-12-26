import Foundation

public enum Eintragsart: String, Codable, Sendable {
    case mahlzeit
    case korrektur
    case nurEssen = "nur_essen"
}

public enum Tempo: String, Codable, Sendable {
    case schnell
    case normal
    case langsam
}

public enum Womit: String, Codable, Sendable {
    case pumpe
    case pen
}

/// Loops Zahl hat drei Zustaende. `keiner` steht immer mit einem Grund.
public enum Vergleichszustand: String, Codable, Sendable {
    case rechnet
    case da
    case keiner
}

public enum OhneVergleich: String, Codable, Sendable {
    case nachtrag
    case verz
    case geaendert
    case finger
    case alt
    case keinsensor
    case lernt
    case unklar
}

public enum NullGrund: String, Codable, Sendable {
    case tief
    case unterBereich = "unter_bereich"
    case bereich
    case klein
}

public enum Note: String, Codable, Sendable {
    case zuWenig = "zu wenig"
    case passend
    case zuViel = "zu viel"
}

public struct Verzoegert: Codable, Equatable, Sendable {
    public struct Geplant: Codable, Equatable, Sendable {
        public var dosis: Double
        public var spaeter: Double
        public var dauerH: Double
    }

    public var spaeter: Double
    public var dauerH: Double
    @OderNull public var abgebrochen: Zeitpunkt?
    @OderNull public var geplant: Geplant?
}

/// Was Loop vorgeschlagen haette.
public struct Loopzahl: Codable, Equatable, Sendable {
    /// Zeit und Wert des Fingertests, in der Datei eine Liste mit zwei Stellen.
    public struct Fingerwert: Codable, Equatable, Sendable {
        public var zeit: Zeitpunkt
        public var wert: Int

        init(zeit: Zeitpunkt, wert: Int) {
            self.zeit = zeit
            self.wert = wert
        }

        public init(from decoder: Decoder) throws {
            var liste = try decoder.unkeyedContainer()
            zeit = try liste.decode(Zeitpunkt.self)
            wert = try liste.decode(Int.self)
        }

        public func encode(to encoder: Encoder) throws {
            var liste = encoder.unkeyedContainer()
            try liste.encode(zeit)
            try liste.encode(wert)
        }
    }

    public var ie: Double
    public var ieGenau: Double
    public var begrenzt: Bool
    @OderNull public var nullGrund: NullGrund?
    public var berechnet: Zeitpunkt
    public var zucker: Int
    @OderNull public var zuckerZeit: Zeitpunkt?
    public var insulinAktiv: Double
    public var essenAktiv: Double
    @OderNull public var fingertest: Fingerwert?
    @OderNull public var fingertestId: UUID?
}

public struct Bewertung: Codable, Equatable, Sendable {
    public var zeit: Zeitpunkt
    @OderNull public var note: Note?
}

/// Ein Eintrag, wie er zu einer Zeit aussah, ohne seine frueheren Staende.
public struct Eintragsstand: Codable, Equatable, Sendable {
    public var id: UUID
    public var art: Eintragsart
    /// Zeit der Dosis, bei „Nur Essen“ die Zeit des Essens.
    public var zeit: Zeitpunkt
    /// Wann er zum ersten Mal eingetragen wurde. Bleibt bei jeder Aenderung stehen.
    public var eingabe: Zeitpunkt
    @OderNull public var gramm: Int?
    @OderNull public var essenZeit: Zeitpunkt?
    @OderNull public var tempo: Tempo?
    public var gegenUnterzucker: Bool
    @OderNull public var dosis: Double?
    @OderNull public var womit: Womit?
    @OderNull public var verzoegert: Verzoegert?
    @OderNull public var vergleich: Vergleichszustand?
    @OderNull public var loop: Loopzahl?
    @OderNull public var ohneVergleich: OhneVergleich?
    @OderNull public var loopFehler: String?
    /// Die letzte gilt. Die Liste wird nie kuerzer.
    public var bewertungen: [Bewertung]
    @OderNull public var geloescht: Zeitpunkt?
}

public struct FruehererStand: Codable, Equatable, Sendable {
    /// Bis wann er galt, also wann geaendert wurde.
    public var bis: Zeitpunkt
    public var stand: Eintragsstand
}

/// Eine Dosis oder ein Essen mit allen frueheren Staenden. In der Datei liegt alles nebeneinander.
public struct Eintrag: Equatable, Sendable {
    public var jetzt: Eintragsstand
    public var frueher: [FruehererStand]
}

extension Eintrag: Codable {
    private enum Feld: String, CodingKey {
        case frueher
    }

    public init(from decoder: Decoder) throws {
        jetzt = try Eintragsstand(from: decoder)
        frueher = try decoder.container(keyedBy: Feld.self).decode([FruehererStand].self, forKey: .frueher)
    }

    public func encode(to encoder: Encoder) throws {
        try jetzt.encode(to: encoder)
        var behaelter = encoder.container(keyedBy: Feld.self)
        try behaelter.encode(frueher, forKey: .frueher)
    }
}
