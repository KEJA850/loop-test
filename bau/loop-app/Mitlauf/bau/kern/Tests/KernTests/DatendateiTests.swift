import Foundation
import XCTest
@testable import Kern

/// Die zwei Dateien an Kevin (T26, `loop-auswertung/DATENFORMAT.md`). Ob das echte PC-Programm sie liest, prueft `datendatei.py`.
final class DatendateiTests: XCTestCase {
    private func um(_ uhr: String, _ tag: String = "2027-02-03") -> String {
        "\(tag)T\(uhr)+01:00"
    }

    private func protokoll(_ name: String = "normal") throws -> Protokoll {
        let alles = try BeispieleDerBrueckeTests.objekt("lage/\(name).json")
        return try Protokoll(daten: JSONSerialization.data(withJSONObject: XCTUnwrap(alles["protokoll"])), format: 1)
    }

    static let app = Dateiangaben.App(fassung: "Testfassung 1", loopVersion: "3.14.15", bau: "17", iphone: "iPhone17,3", ios: "27.1")

    private func dateien(
        _ p: Protokoll, sensor: [Sensorwert] = [], durchgaenge: [String] = [], start: [String] = [], zuletzt: Gesendet.Zuletzt? = nil,
        erstellt: String? = nil
    ) throws -> [Teildatei] {
        let fest = Festgehalten(protokoll: p, sendestand: Sendestand(p), zuletzt: zuletzt)
        let angaben = Dateiangaben(app: Self.app, sensorwerte: sensor, durchgaenge: durchgaenge, startprotokoll: start)
        return try XCTUnwrap(fest.dateien(angaben, erstellt: zeit(erstellt ?? um("12:41:33.412"))))
    }

    private func daten(_ p: Protokoll, sensor: [Sensorwert] = [], durchgaenge: [String] = []) throws -> JSONWert {
        let datei = try XCTUnwrap(dateien(p, sensor: sensor, durchgaenge: durchgaenge).first)
        return try XCTUnwrap(JSONLeser.lies(datei.inhalt))
    }

    // MARK: Kopf und Felder

    func testKopfUndNamen() throws {
        let beide = try dateien(protokoll())
        XCTAssertEqual(beide.map(\.name), ["loop-test-2027-02-03.json", "notizen-2027-02-03.txt"])
        let d = try daten(protokoll())
        XCTAssertEqual(Set(d.felder.keys), [
            "format", "app", "einheit", "erstellt", "test_beginn", "zucker", "eintraege", "pumpe", "werte", "insulin", "pumpenuhr", "durchgaenge", "umstaende", "tage",
        ])
        XCTAssertEqual(d.stelle("format"), .zahl(1))
        XCTAssertEqual(d.stelle("einheit"), .text("mg/dL"))
        XCTAssertEqual(d.stelle("erstellt"), .text(um("12:41:33.412")))
        XCTAssertEqual(d.stelle("test_beginn"), .text("2027-01-30T09:10:22.500+01:00"))
        XCTAssertEqual(d.stelle("app"), .felder([
            "fassung": .text("Testfassung 1"), "loop_version": .text("3.14.15"), "bau": .text("17"), "iphone": .text("iPhone17,3"), "ios": .text("27.1"),
        ]))
        XCTAssertNil(try Festgehalten(protokoll: protokoll("einrichtung"), sendestand: Sendestand(protokoll("einrichtung")), zuletzt: nil)
            .dateien(Dateiangaben(app: Self.app, sensorwerte: [], durchgaenge: [], startprotokoll: []), erstellt: zeit(um("12:00:00.000"))), "ohne Testbeginn gibt es nichts zu senden")
    }

