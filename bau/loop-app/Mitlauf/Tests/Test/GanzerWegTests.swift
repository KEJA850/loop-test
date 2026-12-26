import Foundation
@testable import Kern
@testable import Loop
import LoopKit
import XCTest

/// Der echte Kern, sein Protokoll auf der Platte und Loops echte Rechnung zusammen. Gespielt sind nur Seite und Huelle.
final class GanzerWegTests: XCTestCase {
    private final class Spielhuelle: Huelle, @unchecked Sendable {
        private let schloss = NSLock()
        private var staende: [[String: Any]] = []
        let lage: Umwelt

        init(_ lage: Umwelt) {
            self.lage = lage
        }

        var umwelt: Umwelt { lage }

        func anSeite(_ text: String) {
            let stand = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
            schloss.withLock { staende.append(stand ?? [:]) }
        }

        func melde(_ zeile: String) {}
        func erfuelle(_ wunsch: Wunsch) {}

        var alle: [[String: Any]] {
            schloss.withLock { staende }
        }
    }

    private func warte(_ sekunden: Double, bis fertig: () -> Bool) async -> Bool {
        let ende = Date().addingTimeInterval(sekunden)
        while Date() < ende {
            if fertig() {
                return true
            }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        return fertig()
    }

    private func auftrag(_ name: String, basis: Int?, _ inhalt: [String: Any]) throws -> String {
        var alles: [String: Any] = ["bruecke": 1, "auftrag": name, "nummer": UUID().uuidString, "jetzt": zeitpunkt(Date()).text, "inhalt": inhalt]
        if let basis {
            alles["basis"] = basis
            alles["danach"] = ["folge": 1, "inhalt": NSNull()] as [String: Any]
        }
        return String(decoding: try JSONSerialization.data(withJSONObject: alles), as: UTF8.self)
    }

    func testVonIhremJaBisZuLoopsZahl() async throws {
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("kern-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        let jetzt = Date()
        var protokoll = Protokoll.probe(jetzt: jetzt)
        protokoll.trageEin(vor(90, jetzt), dosis: 3, gramm: 30)
        try protokoll.daten().write(to: ordner.appendingPathComponent("protokoll.json"))

        let welt = Probewelt(protokoll)
        try await welt.gib((0..<300).reversed().map { (jetzt.addingTimeInterval(-60 - Double($0) * 300), 170) })
        var lage = Umwelt()
        lage.zucker = .frisch(Messwert(zeit: vor(1, jetzt), art: .zahl(170)), pfeil: "→", wort: "stabil")
        lage.sensorVerbunden = true
        let huelle = Spielhuelle(lage)
        let kern = Kern(platte: EchtePlatte(ordner: ordner), uhr: Uhr(jetzt: { Date() }, zone: { probezone }), loop: welt.speicher, huelle: huelle)
        Mitlaufdurchgang.kenne(welt.speicher)
        Mitlaufdurchgang.verbinde(kern: kern)

        // Beim App-Start: Werte, dann abgleichen, dann erst ein Durchgang.
        Mitlaufdurchgang.fordereAn(welt.rechner)
        let gelaufen = await warte(5) { welt.rechner.lastLoopCompleted != nil }
        XCTAssertTrue(gelaufen, "\(welt.meldungen.alle)")
        var dosen = try await welt.gespeicherteDosen()
        XCTAssertEqual(dosen.map(\.programmedUnits), [3])
        XCTAssertEqual(welt.rechner.pumpInsulinType, .lyumjev)

        kern.empfange(try auftrag("laden", basis: nil, ["seite": "Probe"]))
        kern.warte()
        let stand = try XCTUnwrap(huelle.alle.last?["stand"] as? Int)
        let id = UUID()
        kern.empfange(try auftrag("eintrag_anlegen", basis: stand, [
            "id": id.uuidString, "art": "mahlzeit", "zeit": zeitpunkt(Date()).text, "gramm": 50, "tempo": "normal", "essen_abstand": 0,
            "gegen_unterzucker": false, "dosis": 4, "womit": "pumpe", "verzoegert": NSNull(),
        ]))
        let aufgedeckt = await warte(12) { huelle.alle.contains { $0["anlass"] as? String == "zahl" } }
        let verlauf = huelle.alle.map { "\($0["anlass"] ?? "?") \($0["antwort"] ?? "")" }
        XCTAssertTrue(aufgedeckt, "\(verlauf)")

        // Loops Zahl erscheint nie, bevor ihre Dosis auf der Platte steht und sie „Loop rechnet noch“ gesehen hat.
        func eintrag(_ stand: [String: Any]) -> [String: Any]? {
            let liste = (stand["protokoll"] as? [String: Any])?["eintraege"] as? [[String: Any]]
            return liste?.first { $0["id"] as? String == id.uuidString }
        }
        let mit = huelle.alle.filter { eintrag($0) != nil }
        XCTAssertEqual(eintrag(mit[0])?["vergleich"] as? String, "rechnet")
        XCTAssertTrue(eintrag(mit[0])?["loop"] is NSNull)
        let zahl = try XCTUnwrap(huelle.alle.last { $0["anlass"] as? String == "zahl" })
        XCTAssertEqual(eintrag(zahl)?["vergleich"] as? String, "da", "\(String(describing: eintrag(zahl)))")
        let ie = try XCTUnwrap((eintrag(zahl)?["loop"] as? [String: Any])?["ie"] as? Double)
        XCTAssertGreaterThan(ie, 2)
        XCTAssertLessThan(ie, 8)

        // Der Abgleich danach ist im selben Stand schon dabei: „Wirkt noch“ kennt ihre neue Dosis.
        let wirkt = try XCTUnwrap(zahl["wirkt"] as? [String: Any], "\(welt.meldungen.alle)")
        XCTAssertGreaterThan(try XCTUnwrap(wirkt["insulin"] as? Double), 5)
        XCTAssertEqual((wirkt["insulin_kurve"] as? [Double])?.count, 25)
        dosen = try await welt.gespeicherteDosen()
        XCTAssertEqual(dosen.map(\.programmedUnits), [3, 4])
        XCTAssertEqual(welt.meldungen.alle, [])
        try FileManager.default.removeItem(at: ordner)
    }
}
