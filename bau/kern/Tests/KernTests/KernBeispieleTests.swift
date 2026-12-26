import Foundation
import XCTest
@testable import Kern

/// Alle Beispiele aus `bau/beispiele/liste.json` gegen den ganzen Kern, wie `pruefe_beispiel` in `pruefen.py`.
final class KernBeispieleTests: XCTestCase {
    private typealias Beispiel = BeispieleDerBrueckeTests.Beispiel

    private static let ohneAntwort: Set<String> = ["sichern", "gezeichnet", "fehler_melden"]

    private func daten(_ datei: String) throws -> Data {
        try Data(contentsOf: BeispieleDerBrueckeTests.ordner().appendingPathComponent(datei))
    }

    func testAlleBeispiele() throws {
        var gezaehlt: [String: Int] = [:]
        for beispiel in try BeispieleDerBrueckeTests.beispiele() {
            switch beispiel.art {
            case "auftrag":
                try pruefeAuftrag(beispiel)
            case "intern":
                try pruefeIntern(beispiel)
            case "protokoll", "sicherung", "gesendet", "eigenes", "start":
                try pruefeDatei(beispiel)
            case "stand":
                try pruefeStand(beispiel)
            default:
                XCTFail("unbekannte Art \(beispiel.art)")
            }
            gezaehlt[beispiel.art, default: 0] += 1
        }
        let seite = gezaehlt["stand"] ?? 0
        let alle = gezaehlt.values.reduce(0, +)
        print("Beispiele: \(alle), davon gegen den Kern \(alle - seite), nur fuer die Seite \(seite): \(gezaehlt.sorted { $0.key < $1.key })")
        XCTAssertGreaterThanOrEqual(alle, 239)
    }

    // MARK: Ein Auftrag der Seite

    private func pruefeAuftrag(_ beispiel: Beispiel) throws {
        let name = beispiel.datei
        let welt = try Spielwelt(lage: XCTUnwrap(beispiel.lage))
        if let vorher = beispiel.vorher {
            try welt.schicke(daten(vorher))
        }
        for schritt in beispiel.schritte ?? [] {
            if let auftrag = schritt.auftrag {
                try welt.schicke(daten(auftrag))
            } else if let gesendet = schritt.gesendet {
                let ziel = try XCTUnwrap(Ereignis.Ziel(rawValue: gesendet.mit))
                try welt.tu { $0.melde(.teilen(.gesendet(mit: ziel, ausEnde: gesendet.aus_ende))) }
            }
        }
        _ = try welt.huelle.hole()
        let davor = welt.platte.dateien
        let auftrag = try daten(beispiel.datei)
        let zeilen = welt.huelle.zeilen.count
        let post = try welt.schicke(auftrag)
        let antwort = post.first { $0["antwort"] != .null }
        let ohneNummer = welt.huelle.zeilen.dropFirst(zeilen).contains("Auftrag ohne Nummer")

        if beispiel.erwartet.ok {
            XCTAssertEqual(antwort == nil, Self.ohneAntwort.contains(Auftrag.name(auftrag)), "\(name): Antwort fehlt oder ist zu viel")
        }
        if let antwort {
            XCTAssertEqual(antwort["antwort.nummer"]?.alsText, try objekt(beispiel.datei)["nummer"] as? String, name)
            XCTAssertEqual(antwort["antwort.ok"], .wahrheit(beispiel.erwartet.ok), "\(name): \(String(describing: antwort["antwort"]?.festerText))")
            XCTAssertEqual(antwort["antwort.grund"]?.alsText, beispiel.erwartet.grund, name)
            if let was = beispiel.erwartet.was {
                XCTAssertEqual(antwort["antwort.was"]?.alsText, was, name)
            }
            if let schon = beispiel.erwartet.schon_gebucht {
                XCTAssertEqual(antwort["antwort.schon_gebucht"], .wahrheit(schon), name)
            }
            if let geschrieben = beispiel.erwartet.geschrieben {
                XCTAssertEqual(antwort["antwort.geschrieben"], .wahrheit(geschrieben), name)
            }
        } else if !beispiel.erwartet.ok {
            XCTAssertTrue(ohneNummer && beispiel.erwartet.was == "nummer", "\(name): keine Antwort")
        }

        let danach = welt.platte.dateien
        guard beispiel.erwartet.ok else {
            XCTAssertEqual(danach, davor, "\(name): abgelehnt, aber etwas hat sich geaendert")
            return
        }
        if beispiel.vorher == beispiel.datei {
            XCTAssertEqual(danach["start.json"], davor["start.json"], "\(name): dasselbe laden ist kein neuer Versuch")
        }
        if Auftrag.name(auftrag) == "sichern" {
            try pruefeSichern(beispiel, auftrag, davor, danach)
        }
        let anders = BeispieleDerBrueckeTests.unterschied(try protokoll(davor), try protokoll(danach))
        let erwartet = (try? objekt("ergebnis/" + (beispiel.datei as NSString).lastPathComponent)) ?? [:]
        XCTAssertTrue(anders as NSDictionary == erwartet as NSDictionary, "\(name)\n ist: \(anders)\n soll: \(erwartet)")
    }

