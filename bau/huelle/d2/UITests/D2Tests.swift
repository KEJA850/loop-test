import XCTest

/// Lauf D2: die kleine App im Simulator. Ein Drehbuch tippt in der Seite, der Test beendet, sperrt und startet die App
/// und liest auf einem unsichtbaren Schild nach, was wirklich gespeichert ist.
///
/// Dieselben Faelle laufen am PC in Chrome (bau/huelle/probe/d2.mjs). Ist hier etwas rot und dort gruen, liegt es an
/// WebKit, an der Szene oder an der Projektdatei.
@MainActor
final class D2Tests: Simulatorfall {
    private static let eingabe = "eintragen;taste=4;taste=5;feld=dosis;taste=4"
    private static let buchung = eingabe + ";fragen;text:4,0 IE schon abgegeben?"
    /// Vier Tage, sechs Eintraege am Tag.
    private nonisolated static let vorher = 24

    override func setUp() async throws {
        continueAfterFailure = false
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
        starte(neu: "4", drehbuch: Self.buchung + ";ja;text:Gespeichert;steht:Vergleich|Loops Vorschlag;marke:1")
        try bisFertig()
        let stand = try bis("Loops Zahl") { $0.letzterVergleich == "da" }
        pruefeEinmal(stand)
        XCTAssertEqual(stand.letzteDosis, 4)
        XCTAssertEqual(stand.rechnungen, 1)
        bild("vergleich", marke: 1)
    }

    // MARK: Beenden mitten in der Buchung

