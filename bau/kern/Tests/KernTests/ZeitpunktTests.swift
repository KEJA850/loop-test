import Foundation
import XCTest
@testable import Kern

final class ZeitpunktTests: XCTestCase {

    // MARK: Schreiben und Lesen

    func testBeispielAusDemBauplan() throws {
        let datum = try moment(2027, 3, 28, 12, 5, 37, tausendstel: 412)
        let punkt = try XCTUnwrap(Zeitpunkt(datum: datum, zone: testzone("Europe/Zurich")))
        XCTAssertEqual(punkt.text, "2027-03-28T14:05:37.412+02:00")
        XCTAssertEqual(try zeit("2027-03-28T14:05:37.412+02:00"), punkt)
    }

    func testWeltzeitStehtNieAlsZDa() throws {
        let datum = try moment(2027, 1, 5, 7, 8, 9, tausendstel: 1)
        let punkt = try XCTUnwrap(Zeitpunkt(datum: datum, zone: testzone("Etc/UTC")))
        XCTAssertEqual(punkt.text, "2027-01-05T07:08:09.001+00:00")
        XCTAssertNil(Zeitpunkt(text: "2027-01-05T07:08:09.001Z"))
    }

    func testNurDieEineSchreibweiseWirdGelesen() {
        let falsch = [
            "", "x", "2027-03-28",
            "2027-03-28T14:05:37+02:00",
            "2027-03-28T14:05:37.4+02:00",
            "2027-03-28T14:05:37.4123+02:00",
            "2027-03-28T14:05:37,412+02:00",
            "2027-03-28 14:05:37.412+02:00",
            "2027-03-28t14:05:37.412+02:00",
            "2027-03-28T14:05:37.412+0200",
            "2027-03-28T14:05:37.412+02",
            "2027-03-28T14:05:37.412",
            "2027-03-28T14:05:37.412-00:00",
            "2027-03-28T14:05:37.412*02:00",
            "2027-03-28T14:05:37.412+02:00 ",
            " 2027-03-28T14:05:37.412+02:00",
            "2027-03-28T14:05:37.412+02:60",
            "2027-03-28T14:05:37.412+18:01",
            "2027-03-28T14:05:37.412-18:01",
            "2027-03-28T14:05:37.412+19:00",
            "2027-03-28T24:00:00.000+02:00",
            "2027-03-28T14:60:37.412+02:00",
            "2027-03-28T14:05:60.412+02:00",
            "2027-00-28T14:05:37.412+02:00",
            "2027-13-28T14:05:37.412+02:00",
            "2027-02-29T14:05:37.412+02:00",
            "2027-04-31T14:05:37.412+02:00",
            "2027-04-00T14:05:37.412+02:00",
            "1969-12-31T23:59:59.999+00:00",
            "2100-01-01T00:00:00.000+00:00",
            "2027-3-28T14:05:37.412+02:00",
            "+027-03-28T14:05:37.412+02:00",
            "2027-03-28T14:05:37.412+-2:00",
            "2027-03-28T14:05:37.-12+02:00",
            "٢٠٢٧-03-28T14:05:37.412+02:00",
            "2027/03/28T14:05:37.412+02:00",
            "2027-03/28T14:05:37.412+02:00",
            "2027-03-28T14.05:37.412+02:00",
            "2027-03-28T14:05.37.412+02:00",
            "2027-03-28T14:05:37.412+02.00",
        ]
        for text in falsch {
            XCTAssertNil(Zeitpunkt(text: text), "sollte unlesbar sein: \(text)")
        }
    }

    func testRaenderWerdenGelesen() throws {
        for text in [
            "1970-01-01T00:00:00.000+00:00", "2099-12-31T23:59:59.999+00:00",
            "1970-01-01T00:00:00.000+18:00", "2099-12-31T23:59:59.999-18:00",
            "2028-02-29T00:00:00.000+05:45", "2027-12-31T23:59:59.999-09:30",
            "2027-06-01T00:00:00.000-00:30", "2027-06-01T00:00:00.000+00:01",
            "2027-06-01T00:00:00.000+01:59", "2027-06-01T00:00:00.000-11:59",
        ] {
            XCTAssertEqual(try zeit(text).text, text)
        }
    }

