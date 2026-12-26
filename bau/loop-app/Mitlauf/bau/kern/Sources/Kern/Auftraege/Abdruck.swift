import Foundation

/// Kurzes Kennzeichen eines Inhalts. Damit faellt auf, wenn unter einer verbrauchten Nummer etwas anderes kommt.
///
/// Es steht auf der Platte und muss darum auf jedem iPhone und nach jedem Update gleich herauskommen.
/// Deshalb schreibt der Kern den Text dafuer selbst und nimmt nicht Swifts JSON-Schreiber.
enum Abdruck {
    /// FNV-1a mit 64 Bit, 16 Zeichen aus 0 bis 9 und a bis f.
    static func fnv1a(_ daten: Data) -> String {
        var wert: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in daten {
            wert = (wert ^ UInt64(byte)) &* 0x0000_0100_0000_01B3
        }
        return mitNullen(String(wert, radix: 16), stellen: 16)
    }
}

extension JSONWert {
    /// JSON ohne Leerzeichen, Felder nach Namen sortiert, ganze Zahlen ohne Komma.
    var festerText: String {
        switch self {
        case .null:
            return "null"
        case .wahrheit(let wahrheit):
            return wahrheit ? "true" : "false"
        case .zahl(let zahl):
            return Self.text(zahl)
        case .text(let text):
            return Self.inAnfuehrung(text)
        case .liste(let liste):
            return "[" + liste.map(\.festerText).joined(separator: ",") + "]"
        case .felder(let felder):
            let sortiert = felder.sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }
            let teile = sortiert.map { Self.inAnfuehrung($0.key) + ":" + $0.value.festerText }
            return "{" + teile.joined(separator: ",") + "}"
        }
    }

    private static func text(_ zahl: Double) -> String {
        // 4 und 4.0 sind dieselbe Zahl und muessen denselben Abdruck geben.
        Int64(exactly: zahl).map { String($0) } ?? "\(zahl)"
    }

    private static func inAnfuehrung(_ text: String) -> String {
        var ergebnis = "\""
        for zeichen in text.unicodeScalars {
            switch zeichen {
            case "\"":
                ergebnis += "\\\""
            case "\\":
                ergebnis += "\\\\"
            case "\n":
                ergebnis += "\\n"
            case "\r":
                ergebnis += "\\r"
            case "\t":
                ergebnis += "\\t"
            case "\u{8}":
                ergebnis += "\\b"
            case "\u{c}":
                ergebnis += "\\f"
            case _ where zeichen.value < 0x20:
                ergebnis += "\\u" + mitNullen(String(zeichen.value, radix: 16), stellen: 4)
            default:
                ergebnis.unicodeScalars.append(zeichen)
            }
        }
        return ergebnis + "\""
    }
}
