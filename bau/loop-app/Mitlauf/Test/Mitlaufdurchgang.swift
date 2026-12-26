import Foundation
import Kern

/// Was der Durchgang vom Kern braucht.
protocol Abgleicher: AnyObject, Sendable {
    func gleicheVorDemDurchgangAb()
    func wennFertig(_ tu: @escaping @Sendable () -> Void)
}

extension Kern: Abgleicher {}

/// Loop will rechnen, meistens weil ein neuer Zuckerwert da ist (Patch `02-rechnen`, `checkPumpDataAndLoop`).
///
/// Vorher muss der Abgleich durch sein, sonst fehlt zum Beispiel eine laufende Pause fast ganz (Bauplan T13). Gibt es
/// den Kern noch nicht, oder hat Loop noch keine Werte, rechnet Loop nicht. Das wird nachgeholt, sobald es geht.
enum Mitlaufdurchgang {
    private struct Zustand {
        var kern: (any Abgleicher)?
        var speicher: Loopspeicher?
        var faellig: LoopDataManager?
    }

    private static let schloss = NSLock()
    nonisolated(unsafe) private static var zustand = Zustand()

    /// Damit reicht spaeter `verbinde(kern:)`.
    static func kenne(_ speicher: Loopspeicher) {
        schloss.withLock { zustand.speicher = speicher }
    }

    /// Einmal, gleich nachdem der Kern angelegt ist. Der hat seinen ersten Abgleich da schon angestellt.
    static func verbinde(kern: any Abgleicher) {
        if let speicher = schloss.withLock({ zustand.speicher }) {
            verbinde(kern: kern, speicher: speicher)
        }
    }

    static func verbinde(kern: any Abgleicher, speicher: Loopspeicher) {
        let faellig = schloss.withLock {
            zustand.kern = kern
            zustand.speicher = speicher
            return zustand.faellig != nil
        }
        if faellig {
            hole(kern, speicher)
        }
    }

    /// Kommt von Loops eigenem Rechenfaden. Hier darf nichts warten.
    static func fordereAn(_ rechner: LoopDataManager) {
        let bekannt = schloss.withLock {
            zustand.faellig = rechner
            return zustand
        }
        if let kern = bekannt.kern, let speicher = bekannt.speicher {
            hole(kern, speicher)
        }
    }

    private static func hole(_ kern: any Abgleicher, _ speicher: Loopspeicher) {
        kern.gleicheVorDemDurchgangAb()
        kern.wennFertig {
            guard speicher.istBereit else {
                return
            }
            // Zweimal schnell hintereinander angefordert ist trotzdem nur ein Durchgang.
            let rechner = schloss.withLock {
                defer { zustand.faellig = nil }
                return zustand.faellig
            }
            guard let rechner else {
                return
            }
            speicher.bereiteDurchgangVor()
            rechner.loop()
        }
    }
}