    func testAbstand() {
        XCTAssertEqual(Abstand(sekunden: 3600)?.sekunden, 3600)
        XCTAssertEqual(Abstand(sekunden: -12_600)?.text, "-03:30")
        XCTAssertEqual(Abstand(sekunden: 20_700)?.text, "+05:45")
        XCTAssertEqual(Abstand(sekunden: 0)?.text, "+00:00")
        XCTAssertEqual(Abstand(sekunden: 64_800)?.text, "+18:00")
        XCTAssertEqual(Abstand(sekunden: -64_800)?.text, "-18:00")
        XCTAssertEqual(Abstand.weltzeit.sekunden, 0)
        for falsch in [1, -1, 59, 61, 3601, 64_860, -64_860, Int.max, Int.min] {
            XCTAssertNil(Abstand(sekunden: falsch), "\(falsch)")
        }
    }

    func testUnmoeglicheDatenGebenNil() throws {
        let zurich = try testzone("Europe/Zurich")
        for sekunden in [Double.nan, .infinity, -.infinity, 1e300, -1e300, 1e18, 4_102_444_800 + 1, -7_200] {
            XCTAssertNil(Zeitpunkt(datum: Date(timeIntervalSince1970: sekunden), zone: zurich), "\(sekunden)")
        }
        XCTAssertNotNil(Zeitpunkt(datum: Date(timeIntervalSince1970: 0), zone: zurich))
        // Der erste und der letzte Augenblick, der noch geht. Es zaehlt das Jahr am Ort.
        for (stunden, vorne, hinten) in [(0, 0.0, 4_102_444_800.0), (18, -64_800, 4_102_380_000), (-18, 64_800, 4_102_509_600)] {
            let abstand = try XCTUnwrap(Abstand(sekunden: stunden * 3600))
            XCTAssertNil(Zeitpunkt(datum: Date(timeIntervalSince1970: vorne - 0.001), abstand: abstand), "\(stunden)")
            XCTAssertEqual(Zeitpunkt(datum: Date(timeIntervalSince1970: vorne), abstand: abstand)?.tag.text, "1970-01-01")
            XCTAssertEqual(Zeitpunkt(datum: Date(timeIntervalSince1970: hinten - 0.001), abstand: abstand)?.tag.text, "2099-12-31")
            XCTAssertNil(Zeitpunkt(datum: Date(timeIntervalSince1970: hinten), abstand: abstand), "\(stunden)")
        }
    }

    // MARK: Sekunden und Millisekunden

    func testJedesTausendstelBleibtStehen() throws {
        let start = try moment(2027, 8, 14, 9, 59, 59)
        let zurich = try testzone("Europe/Zurich")
        for tausendstel in 0..<1000 {
            let datum = start.addingTimeInterval(Double(tausendstel) / 1000)
            let punkt = try XCTUnwrap(Zeitpunkt(datum: datum, zone: zurich))
            let drei = String(format: "%03d", tausendstel)
            XCTAssertEqual(punkt.text, "2027-08-14T11:59:59.\(drei)+02:00")
            XCTAssertEqual(punkt.datum, datum, "tausendstel \(tausendstel)")
        }
    }

    func testBruchteileWerdenAbgeschnittenUndNieAufgerundet() throws {
        // Sonst rutscht ein Sensorwert von 12:04:59,9996 ueber die vollen 5 Minuten, und Loop und PC rechnen verschieden.
        let zurich = try testzone("Europe/Zurich")
        let voll = try moment(2027, 2, 3, 11, 5, 0)
        let knappDavor = try XCTUnwrap(Zeitpunkt(datum: voll.addingTimeInterval(-0.0004), zone: zurich))
        XCTAssertEqual(knappDavor.text, "2027-02-03T12:04:59.999+01:00")
        let genau = try XCTUnwrap(Zeitpunkt(datum: voll, zone: zurich))
        XCTAssertEqual(genau.text, "2027-02-03T12:05:00.000+01:00")
        let knappDanach = try XCTUnwrap(Zeitpunkt(datum: voll.addingTimeInterval(0.0009), zone: zurich))
        XCTAssertEqual(knappDanach.text, "2027-02-03T12:05:00.000+01:00")
    }

    func testUhrzeitUndTagKommenAusDemAbstand() throws {
        let punkt = try zeit("2027-02-03T23:59:58.007+01:00")
        XCTAssertEqual(punkt.tag, Tag(jahr: 2027, monat: 2, tag: 3))
        XCTAssertEqual(punkt.uhrzeit, Uhrzeit(stunde: 23, minute: 59, sekunde: 58, tausendstel: 7))
        XCTAssertEqual(punkt.uhrzeit.text, "23:59")
        XCTAssertEqual(try zeit("2027-02-03T07:05:00.000+01:00").uhrzeit.text, "07:05")
        XCTAssertEqual(punkt.abstand.sekunden, 3600)
    }

