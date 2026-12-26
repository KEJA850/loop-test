import Foundation

/// `gesendet.json`: was Kevin schon hat (T26). Fehlt die Datei oder ist sie kaputt, gilt alles als nie gesendet.
/// Eine Datei zu viel schadet nicht, eine zu wenig schon.
public struct Gesendet: Codable, Equatable, Sendable {
    public struct Zuletzt: Codable, Equatable, Sendable {
        public var um: Zeitpunkt
        /// Der ganze Inhalt von damals. Daraus kommt „Neu seitdem“.
        public var inhalt: [String: JSONWert]
    }

    public struct Ende: Codable, Equatable, Sendable {
        public var um: Zeitpunkt
        public var abdruck: String
        /// Kevin hat gesagt, dass alles da ist.
        public var bestaetigt: Bool
    }

    /// Jedes gelungene Senden mit AirDrop oder Nachrichten.
    @OderNull public var zuletzt: Zuletzt?
    /// Nur ein Senden ueber „Test beenden“.
    @OderNull public var ende: Ende?

    static let nie = Gesendet(zuletzt: nil, ende: nil)
}

extension Gesendet: Speicherbar {
    public static let format = 1

    static let umrechnungen: [Int: Umrechnung] = [:]

    public init(daten: Data, felder alte: [String: JSONWert], format: Int) throws {
        self = try Umschlag<Gesendet>.lies(alte, format: format, regel: "gesendet", Self.umrechnungen)
    }

    public func daten() throws -> Data {
        try Umschlag(self).daten()
    }
}

/// „Neu seitdem“ unter „Daten“.
struct NeuSeitdem: Equatable, Sendable {
    /// Noch nie gesendet.
    var alles: Bool
    var eintraege: Int
    var notizen: Int
    /// Sonst etwas, zum Beispiel ein Wert oder ein besonderer Tag.
    var sonst: Bool
}

/// Was in der Datei an Kevin stuende, ohne Sensorwerte und Durchgaenge, dazu die Notizen.
///
/// Daran sieht der Kern, ob sich seit dem Senden etwas geaendert hat. Es sind die Felder des Protokolls ohne alles, was
/// nie in die Datei kommt (bruecke.md 2.6), auch bei der Pumpe: In der Datei steht dort das ausgerechnete Ende. Loest eine
/// neue Umstellung die alte ab, zaehlten sonst zwei Eintraege als neu, obwohl sie nur einen gemacht hat.
/// `datendatei.py` prueft: Ist das hier gleich, ist auch die Datei gleich. Es geht also nie eine Aenderung verloren.
struct Sendestand: Equatable, Sendable {
    let inhalt: [String: JSONWert]
    let abdruck: String
    /// Je Notiz ihr ganzer Inhalt, nach Kennung.
    private let notizen: [String: JSONWert]

    init(_ p: Protokoll) {
        inhalt = Self.inhalt(p)
        abdruck = Abdruck.fnv1a(Data(JSONWert.liste([.text("datei"), .felder(inhalt)]).festerText.utf8))
        notizen = Self.nachKennung(inhalt["notizen"])
    }

    private static func inhalt(_ p: Protokoll) -> [String: JSONWert] {
        [
            "eintraege": .liste(p.eintraege.map(eintrag)),
            "zucker": .liste(p.fingertests.filter { $0.geloescht == nil }.map { test in
                .liste([.text(test.zeit.text), .zahl(Double(test.wert)), .text("f")])
            }),
            "pumpe": JSONWert(p.pumpe),
            "umstaende": JSONWert(p.umstaende),
            "tage": JSONWert(p.tage),
            "werte": .liste(p.werte.map { JSONWert($0).ohne("nur") }),
            "insulin": .liste(p.insulin.map { JSONWert($0).ohne("nur") }),
            "pumpenuhr": .liste(p.pumpenuhr.map { JSONWert($0).ohne("nur") }),
            "notizen": JSONWert(p.notizen.filter { $0.geloescht == nil }),
        ]
    }

