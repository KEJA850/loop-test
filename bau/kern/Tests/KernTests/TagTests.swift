import Foundation
import XCTest
@testable import Grundlage
@testable import Kern

final class TagTests: XCTestCase {

    func testJederTagStimmtMitApplesKalenderUeberein() throws {
        var kalender = Calendar(identifier: .gregorian)
        kalender.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        var fehler: [String] = []
        let schritt = Laenge.anzahl(1, kurz: 13)
        for nummer in stride(from: 0, through: 47_481, by: schritt) {
            let teile = kalender.dateComponents(
                [.year, .month, .day], from: Date(timeIntervalSince1970: Double(nummer) * 86_400 + 43_200))
            let erwartet = String(format: "%04d-%02d-%02d", teile.year ?? 0, teile.month ?? 0, teile.day ?? 0)
            guard let tag = Tag(nummer: nummer), tag.text == erwartet, tag.nummer == nummer,
                  Tag(text: erwartet) == tag else {
                fehler.append(erwartet)
                continue
            }
        }
        XCTAssertEqual(fehler.count, 0, "zum Beispiel \(fehler.prefix(3))")
    }

    func testRaender() {
        XCTAssertEqual(Tag(nummer: 0)?.text, "1970-01-01")
        XCTAssertEqual(Tag(nummer: 47_481)?.text, "2099-12-31")
        XCTAssertNil(Tag(nummer: -1))
        XCTAssertNil(Tag(nummer: 47_482))
        XCTAssertNil(Tag(jahr: 1969, monat: 12, tag: 31))
        XCTAssertNil(Tag(jahr: 2100, monat: 1, tag: 1))
        XCTAssertNotNil(Tag(jahr: 2028, monat: 2, tag: 29))
        XCTAssertNil(Tag(jahr: 2027, monat: 2, tag: 29))
        XCTAssertNil(Tag(jahr: 2028, monat: 2, tag: 30))
        XCTAssertNil(Tag(jahr: 2027, monat: 0, tag: 1))
        XCTAssertNil(Tag(jahr: 2027, monat: 13, tag: 1))
        XCTAssertNil(Tag(jahr: 2027, monat: 1, tag: 0))
        XCTAssertNil(Tag(jahr: 2027, monat: 1, tag: 32))
        for (monat, laenge) in [(1, 31), (2, 28), (3, 31), (4, 30), (5, 31), (6, 30), (7, 31), (8, 31), (9, 30), (10, 31), (11, 30), (12, 31)] {
            XCTAssertNotNil(Tag(jahr: 2027, monat: monat, tag: laenge))
            XCTAssertNil(Tag(jahr: 2027, monat: monat, tag: laenge + 1))
        }
    }

    func testNurDieEineSchreibweise() {
        for text in ["", "2027-1-30", "2027-01-30 ", "30.01.2027", "2027-01-30T00:00", "2027-02-30", "2027-01", "Heute", "2027.01-30", "2027-01.30"] {
            XCTAssertNil(Tag(text: text), text)
        }
        XCTAssertEqual(Tag(text: "2027-01-30")?.text, "2027-01-30")
    }

    func testVerschiebenUndAbstand() throws {
        let tag = try XCTUnwrap(Tag(text: "2028-02-28"))
        XCTAssertEqual(tag.verschoben(umTage: 1)?.text, "2028-02-29")
        XCTAssertEqual(tag.verschoben(umTage: 2)?.text, "2028-03-01")
        XCTAssertEqual(tag.verschoben(umTage: -59)?.text, "2027-12-31")
        XCTAssertNil(tag.verschoben(umTage: .max))
        XCTAssertNil(tag.verschoben(umTage: .min))
        let spaeter = try XCTUnwrap(Tag(text: "2028-03-01"))
        XCTAssertEqual(tag.tage(bis: spaeter), 2)
        XCTAssertEqual(spaeter.tage(bis: tag), -2)
        XCTAssertTrue(tag < spaeter)
        XCTAssertFalse(spaeter < tag)
        XCTAssertFalse(tag < tag)
        let vorjahr = try XCTUnwrap(Tag(text: "2027-12-31"))
        XCTAssertTrue(vorjahr < tag)
    }

    func testInJSONStehtNurDerText() throws {
        let tag = try XCTUnwrap(Tag(text: "2027-01-30"))
        let daten = try JSONEncoder().encode([tag])
        XCTAssertEqual(String(data: daten, encoding: .utf8), "[\"2027-01-30\"]")
        XCTAssertEqual(try JSONDecoder().decode([Tag].self, from: daten), [tag])
        XCTAssertThrowsError(try JSONDecoder().decode([Tag].self, from: Data("[\"30. Januar\"]".utf8)))
    }
}