    func testUhrzeitKenntIhreGrenzen() {
        XCTAssertNotNil(Uhrzeit(stunde: 0, minute: 0))
        XCTAssertEqual(Uhrzeit(stunde: 7, minute: 5), Uhrzeit(stunde: 7, minute: 5, sekunde: 0, tausendstel: 0))
        XCTAssertNotNil(Uhrzeit(stunde: 23, minute: 59, sekunde: 59, tausendstel: 999))
        XCTAssertNil(Uhrzeit(stunde: 24, minute: 0))
        XCTAssertNil(Uhrzeit(stunde: -1, minute: 0))
        XCTAssertNil(Uhrzeit(stunde: 0, minute: 60))
        XCTAssertNil(Uhrzeit(stunde: 0, minute: -1))
        XCTAssertNil(Uhrzeit(stunde: 0, minute: 0, sekunde: 60, tausendstel: 0))
        XCTAssertNil(Uhrzeit(stunde: 0, minute: 0, sekunde: -1, tausendstel: 0))
        XCTAssertNil(Uhrzeit(stunde: 0, minute: 0, sekunde: 0, tausendstel: 1000))
        XCTAssertNil(Uhrzeit(stunde: 0, minute: 0, sekunde: 0, tausendstel: -1))
    }

    // MARK: Mitternacht

    func testMitternachtTrenntDieTage() throws {
        let zurich = try testzone("Europe/Zurich")
        let mitternacht = try moment(2027, 2, 3, 23, 0)
        let davor = try XCTUnwrap(Zeitpunkt(datum: mitternacht.addingTimeInterval(-0.001), zone: zurich))
        let genau = try XCTUnwrap(Zeitpunkt(datum: mitternacht, zone: zurich))
        XCTAssertEqual(davor.text, "2027-02-03T23:59:59.999+01:00")
        XCTAssertEqual(genau.text, "2027-02-04T00:00:00.000+01:00")
        XCTAssertEqual(davor.tag.text, "2027-02-03")
        XCTAssertEqual(genau.tag.text, "2027-02-04")
        XCTAssertEqual(davor.dauer(bis: genau), Dauer.tausendstel(1))
    }

    // MARK: Zeitumstellung in Zuerich

    func testUmstellungImMaerz() throws {
        let zurich = try testzone("Europe/Zurich")
        let umstellung = try moment(2027, 3, 28, 1, 0)
        let davor = try XCTUnwrap(Zeitpunkt(datum: umstellung.addingTimeInterval(-0.001), zone: zurich))
        let danach = try XCTUnwrap(Zeitpunkt(datum: umstellung, zone: zurich))
        XCTAssertEqual(davor.text, "2027-03-28T01:59:59.999+01:00")
        XCTAssertEqual(danach.text, "2027-03-28T03:00:00.000+02:00")
        XCTAssertEqual(davor.dauer(bis: danach), Dauer.tausendstel(1))
    }

    func testUmstellungImOktober() throws {
        let zurich = try testzone("Europe/Zurich")
        let umstellung = try moment(2027, 10, 31, 1, 0)
        let davor = try XCTUnwrap(Zeitpunkt(datum: umstellung.addingTimeInterval(-0.001), zone: zurich))
        let danach = try XCTUnwrap(Zeitpunkt(datum: umstellung, zone: zurich))
        XCTAssertEqual(davor.text, "2027-10-31T02:59:59.999+02:00")
        XCTAssertEqual(danach.text, "2027-10-31T02:00:00.000+01:00")
        XCTAssertTrue(davor.istVor(danach), "die Uhrzeit springt zurueck, die Zeit nicht")
        XCTAssertFalse(danach.istVor(davor))
    }