    /// Kein Feld, das nur die App braucht, und kein leeres, das der PC nicht kennt.
    func testFelderJeListe() throws {
        var p = try protokoll()
        let stand = p.eintraege[1].jetzt
        p.eintraege[1].frueher = [FruehererStand(bis: p.geschrieben, stand: stand)]
        p.umstaende[0].geloescht = p.geschrieben
        let d = try daten(p)
        let eintrag: Set = [
            "id", "art", "zeit", "eingabe", "gramm", "essen_zeit", "tempo", "gegen_unterzucker", "dosis", "womit", "verzoegert", "loop", "ohne_vergleich", "bewertungen", "geloescht",
        ]
        XCTAssertEqual(d.stelle("eintraege")?.alsListe.count, p.eintraege.count)
        for zeile in d.stelle("eintraege")?.alsListe ?? [] {
            XCTAssertEqual(Set(zeile.felder.keys), eintrag.union(["frueher"]))
        }
        XCTAssertEqual(Set(d.stelle("eintraege.1.frueher.0")?.felder.keys.map { $0 } ?? []), ["bis", "stand"])
        XCTAssertEqual(Set(d.stelle("eintraege.1.frueher.0.stand")?.felder.keys.map { $0 } ?? []), eintrag)
        let loop: Set = ["ie", "ie_genau", "begrenzt", "null_grund", "berechnet", "zucker", "zucker_zeit", "insulin_aktiv", "essen_aktiv", "fingertest"]
        XCTAssertEqual(Set(d.stelle("eintraege.1.loop")?.felder.keys.map { $0 } ?? []), loop)
        XCTAssertEqual(Set(d.stelle("eintraege.1.frueher.0.stand.loop")?.felder.keys.map { $0 } ?? []), loop)
        for (liste, soll) in [
            ("pumpe", ["id", "art", "beginn", "ende", "ende_eingabe", "geplant", "rate", "prozent", "eingabe", "geloescht"] as Set),
            ("werte", ["name", "ab", "eingabe", "zeilen"]), ("insulin", ["name", "ab", "eingabe"]), ("pumpenuhr", ["abstand", "ab", "eingabe"]),
            ("umstaende", ["id", "art", "beginn", "ende", "eingabe", "geloescht"]), ("tage", ["datum", "besonders"]),
        ] {
            let zeilen = d.stelle(liste)?.alsListe ?? []
            XCTAssertFalse(zeilen.isEmpty, liste)
            for zeile in zeilen {
                XCTAssertEqual(Set(zeile.felder.keys), soll, liste)
            }
        }
        XCTAssertEqual(d.stelle("umstaende.0.geloescht"), .text(p.geschrieben.text), "Geloeschtes bleibt drin")
        XCTAssertEqual(d.stelle("werte")?.alsListe.count, p.werte.count)
    }

    // MARK: Pumpe

    private func umstellung(_ nummer: Int, _ art: Pumpenart, _ beginn: String, ende: String? = nil, endeEingabe: String? = nil, eingabe: String? = nil, geloescht: String? = nil) throws -> Pumpenaenderung {
        let ende = try ende.map { try zeit($0) }
        return Pumpenaenderung(
            id: Beispiel.kennung(nummer), art: art, beginn: try zeit(beginn), ende: ende, endeEingabe: try endeEingabe.map { try zeit($0) },
            geplant: art == .pausiert ? nil : ende, rate: art == .pausiert ? nil : 0.5, prozent: nil, eingabe: try zeit(eingabe ?? beginn), geloescht: try geloescht.map { try zeit($0) })
    }

    /// `ende` und `ende_eingabe` je Umstellung.
    private func enden(_ pumpe: [Pumpenaenderung]) throws -> [[String?]] {
        var p = try protokoll()
        p.pumpe = pumpe
        return try daten(p).stelle("pumpe")?.alsListe.map { [$0.stelle("ende")?.alsText, $0.stelle("ende_eingabe")?.alsText] } ?? []
    }

