import Foundation
import XCTest

/// Kein Absturz durch Daten: Was abstuerzen kann, kommt im Kern nicht vor.
final class VerbotenTests: XCTestCase {

    private func quellen(_ wo: String = "Sources/Kern") throws -> [(name: String, zeilen: [String])] {
        let ordner = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(wo)
        guard let alle = FileManager.default.enumerator(at: ordner, includingPropertiesForKeys: nil) else {
            throw XCTSkip("Quellen nicht da")
        }
        let dateien = alle.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        guard !dateien.isEmpty else {
            throw XCTSkip("Quellen nicht da, zum Beispiel am iPhone")
        }
        return try dateien.map { datei in
            let text = try String(contentsOf: datei, encoding: .utf8)
            return (datei.lastPathComponent, text.components(separatedBy: "\n").map(Self.ohneTextUndKommentar))
        }
    }

    /// Kommentare und Texte in Anfuehrungszeichen zaehlen nicht, wohl aber, was in `\\(…)` steht.
    static func ohneTextUndKommentar(_ zeile: String) -> String {
        var ergebnis = ""
        var imText = false
        var klammern: [Int] = []
        var davor: Character = " "
        for zeichen in zeile {
            if imText {
                if davor == "\\" && zeichen == "(" {
                    imText = false
                    klammern.append(1)
                    ergebnis.append(" ")
                } else if zeichen == "\"" && davor != "\\" {
                    imText = false
                    ergebnis.append("\"")
                }
                davor = davor == "\\" ? " " : zeichen
                continue
            }
            if zeichen == "/" && davor == "/" {
                ergebnis.removeLast()
                break
            }
            if zeichen == "\"" {
                imText = true
            }
            if let offen = klammern.last {
                let jetzt = offen + (zeichen == "(" ? 1 : 0) - (zeichen == ")" ? 1 : 0)
                klammern[klammern.count - 1] = jetzt
                if jetzt == 0 {
                    klammern.removeLast()
                    imText = true
                }
            }
            ergebnis.append(zeichen)
            davor = zeichen
        }
        return ergebnis
    }

    static let verboten: [(name: String, muster: String)] = [
        ("Ausrufezeichen hinter einem Wert", #"[A-Za-z0-9_\)\]\}>`"]!(?!=)"#),
        ("try! oder as!", #"\b(try|as)!"#),
        ("absichtlicher Absturz", #"\b(fatalError|preconditionFailure|precondition|assertionFailure|assert|abort|exit)\s*\("#),
        ("ungepruefter Index", #"[A-Za-z0-9_\)\]\?]\["#),
        ("Entfernen ohne Pruefung", #"\.(removeFirst|removeLast|removeSubrange|remove\(at:|swapAt|insert\([^)]*at:|replaceSubrange)"#),
        ("Woerterbuch mit doppelten Schluesseln", #"uniqueKeysWithValues"#),
        ("Verweis ohne Pruefung", #"\bunowned\b|unsafeBitCast|\bunsafe(ly)?Unwrapped"#),
        ("Textstelle ohne Pruefung", #"\bindex\((after|before|_)"#),
    ]

    /// Diese Zeilen duerfen es, jede mit Grund.
    static let erlaubt: [String] = [
        // Woerterbuch: Fehlt der Schluessel, kommt nil.
        "umbenannt[fund.platz]",
        "userInfo[NSUnderlyingErrorKey]",
        "schritte[alt]",
        "arten[name]",
        "regeln[name]",
        "rechnungen[id]",
        "alte[id]",
        "notizen[id]",
        "auftraege[name]",
        "alt[name]",
        "inhalt[name]",
        "felder[name]",
        "felder[feld]",
        "werte[feld]",
        "links[name]",
        "rechts[name]",
        // Schreibt in ein Feld, nicht in eine Liste.
        "erlaubt[keyPath: nur]",
        // Ganzer Bereich, kann nicht danebenliegen.
        "inhalt[...]",
        "benutzbar[...]",
        "stellen[...]",
    ]

    func testNichtsVerbotenesImKern() throws {
        for (datei, zeilen) in try quellen() {
            for (nummer, zeile) in zeilen.enumerated() {
                // Ein Text als Schluessel gibt es nur bei Woerterbuechern. Fehlt er, kommt nil.
                var rest = zeile.replacingOccurrences(of: "[\"\"]", with: "")
                for erlaubtes in Self.erlaubt {
                    rest = rest.replacingOccurrences(of: erlaubtes, with: "")
                }
                for (name, muster) in Self.verboten {
                    XCTAssertNil(
                        rest.range(of: muster, options: .regularExpression),
                        "\(datei):\(nummer + 1) \(name): \(zeile)")
                }
            }
        }
    }

    /// `XCTestCase` erbt bei Apple von `NSObject`. Heisst eine Hilfsfunktion wie eine Methode dort, nimmt Swift die Methode,
    /// und die Tests uebersetzen nur unter Linux.
    func testKeineHilfsfunktionHeisstWieEineVonApple() throws {
        let namen = "zone|copy|mutableCopy|description|debugDescription|hash|value|setValue|perform|isEqual|superclass|responds|load|initialize"
            + "|name|run|record|measure|expectation|wait|add|invokeTest|setUp|tearDown"
        for (datei, zeilen) in try quellen("Tests/KernTests") {
            for (nummer, zeile) in zeilen.enumerated() where zeile.range(of: #"^\s*(private |fileprivate |static )*func (\#(namen))\("#, options: .regularExpression) != nil {
                XCTFail("\(datei):\(nummer + 1) \(zeile)")
            }
        }
    }

    func testNurFoundation() throws {
        for (datei, zeilen) in try quellen() where datei != "Einfuhr.swift" {
            for zeile in zeilen where zeile.contains("import ") {
                XCTAssertEqual(zeile, "import Foundation", datei)
            }
        }
        // Nur hier haengt der Kern an seinem eigenen kleinen Teil.
        let einfuhr = try quellen().filter { $0.name == "Einfuhr.swift" }.flatMap(\.zeilen).filter { $0.contains("import ") }
        XCTAssertEqual(einfuhr, ["@_exported import Grundlage"])
    }

    /// Die Suche selbst muss anschlagen, sonst beweist sie nichts.
    func testDieSucheFindetWasSieFindenSoll() {
        let schlecht = [
            "let a = wert!", "let a = wert!.text", "try! x()", "a as! B", "fatalError(\"x\")", "let a = liste[0]",
            "let a = liste[i]", "f()[0]", "liste.removeLast()", "liste.remove(at: 3)", "\"\\(wert!)\"", "exit(1)",
        ]
        for zeile in schlecht {
            let rest = Self.ohneTextUndKommentar(zeile)
            XCTAssertTrue(
                Self.verboten.contains { rest.range(of: $0.muster, options: .regularExpression) != nil }, "nicht gefunden: \(zeile)")
        }
        let gut = [
            "guard !leer else {", "a != b", "// wert!", "\"Achtung!\"", "let a: [Int] = [1]", "func f(_ a: [Int]) -> [String: Int]",
            "return []", "let a = \"x[0]\"",
        ]
        for zeile in gut {
            let rest = Self.ohneTextUndKommentar(zeile)
            for (name, muster) in Self.verboten {
                XCTAssertNil(rest.range(of: muster, options: .regularExpression), "\(name) faelschlich: \(zeile)")
            }
        }
    }
}
