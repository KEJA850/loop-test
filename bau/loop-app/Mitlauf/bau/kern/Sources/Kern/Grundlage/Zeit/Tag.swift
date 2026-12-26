/// Ein Tag ohne Uhrzeit, geschrieben als `2027-01-30`. Geht von 1970 bis 2099.
///
/// Gerechnet wird mit der Nummer des Tages seit dem 1.1.1970. In dieser Zeit ist jedes vierte
/// Jahr ein Schaltjahr, auch 2000, darum braucht es keine weitere Regel.
public struct Tag: Hashable, Comparable, Sendable {
    public let jahr: Int
    public let monat: Int
    public let tag: Int

    static let letzteNummer = 47_481

    public init?(jahr: Int, monat: Int, tag: Int) {
        guard (1970...2099).contains(jahr), (1...12).contains(monat) else {
            return nil
        }
        guard let laenge = Self.monatslaengen(jahr).dropFirst(monat - 1).first else {
            return nil
        }
        guard (1...laenge).contains(tag) else {
            return nil
        }
        self.jahr = jahr
        self.monat = monat
        self.tag = tag
    }

    /// Der wievielte Tag seit dem 1.1.1970, der erste ist 0.
    init?(nummer: Int) {
        guard (0...Self.letzteNummer).contains(nummer) else {
            return nil
        }
        self.init(gepruefteNummer: nummer)
    }

    /// Nur mit einer Nummer von 0 bis `letzteNummer` aufrufen.
    init(gepruefteNummer nummer: Int) {
        // Vier Jahre haben immer 1461 Tage. Gezaehlt wird ab dem 1.1.1969, damit das Schaltjahr hinten steht.
        let seit1969 = nummer + 365
        let vierer = seit1969 / 1461
        let imVierer = seit1969 % 1461
        let jahrImVierer = min(imVierer / 365, 3)
        jahr = 1969 + vierer * 4 + jahrImVierer
        var rest = imVierer - jahrImVierer * 365
        var gefunden = 1
        for laenge in Self.monatslaengen(jahr) {
            if rest < laenge {
                break
            }
            rest -= laenge
            gefunden += 1
        }
        monat = gefunden
        tag = rest + 1
    }

    public init?(text: String) {
        var leser = Textleser(text)
        guard let gelesen = Tag(leser: &leser), leser.istAmEnde else {
            return nil
        }
        self = gelesen
    }

    init?(leser: inout Textleser) {
        guard let jahr = leser.ziffern(4),
              leser.zeichen(Zeichen.strich),
              let monat = leser.ziffern(2),
              leser.zeichen(Zeichen.strich),
              let tag = leser.ziffern(2) else {
            return nil
        }
        self.init(jahr: jahr, monat: monat, tag: tag)
    }

    public var nummer: Int {
        let schalttageDavor = (jahr - 1969) / 4
        let monateDavor = Self.monatslaengen(jahr).prefix(monat - 1).reduce(0, +)
        return (jahr - 1970) * 365 + schalttageDavor + monateDavor + tag - 1
    }

    public var text: String {
        String(jahr) + "-" + mitNullen(monat, stellen: 2) + "-" + mitNullen(tag, stellen: 2)
    }

    /// „Gestern“ ist `verschoben(umTage: -1)`, auch in der Nacht der Zeitumstellung.
    public func verschoben(umTage anzahl: Int) -> Tag? {
        // `&+` laeuft bei riesigen Zahlen ins Minus, und dort gibt es keinen Tag.
        Tag(nummer: nummer &+ anzahl)
    }

    public func tage(bis spaeter: Tag) -> Int {
        spaeter.nummer - nummer
    }

    public static func < (links: Tag, rechts: Tag) -> Bool {
        links.nummer < rechts.nummer
    }

    private static func monatslaengen(_ jahr: Int) -> [Int] {
        let februar = jahr.isMultiple(of: 4) ? 29 : 28
        return [31, februar, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    }
}

extension Tag: Codable {
    public init(from decoder: Decoder) throws {
        let behaelter = try decoder.singleValueContainer()
        let text = try behaelter.decode(String.self)
        guard let tag = Tag(text: text) else {
            throw DecodingError.dataCorruptedError(in: behaelter, debugDescription: "kein Tag: \(text)")
        }
        self = tag
    }

    public func encode(to encoder: Encoder) throws {
        var behaelter = encoder.singleValueContainer()
        try behaelter.encode(text)
    }
}