    func testEndeDerUmstellungen() throws {
        let erste = try umstellung(1, .weniger, um("08:00:00.000"), ende: um("10:00:00.000"))
        XCTAssertEqual(try enden([erste]), [[um("10:00:00.000"), nil]], "laeuft von selbst aus")
        // Eine neue loest sie ab: Dann endet sie dort, eingetragen mit der neuen.
        let zweite = try umstellung(2, .mehr, um("09:00:00.000"), ende: um("11:00:00.000"), eingabe: um("09:03:00.000"))
        XCTAssertEqual(try enden([erste, zweite]), [[um("09:00:00.000"), um("09:03:00.000")], [um("11:00:00.000"), nil]])
        // Geloescht loest sie nichts ab, und beide behalten ihr eigenes Ende.
        let weg = try umstellung(2, .mehr, um("09:00:00.000"), ende: um("11:00:00.000"), eingabe: um("09:03:00.000"), geloescht: um("09:30:00.000"))
        XCTAssertEqual(try enden([erste, weg]), [[um("10:00:00.000"), nil], [um("11:00:00.000"), nil]])
        let altesWeg = try umstellung(1, .weniger, um("08:00:00.000"), ende: um("10:00:00.000"), geloescht: um("09:30:00.000"))
        XCTAssertEqual(try enden([altesWeg, zweite]), [[um("10:00:00.000"), nil], [um("11:00:00.000"), nil]])
        // Genau am geplanten Ende: Sie lief aus. Das Ende steht wie geplant da, auch wenn die neue aus einer anderen Zeitzone kommt.
        let danach = try umstellung(2, .mehr, "2027-02-03T14:30:00.000+05:30", ende: um("11:00:00.000"))
        XCTAssertEqual(try enden([erste, danach]).first, [um("10:00:00.000"), nil])
    }

    func testEndeEinerPause() throws {
        let offen = try umstellung(1, .pausiert, um("08:00:00.000"))
        XCTAssertEqual(try enden([offen]), [[nil, nil]])
        let neue = try umstellung(2, .weniger, um("08:30:00.000"), ende: um("09:00:00.000"), eingabe: um("08:31:00.000"))
        XCTAssertEqual(try enden([offen, neue]).first, [um("08:30:00.000"), um("08:31:00.000")])
        // Hat sie das Ende selbst eingetragen, bleibt diese Zeit stehen, auch wenn die neue ein paar Minuten davor beginnt.
        let beendet = try umstellung(1, .pausiert, um("08:00:00.000"), ende: um("08:33:00.000"), endeEingabe: um("08:34:00.000"))
        XCTAssertEqual(try enden([beendet]), [[um("08:33:00.000"), um("08:34:00.000")]])
        let kurzDavor = try umstellung(2, .weniger, um("08:30:00.000"), ende: um("09:00:00.000"), eingabe: um("08:40:00.000"))
        XCTAssertEqual(try enden([beendet, kurzDavor]).first, [um("08:30:00.000"), um("08:34:00.000")])
    }

    // MARK: Zucker