    private func pruefeSichern(_ beispiel: Beispiel, _ auftrag: Data, _ davor: [String: Data], _ danach: [String: Data]) throws {
        guard beispiel.ueberholt != true else {
            XCTAssertEqual(danach, davor, beispiel.datei)
            return
        }
        let gesichert = try XCTUnwrap(JSONLeser.lies(XCTUnwrap(danach["sicherung.json"])))
        let inhalt = try XCTUnwrap(JSONLeser.lies(auftrag)?.stelle("inhalt"))
        XCTAssertEqual(gesichert.stelle("format"), .zahl(1))
        XCTAssertEqual(gesichert.ohne("format"), inhalt, beispiel.datei)
    }

    private func protokoll(_ dateien: [String: Data]) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(dateien["protokoll.json"])) as? [String: Any])
    }

    private func objekt(_ datei: String) throws -> [String: Any] {
        try BeispieleDerBrueckeTests.objekt(datei)
    }

    // MARK: Loops Zahl

    private struct Intern: Decodable {
        struct Ergebnis: Decodable {
            let art: String
            let grund: OhneVergleich?
            let fehler: String?
        }

        let id: UUID
        let rechnung: Int
        let ergebnis: Ergebnis
    }

    private func pruefeIntern(_ beispiel: Beispiel) throws {
        let welt = try Spielwelt(lage: XCTUnwrap(beispiel.lage))
        try welt.schicke(daten(XCTUnwrap(beispiel.vorher)))
        let leser = JSONDecoder()
        leser.keyDecodingStrategy = .convertFromSnakeCase
        let x = try leser.decode(Intern.self, from: daten(beispiel.datei))
        let ergebnis: Rechenergebnis
        if x.ergebnis.art == "zahl" {
            let inhalt = try XCTUnwrap(JSONLeser.lies(daten(beispiel.datei))?.stelle("ergebnis")).ohne("art")
            ergebnis = .zahl(try Form.lies(Rechenergebnis.Zahl.self, aus: Data(inhalt.festerText.utf8)))
        } else {
            ergebnis = .keine(grund: try XCTUnwrap(x.ergebnis.grund), fehler: x.ergebnis.fehler)
        }
        let davor = welt.platte.dateien
        // Nur die Rechnung, die gerade laeuft, darf noch etwas eintragen.
        let laeuft = welt.loop.rechnungen.contains { $0.id == x.id && $0.nummer == x.rechnung }
        XCTAssertEqual(laeuft, beispiel.erwartet.ok, beispiel.datei)
        guard laeuft else {
            return
        }
        let post = try welt.tu { _ in welt.loop.antworte(ergebnis) }
        XCTAssertEqual(post.map(\.anlass), ["zahl"], beispiel.datei)
        let anders = BeispieleDerBrueckeTests.unterschied(try protokoll(davor), try protokoll(welt.platte.dateien))
        let erwartet = try objekt("ergebnis/" + (beispiel.datei as NSString).lastPathComponent)
        XCTAssertTrue(anders as NSDictionary == erwartet as NSDictionary, "\(beispiel.datei)\n ist: \(anders)\n soll: \(erwartet)")
    }

    // MARK: Dateien und Staende

    private func pruefeDatei(_ beispiel: Beispiel) throws {
        let daten = try daten(beispiel.datei)
        let lesbar: Bool
        switch beispiel.art {
        case "protokoll": lesbar = Befund<Protokoll>(daten).istLesbar
        case "sicherung": lesbar = Befund<Sicherung>(daten).istLesbar
        case "gesendet": lesbar = Befund<Gesendet>(daten).istLesbar
        case "eigenes": lesbar = Befund<Eigenes>(daten).istLesbar
        default: lesbar = Vertrag.verstoss(gegen: beispiel.art, try XCTUnwrap(JSONLeser.lies(daten))) == nil
        }
        XCTAssertEqual(lesbar, beispiel.erwartet.ok, beispiel.datei)
        guard !beispiel.erwartet.ok else {
            return
        }
        let verstoss = Vertrag.verstoss(gegen: beispiel.art, try XCTUnwrap(JSONLeser.lies(daten)))
        XCTAssertEqual(verstoss?.grund.rawValue, beispiel.erwartet.grund, beispiel.datei)
        XCTAssertEqual(verstoss?.stelle, beispiel.erwartet.was, beispiel.datei)
    }

    /// Diese Staende prueft sonst die Seite. Hier zeigen sie, dass der Pruefer in diesen Tests dasselbe findet.
    private func pruefeStand(_ beispiel: Beispiel) throws {
        let fehler = try Standpruefer.fehler(XCTUnwrap(JSONLeser.lies(daten(beispiel.datei))))
        XCTAssertEqual(fehler == nil, beispiel.erwartet.ok, "\(beispiel.datei): \(fehler ?? "nichts gefunden")")
    }
}
