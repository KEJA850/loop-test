#if PRUEFBAU
import Foundation

/// Erfundener Zucker fuer „Jede Minute ein neuer Wert“ (T21a).
enum Spielwerte {
    /// Eine Welle zwischen 80 und 200 mg/dL, eine Runde in 3 Stunden.
    static func mgdl(minute: Int) -> Int {
        Int((140 + 60 * sin(Double(minute) / 180 * 2 * .pi)).rounded())
    }

    /// Der Pfeil passt zur Welle, mit den Grenzen aus G7GlucoseMessage.swift:33-54.
    static func pfeil(minute: Int) -> Zuckerpfeil {
        pfeil(jeMinute: Double(mgdl(minute: minute + 1) - mgdl(minute: minute - 1)) / 2)
    }

    static func pfeil(jeMinute aenderung: Double) -> Zuckerpfeil {
        switch aenderung {
        case ...(-3): return .sinktSehrSchnell
        case ...(-2): return .sinktSchnell
        case ...(-1): return .sinkt
        case ..<1: return .stabil
        case ..<2: return .steigt
        case ..<3: return .steigtSchnell
        default: return .steigtSehrSchnell
        }
    }
}

/// Schalter, die erst beim naechsten App-Start wirken.
enum Protokollstoerung: Int, CaseIterable {
    case keine
    case neuestes
    case alleVier

    private static let merker = "pruefbau.protokoll_beim_start"

    static var naechsterStart: Protokollstoerung {
        get { Protokollstoerung(rawValue: UserDefaults.standard.integer(forKey: merker)) ?? .keine }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: merker) }
    }

    /// Bevor irgendjemand das Protokoll liest. Wirkt genau einmal.
    static func wende(auf ordner: URL) {
        let stoerung = naechsterStart
        naechsterStart = .keine
        let namen = ["protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json"]
        let gemeint = stoerung == .keine ? [] : stoerung == .neuestes ? Array(namen.prefix(1)) : namen
        for name in gemeint {
            Datenbankstoerung.mache(ordner.appendingPathComponent(name))
        }
    }
}

/// So tun, als waere der Bau aelter.
enum Bautagstoerung {
    private static let merker = "pruefbau.bau_ist_alt"
    static let stufen = [0, 60, 75]

    static var tage: Int {
        get { UserDefaults.standard.integer(forKey: merker) }
        set { UserDefaults.standard.set(newValue, forKey: merker) }
    }
}
#endif