    func testEintragVonGesternNachDerUmstellung() throws {
        // Bauplan T10: Am 28.03.2027 um 08:00 die Dosis von gestern 22:30 nachtragen.
        let zurich = try testzone("Europe/Zurich")
        let jetzt = try XCTUnwrap(Zeitpunkt(datum: moment(2027, 3, 28, 6, 0), zone: zurich))
        XCTAssertEqual(jetzt.text, "2027-03-28T08:00:00.000+02:00")
        let gestern = try XCTUnwrap(jetzt.tag.verschoben(umTage: -1))
        let halbElf = try XCTUnwrap(Uhrzeit(stunde: 22, minute: 30))
        let suche = Zeitpunkt.suche(tag: gestern, uhrzeit: halbElf, zone: zurich)
        XCTAssertEqual(suche, .genau(try zeit("2027-03-27T22:30:00.000+01:00")))
        // Derselbe Weg ueber das Datum: Abstand der eingetragenen Zeit, nicht der von jetzt.
        let ueberDatum = Zeitpunkt(datum: try moment(2027, 3, 27, 21, 30), zone: zurich)
        XCTAssertEqual(ueberDatum?.text, "2027-03-27T22:30:00.000+01:00")
        XCTAssertEqual(ueberDatum?.dauer(bis: jetzt), Dauer.minuten(8 * 60 + 30), "eine Stunde fehlt in dieser Nacht")
    }

    func testDieFehlendeStundeImMaerz() throws {
        let zurich = try testzone("Europe/Zurich")
        let tag = try XCTUnwrap(Tag(text: "2027-03-28"))
        let halbDrei = try XCTUnwrap(Uhrzeit(stunde: 2, minute: 30))
        XCTAssertEqual(
            Zeitpunkt.suche(tag: tag, uhrzeit: halbDrei, zone: zurich),
            .gibtEsNicht(stattdessen: try zeit("2027-03-28T03:30:00.000+02:00"))
        )
        let ersteFehlende = try XCTUnwrap(Uhrzeit(stunde: 2, minute: 0))
        XCTAssertEqual(
            Zeitpunkt.suche(tag: tag, uhrzeit: ersteFehlende, zone: zurich),
            .gibtEsNicht(stattdessen: try zeit("2027-03-28T03:00:00.000+02:00"))
        )
        let letzteDavor = try XCTUnwrap(Uhrzeit(stunde: 1, minute: 59, sekunde: 59, tausendstel: 999))
        XCTAssertEqual(
            Zeitpunkt.suche(tag: tag, uhrzeit: letzteDavor, zone: zurich),
            .genau(try zeit("2027-03-28T01:59:59.999+01:00"))
        )
        let ersteDanach = try XCTUnwrap(Uhrzeit(stunde: 3, minute: 0))
        XCTAssertEqual(
            Zeitpunkt.suche(tag: tag, uhrzeit: ersteDanach, zone: zurich),
            .genau(try zeit("2027-03-28T03:00:00.000+02:00"))
        )
    }

    func testDieDoppelteStundeImOktober() throws {
        let zurich = try testzone("Europe/Zurich")
        let tag = try XCTUnwrap(Tag(text: "2027-10-31"))
        let halbDrei = try XCTUnwrap(Uhrzeit(stunde: 2, minute: 30))
        XCTAssertEqual(
            Zeitpunkt.suche(tag: tag, uhrzeit: halbDrei, zone: zurich),
            .doppelt(
                frueher: try zeit("2027-10-31T02:30:00.000+02:00"),
                spaeter: try zeit("2027-10-31T02:30:00.000+01:00")
            )
        )
        let davor = try XCTUnwrap(Uhrzeit(stunde: 1, minute: 59))
        XCTAssertEqual(
            Zeitpunkt.suche(tag: tag, uhrzeit: davor, zone: zurich),
            .genau(try zeit("2027-10-31T01:59:00.000+02:00"))
        )
        let danach = try XCTUnwrap(Uhrzeit(stunde: 3, minute: 0))
        XCTAssertEqual(
            Zeitpunkt.suche(tag: tag, uhrzeit: danach, zone: zurich),
            .genau(try zeit("2027-10-31T03:00:00.000+01:00"))
        )
    }

