import Foundation
import XCTest
@testable import Kern

final class VertragTests: XCTestCase {

    // MARK: JSON lesen

    func testLiestDasselbeWieApple() throws {
        let texte = [
            "null", "true", "false", "0", "-0", "12", "-3.25", "1e3", "2.5E-3", "123456789012", #""""#, #""a\"b\\c\/d\b\f\n\r\t""#, #""\u00e4\ud83d\ude00\u0000""#,
            "[]", "[1,[2,[3]]]", " { \"a\" : [ 1 , null ] , \"b\":{} }\n", #"{"ä":"ü","x":"→"}"#,
        ]
        for text in texte {
            let apple = try JSONDecoder().decode(JSONWert.self, from: Data(text.utf8))
            XCTAssertEqual(JSONLeser.lies(Data(text.utf8)), apple, text)
        }
        XCTAssertEqual(JSONLeser.lies(Data(ProtokollTests.vollesBeispiel.utf8)), try JSONDecoder().decode(JSONWert.self, from: Data(ProtokollTests.vollesBeispiel.utf8)))
    }

    func testLiestKeinenUnsinn() {
        for text in [
            "", " ", "nul", "tru", "falsch", "01", "1.", ".5", "-", "+1", "1e", "1e+", "0x1", "NaN", "Infinity", "1e999", "\"", "\"a", "\"\\", "\"\\x\"", "\"\\u12\"", "\"\\ud83d\"", "\"\\ud83dx\"",
            "\"\\ude00\"", "\"a\nb\"", "\"\u{1}\"", "[", "[1", "[1,", "[1,]", "[,1]", "[1 2]", "{", "{\"a\"", "{\"a\":", "{\"a\":1", "{\"a\":1,", "{\"a\":1,}", "{a:1}", "{1:1}", "{\"a\" 1}", "1 1", "[] []",
            "{\"a\":1,\"a\":2}", "{x\":1}", "\u{FEFF}1",
        ] {
            XCTAssertNil(JSONLeser.lies(Data(text.utf8)), text)
        }
        XCTAssertNil(JSONLeser.lies(Data([0x22, 0xFF, 0x22])), "kein UTF-8")
        // So tief verschachtelt ist nichts von uns. Ohne Grenze liefe der Speicher fuer Aufrufe ueber.
        XCTAssertNil(JSONLeser.lies(Data((String(repeating: "[", count: 100_000) + String(repeating: "]", count: 100_000)).utf8)))
        XCTAssertNotNil(JSONLeser.lies(Data((String(repeating: "[", count: 60) + String(repeating: "]", count: 60)).utf8)))
        XCTAssertNil(JSONLeser.lies(Data((String(repeating: "{\"a\":", count: 100_000) + "1" + String(repeating: "}", count: 100_000)).utf8)))
        XCTAssertNotNil(JSONLeser.lies(Data((String(repeating: "{\"a\":", count: 60) + "1" + String(repeating: "}", count: 60)).utf8)))
        // Die Raender der zweiten Haelfte eines Bildzeichens, und das letzte Steuerzeichen.
        XCTAssertEqual(JSONLeser.lies(Data(#""\ud83d\udfff""#.utf8)), .text("\u{1F7FF}"))
        XCTAssertEqual(JSONLeser.lies(Data(#""\ud83d\udc00""#.utf8)), .text("\u{1F400}"))
        XCTAssertNil(JSONLeser.lies(Data(#""\ud83d\udbff""#.utf8)))
        // Swift liest auch „+041“ als Zahl. In JSON gibt es das nicht.
        for falsch in [#""\u+041""#, #""\u-041""#, #""\u 041""#, #""\u041""#] {
            XCTAssertNil(JSONLeser.lies(Data(falsch.utf8)), falsch)
        }
        XCTAssertEqual(JSONLeser.lies(Data(#""\ud800\udc00""#.utf8)), .text("\u{10000}"))
        XCTAssertEqual(JSONLeser.lies(Data(#""\udbff\udfff""#.utf8)), .text("\u{10FFFF}"))
        XCTAssertEqual(JSONLeser.lies(Data(#""\ud7ff\ue000""#.utf8)), .text("\u{D7FF}\u{E000}"))
        XCTAssertNil(JSONLeser.lies(Data("\"\u{1F}\"".utf8)))
        XCTAssertEqual(JSONLeser.lies(Data("\r\t[\r\n\t1\r]\t".utf8)), .liste([.zahl(1)]))
    }

    func testZufaelligesJSONKommtGleichZurueck() throws {
        var wuerfel = Wuerfel(11)
        func wert(_ tiefe: Int) -> JSONWert {
            switch wuerfel.zahl(0...(tiefe > 3 ? 3 : 5)) {
            case 0: return .null
            case 1: return .wahrheit(wuerfel.trifft(einsVon: 2))
            case 2: return .zahl(Double(wuerfel.zahl(-100_000...100_000)) / [1, 20, 100, 1000][wuerfel.zahl(0...3)])
            case 3: return .text(String((0..<wuerfel.zahl(0...6)).map { _ in ["a", "ä", "\"", "\\", "\n", "→", "😀", "\u{1}", "7"][wuerfel.zahl(0...8)] as Character }))
            case 4: return .liste((0..<wuerfel.zahl(0...4)).map { _ in wert(tiefe + 1) })
            default: return .felder(Dictionary((0..<wuerfel.zahl(0...4)).map { ("f\($0)", wert(tiefe + 1)) }, uniquingKeysWith: { a, _ in a }))
            }
        }
        for _ in 0..<Laenge.anzahl(3_000, kurz: 200) {
            let vorher = wert(0)
            let text = Data(vorher.festerText.utf8)
            XCTAssertEqual(JSONLeser.lies(text), vorher, vorher.festerText)
            XCTAssertEqual(try JSONDecoder().decode(JSONWert.self, from: text), vorher)
        }
    }

    // MARK: Regeln

    private func vertrag(_ text: String) throws -> Vertrag {
        try XCTUnwrap(Vertrag(regeln: text), text)
    }

    private func pruefe(_ regel: String, _ wert: String, _ erwartet: Verstoss?, line: UInt = #line) throws {
        let v = try vertrag("{\"x\":\(regel),\"kennung\":{\"type\":\"string\",\"pattern\":\"^[0-9a-f]{16}$\"}}")
        XCTAssertEqual(v.verstoss(gegen: "x", try XCTUnwrap(JSONLeser.lies(Data(wert.utf8)))), erwartet, line: line)
    }

    func testEinzelneRegeln() throws {
        let feld = Verstoss(grund: .feld, stelle: "")
        let grenze = Verstoss(grund: .grenze, stelle: "")
        try pruefe(#"{"type":"integer","minimum":1,"maximum":3}"#, "1", nil)
        try pruefe(#"{"type":"integer","minimum":1,"maximum":3}"#, "3.0", nil)
        try pruefe(#"{"type":"integer","minimum":1,"maximum":3}"#, "0", grenze)
        try pruefe(#"{"type":"integer","minimum":1,"maximum":3}"#, "4", grenze)
        try pruefe(#"{"type":"integer"}"#, "1.5", feld)
        try pruefe(#"{"type":"number","multipleOf":0.05}"#, "0.15", nil)
        try pruefe(#"{"type":"number","multipleOf":0.05}"#, "99.95", nil)
        try pruefe(#"{"type":"number","multipleOf":0.05}"#, "0.12", grenze)
        try pruefe(#"{"type":"number"}"#, "\"1\"", feld)
        try pruefe(#"{"type":"number"}"#, "true", feld)
        try pruefe(#"{"type":"boolean"}"#, "true", nil)
        try pruefe(#"{"type":"boolean"}"#, "1", feld)
        try pruefe(#"{"type":"null"}"#, "null", nil)
        try pruefe(#"{"type":"null"}"#, "0", feld)
        try pruefe(#"{"const":1}"#, "1", nil)
        try pruefe(#"{"const":1}"#, "true", feld)
        try pruefe(#"{"enum":["a","b"]}"#, "\"b\"", nil)
        try pruefe(#"{"enum":["a","b"]}"#, "\"c\"", feld)
        // Gezaehlt wird wie im Textfeld der Seite: Ein Bildzeichen sind zwei.
        try pruefe(#"{"type":"string","minLength":1,"maxLength":3}"#, "\"\"", grenze)
        try pruefe(#"{"type":"string","minLength":1,"maxLength":3}"#, "\"a😀\"", nil)
        try pruefe(#"{"type":"string","minLength":1,"maxLength":3}"#, "\"ab😀\"", grenze)
        try pruefe(#"{"type":"string","pattern":"^[0-9a-f]{16}$"}"#, "\"cbf29ce484222325\"", nil)
        try pruefe(#"{"type":"string","pattern":"^[0-9a-f]{16}$"}"#, "\"cbf29ce48422232X\"", feld)
        try pruefe(##"{"$ref":"#/$defs/kennung"}"##, "\"x\"", feld)
        try pruefe(#"{"anyOf":[{"type":"integer","minimum":1},{"type":"null"}]}"#, "null", nil)
        try pruefe(#"{"anyOf":[{"type":"integer","minimum":1},{"type":"null"}]}"#, "0", grenze)
        try pruefe(#"{"anyOf":[{"type":"integer","minimum":1},{"type":"null"}]}"#, "\"x\"", feld)
    }

    func testListenUndFelder() throws {
        let liste = #"{"type":"array","items":{"type":"integer","minimum":1},"minItems":1,"maxItems":2}"#
        try pruefe(liste, "[1,2]", nil)
        try pruefe(liste, "[]", Verstoss(grund: .feld, stelle: ""))
        try pruefe(liste, "[1,2,3]", Verstoss(grund: .feld, stelle: ""))
        try pruefe(#"{"type":"array","items":{"type":"integer"}}"#, "[]", nil)
        try pruefe(#"{"type":"string","maxLength":3}"#, #""""#, nil)
        try pruefe(liste, "[1,0]", Verstoss(grund: .grenze, stelle: "[1]"))
        let stellen = #"{"type":"array","prefixItems":[{"type":"string"},{"type":"integer"}],"minItems":2,"maxItems":2}"#
        try pruefe(stellen, #"["a",1]"#, nil)
        try pruefe(stellen, #"["a","b"]"#, Verstoss(grund: .feld, stelle: "[1]"))
        let felder = #"{"type":"object","properties":{"a":{"type":"integer"},"b":{"type":"object","properties":{"c":{"type":"null"}},"required":["c"],"additionalProperties":false}},"required":["a"],"additionalProperties":false,"minProperties":1,"maxProperties":1}"#
        try pruefe(felder, #"{"a":1}"#, nil)
        try pruefe(felder, "{}", Verstoss(grund: .feld, stelle: "a"))
        try pruefe(felder, "[]", Verstoss(grund: .feld, stelle: ""))
        try pruefe(felder, #"{"a":1,"z":1}"#, Verstoss(grund: .feld, stelle: "z"))
        try pruefe(felder, #"{"a":1,"z":1,"y":1}"#, Verstoss(grund: .feld, stelle: "y"))
        try pruefe(felder, #"{"a":1,"b":{"c":null}}"#, Verstoss(grund: .feld, stelle: ""))
        try pruefe(felder.replacingOccurrences(of: ",\"minProperties\":1,\"maxProperties\":1", with: ""), #"{"a":1,"b":{"c":1}}"#, Verstoss(grund: .feld, stelle: "b.c"))
        try pruefe(#"{"type":"object","properties":{},"minProperties":1}"#, "{}", Verstoss(grund: .feld, stelle: ""))
        try pruefe(#"{"type":"object"}"#, #"{"egal":1}"#, nil)
        let nach = #"{"x-nach":"art","oneOf":[{"type":"object","properties":{"art":{"const":"a"},"n":{"type":"integer"}},"required":["art","n"],"additionalProperties":false},{"type":"object","properties":{"art":{"const":"b"}},"required":["art"],"additionalProperties":false}]}"#
        try pruefe(nach, #"{"art":"a","n":1}"#, nil)
        try pruefe(nach, #"{"art":"b"}"#, nil)
        try pruefe(nach, #"{"art":"a"}"#, Verstoss(grund: .feld, stelle: "n"))
        try pruefe(nach, #"{"art":"c"}"#, Verstoss(grund: .feld, stelle: "art"))
        try pruefe(nach, "{}", Verstoss(grund: .feld, stelle: "art"))
        try pruefe(nach, "1", Verstoss(grund: .feld, stelle: ""))
        // Bei „eines davon“ zaehlt der genaueste Fehler.
        try pruefe("{\"anyOf\":[\(nach),{\"type\":\"null\"}]}", #"{"art":"a"}"#, Verstoss(grund: .feld, stelle: "n"))
    }

    func testMuster() throws {
        func passt(_ name: String, _ text: String) throws -> Bool {
            try XCTUnwrap(Vertrag.eingebaut).verstoss(gegen: name, .text(text)) == nil
        }
        XCTAssertTrue(try passt("kennung", "5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11"))
        XCTAssertFalse(try passt("kennung", "5f0c3b1e-7a52-4c0b-9a57-0d1e5b7c2a11"))
        XCTAssertFalse(try passt("kennung", "5F0C3B1E-7A52-5C0B-9A57-0D1E5B7C2A11"), "Fassung 5")
        XCTAssertFalse(try passt("kennung", "5F0C3B1E-7A52-4C0B-7A57-0D1E5B7C2A11"), "andere Art")
        XCTAssertFalse(try passt("kennung", "5F0C3B1E7A524C0B9A570D1E5B7C2A11"))
        XCTAssertTrue(try passt("datum", "2027-01-30"))
        XCTAssertFalse(try passt("datum", "30. Januar"))
        XCTAssertTrue(try passt("zeitpunkt", "2027-01-30T12:00:00.000+01:00"))
        XCTAssertFalse(try passt("zeitpunkt", "2027-01-30T12:00:00.000Z"))
        for (muster, gut, schlecht) in [
            (Muster.halbeStunde, ["00:00", "09:30", "23:30"], ["24:00", "9:30", "09:15", "09:3", "09:300", "0930"]),
            (Muster.datum, ["2027-02-03", "2000-01-01", "2099-12-31"], ["1999-12-31", "2027-02-30", "2027-13-01", "2027-2-3", "20", "2027-02-03T"]),
            (.abdruck, ["0123456789abcdef"], ["0123456789ABCDEF", "0123456789abcde", "0123456789abcdef0"]),
            (.ohneRand, ["a", "a b", "ä"], [" a", "a ", " ", "\u{a0}a", "a\n"]),
            (.bild, ["seite://app/bild/5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11.jpg"], ["seite://app/bild/x.jpg", "http://app/bild/5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11.jpg", "seite://app/bild/5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11.png"]),
        ] {
            for text in gut {
                XCTAssertTrue(muster.passt(text), "\(muster) \(text)")
            }
            for text in schlecht {
                XCTAssertFalse(muster.passt(text), "\(muster) \(text)")
            }
        }
    }

    func testEineUnbekannteRegelFaelltAuf() {
        for text in ["", "[]", #"{"x":1}"#, #"{"x":{"type":"date"}}"#, #"{"x":{"type":"string","pattern":"^neu$"}}"#, #"{"x":{"type":"integer","exclusiveMinimum":1}}"#, #"{"x":{"oneOf":[]}}"#, ##"{"x":{"$ref":"#/$defs/fehlt"}}"##] {
            XCTAssertNil(Vertrag(regeln: text), text)
        }
    }

    // MARK: Der eingebaute Vertrag ist der aus bau/beispiele

    func testEingebauterVertragIstDerAusDerDatei() throws {
        let datei = try BeispieleDerBrueckeTests.ordner().appendingPathComponent("bruecke.schema.json")
        guard case .felder(let schema)? = JSONLeser.lies(try Data(contentsOf: datei)), case .felder(let regeln)? = schema["$defs"], case .felder(let auftraege)? = schema["x-auftraege"] else {
            return XCTFail("Schema nicht lesbar")
        }
        let ausDerDatei = try XCTUnwrap(Vertrag(regeln: JSONWert.felder(regeln).festerText))
        let eingebaut = try XCTUnwrap(Vertrag.eingebaut)
        for (name, regel) in ausDerDatei.regeln where name.split(separator: ".").first != "stand" {
            XCTAssertEqual(eingebaut.regeln[name], regel, "\(name): python -B werkzeug/vertrag_einbetten.py")
        }
        XCTAssertEqual(eingebaut.regeln.count, ausDerDatei.regeln.keys.filter { $0.split(separator: ".").first != "stand" }.count)
        let buchen = auftraege.compactMapValues { wert -> Bool? in
            guard case .felder(let felder) = wert, case .wahrheit(let bucht)? = felder["bucht"] else {
                return nil
            }
            return bucht
        }
        XCTAssertEqual(eingebaut.auftraege, buchen)
        XCTAssertEqual(buchen.count, auftraege.count)
    }
}
