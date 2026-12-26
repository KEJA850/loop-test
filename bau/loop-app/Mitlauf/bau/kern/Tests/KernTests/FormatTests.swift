import Foundation
import XCTest
@testable import Kern

/// Entscheidung 20: Aendern sich die Felder einer Datei, braucht sie eine neue Formatnummer und eine Umrechnung.
/// Sonst waeren nach einem Update alle vier Staende unlesbar.
final class FormatTests: XCTestCase {

    private var ordner: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Felder")
    }

    /// Jede Datei des Kerns mit ihrer heutigen Nummer.
    private let dateien: [(name: String, format: Int, umrechnungen: [Int: Umrechnung])] = [
        ("protokoll", Protokoll.format, Protokoll.umrechnungen),
        ("sicherung", Sicherung.format, Sicherung.umrechnungen),
        ("gesendet", Gesendet.format, Gesendet.umrechnungen),
        ("eigenes", Eigenes.format, Eigenes.umrechnungen),
    ]

    func testFelderUndFormatnummerPassenZusammen() throws {
        guard FileManager.default.fileExists(atPath: ordner.path) else {
            throw XCTSkip("Feldlisten nicht da, zum Beispiel am iPhone")
        }
        let vertrag = try XCTUnwrap(Vertrag.eingebaut)
        for datei in dateien {
            let liste = try XCTUnwrap(vertrag.regeln[datei.name]).feldliste(vertrag).joined(separator: "\n") + "\n"
            let festgehalten = ordner.appendingPathComponent("\(datei.name)-\(datei.format).txt")
            if ProcessInfo.processInfo.environment["KERN_FELDLISTE_SCHREIBEN"] == "1" {
                try liste.write(to: festgehalten, atomically: true, encoding: .utf8)
            }
            let damals = try? String(contentsOf: festgehalten, encoding: .utf8)
            XCTAssertEqual(
                liste, damals,
                """
                Die Felder von \(datei.name).json sind andere als bei Format \(datei.format).
                Liegt schon ein Bau bei TestFlight: Formatnummer um eins hoeher, Umrechnung schreiben, eine Datei aus dem alten Bau als \
                Test dazulegen. Sonst: KERN_FELDLISTE_SCHREIBEN=1 swift test --filter FormatTests
                """)
        }
    }

    func testZuJedemAltenFormatGibtEsEineUmrechnung() {
        for datei in dateien {
            for alt in 1..<datei.format {
                XCTAssertNotNil(datei.umrechnungen[alt], "\(datei.name): von \(alt) nach \(alt + 1)")
            }
            XCTAssertEqual(datei.umrechnungen.keys.filter { $0 >= datei.format }, [], "\(datei.name): Umrechnung ohne Ziel")
        }
    }

    func testFeldliste() throws {
        let vertrag = try XCTUnwrap(Vertrag(regeln: ##"""
            {"k":{"type":"string","minLength":1,"maxLength":3},
             "x":{"type":"object","properties":{"a":{"$ref":"#/$defs/k"},"b":{"type":"array","items":{"type":"object","properties":{"c":{"anyOf":[{"type":"integer","minimum":1,"maximum":9},{"type":"null"}]}},"required":["c"],"additionalProperties":false}},"d":{"const":1},"e":{"enum":["u","v"]},"f":{"type":"object"}},"required":["a","b","d"],"additionalProperties":false}}
            """##))
        XCTAssertEqual(vertrag.regeln["x"]?.feldliste(vertrag), [
            "a: text 1 bis 3", "b[].c: ganze Zahl 1 bis 9 | null", "d: genau 1", "e?: \"u\", \"v\"", "f?: irgendwelche Felder",
        ])
    }

    // MARK: Der Weg vom alten ins neue Format, erprobt bevor er gebraucht wird

    /// Ein erfundenes Format 2: Jede Notiz bekommt `wichtig`, und `fingertests` heisst `blutwerte`.
    private struct ProtokollVonMorgen: Speicherbar {
        static let format = 2
        static let umrechnungen: [Int: Umrechnung] = [
            1: { felder in
                felder["blutwerte"] = felder.removeValue(forKey: "fingertests")
                guard case .liste(let notizen)? = felder["notizen"] else {
                    return
                }
                felder["notizen"] = .liste(notizen.map { zeile in
                    guard case .felder(var notiz) = zeile else {
                        return zeile
                    }
                    notiz["wichtig"] = .wahrheit(false)
                    return .felder(notiz)
                })
            },
        ]

        var felder: [String: JSONWert]

        init(daten: Data, felder alte: [String: JSONWert], format: Int) throws {
            felder = try Umrechnungen.rechne(alte, von: format, bis: Self.format, Self.umrechnungen)
            guard felder.keys.contains("blutwerte") else {
                throw Formfehler(stelle: "blutwerte")
            }
        }

        func daten() throws -> Data {
            Data(JSONWert.felder(felder).festerText.utf8)
        }
    }

    func testNachEinemUpdateIstAllesNochDa() throws {
        let jetzt = try zeit("2027-03-28T14:05:37.412+02:00")
        let alt = Data(ProtokollTests.vollesBeispiel.utf8)
        let platte = MerkPlatte(["protokoll.json": alt, "protokoll-1.json": alt])
        var ablage = Ablage<ProtokollVonMorgen>(platte: platte, name: "protokoll", fruehereStaende: 3, ohneLesbarenStand: .nichtsAnfassen)
        guard case .da(var neu, false) = ablage.lies(jetzt: jetzt).ergebnis else {
            return XCTFail("nach dem Update unlesbar")
        }
        XCTAssertEqual(platte.dateien["protokoll.json"], alt, "Lesen allein schreibt nichts")
        guard case .felder(let vorher)? = JSONLeser.lies(alt) else {
            return XCTFail("Beispiel kaputt")
        }
        XCTAssertEqual(neu.felder["format"], .zahl(2))
        XCTAssertEqual(neu.felder["blutwerte"], vorher["fingertests"])
        XCTAssertNil(neu.felder["fingertests"])
        XCTAssertEqual(neu.felder["eintraege"], vorher["eintraege"], "kein Eintrag ist anders")
        guard case .liste(let notizen)? = neu.felder["notizen"], case .felder(let erste)? = notizen.first else {
            return XCTFail("Notizen weg")
        }
        XCTAssertEqual(erste["wichtig"], .wahrheit(false))

        neu.felder["stand"] = .zahl(43)
        XCTAssertEqual(ablage.schreibe(neu, jetzt: jetzt), .gespeichert)
        XCTAssertEqual(platte.dateien["protokoll-format-1.json"], alt, "die Kopie unter eigenem Namen")
        guard case .da(let gelesen, false) = ablage.lies(jetzt: jetzt).ergebnis else {
            return XCTFail("neues Format unlesbar")
        }
        XCTAssertEqual(gelesen, neu)
        // Der frueheren Fassung der App ist das neue Format fremd: Sie fasst nichts an, was sie nicht versteht.
        guard case .unlesbar(.neueresFormat(2)) = Befund<Protokoll>(try neu.daten()) else {
            return XCTFail("altes Programm liest neues Format")
        }
    }

    private func felder(_ text: String) -> [String: JSONWert] {
        guard case .felder(let felder)? = JSONLeser.lies(Data(text.utf8)) else {
            return [:]
        }
        return felder
    }

    func testUmrechnenInMehrerenSchritten() throws {
        let schritte: [Int: Umrechnung] = [
            1: { $0["b"] = $0.removeValue(forKey: "a") },
            2: { $0["c"] = $0.removeValue(forKey: "b") },
        ]
        XCTAssertEqual(try Umrechnungen.rechne(felder(#"{"format":1,"a":7}"#), von: 1, bis: 3, schritte), ["format": .zahl(3), "c": .zahl(7)])
        XCTAssertEqual(try Umrechnungen.rechne(felder(#"{"format":2,"b":7}"#), von: 2, bis: 3, schritte), ["format": .zahl(3), "c": .zahl(7)])
        XCTAssertEqual(try Umrechnungen.rechne(felder(#"{"format":3,"c":7}"#), von: 3, bis: 3, schritte), ["format": .zahl(3), "c": .zahl(7)])
        XCTAssertThrowsError(try Umrechnungen.rechne(felder(#"{"format":1,"a":7}"#), von: 1, bis: 4, schritte), "ein Schritt fehlt")
    }
}
