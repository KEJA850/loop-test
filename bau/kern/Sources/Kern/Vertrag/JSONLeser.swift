import Foundation

/// Liest JSON selbst, streng nach der Norm. `nil` heisst: kein JSON.
///
/// Apples Leser braucht fuer unbekannte Inhalte je Wert mehrere Versuche, uebergeht doppelte Felder still und ist
/// nicht auf jedem System gleich. Hier zaehlt ein doppeltes Feld als Fehler.
struct JSONLeser {
    /// Tiefer verschachtelt ist nichts im Vertrag. Ohne Grenze stuerzte die App bei unsinnigem Text ab.
    private static let tiefste = 64

    private var rest: ArraySlice<UInt8>

    static func lies(_ daten: Data) -> JSONWert? {
        var leser = JSONLeser(rest: ArraySlice(daten))
        guard let wert = leser.wert(tiefe: 0) else {
            return nil
        }
        leser.ueberspringe()
        return leser.rest.isEmpty ? wert : nil
    }

    private mutating func ueberspringe() {
        rest = rest.drop { $0 == 0x20 || $0 == 0x0A || $0 == 0x0D || $0 == 0x09 }
    }

    /// Steht nach den Leerzeichen genau dieses Zeichen da? Dann weiter.
    private mutating func nimm(_ zeichen: UInt8) -> Bool {
        ueberspringe()
        guard rest.first == zeichen else {
            return false
        }
        rest = rest.dropFirst()
        return true
    }

    private mutating func wort(_ wort: StaticString, _ wert: JSONWert) -> JSONWert? {
        let erwartet = wort.description.utf8
        guard rest.starts(with: erwartet) else {
            return nil
        }
        rest = rest.dropFirst(erwartet.count)
        return wert
    }

    private mutating func wert(tiefe: Int) -> JSONWert? {
        guard tiefe < Self.tiefste else {
            return nil
        }
        ueberspringe()
        switch rest.first {
        case UInt8(ascii: "{"):
            return felder(tiefe: tiefe)
        case UInt8(ascii: "["):
            return liste(tiefe: tiefe)
        case UInt8(ascii: "\""):
            return text().map { .text($0) }
        case UInt8(ascii: "t"):
            return wort("true", .wahrheit(true))
        case UInt8(ascii: "f"):
            return wort("false", .wahrheit(false))
        case UInt8(ascii: "n"):
            return wort("null", .null)
        default:
            return zahl()
        }
    }

    private mutating func liste(tiefe: Int) -> JSONWert? {
        rest = rest.dropFirst()
        var liste: [JSONWert] = []
        if nimm(UInt8(ascii: "]")) {
            return .liste(liste)
        }
        while true {
            guard let wert = wert(tiefe: tiefe + 1) else {
                return nil
            }
            liste.append(wert)
            if nimm(UInt8(ascii: "]")) {
                return .liste(liste)
            }
            guard nimm(UInt8(ascii: ",")) else {
                return nil
            }
        }
    }

    private mutating func felder(tiefe: Int) -> JSONWert? {
        rest = rest.dropFirst()
        var felder: [String: JSONWert] = [:]
        if nimm(UInt8(ascii: "}")) {
            return .felder(felder)
        }
        while true {
            ueberspringe()
            guard let name = text(), nimm(UInt8(ascii: ":")), let wert = wert(tiefe: tiefe + 1) else {
                return nil
            }
            guard felder.updateValue(wert, forKey: name) == nil else {
                return nil
            }
            if nimm(UInt8(ascii: "}")) {
                return .felder(felder)
            }
            guard nimm(UInt8(ascii: ",")) else {
                return nil
            }
        }
    }

    // MARK: Zahl

    private mutating func ziffern() -> [UInt8]? {
        let ziffern = rest.prefix { (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }
        rest = rest.dropFirst(ziffern.count)
        return ziffern.isEmpty ? nil : Array(ziffern)
    }

    private mutating func eines(von zeichen: String) -> [UInt8] {
        guard let erstes = rest.first, zeichen.utf8.contains(erstes) else {
            return []
        }
        rest = rest.dropFirst()
        return [erstes]
    }

    private mutating func zahl() -> JSONWert? {
        var text = eines(von: "-")
        guard let ganze = ziffern(), ganze.count == 1 || ganze.first != UInt8(ascii: "0") else {
            return nil
        }
        text += ganze
        let punkt = eines(von: ".")
        if !punkt.isEmpty {
            guard let stellen = ziffern() else {
                return nil
            }
            text += punkt + stellen
        }
        let hoch = eines(von: "eE")
        if !hoch.isEmpty {
            text += hoch + eines(von: "+-")
            guard let stellen = ziffern() else {
                return nil
            }
            text += stellen
        }
        guard let zahl = Double(String(decoding: text, as: UTF8.self)), zahl.isFinite else {
            return nil
        }
        return .zahl(zahl)
    }

    // MARK: Text

    private mutating func text() -> String? {
        guard rest.first == UInt8(ascii: "\"") else {
            return nil
        }
        rest = rest.dropFirst()
        var bytes: [UInt8] = []
        while true {
            let glatt = rest.prefix { $0 != UInt8(ascii: "\"") && $0 != UInt8(ascii: "\\") && $0 >= 0x20 }
            bytes += glatt
            rest = rest.dropFirst(glatt.count)
            switch rest.popFirst() {
            case UInt8(ascii: "\""):
                // Swift ersetzt unlesbare Bytes still. Ist danach etwas anders, war es kein gueltiger Text.
                let text = String(decoding: bytes, as: UTF8.self)
                return text.utf8.elementsEqual(bytes) ? text : nil
            case UInt8(ascii: "\\"):
                guard let zeichen = nachSchraegstrich() else {
                    return nil
                }
                bytes += Array(String(zeichen).utf8)
            default:
                // Zu Ende oder ein Steuerzeichen, das so nicht im Text stehen darf.
                return nil
            }
        }
    }

    private mutating func nachSchraegstrich() -> Unicode.Scalar? {
        switch rest.popFirst() {
        case UInt8(ascii: "\""): return "\""
        case UInt8(ascii: "\\"): return "\\"
        case UInt8(ascii: "/"): return "/"
        case UInt8(ascii: "b"): return "\u{8}"
        case UInt8(ascii: "f"): return "\u{c}"
        case UInt8(ascii: "n"): return "\n"
        case UInt8(ascii: "r"): return "\r"
        case UInt8(ascii: "t"): return "\t"
        case UInt8(ascii: "u"): return alsNummer()
        default: return nil
        }
    }

    private mutating func vierStellen() -> UInt32? {
        let stellen = rest.prefix(4)
        guard stellen.count == 4, stellen.allSatisfy({ Unicode.Scalar($0).properties.isASCIIHexDigit }) else {
            return nil
        }
        rest = rest.dropFirst(4)
        return UInt32(String(decoding: stellen, as: UTF8.self), radix: 16)
    }

    /// `\u00e4` oder ein Bildzeichen aus zwei Haelften: `\ud83d\ude00`.
    private mutating func alsNummer() -> Unicode.Scalar? {
        guard let erste = vierStellen() else {
            return nil
        }
        guard (0xD800...0xDBFF).contains(erste) else {
            return Unicode.Scalar(erste)
        }
        guard rest.starts(with: "\\u".utf8) else {
            return nil
        }
        rest = rest.dropFirst(2)
        guard let zweite = vierStellen(), (0xDC00...0xDFFF).contains(zweite) else {
            return nil
        }
        return Unicode.Scalar(0x10000 + (erste - 0xD800) << 10 + (zweite - 0xDC00))
    }
}