    /// - Parameter gebucht: ob die Dosis schon auf der Platte steht, wenn die App endet.
    private func beendeMitten(_ ende: Int, davor: Int = 0, gebucht: Bool) throws {
        starte(neu: "4", drehbuch: Self.buchung + ";ende;ja", ["D2_ENDE": "\(ende)", "D2_ENDE_DAVOR": "\(davor)"])
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 180), "Die App haette sich beenden muessen")
        if gebucht {
            // Nie wieder die Frage, und der Eintrag steht schon da.
            starte(drehbuch: "text:Gespeichert: 4,0 IE;ohne:schon abgegeben?")
            pruefeEinmal(try bisFertig())
        } else {
            // Dann muss die Frage wieder dastehen, und gebucht ist noch nichts (am-iphone-pruefen.md, Punkt 2).
            starte(drehbuch: "text:4,0 IE schon abgegeben?")
            pruefeEinmal(try bisFertig(), eintraege: Self.vorher)
            app.terminate()
            starte(drehbuch: "text:4,0 IE schon abgegeben?;ja?;text:Gespeichert: 4,0 IE")
            try bisFertig()
            pruefeEinmal(try bis("Eintrag da") { $0.eintraege == Self.vorher + 1 })
        }
        // Und so bleibt es: genau eine, auch nach noch einem Start.
        app.terminate()
        starte()
        pruefeEinmal(try bis("Seite steht", 120) { $0.zustand == "steht" })
    }

    func test03EndeVorDemSchreiben() throws {
        try beendeMitten(1, gebucht: false)
    }

    func test04EndeMittenImSchreiben() throws {
        try beendeMitten(2, gebucht: false)
    }

    func test05EndeGleichNachDemSpeichern() throws {
        try beendeMitten(3, gebucht: true)
    }

    func test06EndeBeiLoopsZahl() throws {
        try beendeMitten(1, davor: 1, gebucht: true)
        try beendeMitten(3, davor: 1, gebucht: true)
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
        starte(neu: "4", drehbuch: Self.eingabe + ";warte:1;stumm;seite:2;text:45 g;text:4 IE")
        try bis("stumm") { $0.drehbuch.contains("seite:2") }
        XCUIDevice.shared.press(.home)
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        app.activate()
        // Das Drehbuch wartet, bis die neue Seite wirklich steht, und sieht dann nach, ob 45 und 4 noch da sind.
        let stand = try bisFertig()
        XCTAssertEqual(stand.seiten, 2, "Einmal neu bauen reicht")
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
        // Das Menue gehoert iOS und fuellt sich erst nach und nach.
        RunLoop.current.run(until: Date().addingTimeInterval(8))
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
        print("D2-MESSUNG " + stand.startzeile)
        let anhang = XCTAttachment(string: satz)
        anhang.name = "messung"
        anhang.lifetime = .keepAlways
        add(anhang)
        // Grob. Der Simulator ist kein iPhone, dort misst Punkt 30 in am-iphone-pruefen.md.
        XCTAssertLessThan(stand.laengstesBild, 3)
    }

    func test13BildVonJedemHauptbildschirm() throws {
        for (ansicht, titel) in [("heute", "Heute"), ("verlauf", "Verlauf"), ("daten", "Daten"), ("einstellungen", "Einstellungen")] {
            starte(neu: "4", drehbuch: "tab=\(ansicht);steht:\(titel);marke:1")
            try bisFertig()
            bild(ansicht, marke: 1)
        }
        starte(neu: "4", drehbuch: Self.eingabe + ";steht:Eintragen;marke:1")
        try bisFertig()
        bild("eintragen", marke: 1)
        starte(neu: "leer", drehbuch: "steht:Willkommen;marke:1")
        try bisFertig()
        bild("willkommen", marke: 1)
    }

    /// Schnelle Paare und Dreier mit echten Tipps, dabei springt staendig die Minute um, neuer Zucker kommt, und Antworten
    /// kommen zu spaet. Jede Zahl muss stimmen. In Lauf 51922349852 wurde aus 55 eine 5: Der erste Tipp malte die Tasten neu,
    /// waehrend der zweite Finger schon auflag.
    ///
    /// XCTest tippt nur dieselbe Taste so schnell. Verschiedene Ziffern mit zwei Daumen prueft `probe/tipps.mjs` in Chrome.
    func test17SchnelleZiffern() throws {
        starte(neu: "4", drehbuch: "eintragen;stoere:250")
        try bisFertig()
        let feld = app.webViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Kohlenhydrate")).firstMatch
        XCTAssertTrue(feld.waitForExistence(timeout: 20))
        var falsch: [String] = []
        for nummer in 0..<30 {
            let ziffer = "\(nummer % 9 + 1)", anzahl = nummer.isMultiple(of: 2) ? 2 : 3
            // Noch einmal auf das Feld: Die naechste Ziffer beginnt eine neue Zahl.
            feld.tap()
            app.webViews.buttons[ziffer].firstMatch.tap(withNumberOfTaps: anzahl, numberOfTouches: 1)
            let soll = String(repeating: ziffer, count: anzahl), ende = Date().addingTimeInterval(5)
            var ist = ""
            repeat {
                ist = feld.label.filter(\.isNumber)
            } while ist != soll && Date() < ende
            if ist != soll {
                falsch.append("\(ist.isEmpty ? "nichts" : ist) statt \(soll)")
            }
        }
        print("D2-TIPPS 30 Zahlen, \(falsch.count) falsch\(falsch.isEmpty ? "" : ": " + falsch.joined(separator: ", "))")
        XCTAssertEqual(falsch, [])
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
        XCTAssertTrue(steht("55", in: app.webViews.firstMatch), "Aus zwei schnellen Tipps muss 55 werden")
        let feld = app.buttons["pruefstreifen"].firstMatch
        XCTAssertTrue(feld.waitForExistence(timeout: 10))
        feld.tap()
        XCTAssertTrue(steht("Antwort verzögern", in: app))
        // Ein Schalter laesst sich antippen und zeigt, was gilt
        app.descendants(matching: .any).matching(identifier: "Antwort verzögern").firstMatch.tap()
        XCTAssertTrue(steht("3 Sekunden", in: app))
        bild("pruefbau")
    }
}