    func testSucheFindetJedeUhrzeitRundUmDieUmstellungenWieder() throws {
        // Jeder Moment, als Uhrzeit angesehen und wieder gesucht, muss sich selbst finden.
        var fehler = 0
        for name in ["Europe/Zurich", "America/St_Johns", "Australia/Lord_Howe", "Asia/Kolkata", "Pacific/Chatham"] {
            let ort = try testzone(name)
            for (monat, tag) in [(3, 13), (3, 14), (3, 27), (3, 28), (4, 3), (4, 4), (9, 25), (9, 26), (10, 2), (10, 3), (10, 30), (10, 31), (11, 6), (11, 7)] {
                let start = try moment(2027, monat, tag, 0, 0, 7, tausendstel: 45)
                for schritt in 0..<144 {
                    let datum = start.addingTimeInterval(Double(schritt * 600))
                    let punkt = try XCTUnwrap(Zeitpunkt(datum: datum, zone: ort))
                    let suche = Zeitpunkt.suche(tag: punkt.tag, uhrzeit: punkt.uhrzeit, zone: ort)
                    switch suche {
                    case .genau(let gefunden):
                        fehler += gefunden == punkt ? 0 : 1
                    case .doppelt(let frueher, let spaeter):
                        let dabei = frueher == punkt || spaeter == punkt
                        fehler += dabei && frueher.istVor(spaeter) && frueher != spaeter ? 0 : 1
                    case .gibtEsNicht, nil:
                        fehler += 1
                    }
                }
            }
        }
        XCTAssertEqual(fehler, 0)
    }

    func testSucheAmRandGibtNil() throws {
        let tag = try XCTUnwrap(Tag(text: "2099-12-31"))
        let spaet = try XCTUnwrap(Uhrzeit(stunde: 23, minute: 59))
        XCTAssertNotNil(Zeitpunkt.suche(tag: tag, uhrzeit: spaet, zone: try testzone("Europe/Zurich")))
    }

    func testEinGanzerTagDenEsNichtGibt() throws {
        // Samoa hat den 30.12.2011 ausgelassen: 24 Stunden Sprung.
        let apia = try testzone("Pacific/Apia")
        let tag = try XCTUnwrap(Tag(text: "2011-12-30"))
        let mittag = try XCTUnwrap(Uhrzeit(stunde: 12, minute: 0))
        XCTAssertEqual(
            Zeitpunkt.suche(tag: tag, uhrzeit: mittag, zone: apia),
            .gibtEsNicht(stattdessen: try zeit("2011-12-31T12:00:00.000+14:00"))
        )
    }

    // MARK: Reisen

    func testReiseNachOstenUndWestenMitHalbenStunden() throws {
        let datum = try moment(2027, 2, 10, 20, 0, 1, tausendstel: 5)
        let erwartet = [
            ("Europe/Zurich", "2027-02-10T21:00:01.005+01:00"),
            ("Asia/Kolkata", "2027-02-11T01:30:01.005+05:30"),
            ("Asia/Kathmandu", "2027-02-11T01:45:01.005+05:45"),
            ("Australia/Adelaide", "2027-02-11T06:30:01.005+10:30"),
            ("America/St_Johns", "2027-02-10T16:30:01.005-03:30"),
            ("Pacific/Marquesas", "2027-02-10T10:30:01.005-09:30"),
            ("Pacific/Kiritimati", "2027-02-11T10:00:01.005+14:00"),
            ("Pacific/Pago_Pago", "2027-02-10T09:00:01.005-11:00"),
        ]
        let daheim = try XCTUnwrap(Zeitpunkt(datum: datum, zone: testzone("Europe/Zurich")))
        for (name, text) in erwartet {
            let punkt = try XCTUnwrap(Zeitpunkt(datum: datum, zone: testzone(name)))
            XCTAssertEqual(punkt.text, text)
            XCTAssertEqual(try zeit(text), punkt)
            XCTAssertEqual(daheim.dauer(bis: punkt), Dauer.null, "derselbe Moment")
            XCTAssertTrue(daheim.istGleichzeitig(punkt))
        }
    }

    func testVorUndNachDerReise() throws {
        // Dosis daheim um 22:00, dann Flug, naechste Dosis in Indien um 09:15 Ortszeit.
        let davor = try zeit("2027-02-10T22:00:00.000+01:00")
        let danach = try zeit("2027-02-11T09:15:00.000+05:30")
        XCTAssertEqual(davor.dauer(bis: danach), Dauer.minuten(6 * 60 + 45), "nicht 11 Stunden 15 wie auf den Uhren")
        XCTAssertEqual(danach.dauer(bis: davor), Dauer.minuten(-(6 * 60 + 45)))
        // Nach Westen: Auf der Uhr steht danach eine fruehere Zeit.
        let west = try zeit("2027-02-10T18:00:00.000-03:30")
        XCTAssertTrue(davor.istVor(west))
        XCTAssertTrue(west.istNach(davor))
        XCTAssertFalse(davor.istNach(west))
        XCTAssertEqual(davor.uhrzeit.text, "22:00")
        XCTAssertEqual(west.uhrzeit.text, "18:00")
    }

