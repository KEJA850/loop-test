import Foundation

/// Ein Wert ueber den Tag, zum Beispiel die Basalrate. Er folgt der Uhr der Pumpe, nicht der des iPhones.
struct Tagesplan: Equatable, Sendable {
    private struct Zeile: Equatable {
        /// Minuten nach Mitternacht.
        let ab: Int
        let wert: Double
    }

    private static let minute = 60_000
    private static let tag = 24 * 60 * minute

    private let zeilen: [Zeile]
    /// Uhr der Pumpe minus Weltzeit, in Minuten.
    private let abstand: Int

    /// `nil`, wenn es keine Zeile gibt, die ab Mitternacht gilt. So etwas nimmt der Kern nie an.
    init?(_ zeilen: [Wertzeile], abstand: Int) {
        let gelesen = zeilen.compactMap { zeile -> Zeile? in
            guard let ab = Self.minuten(zeile.ab), let wert = zeile.zahlen.first else {
                return nil
            }
            return Zeile(ab: ab, wert: wert)
        }
        guard gelesen.count == zeilen.count, gelesen.first?.ab == 0 else {
            return nil
        }
        self.zeilen = gelesen
        self.abstand = abstand
    }

    private static func minuten(_ text: String) -> Int? {
        var leser = Textleser(text)
        guard let stunde = leser.ziffern(2), leser.zeichen(Zeichen.doppelpunkt), let minute = leser.ziffern(2), leser.istAmEnde else {
            return nil
        }
        return stunde * 60 + minute
    }

    /// Tausendstel seit 1970, so wie die Uhr der Pumpe zaehlt.
    private func anDerPumpe(_ zeit: Zeitpunkt) -> Int {
        zeit.tausendstel + abstand * Self.minute
    }

    func wert(um zeit: Zeitpunkt) -> Double {
        let minuten = anDerPumpe(zeit) % Self.tag / Self.minute
        return zeilen.last { $0.ab <= minuten }?.wert ?? 0
    }

    /// Wo zwischen den zwei Zeiten eine neue Zeile beginnt, ohne die zwei selbst.
    func grenzen(zwischen von: Zeitpunkt, und bis: Zeitpunkt) -> [Zeitpunkt] {
        guard von.istVor(bis) else {
            return []
        }
        let tage = (anDerPumpe(von) / Self.tag)...(anDerPumpe(bis) / Self.tag)
        return tage.flatMap { tag in
            zeilen.compactMap { zeile in
                let moment = tag * Self.tag + (zeile.ab - abstand) * Self.minute
                return Zeitpunkt(tausendstel: moment, abstand: von.abstand)
            }
        }
        .filter { $0.istNach(von) && $0.istVor(bis) }
    }
}
