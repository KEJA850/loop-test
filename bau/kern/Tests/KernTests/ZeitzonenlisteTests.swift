import Foundation
import XCTest
@testable import Kern

final class ZeitzonenlisteTests: XCTestCase {

    func testSchreibtNurWennEsEineAndereIst() throws {
        let zurich = try testzone("Europe/Zurich")
        let start = try moment(2027, 2, 1, 9, 0)
        let leer = Zeitzonenliste()
        let eine = try XCTUnwrap(leer.ergaenzt(zone: zurich, jetzt: start))
        XCTAssertEqual(eine.staende.count, 1)
        XCTAssertEqual(eine.staende.first?.zone, "Europe/Zurich")
        XCTAssertEqual(eine.staende.first?.ab.text, "2027-02-01T10:00:00.000+01:00")
        XCTAssertNil(eine.ergaenzt(zone: zurich, jetzt: start.addingTimeInterval(86_400)), "gleiche Zone, nichts zu schreiben")
        // Die Sommerzeit ist keine neue Zeitzone.
        XCTAssertNil(eine.ergaenzt(zone: zurich, jetzt: try moment(2027, 6, 1, 9, 0)))
    }

    func testZuckerVorWaehrendUndNachDerReise() throws {
        var liste = Zeitzonenliste()
        liste = try XCTUnwrap(liste.ergaenzt(zone: testzone("Europe/Zurich"), jetzt: moment(2027, 2, 1, 9, 0)))
        liste = try XCTUnwrap(liste.ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: moment(2027, 2, 10, 6, 0)))
        liste = try XCTUnwrap(liste.ergaenzt(zone: testzone("America/St_Johns"), jetzt: moment(2027, 2, 20, 12, 0)))
        liste = try XCTUnwrap(liste.ergaenzt(zone: testzone("Europe/Zurich"), jetzt: moment(2027, 3, 1, 8, 0)))
        XCTAssertEqual(liste.staende.count, 4)
        XCTAssertEqual(liste.zeitpunkt(fuer: try moment(2027, 2, 10, 5, 59, 59))?.text, "2027-02-10T06:59:59.000+01:00")
        XCTAssertEqual(liste.zeitpunkt(fuer: try moment(2027, 2, 10, 6, 0))?.text, "2027-02-10T11:30:00.000+05:30")
        XCTAssertEqual(liste.zeitpunkt(fuer: try moment(2027, 2, 20, 11, 59))?.text, "2027-02-20T17:29:00.000+05:30")
        XCTAssertEqual(liste.zeitpunkt(fuer: try moment(2027, 2, 20, 12, 0))?.text, "2027-02-20T08:30:00.000-03:30")
        XCTAssertEqual(liste.zeitpunkt(fuer: try moment(2027, 3, 1, 8, 0))?.text, "2027-03-01T09:00:00.000+01:00")
        // Nach der Umstellung gilt in derselben Zone der neue Abstand.
        XCTAssertEqual(liste.zeitpunkt(fuer: try moment(2027, 3, 28, 0, 59))?.text, "2027-03-28T01:59:00.000+01:00")
        XCTAssertEqual(liste.zeitpunkt(fuer: try moment(2027, 3, 28, 1, 0))?.text, "2027-03-28T03:00:00.000+02:00")
    }

    func testVorDemErstenStandGiltDerErste() throws {
        let liste = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: moment(2027, 2, 10, 6, 0)))
        XCTAssertEqual(liste.zeitpunkt(fuer: try moment(2027, 2, 9, 0, 0))?.text, "2027-02-09T05:30:00.000+05:30")
        XCTAssertNil(Zeitzonenliste().zeitpunkt(fuer: try moment(2027, 2, 9, 0, 0)), "ohne Liste wird nichts geraten")
        XCTAssertNil(Zeitzonenliste().stand(zu: try moment(2027, 2, 9, 0, 0)))
    }

    func testUhrZurueckgestelltDannGiltDerZuletztEingetragene() throws {
        var liste = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Europe/Zurich"), jetzt: moment(2027, 2, 10, 0, 0)))
        liste = try XCTUnwrap(liste.ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: moment(2027, 2, 5, 0, 0)))
        XCTAssertEqual(liste.stand(zu: try moment(2027, 2, 12, 0, 0))?.zone, "Asia/Kolkata")
        XCTAssertEqual(liste.stand(zu: try moment(2027, 2, 1, 0, 0))?.zone, "Europe/Zurich")
    }

    func testUnbekannteZoneNimmtDenGespeichertenAbstand() throws {
        let text = #"[{"ab":"2027-02-10T11:30:00.000+05:30","zone":"Mond/Meer"}]"#
        let liste = try JSONDecoder().decode(Zeitzonenliste.self, from: Data(text.utf8))
        XCTAssertEqual(liste.zeitpunkt(fuer: try moment(2027, 2, 11, 0, 0))?.text, "2027-02-11T05:30:00.000+05:30")
        XCTAssertEqual(liste.zone(zu: try moment(2027, 2, 11, 0, 0))?.secondsFromGMT(), 19_800)
        XCTAssertNil(Zeitzonenliste().zone(zu: try moment(2027, 2, 11, 0, 0)))
    }

    func testHinUndZurueck() throws {
        var liste = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Europe/Zurich"), jetzt: moment(2027, 2, 10, 0, 0)))
        liste = try XCTUnwrap(liste.ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: moment(2027, 2, 15, 0, 0)))
        let daten = try JSONEncoder().encode(liste)
        XCTAssertEqual(try JSONDecoder().decode(Zeitzonenliste.self, from: daten), liste)
    }

    func testUnmoeglicheZeitSchreibtNichts() throws {
        XCTAssertNil(Zeitzonenliste().ergaenzt(zone: try testzone("Europe/Zurich"), jetzt: Date(timeIntervalSince1970: .nan)))
    }
}
