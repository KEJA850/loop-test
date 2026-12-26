import Foundation
import Kern

/// Wo alles liegt, was die Testfassung selbst schreibt. Loops Zuruecksetzen kommt dort nicht hin (T10).
enum Testordner {
    static let mitlauf: URL = {
        let unterstuetzung = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        return (unterstuetzung ?? FileManager.default.temporaryDirectory).appendingPathComponent("Mitlauf", isDirectory: true)
    }()
}

/// Liest einzelne Felder aus den Dateien des Kerns, ohne etwas daran zu aendern.
///
/// Nur fuer den Anfang von `launchManagers`: Dort legt Loop die Live-Anzeige an, und den Kern gibt es noch nicht.
/// Schreiben und umbenennen darf nur er.
struct Dateiblick: Sendable {
    let ordner: URL

    enum Einrichtung: Equatable, Sendable {
        /// Es gibt noch gar kein Protokoll.
        case neu
        case mittendrin
        case fertig
        /// Gesperrt oder kein Stand lesbar. Dann aendert der App-Start nichts.
        case unbekannt
    }

    struct Aussehen: Equatable, Sendable {
        var design = "klar"
        /// „auto“, „hell“ oder „dunkel“
        var modus = "auto"
        /// Zucker auf dem Sperrbildschirm.
        var aussen = true

        var dunkel: Bool? {
            Modus(rawValue: modus)?.dunkel
        }
    }

    /// In derselben Reihenfolge wie der Kern: der neueste Stand, der sich lesen laesst. Eine gesperrte Datei koennte die
    /// juengste sein, dann sagt es niemand.
    func einrichtung() -> Einrichtung {
        var gabEineDatei = false
        for name in ["protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json"] {
            switch lies(name) {
            case .fehlt:
                continue
            case .gesperrt:
                return .unbekannt
            case .felder(let felder):
                gabEineDatei = true
                guard let einrichtung = felder["einrichtung"], felder["format"] is Int else {
                    continue
                }
                return einrichtung is NSNull ? .fertig : .mittendrin
            case .kaputt:
                gabEineDatei = true
            }
        }
        return gabEineDatei ? .unbekannt : .neu
    }

    /// `nil`: Die Datei gibt es, aber sie laesst sich nicht lesen. Dann bleibt die Live-Anzeige, wie sie steht (T13).
    func aussehen() -> Aussehen? {
        switch lies("eigenes.json") {
        case .fehlt:
            return Aussehen()
        case .gesperrt, .kaputt:
            return nil
        case .felder(let felder):
            guard let gewaehlt = felder["aussehen"] as? [String: Any], let aussen = gewaehlt["aussen"] as? Bool else {
                return nil
            }
            var aussehen = Aussehen()
            aussehen.aussen = aussen
            aussehen.design = gewaehlt["design"] as? String ?? aussehen.design
            aussehen.modus = gewaehlt["modus"] as? String ?? aussehen.modus
            return aussehen
        }
    }

    private enum Inhalt {
        case fehlt
        case gesperrt
        case kaputt
        case felder([String: Any])
    }

    /// Gelesen wird wie im Kern: Kommt nicht alles an, ist das ein Fehler und keine kaputte Datei.
    private func lies(_ name: String) -> Inhalt {
        switch EchtePlatte(ordner: ordner).lies(name) {
        case .fehlt:
            return .fehlt
        case .fehler:
            return .gesperrt
        case .inhalt(let daten):
            guard let felder = try? JSONSerialization.jsonObject(with: daten) as? [String: Any] else {
                return .kaputt
            }
            return .felder(felder)
        }
    }
}

extension Modus {
    /// Leer heisst: wie am iPhone.
    var dunkel: Bool? {
        switch self {
        case .auto: return nil
        case .hell: return false
        case .dunkel: return true
        }
    }
}
