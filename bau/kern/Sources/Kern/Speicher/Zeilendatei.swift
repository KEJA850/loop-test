import Foundation

/// Eine Textdatei, an die nur angehaengt wird: Startprotokoll und Loops Durchgaenge (T10, T13, T25).
///
/// Endet die App mitten im Anhaengen, bleibt eine halbe Zeile stehen. Die naechste beginnt dann in einer neuen
/// Zeile, sonst waeren beide unlesbar.
public struct Zeilendatei: Sendable {
    private let platte: any Platte
    private let name: String

    public init(platte: any Platte, name: String) {
        self.platte = platte
        self.name = name
    }

    /// Alle Zeilen, auch halbe. Unlesbare Zeichen stehen als „?“ da. `nil`: gerade nicht zu oeffnen.
    public func zeilen() -> [String]? {
        switch platte.lies(name) {
        case .fehlt:
            return []
        case .fehler:
            return nil
        case .inhalt(let daten):
            return daten.split(separator: Zeichen.zeilenende).map { zeile in
                String(decoding: zeile, as: UTF8.self).replacingOccurrences(of: "\u{FFFD}", with: "?")
            }
        }
    }

    /// Gibt den Fehler zurueck oder `nil`, wenn alles steht.
    public func haengeAn(_ zeilen: [String]) -> Plattenfehler? {
        guard !zeilen.isEmpty else {
            return nil
        }
        var text = ""
        switch platte.lies(name) {
        case .fehler(let fehler):
            return fehler
        case .inhalt(let daten):
            if let letztes = daten.last, letztes != Zeichen.zeilenende {
                text = "\n"
            }
        case .fehlt:
            break
        }
        for zeile in zeilen {
            text += zeile.components(separatedBy: .newlines).filter { !$0.isEmpty }.joined(separator: " ") + "\n"
        }
        do throws(Plattenfehler) {
            try platte.haengeAn(Data(text.utf8), an: name)
            return nil
        } catch {
            return error
        }
    }
}
