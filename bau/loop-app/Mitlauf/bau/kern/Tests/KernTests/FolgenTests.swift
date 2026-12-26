import Foundation
import XCTest
@testable import Kern

/// Spielt nach, was `zufall.py aufzeichnen` mit dem Modell des Kerns aufgezeichnet hat: dieselben Zufallsauftraege,
/// danach dieselben Nachrichten und dasselbe Protokoll. Beide sind unabhaengig voneinander geschrieben.
///
/// Wird hier etwas rot, zeigt `python3 zufall.py`, welches Feld anders ist.
final class FolgenTests: XCTestCase {
    private func folgen() throws -> [JSONWert] {
        let datei = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Folgen/folgen.json")
        guard FileManager.default.fileExists(atPath: datei.path) else {
            throw XCTSkip("Aufzeichnung nicht da, zum Beispiel am iPhone")
        }
        return try XCTUnwrap(JSONLeser.lies(try Data(contentsOf: datei))).alsListe
    }

    func testGleichWieDasModell() throws {
        let alle = try folgen()
        var schritte = 0
        for folge in alle.prefix(Laenge.anzahl(alle.count, kurz: 20)) {
            schritte += try spiele(folge)
        }
        print("Nachgespielt: \(schritte) Schritte")
        XCTAssertGreaterThan(schritte, 500)
    }

    private func spiele(_ folge: JSONWert) throws -> Int {
        let name = try XCTUnwrap(folge.stelle("lage")?.alsText)
        let welt = try Spielwelt(lage: name, gestoert: false)
        _ = try welt.huelle.hole()
        var protokoll = ""
        let schritte = try XCTUnwrap(folge.stelle("schritte")).alsListe
        for (nummer, schritt) in schritte.enumerated() {
            try stelleEin(welt, XCTUnwrap(schritt.stelle("u")))
            let post = try tu(welt, schritt).filter { $0["zustand"] != .text("einrichtung") || $0.anlass != "eigene" }
            let ort = "Saat \(folge.stelle("saat")?.festerText ?? "?") (\(name)), Schritt \(nummer): \(schritt.stelle("tu")?.alsText ?? "")"
            let erwartet = schritt.stelle("post")?.alsListe ?? []
            XCTAssertEqual(post.map(\.anlass), erwartet.map { $0.stelle("anlass")?.alsText }, ort)
            for (links, rechts) in zip(post, erwartet) where Self.abdruck("stand", Self.glatt(links.json)) != rechts.stelle("abdruck")?.alsText {
                XCTFail("\(ort)\n ist: \(links["antwort"]?.festerText ?? "") \(links["protokoll"]?.festerText.prefix(600) ?? "")\n soll: \(rechts.stelle("antwort")?.festerText ?? "")")
                return nummer
            }
            if let daten = welt.platte.dateien["protokoll.json"] {
                protokoll = Self.abdruck("protokoll", try XCTUnwrap(JSONLeser.lies(daten)))
            }
            guard protokoll == schritt.stelle("protokoll")?.alsText else {
                XCTFail("\(ort): ein anderes Protokoll")
                return nummer
            }
        }
        return schritte.count
    }

    private static func abdruck(_ name: String, _ inhalt: JSONWert) -> String {
        Abdruck.fnv1a(Data(JSONWert.liste([.text(name), inhalt]).festerText.utf8))
    }

    /// Dasselbe wie `glatt` in zufall.py: was beide mit Absicht verschieden sagen.
    private static func glatt(_ stand: JSONWert) -> JSONWert {
        guard case .felder(var felder) = stand.ohne("laufend"), case .felder(var uhr)? = felder["uhr"] else {
            return stand
        }
        uhr["zonen"] = .liste((uhr["zonen"]?.alsListe ?? []).map { zone in
            guard case .felder(var zeile) = zone, let abstaende = zeile["abstaende"]?.alsListe, let erster = abstaende.first else {
                return zone
            }
            zeile["abstaende"] = .liste([erster.ohne("ab")] + abstaende.dropFirst())
            return .felder(zeile)
        })
        felder["uhr"] = .felder(uhr)
        return .felder(felder)
    }

    private func stelleEin(_ welt: Spielwelt, _ u: JSONWert) throws {
        let umgebung = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(u.festerText.utf8)) as? [String: Any])
        welt.uhr.jetzt = try zeit(XCTUnwrap(u.stelle("jetzt")?.alsText)).datum
        welt.uhr.zone = try testzone(XCTUnwrap(u.stelle("zone")?.alsText))
        welt.huelle.umwelt = try BeispieleDerBrueckeTests.umwelt(umgebung)
    }

    private func tu(_ welt: Spielwelt, _ schritt: JSONWert) throws -> [Post] {
        let mit = schritt.stelle("mit")?.alsListe ?? []
        switch schritt.stelle("tu")?.alsText {
        case "empfange":
            return try welt.schicke(Data(try XCTUnwrap(mit.first?.alsText).utf8))
        case "neu":
            welt.neuerKern()
            return try welt.huelle.hole()
        case "schicke":
            return try welt.tu { $0.melde(.eigene) }
        case "kehre_zurueck":
            return try welt.tu { $0.kehreZurueck() }
        case "minute":
            return try welt.tu { $0.neueMinute() }
        case "pruefe_fristen":
            return try welt.tu { kern in kern.inDerSchlange { kern.pruefeFristen() } }
        case "gesendet":
            let ziel = try XCTUnwrap(mit.first?.alsText.flatMap(Ereignis.Ziel.init))
            return try welt.tu { $0.melde(.teilen(.gesendet(mit: ziel, ausEnde: mit.last == .wahrheit(true)))) }
        case "zahl_eintragen":
            let inhalt = try XCTUnwrap(mit.first?.stelle("ergebnis"))
            if inhalt.stelle("art") == .text("zahl") {
                let zahl = try Form.lies(Rechenergebnis.Zahl.self, aus: Data(inhalt.ohne("art").festerText.utf8))
                return try welt.tu { _ in welt.loop.antworte(.zahl(zahl)) }
            }
            let grund = try XCTUnwrap(inhalt.stelle("grund")?.alsText.flatMap(OhneVergleich.init))
            return try welt.tu { _ in welt.loop.antworte(.keine(grund: grund, fehler: inhalt.stelle("fehler")?.alsText)) }
        default:
            XCTFail("unbekannter Schritt \(schritt.festerText.prefix(200))")
            return []
        }
    }
}
