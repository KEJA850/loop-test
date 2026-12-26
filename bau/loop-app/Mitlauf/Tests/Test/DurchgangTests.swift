import Foundation
@testable import Kern
@testable import Loop
import LoopKit
import XCTest

/// Vor jedem Durchgang ein Abgleich, und keiner, bevor Loop alles weiss (Bauplan T11, T13).
final class DurchgangTests: XCTestCase {
    private final class Spielkern: Abgleicher, @unchecked Sendable {
        let liste: Merkliste
        private var fertige: [@Sendable () -> Void] = []

        init(_ liste: Merkliste) {
            self.liste = liste
        }

        func gleicheVorDemDurchgangAb() {
            liste.merke("abgleich")
        }

        func wennFertig(_ tu: @escaping @Sendable () -> Void) {
            fertige.append(tu)
        }

        func werdeFertig() {
            let alle = fertige
            fertige = []
            alle.forEach { $0() }
        }
    }

    private func warteAufDurchgang(_ w: Probewelt, _ dauer: TimeInterval) async -> Bool {
        let vorher = w.rechner.lastLoopCompleted
        let ende = Date().addingTimeInterval(dauer)
        while Date() < ende {
            if w.rechner.lastLoopCompleted != vorher {
                return true
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return false
    }

    func testErstAbgleichenDannRechnen() async throws {
        let liste = Merkliste(), jetzt = Date()
        let w = Probewelt(Protokoll.probe(jetzt: jetzt)), kern = Spielkern(liste)
        try await w.gib((0..<60).reversed().map { (jetzt.addingTimeInterval(-60 - Double($0) * 300), 130) })

        // Ein Zuckerwert kommt, bevor es den Kern gibt: nichts rechnen, aber merken.
        Mitlaufdurchgang.fordereAn(w.rechner)
        var gelaufen = await warteAufDurchgang(w, 0.2)
        XCTAssertFalse(gelaufen)
        Mitlaufdurchgang.verbinde(kern: kern, speicher: w.speicher)
        XCTAssertEqual(liste.alle, ["abgleich"])

        // Der Kern ist fertig, aber Loop hat noch keine Werte: wieder nichts.
        kern.werdeFertig()
        gelaufen = await warteAufDurchgang(w, 0.2)
        XCTAssertFalse(gelaufen)

        try w.setzeWerte()
        await w.gleicheAb()
        Mitlaufdurchgang.fordereAn(w.rechner)
        Mitlaufdurchgang.fordereAn(w.rechner)
        gelaufen = await warteAufDurchgang(w, 0.2)
        XCTAssertFalse(gelaufen, "der Abgleich ist noch nicht zurueck")
        kern.werdeFertig()
        gelaufen = await warteAufDurchgang(w, 5)
        XCTAssertTrue(gelaufen, "mit frischem Stempel klappt der Durchgang auch ohne Pumpe")
        gelaufen = await warteAufDurchgang(w, 0.3)
        XCTAssertFalse(gelaufen, "zweimal angefordert ist ein Durchgang")
    }
}