    func testZucker() throws {
        var p = try protokoll()
        p.testBeginn = try zeit(um("00:00:00.000"))
        p.zeitzonen = try XCTUnwrap(p.zeitzonen.ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: zeit(um("09:00:00.000")).datum))
        func wert(_ uhr: String, _ art: Sensorwert.Art) throws -> Sensorwert {
            Sensorwert(zeit: try zeit(um(uhr)).datum, art: art)
        }
        p.fingertests.append(Fingertest(id: Beispiel.kennung(9), zeit: try zeit(um("08:10:00.000")), wert: 99, eingabe: p.geschrieben, geloescht: p.geschrieben))
        let sensor = try [
            wert("08:59:59.999", .zahl(122)), wert("09:00:00.000", .tief), wert("09:05:00.123", .hoch), wert("07:00:00.000", .kalibriert(40)), wert("00:00:00.000", .zahl(90)),
        ] + [Sensorwert(zeit: zeit("2027-02-02T23:59:59.999+01:00").datum, art: .zahl(80)), Sensorwert(zeit: Date(timeIntervalSince1970: 1e13), art: .zahl(80))]
        func zeile(_ zeit: String, _ wert: Double, _ art: String) -> JSONWert {
            .liste([.text(zeit), .zahl(wert), .text(art)])
        }
        XCTAssertEqual(try daten(p, sensor: sensor).stelle("zucker"), .liste([
            zeile(um("00:00:00.000"), 90, "s"), zeile(um("07:00:00.000"), 40, "k"), zeile(um("08:00:00.000"), 118, "f"), zeile(um("08:59:59.999"), 122, "s"),
            zeile("2027-02-03T13:30:00.000+05:30", 40, "tief"), zeile("2027-02-03T13:35:00.123+05:30", 400, "hoch"),
        ]), "ab Testbeginn, nach Zeit, mit dem Abstand von damals, Geloeschtes nicht")
    }

    func testVorDerErstenZeitzoneGiltDieErste() throws {
        var p = try protokoll()
        p.testBeginn = try zeit(um("08:00:00.000"))
        p.zeitzonen = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Europe/Zurich"), jetzt: zeit(um("09:00:00.000")).datum))
        p.zeitzonen = try XCTUnwrap(p.zeitzonen.ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: zeit(um("10:00:00.000")).datum))
        p.fingertests = []
        XCTAssertEqual(try daten(p, sensor: [Sensorwert(zeit: zeit(um("08:30:00.000")).datum, art: .zahl(90))]).stelle("zucker.0.0"), .text(um("08:30:00.000")))
    }

    // MARK: Durchgaenge

    private func durchgang(_ zeit: String, zucker: String? = nil, _ rest: String = "null,0.4512,30,104.2,71.8,1.35,0,24") -> String {
        "[\"\(zeit)\",\(zucker.map { "\"\($0)\"" } ?? "null"),\(rest)]"
    }

    func testDurchgaenge() throws {
        var p = try protokoll()
        p.testBeginn = try zeit(um("00:00:00.000"))
        let gut = durchgang(um("08:00:06.318"), zucker: um("08:00:01.112"))
        let mitGrund = durchgang(um("08:05:06.000"), "\"missingDataError:glucose\",null,null,null,null,null,null,null")
        let zeilen = [
            mitGrund, gut, "", "[\"" + um("08:00:06.318"), gut + gut, "[]", "{}", "null", durchgang("gestern"), durchgang(um("08:10:00.000"), "null,1,30,1,1,1,1"),
            durchgang(um("08:10:00.000"), "null,1,null,1,1,1,1,1"), durchgang(um("08:10:00.000"), "null,1,30,1,1,1,1,true"), durchgang(um("08:10:00.000"), "7,1,30,1,1,1,1,1"),
            durchgang(um("08:10:00.000"), "null,1,30,100000,1,1,1,1"), durchgang(um("08:10:00.000"), zucker: "x"), durchgang(um("08:10:00.000"), "null,1,30,\"1\",1,1,1,1"),
            // Doppelt, einmal mit anderem Abstand: Es ist derselbe Moment.
            gut, durchgang("2027-02-03T12:30:06.318+05:30", zucker: um("08:00:01.112")),
            // Vor dem Testbeginn gehoert nichts hinein.
            durchgang("2027-02-02T23:59:59.999+01:00", zucker: um("08:00:01.112")),
            " " + durchgang(um("07:55:00.000"), zucker: um("07:54:00.000"), "null, null, null, 131.6, -118.4, 1e-3, 0, 24") + " ",
        ]
        let d = try XCTUnwrap(daten(p, durchgaenge: zeilen).stelle("durchgaenge")?.alsListe)
        XCTAssertEqual(d.compactMap { $0.stelle("0")?.alsText }, [um("07:55:00.000"), um("08:00:06.318"), um("08:05:06.000")])
        XCTAssertEqual(d.dropFirst().first, JSONLeser.lies(Data(gut.utf8)))
        XCTAssertEqual(d.last, JSONLeser.lies(Data(mitGrund.utf8)))
        XCTAssertEqual(d.first?.alsListe.suffix(3), [.zahl(0.001), .zahl(0), .zahl(24)])
        XCTAssertNotNil(Durchgangszeile(durchgang(um("08:00:00.000"), "null,1,30,99999,1,1,1,1")))
        XCTAssertNil(Durchgangszeile(durchgang(um("08:00:00.000"), "null,1,30,-100000,1,1,1,1")))
        // Wie viele wegblieben, steht bei den Notizen. Leere Zeilen und doppelte zaehlen nicht.
        let notizen = String(decoding: try XCTUnwrap(dateien(p, durchgaenge: zeilen).last).inhalt, as: UTF8.self)
        XCTAssertTrue(notizen.contains("\nZeilen von Loops Durchgängen, die nicht lesbar sind: 13\n"), notizen)
    }

    func testLuecken() throws {
        var p = try protokoll()
        p.testBeginn = try zeit(um("02:00:00.000"))
        func technik(_ zeilen: [String], erstellt: String) throws -> [String] {
            let text = try XCTUnwrap(dateien(p, durchgaenge: zeilen, erstellt: erstellt).last).inhalt
            return String(decoding: text, as: UTF8.self).components(separatedBy: "\n").filter { $0.contains("Lücke") }
        }
        func lauf(_ uhr: String, zucker: String? = nil, bekannt: Int = 24, tag: String = "2027-02-03") -> String {
            durchgang(um(uhr, tag), zucker: um(zucker ?? uhr, tag), "null,null,null,100,90,1,0,\(bekannt)")
        }
        // Genau 16 Minuten sind noch keine Luecke, eine Tausendstelsekunde mehr schon.
        XCTAssertEqual(try technik([lauf("02:16:00.000"), lauf("02:32:00.000")], erstellt: um("02:48:00.000")), [])
        XCTAssertEqual(try technik([lauf("02:16:00.001", bekannt: 9)], erstellt: um("02:20:00.000")), ["Lücke 03.02.2027, 02:00 bis 02:16, danach kannte Loop 9 Werte aus 2 Stunden"])
        XCTAssertEqual(try technik([lauf("02:10:00.000")], erstellt: um("02:26:00.001")), ["Lücke seit 03.02.2027, 02:10, noch offen"])
        // Ein Durchgang ohne neuen Wert beendet sie nicht, einer ohne jeden Wert auch nicht.
        XCTAssertEqual(
            try technik([lauf("02:10:00.000"), lauf("02:20:00.000", zucker: "02:10:00.000"), durchgang(um("02:22:00.000"), "\"x\",null,null,null,null,null,null,null"), lauf("02:30:00.000", bekannt: 1)], erstellt: um("02:40:00.000")),
            ["Lücke 03.02.2027, 02:10 bis 02:30, danach kannte Loop 1 Wert aus 2 Stunden"])
        // Ueber Mitternacht mit beiden Tagen.
        XCTAssertEqual(
            try technik([lauf("02:10:00.000"), lauf("03:25:00.000", bekannt: 9, tag: "2027-02-04")], erstellt: um("03:30:00.000", "2027-02-04")),
            ["Lücke 03.02.2027, 02:10 bis 04.02.2027, 03:25, danach kannte Loop 9 Werte aus 2 Stunden"])
        XCTAssertEqual(try technik([], erstellt: um("03:00:00.000")), ["Lücke seit 03.02.2027, 02:00, noch offen"])
        // Fehlt die Zahl, wird nichts erfunden.
        XCTAssertEqual(try technik([durchgang(um("02:30:00.000"), zucker: um("02:29:00.000"), "null,null,null,100,90,1,0,null")], erstellt: um("02:40:00.000")), ["Lücke 03.02.2027, 02:00 bis 02:30"])
    }

    // MARK: Notizen

    private func notiz(_ nummer: Int, _ zeit: String, _ text: String, umstand: Int? = nil, zucker: String = "122, stabil") throws -> Notiz {
        Notiz(
            id: Beispiel.kennung(nummer), zeit: try self.zeit(zeit), seite: "Heute", text: text, zucker: zucker, umstand: umstand.map(Beispiel.kennung), eingabe: try self.zeit(zeit),
            geaendert: nil, geloescht: nil)
    }

    private func zeit(_ text: String) throws -> Zeitpunkt {
        try KernTests.zeit(text)
    }

    func testNotizen() throws {
        var p = try protokoll()
        p.testBeginn = try zeit(um("12:30:00.000"))
        p.umstaende = [Umstand(id: Beispiel.kennung(50), art: .auswaerts, beginn: p.geschrieben, ende: nil, eingabe: p.geschrieben, geloescht: nil)]
        p.notizen = try [
            notiz(1, um("08:00:00.000", "2027-02-02"), "alt"), notiz(2, um("09:05:00.000"), "eine\nzwei", umstand: 50), notiz(3, um("10:00:00.000"), "", umstand: 50),
            notiz(4, um("11:00:00.000"), "geändert", zucker: "kein Wert"), notiz(5, um("12:00:00.000"), "weg"),
        ]
        let zuletzt = Gesendet.Zuletzt(um: p.geschrieben, inhalt: Sendestand(p).inhalt)
        p.notizen[3].text = "geändert!"
        p.notizen[4].geloescht = p.geschrieben
        p.notizen.append(try notiz(6, um("12:10:00.000"), "neu"))
        p.eintraege[0].jetzt.ohneVergleich = .unklar
        p.eintraege[0].jetzt.loopFehler = "missingDataError"
        p.eintraege[1].jetzt.ohneVergleich = .unklar
        // Stehen zwei Fehler da, zaehlt der juengste.
        var davor = p.eintraege[0].jetzt
        davor.loopFehler = "frueher"
        p.eintraege[0].frueher = [FruehererStand(bis: p.geschrieben, stand: davor)]
        let text = String(decoding: try XCTUnwrap(dateien(p, start: ["03.02.2027, 07:02:11 Uhr: App gestartet", ""], zuletzt: zuletzt).last).inhalt, as: UTF8.self)
        XCTAssertEqual(text, """
            Notizen zur Testfassung 1
            Erstellt: 03.02.2027, 12:41 Uhr
            Anzahl: 4

            NEU SEIT DEM LETZTEN SENDEN

            03.02.2027, 12:10 Uhr, Seite „Heute“, Zucker: 122, stabil
            neu

            03.02.2027, 11:00 Uhr, Seite „Heute“, Zucker: kein Wert
            geändert!

            SCHON GESENDET

            03.02.2027, 09:05 Uhr, Seite „Heute“, Zucker: 122, stabil, Art: Auswärts gegessen
            eine
            zwei

            02.02.2027, 08:00 Uhr, Seite „Heute“, Zucker: 122, stabil
            alt

            TECHNIK

            03.02.2027, 07:02:11 Uhr: App gestartet
            02.02.2027, 18:40 Uhr, Eintrag \(p.eintraege[0].jetzt.id.uuidString): Loop konnte nicht rechnen (missingDataError)
            02.02.2027, 21:05 Uhr, Eintrag \(p.eintraege[1].jetzt.id.uuidString): Loop konnte nicht rechnen (ohne Angabe)

            """)
    }

    func testNotizenOhneNotiz() throws {
        var p = try protokoll()
        p.testBeginn = try zeit(um("12:30:00.000"))
        p.notizen = []
        // Rechnet Loop gerade noch, ist das kein Fehler. Wurde der Eintrag danach geaendert, steht die Fehlerart im alten Stand.
        p.eintraege[0].jetzt.vergleich = .rechnet
        p.eintraege[0].jetzt.ohneVergleich = .unklar
        var alt = p.eintraege[1].jetzt
        alt.ohneVergleich = .unklar
        alt.loopFehler = "x"
        p.eintraege[1].frueher = [FruehererStand(bis: p.geschrieben, stand: alt)]
        p.eintraege[1].jetzt.ohneVergleich = .geaendert
        p.eintraege[1].jetzt.geloescht = p.geschrieben
        let text = String(decoding: try XCTUnwrap(dateien(p).last).inhalt, as: UTF8.self)
        XCTAssertEqual(text, """
            Notizen zur Testfassung 1
            Erstellt: 03.02.2027, 12:41 Uhr
            Anzahl: 0

            Keine Notizen.

            TECHNIK

            02.02.2027, 21:05 Uhr, Eintrag \(p.eintraege[1].jetzt.id.uuidString): Loop konnte nicht rechnen (x)

            """)
    }

    // MARK: Im Kern

    func testDerKernHaeltDenStandFest() throws {
        let welt = try Spielwelt(lage: "normal")
        let angaben = Dateiangaben(app: Self.app, sensorwerte: [], durchgaenge: [], startprotokoll: [])
        func auftrag(_ name: String, _ inhalt: String) throws -> Data {
            try Data(JSONWert.felder([
                "bruecke": .zahl(1), "auftrag": .text(name), "nummer": .text(UUID().uuidString), "jetzt": .text(welt.uhr.text), "basis": .zahl(Double(welt.protokoll.stand)),
                "danach": .felder(["folge": .zahl(Double(welt.protokoll.rest.folge + 1)), "inhalt": .null]), "inhalt": XCTUnwrap(JSONLeser.lies(Data(inhalt.utf8))),
            ]).festerText.utf8)
        }
        func ohneBuchung(_ name: String, _ inhalt: String) throws -> Data {
            try Data(JSONWert.felder([
                "bruecke": .zahl(1), "auftrag": .text(name), "nummer": .text(UUID().uuidString), "jetzt": .text(welt.uhr.text), "inhalt": XCTUnwrap(JSONLeser.lies(Data(inhalt.utf8))),
            ]).festerText.utf8)
        }
        XCTAssertNil(welt.kern.teildateien(angaben), "es wird nichts geteilt")
        // Auch wenn die Huelle gleich mitten im Wunsch danach fragt, darf nichts haengen.
        let post = try welt.schicke(ohneBuchung("teilen", #"{"was":"daten","aus_ende":false}"#))
        XCTAssertEqual(post.last?["antwort.ok"], .wahrheit(true))
        XCTAssertEqual(welt.kern.inDerSchlange { welt.kern.teildateien(angaben)?.count }, 2)
        // Was danach dazukommt, steht nicht darin und gilt auch nicht als gesendet.
        XCTAssertEqual(try welt.schicke(auftrag("besonderer_tag", #"{"datum":"2027-02-02","besonders":true}"#)).last?["antwort.ok"], .wahrheit(true))
        welt.uhr.jetzt += 60
        let datei = try XCTUnwrap(JSONLeser.lies(XCTUnwrap(welt.kern.teildateien(angaben)?.first).inhalt))
        XCTAssertEqual(datei.stelle("tage")?.alsListe.count, 1)
        XCTAssertEqual(datei.stelle("erstellt"), .text(welt.uhr.text))
        XCTAssertEqual(try welt.tu { $0.melde(.teilen(.gesendet(mit: .airDrop, ausEnde: false))) }.last?["daten.neu_seitdem.sonst"], .wahrheit(true))
        XCTAssertNil(welt.kern.teildateien(angaben), "vorbei")
    }

    /// Drei Monate: 90 Tage zu 288 Werten und Durchgaengen.
    func testNachDreiMonatenSchnellGenug() throws {
        var p = try protokoll()
        p.testBeginn = try zeit("2026-11-05T00:00:00.000+01:00")
        let beginn = try zeit("2026-11-05T00:00:00.000+01:00").datum
        let zone = try testzone("Europe/Zurich")
        let zeiten = (0..<Laenge.anzahl(25_920, kurz: 2_880)).map { beginn + Double($0) * 300 }
        let sensor = zeiten.map { Sensorwert(zeit: $0, art: .zahl(122)) }
        let zeilen = zeiten.compactMap { Zeitpunkt(datum: $0 + 5, zone: zone)?.text }.map { durchgang($0, zucker: $0) }
        let anfang = Date()
        let datei = try XCTUnwrap(dateien(p, sensor: sensor, durchgaenge: zeilen).first)
        XCTAssertLessThan(Date().timeIntervalSince(anfang), 20)
        XCTAssertEqual(try XCTUnwrap(JSONLeser.lies(datei.inhalt)).stelle("durchgaenge")?.alsListe.count, zeiten.count)
    }
}

private extension JSONWert {
    var felder: [String: JSONWert] {
        guard case .felder(let felder) = self else {
            return [:]
        }
        return felder
    }
}
