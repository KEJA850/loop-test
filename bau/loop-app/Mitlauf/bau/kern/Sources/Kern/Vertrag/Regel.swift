import Foundation

/// Wo etwas nicht zum Vertrag passt. `feld`: falsche Form. `grenze`: richtige Form, aber der Wert geht nicht.
struct Verstoss: Error, Equatable {
    let grund: Ablehnungsgrund
    /// Zum Beispiel `inhalt.zeilen[0][1]`.
    let stelle: String
}

/// Schreibweisen, die der Vertrag als Muster beschreibt. Jede ist hier von Hand geprueft, damit es schnell geht.
enum Muster: String, Equatable, Sendable {
    case zeitpunkt = #"^20\d\d-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])T([01]\d|2[0-3]):[0-5]\d:[0-5]\d\.\d{3}([+]([01]\d):[0-5]\d|-(?!00:00)([01]\d):[0-5]\d)$"#
    case datum = #"^20\d\d-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$"#
    case kennung = "^[0-9A-F]{8}-[0-9A-F]{4}-4[0-9A-F]{3}-[89AB][0-9A-F]{3}-[0-9A-F]{12}$"
    case abdruck = "^[0-9a-f]{16}$"
    case halbeStunde = #"^([01]\d|2[0-3]):[03]0$"#
    case bild = #"^seite://app/bild/[0-9A-F]{8}-[0-9A-F]{4}-4[0-9A-F]{3}-[89AB][0-9A-F]{3}-[0-9A-F]{12}\.jpg$"#
    case ohneRand = #"^\S(.*\S)?$"#

