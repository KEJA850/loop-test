import Foundation

/// Liest die Zahl vom linken Rand eines Fotos, die `marke:` im Drehbuch dorthin malt (App/Drehbuch.js): blau, vier Felder, blau.
///
/// Seite und Marke kommen im selben Bild auf den Bildschirm. Ist die Marke da, ist also auch der Bildschirm der neue.
enum Marke {
    /// Rot, Gruen, Blau
    typealias Farbe = (UInt8, UInt8, UInt8)
    /// Punkte je Feld
    static let feld = 4

    /// - Parameter rand: die Farben am linken Rand von oben nach unten, je Punkt eine.
    static func lies(_ rand: [Farbe]) -> Int? {
        let felder = rand.map(Self.art)
        guard felder.count >= 6 * feld else {
            return nil
        }
        // In der Mitte jedes Felds, damit ein verschobener Rand nichts ausmacht.
        for oben in 0...(felder.count - 6 * feld) where oben == 0 || felder[oben - 1] != "b" {
            let sechs = (0..<6).map { felder[oben + $0 * feld + feld / 2] }
            guard felder[oben] == "b", sechs[0] == "b", sechs[5] == "b", sechs[1...4].allSatisfy({ $0 == "1" || $0 == "0" }) else {
                continue
            }
            return Int(String(sechs[1...4]), radix: 2)
        }
        return nil
    }

    /// Nur der Abstand zaehlt: Auf dem iPhone sind dieselben Farben etwas anders als in der Seite.
    private static func art(_ farbe: Farbe) -> Character {
        let (rot, gruen, blau) = (Int(farbe.0), Int(farbe.1), Int(farbe.2))
        let klar = 80
        if rot > gruen + klar, blau > gruen + klar {
            return "1"
        }
        if gruen > rot + klar, gruen > blau + klar {
            return "0"
        }
        return blau > rot + klar && blau > gruen + klar ? "b" : " "
    }
}
