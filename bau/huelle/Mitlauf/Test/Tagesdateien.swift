import Foundation
import Kern

/// Loops Durchgaenge, je Tag eine Datei, eine Zeile je Durchgang, nur angehaengt (T10, T26).
///
/// Ins Protokoll gehoeren sie nicht, das wird bei jedem Speichern ganz neu geschrieben. Eine Zeile sind rund 92 Byte, ein Tag
/// rund 26 KB. Was in einer Zeile steht, prueft erst der Kern beim Zusammenstellen der Datendatei.
struct Tagesdateien: Sendable {
    static let ordnername = "durchgaenge"

    private let ordner: URL
    private let platte: EchtePlatte

    /// - Parameter ordner: der Ordner des Kerns. Die Tagesdateien liegen darin unter `durchgaenge`.
    init(ordner: URL) {
        self.ordner = ordner.appendingPathComponent(Self.ordnername, isDirectory: true)
        platte = EchtePlatte(ordner: self.ordner)
    }

    /// - Parameter tag: der Tag aus der Zeit des Durchgangs, nicht der von jetzt. So steht derselbe immer in derselben Datei.
    /// - Returns: der Fehler oder `nil`, wenn alles steht. Dann holt es der naechste Durchgang nach.
    func haengeAn(_ zeilen: [String], am tag: Tag) -> Plattenfehler? {
        do throws(Plattenfehler) {
            try platte.legeOrdnerAn()
        } catch {
            return error
        }
        return Zeilendatei(platte: platte, name: tag.text + ".txt").haengeAn(zeilen)
    }

    /// Alle Zeilen aller Tage und die Namen der Dateien, die sich gerade nicht oeffnen liessen.
    func alle() -> (zeilen: [String], unlesbar: [String]) {
        let da = (try? FileManager.default.contentsOfDirectory(atPath: ordner.path)) ?? []
        var zeilen: [String] = []
        var unlesbar: [String] = []
        for name in da.sorted() where name.hasSuffix(".txt") && Tag(text: String(name.dropLast(4))) != nil {
            if let tag = Zeilendatei(platte: platte, name: name).zeilen() {
                zeilen += tag
            } else {
                unlesbar.append(name)
            }
        }
        return (zeilen, unlesbar)
    }
}
