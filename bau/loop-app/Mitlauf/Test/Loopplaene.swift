import Foundation
import Kern

/// Die Werte aus dem Protokoll, umgerechnet in das, was Loop haben will (Bauplan T12). Zucker bleibt mg/dL.
struct Loopplaene: Equatable {
    struct Zeile: Equatable {
        /// Sekunden nach Mitternacht, nach der Uhr der Pumpe.
        var ab: TimeInterval
        var wert: Double
    }

    struct Bereich: Equatable {
        var ab: TimeInterval
        var von: Double
        var bis: Double
    }

    /// Steht an jedem Plan. Ohne sie naehme Loop still die des iPhones.
    let zone: TimeZone
    let basalrate: [Zeile]
    let kohlenhydrate: [Zeile]
    let korrekturfaktor: [Zeile]
    let korrekturbereich: [Bereich]
    let sicherheitsgrenze: Double
    let maximalerBolus: Double
    let maximaleBasalrate: Double
    let insulin: Insulinname

    /// `nil`, sobald irgendetwas nicht stimmt. Halb gefuellte Werte lassen Loop abstuerzen, darum alle oder keine.
    init?(_ werte: Loopwerte) {
        guard let zone = TimeZone(secondsFromGMT: werte.pumpenuhr * 60), zone.secondsFromGMT() == werte.pumpenuhr * 60,
              let basalrate = Self.zeilen(werte, .basalrate, 0...30),
              let kohlenhydrate = Self.zeilen(werte, .kohlenhydrate, 0.1...500),
              let korrekturfaktor = Self.zeilen(werte, .korrekturfaktor, 1...1000),
              let korrekturbereich = Self.bereiche(werte),
              let sicherheitsgrenze = Self.einzeln(werte, .sicherheitsgrenze, 1...1000),
              let maximalerBolus = Self.einzeln(werte, .maximalerBolus, 0...30),
              let maximaleBasalrate = Self.einzeln(werte, .maximaleBasalrate, 0...30) else {
            return nil
        }
        self.zone = zone
        self.basalrate = basalrate
        self.kohlenhydrate = kohlenhydrate
        self.korrekturfaktor = korrekturfaktor
        self.korrekturbereich = korrekturbereich
        self.sicherheitsgrenze = sicherheitsgrenze
        self.maximalerBolus = maximalerBolus
        self.maximaleBasalrate = maximaleBasalrate
        insulin = werte.insulin
    }

    /// Die Grenzen hier sind weit. Ob ein Wert zu ihr passt, prueft der Kern. Hier geht es nur darum, dass Loop damit rechnen kann.
    private static func zeilen(_ werte: Loopwerte, _ name: Wertname, _ erlaubt: ClosedRange<Double>) -> [Zeile]? {
        guard let roh = geordnet(werte, name, zahlen: 1), roh.allSatisfy({ erlaubt.contains($0.zahlen[0]) }) else {
            return nil
        }
        return roh.map { Zeile(ab: $0.ab, wert: $0.zahlen[0]) }
    }

    private static func bereiche(_ werte: Loopwerte) -> [Bereich]? {
        guard let roh = geordnet(werte, .korrekturbereich, zahlen: 2),
              roh.allSatisfy({ (1...1000).contains($0.zahlen[0]) && $0.zahlen[0] <= $0.zahlen[1] && $0.zahlen[1] <= 1000 }) else {
            return nil
        }
        return roh.map { Bereich(ab: $0.ab, von: $0.zahlen[0], bis: $0.zahlen[1]) }
    }

    private static func einzeln(_ werte: Loopwerte, _ name: Wertname, _ erlaubt: ClosedRange<Double>) -> Double? {
        guard let zeilen = zeilen(werte, name, erlaubt), zeilen.count == 1 else {
            return nil
        }
        return zeilen[0].wert
    }

    /// Ab Mitternacht, aufsteigend, keine Uhrzeit doppelt.
    private static func geordnet(_ werte: Loopwerte, _ name: Wertname, zahlen: Int) -> [(ab: TimeInterval, zahlen: [Double])]? {
        guard let zeilen = werte.werte[name], !zeilen.isEmpty else {
            return nil
        }
        var aus: [(ab: TimeInterval, zahlen: [Double])] = []
        for zeile in zeilen {
            guard let ab = sekunden(zeile.ab), zeile.zahlen.count == zahlen, ab > (aus.last?.ab ?? -1) else {
                return nil
            }
            aus.append((ab, zeile.zahlen))
        }
        return aus[0].ab == 0 ? aus : nil
    }

    /// „06:30“ wird 23400.
    private static func sekunden(_ text: String) -> TimeInterval? {
        let teile = text.split(separator: ":", omittingEmptySubsequences: false)
        guard teile.count == 2, teile.allSatisfy({ $0.utf8.count == 2 && $0.utf8.allSatisfy((48...57).contains) }),
              let stunde = Int(teile[0]), let minute = Int(teile[1]), stunde < 24, minute < 60 else {
            return nil
        }
        return TimeInterval(stunde * 3600 + minute * 60)
    }
}
