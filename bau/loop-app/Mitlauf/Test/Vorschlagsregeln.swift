import Foundation
import Kern

/// Was bei Loops Vorschlag zu entscheiden ist, ohne Loop selbst zu brauchen (Bauplan T16).
enum Vorschlagsregeln {
    /// Aelter darf weder der Sensorwert noch der Fingertest sein, genau 15 Minuten gelten noch (LoopCoreConstants.swift:14).
    static let frist: TimeInterval = 15 * 60

    enum Quelle: Equatable {
        case sensor
        case fingertest(Fingertest)
    }

    /// Es zaehlt die Zeit der Rechnung, nicht die der Dosis.
    static func quelle(sensor: Date?, fingertest: Fingertest?, jetzt: Date) -> Quelle {
        if let sensor, jetzt.timeIntervalSince(sensor) <= frist {
            return .sensor
        }
        guard let fingertest, (0...frist).contains(jetzt.timeIntervalSince(fingertest.zeit.datum)) else {
            return .sensor
        }
        return .fingertest(fingertest)
    }

    /// Warum Loop nicht rechnen konnte.
    enum Hindernis: Equatable {
        case keinZucker
        case zuckerZuAlt
        /// Mit Loops eigenem Wort, fuer den Abschnitt „Technik“. Nie mit einem Messwert darin.
        case anderes(String)
    }

    static func grund(_ hindernis: Hindernis, sensorVerbunden: Bool) -> Rechenergebnis {
        switch hindernis {
        case .keinZucker:
            return .keine(grund: sensorVerbunden ? .alt : .keinsensor, fehler: "missingDataError glucose")
        case .zuckerZuAlt:
            return .keine(grund: sensorVerbunden ? .alt : .keinsensor, fehler: "glucoseTooOld")
        case .anderes(let wort):
            return .keine(grund: .unklar, fehler: wort)
        }
    }

    /// Mit einem Fingertest darf der Sensorwert fehlen oder zu alt sein, denn genau dafuer ist er da. Alles andere nicht.
    static func stoert(_ hindernis: Hindernis?, _ quelle: Quelle) -> Hindernis? {
        guard let hindernis else {
            return nil
        }
        if case .fingertest = quelle, hindernis == .keinZucker || hindernis == .zuckerZuAlt {
            return nil
        }
        return hindernis
    }

    /// Loop deckelt genau auf den maximalen Bolus (DoseMath.swift:97).
    static func istBegrenzt(_ ie: Double, maximalerBolus: Double?) -> Bool {
        guard let maximalerBolus, ie > 0 else {
            return false
        }
        return ie >= maximalerBolus - 1e-9
    }

    /// Nur eine Zahl, mit der sich etwas anfangen laesst. Ueber dem maximalen Bolus kann Loops Zahl nie liegen.
    static func istBrauchbar(_ ie: Double, maximalerBolus: Double?) -> Bool {
        guard let maximalerBolus else {
            return false
        }
        return ie.isFinite && ie >= 0 && ie <= maximalerBolus + 1e-9
    }
}
