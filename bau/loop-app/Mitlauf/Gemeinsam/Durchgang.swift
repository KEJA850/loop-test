import Foundation
import Grundlage

/// Ein Durchgang von Loop: wann es gerechnet hat, was es da wusste und was die Automatik eingestellt haette.
///
/// Zehn Stellen in fester Reihenfolge, die einzige Beschreibung steht in `loop-auswertung/DATENFORMAT.md`, „Durchgang“.
/// Die fertige App haengt ihre eigenen dahinter (Bauplan F21). Gelesen werden sie vom Kern und vom PC.
struct Durchgang: Equatable, Sendable {
    /// Zugleich die Kennung: Derselbe Durchgang ergibt immer dieselbe Zeile, auch in einer anderen Zeitzone abgeholt.
    var zeit: Zeitpunkt
    /// Messzeit des letzten Sensorwerts, den Loop da kannte.
    var zuckerZeit: Zeitpunkt?
    /// Loops Name fuer den Fehler. Er besteht nur aus Buchstaben und einem Doppelpunkt.
    var grund: String?
    /// IE/h, ohne Pumpe auch unter 0. `nil` ohne Grund heisst: Was gerade laeuft, passt.
    var rate: Double?
    /// Minuten.
    var dauer: Double?
    /// Letzter und tiefster Punkt der Vorhersage, mg/dL.
    var ende: Double?
    var tief: Double?
    /// IE.
    var insulinAktiv: Double?
    /// Gramm.
    var essenAktiv: Double?
    /// Wie viele Zuckerwerte aus den zwei Stunden davor.
    var bekannt: Int?

    var stellen: [String] {
        // Eine ohne die andere kann der PC nicht lesen.
        let umstellung = [Self.zahl(rate, 4), Self.zahl(dauer, 4)]
        return [Self.text(zeit.text), Self.text(zuckerZeit?.text), Self.text(grund)]
            + (umstellung.contains(Self.leer) ? [Self.leer, Self.leer] : umstellung)
            + [Self.zahl(ende, 1), Self.zahl(tief, 1), Self.zahl(insulinAktiv, 3), Self.zahl(essenAktiv, 1), Self.zahl(bekannt.map(Double.init), 0)]
    }

    var zeile: String {
        "[" + stellen.joined(separator: ",") + "]"
    }

    /// Steht in dieser Datei etwas Brauchbares? Loops Durchgaenge eines Tages fangen alle gleich an.
    static func gibtEs(am tag: Tag, in zeilen: [String]) -> Bool {
        zeilen.contains { $0.hasPrefix("[\"\(tag.text)T") && $0.hasSuffix("]") }
    }

    private static let leer = "null"

    private static func text(_ text: String?) -> String {
        text.map { "\"\($0)\"" } ?? leer
    }

    /// Kaufmaennisch gerundet, ohne Nullen am Ende. Ab 100.000 oder ohne Wert kann der PC die ganze Zeile nicht lesen, dann lieber leer.
    private static func zahl(_ zahl: Double?, _ stellen: Int) -> String {
        guard let zahl, abs(zahl) < 99_999 else {
            return leer
        }
        let faktor = pow(10, Double(stellen))
        let gerundet = (zahl * faktor).rounded() / faktor
        return gerundet == gerundet.rounded() ? String(Int(gerundet)) : String(gerundet)
    }
}
