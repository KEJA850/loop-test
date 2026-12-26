import Foundation

/// Macht aus den Feldern eines alten Formats die des naechsten. Geaendert wird nur, was sich geaendert hat.
public typealias Umrechnung = @Sendable (inout [String: JSONWert]) -> Void

/// Nach einem Update steht auf dem iPhone noch das alte Format. Es wird Schritt fuer Schritt umgerechnet,
/// immer von einer Nummer zur naechsten (Entscheidung 20).
enum Umrechnungen {
    /// Fehlt ein Schritt, ist die Datei fuer diesen Kern unlesbar. Ein Test verlangt, dass keiner fehlt.
    static func rechne(_ alte: [String: JSONWert], von: Int, bis: Int, _ schritte: [Int: Umrechnung]) throws -> [String: JSONWert] {
        var felder = alte
        for alt in von..<max(von, bis) {
            guard let schritt = schritte[alt] else {
                throw Formfehler(stelle: "format")
            }
            schritt(&felder)
        }
        felder.updateValue(.zahl(Double(bis)), forKey: "format")
        return felder
    }
}
