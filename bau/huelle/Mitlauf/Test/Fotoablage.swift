import Foundation

/// Das Foto hinter den vier Reitern (T18a, bruecke.md 2.2). Jedes bekommt eine neue Kennung, sonst zeigt die Seite das alte.
///
/// Welches gilt, steht nur in `eigenes.json`, und die schreibt der Kern. Hier wird nur abgelegt und weggeraeumt.
final class Fotoablage: @unchecked Sendable {
    private let ordner: URL
    private let schloss = NSLock()
    /// In dieser Sitzung geschrieben. Der Kern kennt sie vielleicht noch nicht, wenn er zum Aufraeumen auffordert.
    private var frische: Set<UUID> = []

    init(ordner: URL) {
        self.ordner = ordner
    }

    private func datei(_ kennung: UUID) -> URL {
        ordner.appendingPathComponent("\(kennung.uuidString).jpg")
    }

    /// `nil`: ging nicht, zum Beispiel weil der Speicher voll ist.
    func lege(_ bild: Data) -> UUID? {
        guard !bild.isEmpty else {
            return nil
        }
        let kennung = UUID()
        schloss.lock()
        frische.insert(kennung)
        schloss.unlock()
        do {
            try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
            try bild.write(to: datei(kennung), options: Self.schreibart)
            return kennung
        } catch {
            try? FileManager.default.removeItem(at: datei(kennung))
            return nil
        }
    }

    private static var schreibart: Data.WritingOptions {
        #if os(iOS)
        return [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        #else
        return [.atomic]
        #endif
    }

    func lies(_ kennung: UUID) -> Data? {
        try? Data(contentsOf: datei(kennung))
    }

    /// Fragt der Kern bei jedem Stand.
    func istDa(_ kennung: UUID) -> Bool {
        FileManager.default.fileExists(atPath: datei(kennung).path)
    }

    /// Erst wenn es nicht mehr in `eigenes.json` steht.
    func loesche(_ kennung: UUID) {
        try? FileManager.default.removeItem(at: datei(kennung))
    }

    /// Beim App-Start: Was uebrig ist, weil die App zwischen zwei Schritten endete.
    func raeumeAuf(behalte: UUID?) {
        schloss.lock()
        let behalten = frische.union(behalte.map { [$0] } ?? [])
        schloss.unlock()
        let da = (try? FileManager.default.contentsOfDirectory(atPath: ordner.path)) ?? []
        for name in da where name.hasSuffix(".jpg") {
            guard let kennung = UUID(uuidString: String(name.dropLast(4))), !behalten.contains(kennung) else {
                continue
            }
            loesche(kennung)
        }
    }

    /// So gross wird es hoechstens, die laengere Seite in Bildpunkten. Mehr hat kein iPhone.
    static let laengsteSeite = 2000
}