    func passt(_ text: String) -> Bool {
        switch self {
        case .zeitpunkt:
            return text.hasPrefix("20") && Zeitpunkt(text: text) != nil
        case .datum:
            return text.hasPrefix("20") && Tag(text: text) != nil
        case .kennung:
            return Self.istKennung(text)
        case .abdruck:
            return text.utf8.count == 16 && text.utf8.allSatisfy { "0123456789abcdef".utf8.contains($0) }
        case .halbeStunde:
            var leser = Textleser(text)
            guard let stunde = leser.ziffern(2), leser.zeichen(Zeichen.doppelpunkt), let minute = leser.ziffern(2), leser.istAmEnde else {
                return false
            }
            return stunde < 24 && (minute == 0 || minute == 30)
        case .bild:
            let vorne = "seite://app/bild/"
            let hinten = ".jpg"
            guard text.hasPrefix(vorne), text.hasSuffix(hinten) else {
                return false
            }
            return Self.istKennung(String(text.dropFirst(vorne.count).dropLast(hinten.count)))
        case .ohneRand:
            return !text.contains("\n") && text == text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// Zufaellige UUID in Grossbuchstaben: vorne im dritten Teil eine 4, im vierten 8, 9, A oder B.
    private static func istKennung(_ text: String) -> Bool {
        guard let kennung = UUID(uuidString: text), kennung.uuidString == text else {
            return false
        }
        return kennung.uuid.6 >> 4 == 4 && kennung.uuid.8 >> 6 == 2
    }
}

/// Eine Regel aus dem Vertrag. Nur was dort vorkommt, sonst nichts.
indirect enum Regel: Equatable, Sendable {
    case verweis(String)
    /// Das Feld entscheidet, welche Form gilt, zum Beispiel `art`.
    case nach(feld: String, formen: [Regel])
    case einesVon([Regel])
    case genau(JSONWert)
    case worte([JSONWert])
    case nichts
    case wahrheit
    case text(von: Int, bis: Int?, muster: Muster?)
    case zahl(ganz: Bool, von: Double?, bis: Double?, schritt: Double?)
    /// `stellen`: jede Stelle hat ihre eigene Regel. Sonst gilt `jede` fuer alle.
    case liste(stellen: [Regel], jede: Regel?, von: Int, bis: Int?)
    /// `felder` ist leer und `offen`: irgendwelche Felder.
    case felder(felder: [String: Regel], pflicht: [String], offen: Bool, von: Int, bis: Int?)
}

// MARK: Regeln lesen

extension Regel {
    /// `nil`, sobald etwas dasteht, das dieser Kern nicht kennt. So kann der Vertrag nicht still strenger werden.
    init?(_ wert: JSONWert) {
        guard case .felder(let alles) = wert else {
            return nil
        }
        var angaben = alles
        angaben.removeValue(forKey: "description")
        guard let regel = Self.lies(&angaben), angaben.isEmpty else {
            return nil
        }
        self = regel
    }

    private static func lies(_ angaben: inout [String: JSONWert]) -> Regel? {
        if case .text(let verweis)? = angaben.removeValue(forKey: "$ref") {
            return .verweis(verweis.replacingOccurrences(of: "#/$defs/", with: ""))
        }
        if case .text(let feld)? = angaben.removeValue(forKey: "x-nach") {
            return regeln(&angaben, "oneOf").map { .nach(feld: feld, formen: $0) }
        }
        if angaben.keys.contains("anyOf") {
            return regeln(&angaben, "anyOf").map { .einesVon($0) }
        }
        if let wert = angaben.removeValue(forKey: "const") {
            return .genau(wert)
        }
        if case .liste(let worte)? = angaben.removeValue(forKey: "enum") {
            return .worte(worte)
        }
        guard case .text(let art)? = angaben.removeValue(forKey: "type") else {
            return nil
        }
        return lies(art, &angaben)
    }

    private static func lies(_ art: String, _ angaben: inout [String: JSONWert]) -> Regel? {
        switch art {
        case "null":
            return .nichts
        case "boolean":
            return .wahrheit
        case "string":
            return text(&angaben)
        case "integer", "number":
            return .zahl(
                ganz: art == "integer",
                von: zahl(&angaben, "minimum"),
                bis: zahl(&angaben, "maximum"),
                schritt: zahl(&angaben, "multipleOf")
            )
        case "array":
            return .liste(
                stellen: regeln(&angaben, "prefixItems") ?? [],
                jede: angaben.removeValue(forKey: "items").flatMap { Regel($0) },
                von: ganze(&angaben, "minItems") ?? 0,
                bis: ganze(&angaben, "maxItems")
            )
        case "object":
            return felder(&angaben)
        default:
            return nil
        }
    }

    private static func text(_ angaben: inout [String: JSONWert]) -> Regel? {
        var muster: Muster?
        if case .text(let text)? = angaben.removeValue(forKey: "pattern") {
            guard let bekannt = Muster(rawValue: text) else {
                return nil
            }
            muster = bekannt
        }
        return .text(von: ganze(&angaben, "minLength") ?? 0, bis: ganze(&angaben, "maxLength"), muster: muster)
    }

    private static func felder(_ angaben: inout [String: JSONWert]) -> Regel? {
        var felder: [String: Regel] = [:]
        if case .felder(let namen)? = angaben.removeValue(forKey: "properties") {
            for (name, wert) in namen {
                guard let regel = Regel(wert) else {
                    return nil
                }
                felder.updateValue(regel, forKey: name)
            }
        }
        var pflicht: [String] = []
        if case .liste(let namen)? = angaben.removeValue(forKey: "required") {
            pflicht = namen.compactMap { name in
                guard case .text(let name) = name else {
                    return nil
                }
                return name
            }
        }
        let offen = angaben.removeValue(forKey: "additionalProperties") != .wahrheit(false)
        return .felder(
            felder: felder,
            pflicht: pflicht,
            offen: offen,
            von: ganze(&angaben, "minProperties") ?? 0,
            bis: ganze(&angaben, "maxProperties")
        )
    }

    private static func regeln(_ angaben: inout [String: JSONWert], _ name: String) -> [Regel]? {
        guard case .liste(let liste)? = angaben.removeValue(forKey: name) else {
            return nil
        }
        let regeln = liste.compactMap { Regel($0) }
        return regeln.count == liste.count ? regeln : nil
    }

    private static func zahl(_ angaben: inout [String: JSONWert], _ name: String) -> Double? {
        guard case .zahl(let zahl)? = angaben.removeValue(forKey: name) else {
            return nil
        }
        return zahl
    }

    private static func ganze(_ angaben: inout [String: JSONWert], _ name: String) -> Int? {
        zahl(&angaben, name).flatMap { Int(exactly: $0) }
    }

    /// Alle Regeln, auf die diese verweist, auch verschachtelt.
    var verweise: Set<String> {
        switch self {
        case .verweis(let name):
            return [name]
        case .nach(_, let regeln), .einesVon(let regeln):
            return regeln.reduce(into: []) { $0.formUnion($1.verweise) }
        case .liste(let stellen, let jede, _, _):
            return stellen.reduce(into: jede?.verweise ?? []) { $0.formUnion($1.verweise) }
        case .felder(let felder, _, _, _, _):
            return felder.values.reduce(into: []) { $0.formUnion($1.verweise) }
        case .genau, .worte, .nichts, .wahrheit, .text, .zahl:
            return []
        }
    }
}
