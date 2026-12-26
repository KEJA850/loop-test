import Foundation
import XCTest
@testable import Kern

/// Der erste Test ist der einzige, der wirklich wartet: Loop antwortet nie, und der Kern meldet sich nach gut 10 Sekunden von selbst.
final class WeckerTests: XCTestCase {
    func testWeckerMeldetSichVonSelbst() throws {
        let welt = try Spielwelt(lage: "normal")
        let ort = welt.uhr
        let loop = Spielloop(ort)
        let gefragt = Zaehler()
        let uhr = Uhr(jetzt: { ort.jetzt }, zone: { ort.zone }, laufzeit: {
            gefragt.eins()
            return Uhr.seitDemEinschalten()
        })
        let kern = Kern(platte: welt.platte, uhr: uhr, loop: loop, huelle: welt.huelle)
        kern.warte()
        let stand = try welt.protokoll.stand
        kern.empfange("""
            {"bruecke":1,"auftrag":"eintrag_anlegen","nummer":"\(Beispiel.kennung(1).uuidString)","jetzt":"\(ort.text)","basis":\(stand),
             "danach":{"folge":500,"inhalt":null},"inhalt":{"id":"\(Beispiel.kennung(2).uuidString)","art":"korrektur","zeit":"\(ort.text)",
             "gramm":null,"tempo":null,"essen_abstand":null,"gegen_unterzucker":false,"dosis":1,"womit":"pumpe","verzoegert":null}}
            """)
        kern.warte()
        XCTAssertEqual(loop.wartendeRechnungen, 1)
        let beginn = Date()
        while Date().timeIntervalSince(beginn) < 14, try welt.protokoll.eintraege.last?.jetzt.vergleich == .rechnet {
            Thread.sleep(forTimeInterval: 0.1)
        }
        XCTAssertEqual(try welt.protokoll.eintraege.last?.jetzt.loopFehler, "zu lange gerechnet")
        XCTAssertGreaterThan(Date().timeIntervalSince(beginn), 9, "vorher ist die Zeit nicht um")
        kern.warte()
        XCTAssertLessThan(gefragt.zahl, 100, "er schlaeft bis zur Frist, statt dauernd nachzusehen")
    }

    func testDieNaechsteFristIstDieFrueheste() {
        var reihe = Rechenreihe()
        XCTAssertNil(reihe.naechsteFrist)
        reihe.merke(Beispiel.kennung(1), jetzt: .null)
        reihe.merke(Beispiel.kennung(2), jetzt: .null)
        reihe.stelleAn(.rechnung(Beispiel.kennung(1)))
        reihe.stelleAn(.rechnung(Beispiel.kennung(2)))
        XCTAssertEqual(reihe.beginne(jetzt: .minuten(0)), .rechnung(Beispiel.kennung(1), nummer: 1))
        XCTAssertEqual(reihe.naechsteFrist, .tausendstel(10_000), "die erste rechnet, die zweite wartet bis 30 Sekunden")
        // Wer wartet, darf das 30 Sekunden lang.
        XCTAssertEqual(reihe.abgelaufene(jetzt: .tausendstel(10_000)).map(\.nummer), [])
        XCTAssertEqual(reihe.abgelaufene(jetzt: .tausendstel(10_001)).map(\.nummer), [1])
        XCTAssertEqual(reihe.abgelaufene(jetzt: .tausendstel(30_000)).map(\.nummer), [1])
        XCTAssertEqual(reihe.abgelaufene(jetzt: .tausendstel(30_001)).map(\.nummer), [1, 2])
        reihe.rechnungVorbei(Beispiel.kennung(1), jetzt: .tausendstel(2_000))
        XCTAssertEqual(reihe.naechsteFrist, .tausendstel(7_000), "die Zahl wartet 5 Sekunden auf den Abgleich")
    }

    /// Ist die Rechnung vorbei, gehoert die Dosis in Loops Speicher. Was davor gelesen wurde, gilt nicht mehr.
    func testNachDerRechnungBrauchtEsEinenAbgleich() {
        var reihe = Rechenreihe()
        reihe.stelleAn(.abgleich)
        guard case .abgleich(let lauf)? = reihe.beginne(jetzt: .null) else {
            return XCTFail("nichts begonnen")
        }
        _ = reihe.abgleichFertig(lauf: lauf, gelungen: true)
        XCTAssertTrue(reihe.istAbgeglichen)
        reihe.merke(Beispiel.kennung(1), jetzt: .null)
        reihe.rechnungVorbei(Beispiel.kennung(1), jetzt: .null)
        XCTAssertFalse(reihe.istAbgeglichen)
    }

    /// Nach Loops Antwort laeuft keine Rechnung mehr. Kommt dieselbe Antwort noch einmal, gehoert sie nicht zum naechsten Abgleich.
    func testAntwortEinesFrueherenAbgleichsGiltNicht() {
        var reihe = Rechenreihe()
        reihe.stelleAn(.abgleich)
        guard case .abgleich(let erster)? = reihe.beginne(jetzt: .null) else {
            return XCTFail("nichts begonnen")
        }
        XCTAssertEqual(reihe.abgleichFertig(lauf: erster, gelungen: false), .nichts)
        reihe.verlangeAbgleich()
        reihe.stelleAn(.abgleich)
        guard case .abgleich(let zweiter)? = reihe.beginne(jetzt: .null) else {
            return XCTFail("nichts begonnen")
        }
        XCTAssertEqual(reihe.abgleichFertig(lauf: erster, gelungen: true), .veraltet)
        XCTAssertFalse(reihe.istAbgeglichen)
        XCTAssertFalse(reihe.istLeer)
        XCTAssertEqual(reihe.abgleichFertig(lauf: zweiter, gelungen: true), .nichts)
        XCTAssertTrue(reihe.istAbgeglichen)
    }
}

private final class Zaehler: @unchecked Sendable {
    private let schloss = NSLock()
    private var bisher = 0

    func eins() {
        schloss.withLock { bisher += 1 }
    }

    var zahl: Int {
        schloss.withLock { bisher }
    }
}
