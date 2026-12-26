import Foundation
import HealthKit
import Kern
import LoopKit

/// Loops Zuckerspeicher, nur zum Lesen.
@MainActor
final class Testspeicher: Zuckerquelle {
    /// Loops Speicher hat seine eigene Warteschlange, fragen darf man ihn von ueberall.
    private nonisolated(unsafe) let speicher: GlucoseStore
    private var zaehler: Wertezaehler?

    init(_ speicher: GlucoseStore) {
        self.speicher = speicher
    }

    func wennBereit(_ tu: @escaping @MainActor () -> Void) {
        speicher.onReady { _ in
            DispatchQueue.main.async {
                tu()
            }
        }
    }

    func hole(ab: Date, _ fertig: @escaping @MainActor (Zuckerwert?, [Zuckerwert]) -> Void) {
        let speicher = speicher
        speicher.getGlucoseSamples(start: ab, end: nil) { ergebnis in
            let werte = ((try? ergebnis.get()) ?? []).map { Zuckerwert($0) }
            // Auch ein Wert von vor drei Tagen zaehlt als letzter.
            let letzter = speicher.latestGlucose.map { Zuckerwert($0) } ?? werte.last
            DispatchQueue.main.async {
                fertig(letzter, werte)
            }
        }
    }

    func zaehle(ab: Date, _ fertig: @escaping @MainActor (Int) -> Void) {
        let zaehler = zaehler.flatMap { $0.ab == ab ? $0 : nil } ?? Wertezaehler(ab: ab)
        speicher.getGlucoseSamples(start: zaehler.grenze, end: nil) { [weak self] ergebnis in
            guard let zeiten = (try? ergebnis.get())?.map(\.startDate) else {
                return
            }
            DispatchQueue.main.async {
                var neu = zaehler
                let anzahl = neu.zaehle(zeiten, jetzt: Date())
                self?.zaehler = neu
                fertig(anzahl)
            }
        }
    }
}

// MARK: Fuer die Datendatei (T26)

extension Testspeicher: Dateiquelle {
    /// Kommt aus der Warteschlange von Loops Speicher.
    nonisolated func sensorwerte(ab beginn: Date, _ fertig: @escaping @Sendable ([Sensorwert]?) -> Void) {
        let speicher = speicher
        // Liess sich Loops Datenbank nicht oeffnen, saehe die leere Antwort sonst aus wie „keine Werte“.
        speicher.onReady { fehler in
            guard fehler == nil else {
                fertig(nil)
                return
            }
            speicher.getGlucoseSamples(start: beginn, end: nil) { ergebnis in
                fertig((try? ergebnis.get())?.compactMap { Zuckerwert($0).fuerDieDatendatei(nurAnzeige: $0.isDisplayOnly) })
            }
        }
    }

    nonisolated func startzeilen() -> [String] {
        Startprotokoll.zeilen()
    }
}

extension Zuckerwert {
    /// `trend` und `condition` gehoeren zu demselben Messwert wie die Zahl (T24).
    init(_ wert: GlucoseSampleValue) {
        let bereich: Bereich?
        switch wert.condition {
        case .belowRange: bereich = .darunter
        case .aboveRange: bereich = .darueber
        case nil: bereich = nil
        }
        self.init(
            zeit: wert.startDate, mgdl: wert.quantity.doubleValue(for: .milligramsPerDeciliter), bereich: bereich, pfeil: wert.trend?.rawValue
        )
    }
}
