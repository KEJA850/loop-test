import Foundation

/// Was App und Live-Anzeige beim Zucker gleich sagen (Bauplan T18a, T24). Die Seite hat dieselben Grenzen in `regeln.js`,
/// Pruefung 8 der Vorpruefung vergleicht beide.
enum Zuckeranzeige {
    /// Ab so vielen Minuten steht „– –“ da.
    static let hoechstensMinuten = 15
    /// Das gruene Band der Kurve, in mg/dL. Nur Woerter, kein Alarm.
    static let zielband = 70...180
    static let ohneWert = "– –"
    static let einheit = "mg/dL"

    /// „tief“, „hoch“ oder nichts. Steht vor der Richtung: „tief, sinkt“.
    static func wort(mgdl: Int) -> String {
        mgdl < zielband.lowerBound ? "tief" : mgdl > zielband.upperBound ? "hoch" : ""
    }

    /// Sonst steht „– –“ da.
    static func zeigtZahl(nachMinuten minuten: Int) -> Bool {
        minuten < hoechstensMinuten
    }

    /// Dieselbe Grenze mit zwei Zeitpunkten. Liegt der Wert ueber eine Minute in der Zukunft, hat jemand die Uhr
    /// zurueckgestellt, und wie alt er ist, weiss niemand.
    static func zeigtZahl(gemessen: Date, jetzt: Date) -> Bool {
        let alter = jetzt.timeIntervalSince(gemessen)
        return alter >= -60 && zeigtZahl(nachMinuten: Int((max(0, alter) / 60).rounded(.down)))
    }
}

/// Die sieben Pfeile des Sensors, mit denselben Nummern wie `GlucoseTrend` in LoopKit.
///
/// `GlucoseTrend.symbol` passt nicht: Hinter zwei seiner Pfeile steht ein unsichtbares Zeichen, das die Seite ablehnt.
enum Zuckerpfeil: Int, CaseIterable, Sendable {
    case steigtSehrSchnell = 1
    case steigtSchnell
    case steigt
    case stabil
    case sinkt
    case sinktSchnell
    case sinktSehrSchnell

    var zeichen: String {
        switch self {
        case .steigtSehrSchnell: return "\u{21C8}"
        case .steigtSchnell: return "\u{2191}"
        case .steigt: return "\u{2197}"
        case .stabil: return "\u{2192}"
        case .sinkt: return "\u{2198}"
        case .sinktSchnell: return "\u{2193}"
        case .sinktSehrSchnell: return "\u{21CA}"
        }
    }

    var wort: String {
        switch self {
        case .steigtSehrSchnell: return "steigt sehr schnell"
        case .steigtSchnell: return "steigt schnell"
        case .steigt: return "steigt"
        case .stabil: return "stabil"
        case .sinkt: return "sinkt"
        case .sinktSchnell: return "sinkt schnell"
        case .sinktSehrSchnell: return "sinkt sehr schnell"
        }
    }
}
