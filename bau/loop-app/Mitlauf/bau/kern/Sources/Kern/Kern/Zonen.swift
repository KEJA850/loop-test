import Foundation

/// Eine Zeitzone fuer die Seite: ab wann sie welchen Abstand hatte. JavaScripts eigene hinkt nach einer Reise nach.
struct Zonenzeile: Encodable, Equatable, Sendable {
    struct Abstandszeile: Encodable, Equatable, Sendable {
        let ab: Zeitpunkt
        /// In Minuten.
        let abstand: Int
    }

    let zone: String
    let abstaende: [Abstandszeile]

    /// In so kurzer Zeit stellt keine Zeitzone zweimal um.
    private static let schritt: TimeInterval = 6 * 3600

    /// `nil`, wenn es in dieser Zone keinen brauchbaren Abstand gibt.
    init?(_ zone: TimeZone, von: Date, bis: Date) {
        self.zone = zone.identifier
        var zeilen = [Self.zeile(zone, von)]
        var stelle = von
        while stelle < bis {
            let naechste = min(stelle + Self.schritt, bis)
            if zone.secondsFromGMT(for: stelle) != zone.secondsFromGMT(for: naechste) {
                zeilen.append(Self.zeile(zone, Self.umstellung(zone, stelle, naechste)))
            }
            stelle = naechste
        }
        abstaende = zeilen.compactMap { $0 }
        guard !abstaende.isEmpty, abstaende.count == zeilen.count else {
            return nil
        }
    }

    private static func zeile(_ zone: TimeZone, _ datum: Date) -> Abstandszeile? {
        Zeitpunkt(datum: datum, zone: zone).map { Abstandszeile(ab: $0, abstand: $0.abstandInMinuten) }
    }

    /// Der Moment der Umstellung, auf die Tausendstelsekunde: `davor` hat noch den alten Abstand, `danach` den neuen.
    private static func umstellung(_ zone: TimeZone, _ davor: Date, _ danach: Date) -> Date {
        var links = Int((davor.timeIntervalSince1970 * 1000).rounded(.down))
        var rechts = Int((danach.timeIntervalSince1970 * 1000).rounded(.up))
        let alt = zone.secondsFromGMT(for: davor)
        while rechts - links > 1 {
            let mitte = (links + rechts) / 2
            if zone.secondsFromGMT(for: Date(timeIntervalSince1970: Double(mitte) / 1000)) == alt {
                links = mitte
            } else {
                rechts = mitte
            }
        }
        return Date(timeIntervalSince1970: Double(rechts) / 1000)
    }

    /// Die jetzige zuerst, danach jede andere aus dem Protokoll einmal, die juengste zuerst (bruecke.md 4.1).
    static func liste(_ lage: Lage, _ p: Protokoll?) -> [Zonenzeile] {
        let tag: TimeInterval = 24 * 3600
        let von = (p?.testBeginn ?? lage.jetzt).datum - tag
        let bis = lage.jetzt.datum + tag
        var namen: Set<String> = []
        return ([lage.zone] + (p?.zeitzonen.alleZonen ?? []))
            .filter { namen.insert($0.identifier).inserted }
            .compactMap { Zonenzeile($0, von: min(von, bis), bis: bis) }
    }
}
