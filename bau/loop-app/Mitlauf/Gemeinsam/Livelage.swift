import Foundation

/// Was die Live-Anzeige ausser dem Zucker wissen muss (Bauplan T24). Loop kennt nichts davon, darum setzt es die App,
/// und `LiveActivityManager` liest es bei jedem Zeichnen.
struct Livelage: Equatable, Sendable {
    var bluetoothAus = false
    var waermtAufBis: Date?
    var sucheBis: Date?
    /// Das Muster aus dem Blatt „Aussehen“, zum Beispiel „klar“.
    var design = "klar"
    /// Leer heisst: wie am iPhone.
    var dunkel: Bool?

    /// Darauf hoert `LiveActivityManager` und zeichnet neu. Loop selbst tut das nur bei Zucker, Essen und Dosis.
    static let geaendert = Notification.Name("ch.mitlauf.LivelageGeaendert")

    private static let schloss = NSLock()
    private static var aktuelle = Livelage()

    /// Von ueberall.
    static var jetzt: Livelage {
        schloss.lock()
        defer { schloss.unlock() }
        return aktuelle
    }

    /// Meldet sich nur, wenn sich etwas geaendert hat.
    static func setze(_ neu: Livelage) {
        schloss.lock()
        let anders = aktuelle != neu
        aktuelle = neu
        schloss.unlock()
        if anders {
            NotificationCenter.default.post(name: geaendert, object: nil)
        }
    }
}