    func testGleicherMomentAndererAbstandIstNichtDasselbe() throws {
        let hier = try zeit("2027-02-10T12:00:00.000+01:00")
        let dort = try zeit("2027-02-10T16:30:00.000+05:30")
        XCTAssertNotEqual(hier, dort, "die Uhrzeit daneben ist eine andere")
        XCTAssertTrue(hier.istGleichzeitig(dort))
        XCTAssertFalse(hier.istVor(dort))
        XCTAssertFalse(hier.istNach(dort))
        XCTAssertFalse(hier.istGleichzeitig(try zeit("2027-02-10T12:00:00.001+01:00")))
    }

    func testGanzeMinuten() throws {
        // Grenzen zaehlen wie auf dem Bildschirm: Sekunden werden vorher abgeschnitten (bruecke.md 2.1).
        let a = try zeit("2027-02-10T12:00:59.999+01:00")
        XCTAssertEqual(a.ganzeMinuten(bis: try zeit("2027-02-10T12:16:00.000+01:00")), 16)
        XCTAssertEqual(a.ganzeMinuten(bis: try zeit("2027-02-10T12:15:59.999+01:00")), 15)
        XCTAssertEqual(a.ganzeMinuten(bis: try zeit("2027-02-10T12:00:00.000+01:00")), 0)
        XCTAssertEqual(a.ganzeMinuten(bis: try zeit("2027-02-10T11:59:59.999+01:00")), -1)
        XCTAssertEqual(a.ganzeMinuten(bis: try zeit("2027-02-10T16:31:00.000+05:30")), 1)
        XCTAssertTrue(a.istInDerselbenMinute(wie: try zeit("2027-02-10T12:00:00.000+01:00")))
        XCTAssertFalse(a.istInDerselbenMinute(wie: try zeit("2027-02-10T12:01:00.000+01:00")))
    }

    // MARK: Verschieben und Dauer

    func testVerschiebenUeberDieUmstellung() throws {
        // Verzoegerter Bolus am 27.03. um 23:30 ueber 4 Stunden: Er endet um 04:30 Sommerzeit.
        let zurich = try testzone("Europe/Zurich")
        let beginn = try zeit("2027-03-27T23:30:00.000+01:00")
        let ende = try XCTUnwrap(beginn.verschoben(um: .stunden(4), zone: zurich))
        XCTAssertEqual(ende.text, "2027-03-28T04:30:00.000+02:00")
        XCTAssertEqual(beginn.dauer(bis: ende), Dauer.stunden(4))
        XCTAssertEqual(ende.verschoben(um: .stunden(-4), zone: zurich), beginn)
        // Pause um 04:00: Dazwischen liegen 3,5 Stunden, nicht 4,5.
        let pause = try zeit("2027-03-28T04:00:00.000+02:00")
        XCTAssertEqual(beginn.dauer(bis: pause), Dauer.minuten(210))
    }

    func testDauerRechnetInAllenEinheitenGleich() {
        XCTAssertEqual(Dauer.sekunden(1), Dauer.tausendstel(1000))
        XCTAssertEqual(Dauer.minuten(1), Dauer.sekunden(60))
        XCTAssertEqual(Dauer.stunden(1), Dauer.minuten(60))
        XCTAssertEqual(Dauer.tage(1), Dauer.stunden(24))
        XCTAssertEqual(Dauer.minuten(90).inStunden, 1.5)
        XCTAssertEqual(Dauer.sekunden(90).inMinuten, 1.5)
        XCTAssertEqual(Dauer.tausendstel(1500).inSekunden, 1.5)
        XCTAssertTrue(Dauer.minuten(15) < Dauer.minuten(16))
        XCTAssertFalse(Dauer.minuten(16) < Dauer.minuten(16))
        XCTAssertEqual(Dauer.null, Dauer.sekunden(0))
    }

