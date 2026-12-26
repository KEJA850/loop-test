import Foundation

/// Die 25 Werte der naechsten sechs Stunden fuer „Wirkt noch“ (bruecke.md 4.1), aus Loops Zeitreihen im Abstand von 5 Minuten.
enum Wirkungskurve {
    static let anzahl = 25
    static let schritt: TimeInterval = 15 * 60
    static let dauer = schritt * Double(anzahl - 1)
    /// So weit muss Loops Zeitreihe an beiden Seiten darueber hinausgehen, damit auch der erste und der letzte Wert Nachbarn haben.
    static let rand: TimeInterval = 5 * 60

    struct Punkt: Equatable {
        var zeit: Date
        var wert: Double
    }

    /// Wie Loop bei `insulinOnBoard(at:)`: der groessere der zwei Nachbarn (DoseStore.swift:1288-1310).
    static func insulin(_ punkte: [Punkt], ab jetzt: Date) -> [Double] {
        zeiten(ab: jetzt).map { zeit in
            let nachbarn = [punkte.last { $0.zeit <= zeit }, punkte.first { $0.zeit > zeit }].compactMap { $0?.wert }
            return nachbarn.max() ?? 0
        }
    }

    /// Wie Loop bei `carbsOnBoard(at:)`: der letzte Wert davor (CarbStore.swift:1012-1026).
    static func essen(_ punkte: [Punkt], ab jetzt: Date) -> [Double] {
        zeiten(ab: jetzt).map { zeit in
            punkte.last { $0.zeit <= zeit }?.wert ?? 0
        }
    }

    private static func zeiten(ab jetzt: Date) -> [Date] {
        (0..<anzahl).map { jetzt.addingTimeInterval(Double($0) * schritt) }
    }
}
