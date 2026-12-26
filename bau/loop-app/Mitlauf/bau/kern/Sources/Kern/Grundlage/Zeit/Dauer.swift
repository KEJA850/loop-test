/// Vergangene Zeit zwischen zwei Zeitpunkten. Keine Uhrzeit und keine nackte Zahl.
public struct Dauer: Hashable, Comparable, Sendable {
    public let tausendstel: Int

    /// Mehr als jede Zeit in der App, aber weit weg vom Ueberlauf. Groesseres wird darauf gekuerzt.
    private static let grenze = 1_000_000_000_000_000

    public static let null = Dauer(ungekuerzt: 0)

    private init(ungekuerzt: Int) {
        tausendstel = min(max(ungekuerzt, -Self.grenze), Self.grenze)
    }

    public static func tausendstel(_ anzahl: Int) -> Dauer {
        Dauer(ungekuerzt: anzahl)
    }

    public static func sekunden(_ anzahl: Int) -> Dauer {
        mal(anzahl, 1000)
    }

    public static func minuten(_ anzahl: Int) -> Dauer {
        mal(anzahl, 60 * 1000)
    }

    public static func stunden(_ anzahl: Int) -> Dauer {
        mal(anzahl, 3600 * 1000)
    }

    /// Ein Tag zu 24 Stunden. Fuer „gestern“ nicht geeignet, dafuer gibt es `Tag.verschoben`.
    public static func tage(_ anzahl: Int) -> Dauer {
        mal(anzahl, 24 * 3600 * 1000)
    }

    /// Mal rechnen ohne Absturz bei riesigen Zahlen.
    private static func mal(_ anzahl: Int, _ faktor: Int) -> Dauer {
        let ergebnis = anzahl.multipliedReportingOverflow(by: faktor)
        if ergebnis.overflow {
            return Dauer(ungekuerzt: anzahl < 0 ? -grenze : grenze)
        }
        return Dauer(ungekuerzt: ergebnis.partialValue)
    }

    public var umgekehrt: Dauer {
        Dauer(ungekuerzt: -tausendstel)
    }

    public var inSekunden: Double {
        Double(tausendstel) / 1000
    }

    public var inMinuten: Double {
        inSekunden / 60
    }

    public var inStunden: Double {
        inMinuten / 60
    }

    public static func < (links: Dauer, rechts: Dauer) -> Bool {
        links.tausendstel < rechts.tausendstel
    }
}

extension Dauer {
    public func plus(_ andere: Dauer) -> Dauer {
        .tausendstel(tausendstel + andere.tausendstel)
    }
}
