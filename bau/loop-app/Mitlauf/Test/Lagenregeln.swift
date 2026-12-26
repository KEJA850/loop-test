import Foundation
import Kern

/// Welche Hinweise auf „Heute“ gelten, so weit die Huelle sie kennt (Vertrag 4.1, Bauplan T23). Welcher oben steht, sagt der Kern,
/// und „Daten senden“ rechnet er selbst.
struct Lagenquelle: Equatable, Sendable {
    /// So lange fragt Loop selbst nach einer vergessenen Mahlzeit (NotificationManager.swift:206-207).
    static let zuckerHinweisGilt: TimeInterval = 5 * 3600

    enum Mitteilungen: Equatable, Sendable {
        /// Noch nicht nachgesehen oder noch nie gefragt. Dann fragt die App von selbst (T20).
        case unbekannt
        case erlaubt
        case aus
    }

    var bluetooth = Bluetoothlage.unbekannt
    var bau: Baualter?
    var mitteilungen = Mitteilungen.unbekannt
    /// Wann Loop steigenden Zucker ohne Eintrag gefunden hat. Kommt nur, wenn Kevin es haben will (Bauplan Abschnitt 8).
    var zuckerSteigtSeit: Date?
    /// Wann zuletzt etwas eingetragen wurde.
    var letzteEingabe: Date?

    func lagen(jetzt: Date) -> Set<Huellenlage> {
        var gelten: Set<Huellenlage> = []
        switch bluetooth {
        case .aus: gelten.insert(.bluetoothAus)
        case .verboten: gelten.insert(.bluetoothVerboten)
        case .unbekannt, .an: break
        }
        if let bau, bau.laeuftBaldAb(jetzt) {
            gelten.insert(.laeuftBaldAb)
        }
        if let bau, bau.zeitFuerUpdate(jetzt) {
            gelten.insert(.update)
        }
        if mitteilungen == .aus {
            gelten.insert(.mitteilungenAus)
        }
        if let seit = zuckerSteigtSeit, (0...Self.zuckerHinweisGilt).contains(jetzt.timeIntervalSince(seit)),
           letzteEingabe.map({ $0 < seit }) ?? true {
            gelten.insert(.zuckerSteigt)
        }
        return gelten
    }
}