    private static func eintrag(_ eintrag: Eintrag) -> JSONWert {
        guard case .felder(var felder) = stand(eintrag.jetzt) else {
            return .null
        }
        let frueher = eintrag.frueher.map { alt in
            JSONWert.felder(["bis": .text(alt.bis.text), "stand": stand(alt.stand)])
        }
        felder.updateValue(.liste(frueher), forKey: "frueher")
        return .felder(felder)
    }

    private static func stand(_ stand: Eintragsstand) -> JSONWert {
        guard case .felder(var felder) = JSONWert(stand).ohne("vergleich", "loop_fehler") else {
            return .null
        }
        if let loop = felder["loop"] {
            felder.updateValue(loop.ohne("fingertest_id"), forKey: "loop")
        }
        return .felder(felder)
    }

    private static func nachKennung(_ liste: JSONWert?) -> [String: JSONWert] {
        guard case .liste(let zeilen)? = liste else {
            return [:]
        }
        let paare = zeilen.compactMap { zeile -> (String, JSONWert)? in
            guard case .felder(let felder) = zeile, case .text(let id)? = felder["id"] else {
                return nil
            }
            return (id, zeile)
        }
        return Dictionary(paare, uniquingKeysWith: { erste, _ in erste })
    }

    // MARK: Vergleichen

    func neuSeit(_ zuletzt: Gesendet.Zuletzt?) -> NeuSeitdem {
        let alt = zuletzt?.inhalt ?? [:]
        let eintraege = ["eintraege", "pumpe", "zucker"].map { anders($0, alt).filter { !$0.istGeloescht }.count }.reduce(0, +)
        let notizen = anders("notizen", alt).count
        return NeuSeitdem(
            alles: zuletzt == nil,
            eintraege: eintraege,
            notizen: notizen,
            sonst: zuletzt != nil && eintraege == 0 && notizen == 0 && alt != inhalt
        )
    }

    /// Zeilen, die es damals so noch nicht gab.
    private func anders(_ name: String, _ alt: [String: JSONWert]) -> [JSONWert] {
        guard case .liste(let neue)? = inhalt[name] else {
            return []
        }
        guard case .liste(let alte)? = alt[name] else {
            return neue
        }
        // Verglichen wird der Text. Jede Zeile mit jeder waere nach drei Monaten zu langsam.
        let bekannt = Set(alte.map(\.festerText))
        return neue.filter { !bekannt.contains($0.festerText) }
    }

    /// Wie viele Schritte von „Test beenden“ erledigt sind.
    func testEnde(_ ende: Gesendet.Ende?) -> Int {
        guard let ende, ende.abdruck == abdruck else {
            return 0
        }
        return ende.bestaetigt ? 2 : 1
    }

    /// Hat Kevin diese Notiz schon, und zwar genau so?
    func stand(derNotiz id: UUID, gesendet: Gesendet.Zuletzt?) -> Notizstand {
        let id = id.uuidString
        let alte = Self.nachKennung(gesendet?.inhalt["notizen"])
        guard let damals = alte[id] else {
            return .nein
        }
        return damals == notizen[id] ? .ja : .fruehereFassung
    }
}

enum Notizstand: String, Encodable, Sendable {
    case nein
    case ja
    case fruehereFassung = "fruehere_fassung"
}

extension JSONWert {
    /// Derselbe Inhalt, wie er in der Datei steht.
    init(_ inhalt: some Encodable) {
        self = (try? Form.schreibe(inhalt)).flatMap { JSONLeser.lies($0) } ?? .null
    }

    func ohne(_ namen: String...) -> JSONWert {
        guard case .felder(let felder) = self else {
            return self
        }
        return .felder(felder.filter { !namen.contains($0.key) })
    }

    fileprivate var istGeloescht: Bool {
        guard case .felder(let felder) = self else {
            return false
        }
        return felder["geloescht"] ?? .null != .null
    }
}
