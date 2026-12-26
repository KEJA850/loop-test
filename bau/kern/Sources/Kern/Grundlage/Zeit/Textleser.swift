/// Liest einen Text Zeichen fuer Zeichen. Ist er zu kurz, kommt nil, nie ein Absturz.
public struct Textleser {
    private var rest: ArraySlice<UInt8>

    public init(_ text: String) {
        rest = ArraySlice(text.utf8)
    }

    public var istAmEnde: Bool {
        rest.isEmpty
    }

    /// Genau so viele Ziffern, keine Vorzeichen, keine Leerzeichen.
    public mutating func ziffern(_ anzahl: Int) -> Int? {
        var wert = 0
        for _ in 0..<anzahl {
            guard let zeichen = rest.popFirst() else {
                return nil
            }
            guard (Zeichen.null...Zeichen.neun).contains(zeichen) else {
                return nil
            }
            wert = wert * 10 + Int(zeichen - Zeichen.null)
        }
        return wert
    }

    /// Steht genau dieses Zeichen da? Dann weiter.
    public mutating func zeichen(_ erwartet: UInt8) -> Bool {
        rest.popFirst() == erwartet
    }

    public mutating func irgendeines() -> UInt8? {
        rest.popFirst()
    }
}

public enum Zeichen {
    public static let null = UInt8(ascii: "0")
    public static let neun = UInt8(ascii: "9")
    public static let strich = UInt8(ascii: "-")
    public static let plus = UInt8(ascii: "+")
    public static let doppelpunkt = UInt8(ascii: ":")
    public static let punkt = UInt8(ascii: ".")
    public static let zeitbeginn = UInt8(ascii: "T")
    public static let zeilenende = UInt8(ascii: "\n")
}

/// Zahl mit fuehrenden Nullen. Rechnet selbst, damit es auf jedem iPhone gleich aussieht.
public func mitNullen(_ zahl: Int, stellen: Int) -> String {
    mitNullen(String(zahl), stellen: stellen)
}

public func mitNullen(_ ziffern: String, stellen: Int) -> String {
    String(repeating: "0", count: max(0, stellen - ziffern.count)) + ziffern
}
