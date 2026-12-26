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

    func testErstAbgleichenDannRechnen() async throws {
        let liste = Merkliste(), jetzt = Date()
        let w = Probewelt(Protokoll.probe(jetzt: jetzt)), kern = Spielkern(liste)
        try await w.gib((0..<60).reversed().map { (jetzt.addingTimeInterval(-60 - Double($0) * 300), 130) })

        // Jeder Anlauf zaehlt, auch einer, der scheitert. `lastLoopCompleted` zeigt nur die gelungenen.
        let anlaeufe = Merkliste()
        let beobachter = NotificationCenter.default.addObserver(forName: .LoopRunning, object: w.rechner, queue: nil) { _ in anlaeufe.merke("rechnet") }
        defer { NotificationCenter.default.removeObserver(beobachter) }
        func anzahl() async -> Int {
            await w.bisLoopRuht()
            return anlaeufe.alle.count
        }

        // Ein Zuckerwert kommt, bevor es den Kern gibt: nichts rechnen, aber merken.
        Mitlaufdurchgang.fordereAn(w.rechner)
        var bisher = await anzahl()
        XCTAssertEqual(bisher, 0, "es gibt noch keinen Kern")
        Mitlaufdurchgang.verbinde(kern: kern, speicher: w.speicher)
        XCTAssertEqual(liste.alle, ["abgleich"])

        // Der Kern ist fertig, aber Loop hat noch keine Werte: wieder nichts.
        kern.werdeFertig()
        bisher = await anzahl()
        XCTAssertEqual(bisher, 0, "Loop kennt noch keine Werte")

        try w.setzeWerte()
        await w.gleicheAb()
        Mitlaufdurchgang.fordereAn(w.rechner)
        Mitlaufdurchgang.fordereAn(w.rechner)
        bisher = await anzahl()
        XCTAssertEqual(bisher, 0, "der Abgleich ist noch nicht zurueck")
        kern.werdeFertig()
        bisher = await anzahl()
        XCTAssertEqual(bisher, 1, "zweimal angefordert ist ein Durchgang")
        XCTAssertNotNil(w.rechner.lastLoopCompleted, "mit frischem Stempel klappt er auch ohne Pumpe")
    }
}
