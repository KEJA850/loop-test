import XCTest

/// Lauf D2: die kleine App im Simulator. Ein Drehbuch tippt in der Seite, der Test beendet, sperrt und startet die App
/// und liest auf einem unsichtbaren Schild nach, was wirklich gespeichert ist.
///
/// Dieselben Faelle laufen am PC in Chrome (bau/huelle/probe/d2.mjs). Ist hier etwas rot und dort gruen, liegt es an
/// WebKit, an der Szene oder an der Projektdatei.
@MainActor
final class D2Tests: XCTestCase {
    private lazy var app = XCUIApplication()

    /// Was auf dem Schild steht.
    private struct Stand: Decodable {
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
        let eintraege: Int?
        let kennungen: Int?
        let letzteDosis: Double?
        let letzterVergleich: String?
        let pumpe: Int?
    }

    private static let eingabe = "eintragen;taste=4;taste=5;feld=dosis;taste=4"
    private static let buchung = eingabe + ";fragen;text:4,0 IE schon abgegeben?"
    /// Vier Tage, sechs Eintraege am Tag.
    private nonisolated static let vorher = 24

    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        // Bei Rot zaehlt, was dastand.
        let bild = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        bild.name = "am-ende-\(name)"
        bild.lifetime = .deleteOnSuccess
        add(bild)
        app.terminate()
    }

    // MARK: Hilfen

    private func starte(neu: String? = nil, drehbuch: String = "", _ mehr: [String: String] = [:]) {
        var umgebung = mehr
        umgebung["D2_NEU"] = neu
        umgebung["D2_DREHBUCH"] = drehbuch
        app.launchEnvironment = umgebung
        app.launch()
    }

    private func stand() -> Stand? {
        let schild = app.descendants(matching: .any).matching(identifier: "d2-stand").firstMatch
        guard schild.exists else {
            return nil
        }
        let leser = JSONDecoder()
        leser.keyDecodingStrategy = .convertFromSnakeCase
        return try? leser.decode(Stand.self, from: Data(schild.label.utf8))
    }

    @discardableResult
    private func bis(_ was: String, _ sekunden: Double = 60, _ stimmt: (Stand) -> Bool) throws -> Stand {
        let ende = Date().addingTimeInterval(sekunden)
        var letzter: Stand?
        while Date() < ende {
            if let jetzt = stand() {
                letzter = jetzt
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

    private enum Fehler: Error {
        case kamNie(String, String)
    }

    @discardableResult
    private func bisFertig(_ sekunden: Double = 90) throws -> Stand {
        try bis("Drehbuch fertig", sekunden) { $0.drehbuch == "fertig" }
    }

    private func bild(_ name: String) {
        let anhang = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        anhang.name = "bild-" + name
        anhang.lifetime = .keepAlways
        add(anhang)
    }

    private func pruefeEinmal(_ stand: Stand, eintraege: Int = vorher + 1, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(stand.eintraege, eintraege, "Eintraege", file: file, line: line)
        XCTAssertEqual(stand.kennungen, stand.eintraege, "eine Kennung doppelt", file: file, line: line)
        XCTAssertEqual(stand.verstoesse, 0, "Loops Zahl vor der Dosis", file: file, line: line)
    }

    // MARK: Zuerst das Einfachste. Ist das rot, sagt der Rest nichts

    func test01SeiteLaedtUeberDieEigeneAdresse() throws {
        starte(neu: "4")
        let stand = try bis("Seite steht") { $0.zustand == "steht" }
        XCTAssertEqual(stand.seiten, 1)
        XCTAssertEqual(stand.eintraege, Self.vorher)
    }

    func test02DosisBuchen() throws {
        starte(neu: "4", drehbuch: Self.buchung + ";ja;text:Gespeichert")
        try bisFertig()
        let stand = try bis("Loops Zahl") { $0.letzterVergleich == "da" }
        pruefeEinmal(stand)
        XCTAssertEqual(stand.letzteDosis, 4)
        XCTAssertEqual(stand.rechnungen, 1)
        bild("vergleich")
    }

    // MARK: Beenden mitten in der Buchung

    private func beendeMitten(_ ende: Int, davor: Int = 0) throws {
        starte(neu: "4", drehbuch: Self.buchung + ";ende;ja", ["D2_ENDE": "\(ende)", "D2_ENDE_DAVOR": "\(davor)"])
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 90), "Die App haette sich beenden muessen")
        // „Ja“ nur, wenn die Frage noch dasteht. Genauso wuerde sie es tun.
        starte(drehbuch: "ja?;text:Gespeichert")
        try bisFertig()
        pruefeEinmal(try bis("Eintrag da") { $0.eintraege == Self.vorher + 1 })
    }

    func test03EndeVorDemSchreiben() throws {
        try beendeMitten(1)
    }

    func test04EndeMittenImSchreiben() throws {
        try beendeMitten(2)
    }

    func test05EndeGleichNachDemSpeichern() throws {
        try beendeMitten(3)
    }

    func test06EndeBeiLoopsZahl() throws {
        try beendeMitten(1, davor: 1)
        try beendeMitten(3, davor: 1)
    }

    // MARK: Wegwerfen, sperren, haengen

    func test07SeiteWegwerfen() throws {
        starte(neu: "4", drehbuch: Self.eingabe + ";warte:1;wegwerfen;warte:1;text:45 g;text:4 IE;fragen;warte:1;wegwerfen;warte:1;text:4,0 IE schon abgegeben?;ja;text:Gespeichert")
        let stand = try bisFertig()
        XCTAssertEqual(stand.seiten, 3)
        pruefeEinmal(try bis("Eintrag da") { $0.eintraege == Self.vorher + 1 })
    }

    func test08SperrenUndRueckkehr() throws {
        starte(neu: "4", drehbuch: Self.eingabe + ";warte:12;text:45 g;text:4 IE;fragen;ja;text:Gespeichert")
        try bis("wartet") { $0.drehbuch.contains("warte") }
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 20) || app.wait(for: .runningBackgroundSuspended, timeout: 20))
        RunLoop.current.run(until: Date().addingTimeInterval(10))
        app.activate()
        let stand = try bisFertig()
        XCTAssertEqual(stand.seiten, 1, "Die Seite wurde ohne Not neu gebaut")
        pruefeEinmal(try bis("Eintrag da") { $0.eintraege == Self.vorher + 1 })
    }

    func test09JaUndSofortSperren() throws {
        starte(neu: "4", drehbuch: Self.buchung + ";warte:2;ja;warte:1")
        try bis("Frage steht da") { $0.drehbuch.contains("warte:2") }
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        XCUIDevice.shared.press(.home)
        RunLoop.current.run(until: Date().addingTimeInterval(15))
        app.activate()
        try bisFertig()
        try bis("gebucht oder die Frage") { $0.zustand == "steht" }
        app.terminate()
        starte(drehbuch: "ja?;text:Gespeichert")
        try bisFertig()
        pruefeEinmal(try bis("Eintrag da") { $0.eintraege == Self.vorher + 1 })
    }

    func test10AntwortetNachDerRueckkehrNicht() throws {
        starte(neu: "4", drehbuch: Self.eingabe + ";warte:1;stumm;warte:8;text:45 g;text:4 IE")
        try bis("stumm") { $0.drehbuch.contains("warte:8") }
        XCUIDevice.shared.press(.home)
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        app.activate()
        let stand = try bis("neue Seite", 40) { $0.seiten == 2 && $0.drehbuch == "fertig" }
        XCTAssertEqual(stand.zustand, "steht")
    }

    func test11Notseite() throws {
        starte(neu: "4", ["D2_ZEICHNEN_SCHEITERT": "3"])
        try bis("Notseite") { $0.zustand == "notseite" }
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "Die Anzeige geht gerade nicht.")).firstMatch.exists)
        XCTAssertTrue(app.buttons["Dateien an Kevin senden"].exists)
        bild("notseite")
        app.buttons["Nochmal versuchen"].tap()
        try bis("Seite steht") { $0.zustand == "steht" }
    }

    // MARK: Was iOS darueber zeigt

    func test15TeilenMenueMitBeidenDateien() throws {
        starte(neu: "4", drehbuch: "tab=daten;vorbereiten")
        try bis("Teilen-Menue") { $0.darueber.contains("UIActivityViewController") }
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        bild("teilen")
    }

    func test16Fotowahl() throws {
        starte(neu: "4", drehbuch: "tab=einstellungen;aussehen;bildwahl")
        try bis("Fotowahl") { $0.darueber.contains("PHPickerViewController") }
    }

    // MARK: Messen und ansehen

    func test12NeunzigTage() throws {
        starte(neu: "90", drehbuch: Self.buchung + ";ja;text:Gespeichert;fertig;tab=verlauf;warte:1;tab=heute")
        try bisFertig(180)
        let stand = try bis("gebucht") { $0.eintraege == 541 }
        pruefeEinmal(stand, eintraege: 541)
        let satz = "D2-MESSUNG 90 Tage: Stand \(stand.standByte) Byte, bis laden \(stand.bisLaden) s, bis zum ersten Bild \(stand.bisBild) s, "
            + "laengstes Bild \(stand.laengstesBild) s"
        print(satz)
        let anhang = XCTAttachment(string: satz)
        anhang.name = "messung"
        anhang.lifetime = .keepAlways
        add(anhang)
        // Grob. Der Simulator ist kein iPhone, dort misst Punkt 30 in am-iphone-pruefen.md.
        XCTAssertLessThan(stand.laengstesBild, 3)
    }

    func test13BildVonJedemHauptbildschirm() throws {
        for ansicht in ["heute", "verlauf", "daten", "einstellungen"] {
            starte(neu: "4", drehbuch: "tab=\(ansicht);warte:1")
            try bisFertig()
            bild(ansicht)
        }
        starte(neu: "4", drehbuch: Self.eingabe + ";warte:1")
        try bisFertig()
        bild("eintragen")
        starte(neu: "leer", drehbuch: "text:Willkommen;warte:1")
        try bisFertig()
        bild("willkommen")
    }

    /// Mit echten Tipps statt dem Drehbuch. Steht hinten, weil es an WebKits Bedienungshilfen haengt.
    func test14EchteTipps() throws {
        starte(neu: "4")
        try bis("Seite steht") { $0.zustand == "steht" }
        let knopf = app.webViews.buttons["Eintragen"].firstMatch
        XCTAssertTrue(knopf.waitForExistence(timeout: 20))
        knopf.tap()
        let ziffer = app.webViews.buttons["5"].firstMatch
        XCTAssertTrue(ziffer.waitForExistence(timeout: 10))
        // „55“ schnell getippt ist kein Doppeltipp, und nichts zoomt
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        ziffer.doubleTap()
        XCTAssertTrue(app.webViews.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "55")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["pruefstreifen"].tap()
        XCTAssertTrue(app.staticTexts["Antwort verzögern"].waitForExistence(timeout: 10))
        bild("pruefbau")
    }
}