    func testRiesigeDauerStuerztNichtAb() throws {
        let punkt = try zeit("2027-02-10T12:00:00.000+01:00")
        let zurich = try testzone("Europe/Zurich")
        for dauer in [Dauer.stunden(.max), .stunden(.min), .tage(.max), .tausendstel(.min), .sekunden(.max), .minuten(.min)] {
            XCTAssertNil(punkt.verschoben(um: dauer, zone: zurich))
        }
        XCTAssertTrue(Dauer.tage(.min) < Dauer.null)
        XCTAssertTrue(Dauer.null < Dauer.tage(.max))
    }

    // MARK: Hin und zurueck

    func testHunderttausendZufaelligeZeitpunkte() throws {
        var wuerfel = Wuerfel(20_270_328)
        let namen = [
            "Europe/Zurich", "Asia/Kolkata", "America/St_Johns", "Pacific/Marquesas",
            "Asia/Kathmandu", "America/Los_Angeles", "Pacific/Kiritimati", "Etc/UTC",
        ]
        let orte = try namen.map { try testzone($0) }
        var fehler: [String] = []
        for _ in 0..<Laenge.anzahl(100_000, kurz: 3_000) {
            // 2026 bis 2030, auf das Tausendstel genau
            let sekunden = wuerfel.zahl(1_767_225_600...1_924_991_999)
            let tausendstel = wuerfel.zahl(0...999)
            let datum = Date(timeIntervalSince1970: Double(sekunden) + Double(tausendstel) / 1000)
            let ort = try XCTUnwrap(orte.randomElement(using: &wuerfel))
            guard let punkt = Zeitpunkt(datum: datum, zone: ort),
                  let zurueck = Zeitpunkt(text: punkt.text) else {
                fehler.append("\(sekunden).\(tausendstel) \(ort.identifier)")
                continue
            }
            let drei = String(format: "%03d", tausendstel)
            let ueberDatum = Zeitpunkt(datum: punkt.datum, abstand: punkt.abstand)
            let stimmt = zurueck == punkt
                && zurueck.text == punkt.text
                && ueberDatum == punkt
                && abs(zurueck.datum.timeIntervalSince(datum)) < 0.000_01
                && punkt.text.contains(".\(drei)")
                && punkt.abstand.sekunden == ort.secondsFromGMT(for: datum)
            if !stimmt {
                fehler.append(punkt.text)
            }
        }
        XCTAssertEqual(fehler.count, 0, "zum Beispiel \(fehler.prefix(3))")
    }

    func testGleichWieApplesEigeneFunktion() throws {
        // T10 nennt ISO8601DateFormatter. Unsere Schreibweise muss dieselbe sein.
        var wuerfel = Wuerfel(7)
        let orte = try ["Europe/Zurich", "Asia/Kolkata", "America/St_Johns"].map { try testzone($0) }
        for _ in 0..<Laenge.anzahl(3_000, kurz: 100) {
            let sekunden = wuerfel.zahl(1_767_225_600...1_924_991_999)
            let tausendstel = wuerfel.zahl(0...999)
            // Ein halbes Tausendstel dazu, damit Apples Rechnung nicht am Rand steht.
            let datum = Date(timeIntervalSince1970: Double(sekunden) + (Double(tausendstel) + 0.4) / 1000)
            let ort = try XCTUnwrap(orte.randomElement(using: &wuerfel))
            let punkt = try XCTUnwrap(Zeitpunkt(datum: datum, zone: ort))
            let festerOrt = try XCTUnwrap(TimeZone(secondsFromGMT: punkt.abstand.sekunden))
            let apple = ISO8601DateFormatter.string(
                from: datum, timeZone: festerOrt, formatOptions: [.withInternetDateTime, .withFractionalSeconds])
            let erwartet = apple.hasSuffix("Z") ? String(apple.dropLast()) + "+00:00" : apple
            XCTAssertEqual(punkt.text, erwartet)
        }
    }

    func testInJSONStehtNurDerText() throws {
        let punkt = try zeit("2027-03-28T14:05:37.412+02:00")
        let daten = try JSONEncoder().encode([punkt])
        XCTAssertEqual(String(data: daten, encoding: .utf8), "[\"2027-03-28T14:05:37.412+02:00\"]")
        XCTAssertEqual(try JSONDecoder().decode([Zeitpunkt].self, from: daten), [punkt])
        XCTAssertThrowsError(try JSONDecoder().decode([Zeitpunkt].self, from: Data("[\"2027-03-28T14:05:37Z\"]".utf8)))
        XCTAssertThrowsError(try JSONDecoder().decode([Zeitpunkt].self, from: Data("[1806235537]".utf8)))
    }
}
