import XCTest

/// Was alle Simulator-Tests brauchen: starten, das Schild lesen, warten, Bilder machen.
@MainActor
class Simulatorfall: XCTestCase {
    lazy var app = XCUIApplication()
    var startzeile = ""

    /// Was auf dem Schild steht.
    struct Stand: Decodable {
        let zustand: String
        let seiten: Int
        let drehbuch: String
        let verstoesse: Int
        let rechnungen: Int
        let standByte: Int
        let bisLaden: Double
        let bisBild: Double
        let laengstesBild: Double
        /// Was iOS ueber der Seite zeigt, zum Beispiel das Teilen-Menue.
        let darueber: String
        /// „Seite steht nach 9,84 s: App-Start …“
        let startzeile: String
        /// Je `messen` im Drehbuch ein JSON.
        let messungen: [String]
        /// Nur mit `D2_TASTEN`: ein JSON mit dem, was in den Feldern steht, und wo die Tasten in der Seite liegen.
        let tasten: String?
        let seiteLinks: Double?
        let seiteOben: Double?
        let eintraege: Int?
        let kennungen: Int?
        let letzteDosis: Double?
        let letzterVergleich: String?
        let pumpe: Int?
    }

    override func tearDown() async throws {
        // Bei Rot zaehlt, was dastand.
        let bild = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        bild.name = "am-ende-\(name)"
        bild.lifetime = .deleteOnSuccess
        add(bild)
        // Was iOS braucht und was wir. Zum Vergleichen mit dem echten iPhone steht dieselbe Zeile dort im Startprotokoll.
        print("D2-ZEITEN \(name): \(startzeile)")
        app.terminate()
    }

    // MARK: Hilfen

    func starte(neu: String? = nil, drehbuch: String = "", _ mehr: [String: String] = [:]) {
        var umgebung = mehr
        umgebung["D2_NEU"] = neu
        umgebung["D2_DREHBUCH"] = drehbuch
        app.launchEnvironment = umgebung
        app.launch()
    }

    func stand() -> Stand? {
        let schild = app.descendants(matching: .any).matching(identifier: "d2-stand").firstMatch
        guard schild.exists else {
            return nil
        }
        let leser = JSONDecoder()
        leser.keyDecodingStrategy = .convertFromSnakeCase
        return try? leser.decode(Stand.self, from: Data(schild.label.utf8))
    }

    @discardableResult
    func bis(_ was: String, _ sekunden: Double = 60, _ stimmt: (Stand) -> Bool) throws -> Stand {
        let ende = Date().addingTimeInterval(sekunden)
        var letzter: Stand?
        while Date() < ende {
            if let jetzt = stand() {
                letzter = jetzt
                startzeile = jetzt.startzeile
                if stimmt(jetzt) {
                    return jetzt
                }
                if jetzt.drehbuch.hasPrefix("gescheitert") {
                    break
                }
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        throw Fehler.kamNie(was, letzter.map { "\($0)" } ?? "die App zeigt nichts")
    }

    enum Fehler: Error {
        case kamNie(String, String)
    }

    @discardableResult
    func bisFertig(_ sekunden: Double = 180) throws -> Stand {
        try bis("Drehbuch fertig", sekunden) { $0.drehbuch == "fertig" }
    }

    /// Steht dieser Text irgendwo, auch als Teil eines Knopfs? WebKit gibt „Kohlenhydrate 55 g“ als einen einzigen Knopf aus.
    func steht(_ text: String, in wo: XCUIElement) -> Bool {
        wo.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.waitForExistence(timeout: 20)
    }

    /// - Parameter marke: die Zahl aus `marke:` im Drehbuch. Ein voller Rechner malt spaeter, als die Seite umbaut: Im Lauf
    ///   51912280125 zeigten vier Bilder noch den Bildschirm davor. Fotografiert wird darum, bis die Marke darauf ist.
    func bild(_ name: String, marke: Int? = nil) {
        var foto = XCUIScreen.main.screenshot()
        let ende = Date().addingTimeInterval(60)
        while let marke, Marke.lies(Bildrand.lies(foto)) != marke {
            guard Date() < ende else {
                XCTFail("Das Bild „\(name)“ zeigt auch nach 60 Sekunden nicht, was in der Seite steht")
                break
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            foto = XCUIScreen.main.screenshot()
        }
        let anhang = XCTAttachment(screenshot: foto)
        anhang.name = "bild-" + name
        anhang.lifetime = .keepAlways
        add(anhang)
    }
}
