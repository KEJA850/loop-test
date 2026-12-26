import Foundation
import Kern
#if canImport(UIKit)
import UIKit
#endif

/// Jeder App-Start und was die App selbst gestoert hat (Bauplan T25). Nie mit Werten, nie mit Text aus einer Notiz.
///
/// Ohne Dateischutz: Es muss auch vor dem ersten Entsperren schreiben, genau der Fall wird gesucht. So liest man es:
/// Steht nur „App gestartet“ da, gab es kein Fenster, und Loop hat nichts aufgezeichnet. Ist das Fenster da, aber
/// „Loop laeuft“ fehlt, war das iPhone nach einem Neustart noch nicht entsperrt.
enum Startprotokoll {
    static let name = "startprotokoll.txt"

    /// Neben den Dateien des Kerns. In Tests ein anderer Ordner.
    static var ordner = Testordner.mitlauf
    static var uhr: () -> Date = { Date() }
    static var zone: () -> TimeZone = { TimeZone.current }

    private static let schlange = DispatchQueue(label: "Startprotokoll")

    private static func datei() -> Zeilendatei {
        let platte = EchtePlatte(ordner: ordner, schutz: .ohne)
        try? platte.legeOrdnerAn()
        return Zeilendatei(platte: platte, name: name)
    }

    #if canImport(UIKit)
    /// PFLICHT-03-1, ganz am Ende von `didFinishLaunchingWithOptions`.
    static func appGestartet(zustand: UIApplication.State) {
        // Der Text am Ende steht in keiner anderen Fassung. Daran erkennt Tor 3 die Testfassung (T6).
        schreibe("App gestartet, \(zustand == .background ? "im Hintergrund" : "vorne"). \(TestTexte.marke)")
    }
    #endif

    /// PFLICHT-03-2: iOS hat das Fenster angelegt. Erst danach startet Loop.
    static func fensterDa() {
        schreibe("Fenster da")
    }

    /// PFLICHT-03-3: Der Zustand beim Start sagt allein nicht sicher, ob jemand die App geoeffnet hat.
    static func geoeffnet() {
        schreibe("App geöffnet")
    }

    /// Die vierte Zeile, aus dem Startfenster.
    static func loopLaeuft() {
        schreibe("Loop läuft")
    }

    /// Von ueberall. Kehrt erst zurueck, wenn die Zeile steht: Vielleicht endet die App gleich danach.
    static func schreibe(_ zeile: String) {
        let um = zeit(uhr(), zone())
        schlange.sync {
            _ = datei().haengeAn(["\(um): \(zeile)"])
        }
    }

    /// Fuer den Abschnitt „Technik“ der Notizen-Datei (T26).
    static func zeilen() -> [String] {
        schlange.sync {
            datei().zeilen() ?? []
        }
    }

    /// „03.02.2027, 14:05:12 Uhr“
    static func zeit(_ datum: Date, _ zone: TimeZone) -> String {
        var kalender = Calendar(identifier: .gregorian)
        kalender.timeZone = zone
        let t = kalender.dateComponents([.year, .month, .day, .hour, .minute, .second], from: datum)
        return String(
            format: "%02d.%02d.%04d, %02d:%02d:%02d Uhr", t.day ?? 0, t.month ?? 0, t.year ?? 0, t.hour ?? 0, t.minute ?? 0, t.second ?? 0
        )
    }
}
