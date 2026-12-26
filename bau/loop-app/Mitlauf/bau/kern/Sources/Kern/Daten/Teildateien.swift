import Foundation

/// Was „teilen“ festgehalten hat. Was danach dazukommt, steht nicht in der Datei und gilt auch nicht als gesendet.
struct Festgehalten: Sendable {
    let protokoll: Protokoll
    let sendestand: Sendestand
    /// Was Kevin davor schon hatte. Daraus kommt „Neu seit dem letzten Senden“ in den Notizen.
    let zuletzt: Gesendet.Zuletzt?
}

extension Festgehalten {
    /// Datendatei und Notizen, immer beide (T26).
    func dateien(_ angaben: Dateiangaben, erstellt: Zeitpunkt) -> [Teildatei]? {
        // In der Einrichtung gibt es noch nichts zu senden.
        guard let beginn = protokoll.testBeginn else {
            return nil
        }
        let durchgaenge = Durchgangszeile.liste(angaben.durchgaenge, ab: beginn)
        return [
            Teildatei(
                name: "loop-test-\(erstellt.tag.text).json", inhalt: Datendatei.schreibe(self, angaben, durchgaenge, beginn: beginn, erstellt: erstellt)),
            Teildatei(
                name: "notizen-\(erstellt.tag.text).txt", inhalt: Notizendatei.schreibe(self, angaben, durchgaenge, beginn: beginn, erstellt: erstellt)),
        ]
    }
}
