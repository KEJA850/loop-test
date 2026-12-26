import Foundation
@testable import Kern
import LoopCore
@testable import Loop
import XCTest

/// Alles, was ohne Loops Speicher geht: Abgleichsliste, Werte umrechnen, Kurve, Gruende, Reihenfolge und Fristen.
final class RechenteileTests: XCTestCase {
    private let jetzt = Date(timeIntervalSinceReferenceDate: 820_000_000)
    private let eine = "test-11111111-1111-4111-8111-111111111111"

    private func z(_ minuten: Double) -> Zeitpunkt {
        zeitpunkt(jetzt.addingTimeInterval(minuten * 60))
    }

    private func dosis(_ teil: String, _ art: Loopdosis.Art = .bolus, von: Double, bis: Double? = nil, menge: Double = 2, rate: Double = 0, plan: Double = 0.8, _ insulin: Insulinname = .lyumjev) -> Loopdosis {
        Loopdosis(kennung: "\(eine)-\(teil)", art: art, beginn: z(von), ende: bis.map(z), menge: menge, rate: rate, planrate: plan, insulin: insulin)
    }

    private func soll(_ dosen: [Loopdosis], _ essen: [Loopessen] = []) -> Loopsoll {
        Loopsoll(ab: z(-36 * 60), dosen: dosen, essen: essen, laufendeRate: nil)
    }

    // MARK: Abgleichsliste

    func testGleichesBleibtStehen() {
        let dosen = [dosis("sofort", von: -60), dosis("1", .pause, von: -50, bis: -20, menge: 0), dosis("2", .rate, von: -20, bis: 10, menge: 0.2, rate: 0.4)]
        let essen = [Loopessen(kennung: "\(eine)-essen", zeit: z(-60), gramm: 40, tempo: .normal)]
        let plan = Abgleichplan(soll: soll(dosen, essen), dosen: dosen.map(Dosisbild.init), essen: essen.map(Essensbild.init))
        XCTAssertTrue(plan.istLeer)
        XCTAssertFalse(plan.nurPauseLaenger)
    }

    func testJedesFeldZaehlt() {
        let alte = dosis("1", .rate, von: -60, bis: -30, menge: 0.2, rate: 0.4)
        let andere: [Loopdosis] = [
            dosis("1", .rate, von: -59, bis: -30, menge: 0.2, rate: 0.4), dosis("1", .rate, von: -60, bis: -29, menge: 0.2, rate: 0.4),
            dosis("1", .rate, von: -60, bis: -30, menge: 0.3, rate: 0.4), dosis("1", .rate, von: -60, bis: -30, menge: 0.2, rate: 0.5),
            dosis("1", .rate, von: -60, bis: -30, menge: 0.2, rate: 0.4, plan: 0.9), dosis("1", .rate, von: -60, bis: -30, menge: 0.2, rate: 0.4, .novoRapid),
            dosis("1", .pause, von: -60, bis: -30, menge: 0.2),
        ]
        for neue in andere {
            XCTAssertEqual(Abgleichplan(soll: soll([neue]), dosen: [Dosisbild(alte)], essen: []).dosenHin, [Dosisbild(neue)])
        }
        var automatisch = Dosisbild(alte)
        automatisch.istVonHand = false
        XCTAssertEqual(Abgleichplan(soll: soll([alte]), dosen: [automatisch], essen: []).dosenHin.count, 1)

        let essen = Loopessen(kennung: "\(eine)-essen", zeit: z(-60), gramm: 40, tempo: .normal)
        for neues in [Loopessen(kennung: essen.kennung, zeit: z(-61), gramm: 40, tempo: .normal), Loopessen(kennung: essen.kennung, zeit: z(-60), gramm: 41, tempo: .normal),
                      Loopessen(kennung: essen.kennung, zeit: z(-60), gramm: 40, tempo: .langsam)] {
            XCTAssertEqual(Abgleichplan(soll: soll([], [neues]), dosen: [], essen: [Essensbild(essen)]).essenHin, [Essensbild(neues)])
        }
    }

    func testUeberzaehligesDoppeltesUndFremdes() {
        let da = Dosisbild(dosis("sofort", von: -60))
        var fremd = da
        fremd.kennung = "A1B2"
        let weg = Abgleichplan(soll: soll([]), dosen: [da, fremd], essen: [])
        XCTAssertEqual(weg.dosenWeg, [da.kennung])
        XCTAssertEqual(weg.dosenHin, [])
        let doppelt = Abgleichplan(soll: soll([dosis("sofort", von: -60)]), dosen: [da, da], essen: [])
        XCTAssertEqual(doppelt.dosenWeg, [da.kennung])
        XCTAssertEqual(doppelt.dosenHin, [da])
    }

    func testStueckOhneDauerWirdNieGeschrieben() {
        let stuecke = [dosis("1", .pause, von: -60, bis: -60), dosis("2", .rate, von: -60, bis: -61, rate: 1), dosis("3", .pause, von: -60)]
        XCTAssertTrue(Abgleichplan(soll: soll(stuecke), dosen: [], essen: []).istLeer)
        // Stand es schon in Loop, muss es weg.
        XCTAssertEqual(Abgleichplan(soll: soll([stuecke[0]]), dosen: [Dosisbild(stuecke[0])], essen: []).dosenWeg.count, 1)
    }

    func testNurEinePauseDieLaengerWirdGiltAlsKleineAenderung() {
        let alt = dosis("1", .pause, von: -60, bis: -5, menge: 0)
        func plan(_ neue: [Loopdosis], _ alte: Loopdosis) -> Abgleichplan {
            Abgleichplan(soll: soll(neue), dosen: [Dosisbild(alte)], essen: [])
        }
        XCTAssertTrue(plan([dosis("1", .pause, von: -60, bis: 0, menge: 0)], alt).nurPauseLaenger)
        // Ueber eine Grenze im Basalplan: Das alte Stueck endet dort, ein neues beginnt.
        XCTAssertTrue(plan([dosis("1", .pause, von: -60, bis: -2, menge: 0), dosis("2", .pause, von: -2, bis: 0, menge: 0, plan: 0.9)], alt).nurPauseLaenger)
        XCTAssertFalse(plan([dosis("1", .pause, von: -60, bis: -10, menge: 0)], alt).nurPauseLaenger, "kuerzer")
        XCTAssertFalse(plan([dosis("1", .pause, von: -61, bis: 0, menge: 0)], alt).nurPauseLaenger, "anderer Beginn")
        XCTAssertFalse(plan([dosis("1", .pause, von: -60, bis: 30, menge: 0)], alt).nurPauseLaenger, "lange weg")
        XCTAssertFalse(plan([dosis("1", .pause, von: -60, bis: 0, menge: 0), dosis("sofort", von: -1)], alt).nurPauseLaenger, "dazu eine Dosis")
        let rate = dosis("1", .rate, von: -60, bis: -5, menge: 1, rate: 1)
        XCTAssertFalse(plan([dosis("1", .rate, von: -60, bis: 0, menge: 1, rate: 1)], rate).nurPauseLaenger, "keine Pause")
    }

    func testDieDreiZeitenFuerEssenSindDieVonLoop() {
        let loops = LoopCoreConstants.defaultCarbAbsorptionTimes
        XCTAssertEqual([Tempo.schnell, .normal, .langsam].map(\.dauer), [loops.fast, loops.medium, loops.slow])
    }

    // MARK: Werte

    private func werte(_ name: Wertname? = nil, _ zeilen: [Wertzeile] = [], uhr: Int = 60) -> Loopwerte {
        var alle: [Wertname: [Wertzeile]] = [
            .basalrate: [Wertzeile(ab: "00:00", zahlen: [0.8]), Wertzeile(ab: "06:30", zahlen: [0.95])], .kohlenhydrate: [Wertzeile(ab: "00:00", zahlen: [10])],
            .korrekturfaktor: [Wertzeile(ab: "00:00", zahlen: [45])], .korrekturbereich: [Wertzeile(ab: "00:00", zahlen: [100, 110])],
            .sicherheitsgrenze: [Wertzeile(ab: "00:00", zahlen: [75])], .maximalerBolus: [Wertzeile(ab: "00:00", zahlen: [10])], .maximaleBasalrate: [Wertzeile(ab: "00:00", zahlen: [2])],
        ]
        if let name {
            alle[name] = zeilen.isEmpty ? nil : zeilen
        }
        return Loopwerte(werte: alle, insulin: .lyumjev, pumpenuhr: uhr)
    }

    func testWerteWerdenGenauUmgerechnet() throws {
        let plaene = try XCTUnwrap(Loopplaene(werte(uhr: -330)))
        XCTAssertEqual(plaene.basalrate, [.init(ab: 0, wert: 0.8), .init(ab: 23400, wert: 0.95)])
        XCTAssertEqual(plaene.korrekturbereich, [.init(ab: 0, von: 100, bis: 110)])
        XCTAssertEqual(plaene.zone.secondsFromGMT(), -330 * 60)
        for uhr in [-840, 0, 840] {
            XCTAssertNotNil(Loopplaene(werte(uhr: uhr)), "\(uhr)")
        }
    }

    func testEinFalscherWertUndLoopBekommtKeinen() {
        let w = { (ab: String, zahlen: [Double]) in Wertzeile(ab: ab, zahlen: zahlen) }
        let falsche: [(Wertname, [Wertzeile])] = [
            (.basalrate, []), (.basalrate, [w("06:00", [1])]), (.basalrate, [w("00:00", [1]), w("00:00", [2])]), (.basalrate, [w("00:00", [1]), w("08:00", [2]), w("07:00", [2])]),
            (.basalrate, [w("00:00", [-1])]), (.basalrate, [w("00:00", [.nan])]), (.basalrate, [w("00:00", [1, 2])]), (.basalrate, [w("0:00", [1])]), (.basalrate, [w("00:00", [1]), w("24:00", [1])]),
            (.kohlenhydrate, [w("00:00", [0])]), (.korrekturfaktor, [w("00:00", [0])]), (.korrekturbereich, [w("00:00", [100])]), (.korrekturbereich, [w("00:00", [110, 100])]),
            (.sicherheitsgrenze, [w("00:00", [75]), w("06:00", [80])]), (.maximalerBolus, []), (.maximaleBasalrate, []),
        ]
        for (name, zeilen) in falsche {
            XCTAssertNil(Loopplaene(werte(name, zeilen)), "\(name) \(zeilen)")
        }
        XCTAssertNil(Loopplaene(werte(uhr: 2000)), "so weit gibt es keine Zeitzone")
    }

    // MARK: Kurve

    func testKurveHat25WerteUndNimmtDieRichtigenNachbarn() {
        let punkte = (-1...73).map { Wirkungskurve.Punkt(zeit: jetzt.addingTimeInterval(Double($0) * 300 - 100), wert: Double(100 - $0)) }
        let insulin = Wirkungskurve.insulin(punkte, ab: jetzt), essen = Wirkungskurve.essen(punkte, ab: jetzt)
        XCTAssertEqual(insulin.count, 25)
        XCTAssertEqual(essen.count, 25)
        XCTAssertEqual(insulin[0], 100)
        XCTAssertEqual(insulin[24], 100 - 72)
        XCTAssertEqual(essen, insulin)
        let steigend = punkte.map { Wirkungskurve.Punkt(zeit: $0.zeit, wert: -$0.wert) }
        XCTAssertEqual(Wirkungskurve.insulin(steigend, ab: jetzt)[0], -99, "der groessere Nachbar kommt danach")
        XCTAssertEqual(Wirkungskurve.essen(steigend, ab: jetzt)[0], -100, "nur der davor")
        XCTAssertEqual(Wirkungskurve.insulin([], ab: jetzt), Array(repeating: 0, count: 25))
    }

    // MARK: Gruende

    func testFingertestOderSensorAufDieSekunde() {
        let test = Fingertest(id: UUID(), zeit: z(-15), wert: 90, eingabe: z(-15), geloescht: nil)
        XCTAssertEqual(Vorschlagsregeln.quelle(sensor: z(-15).datum, fingertest: test, jetzt: jetzt), .sensor)
        XCTAssertEqual(Vorschlagsregeln.quelle(sensor: z(-15).datum.addingTimeInterval(-1), fingertest: test, jetzt: jetzt), .fingertest(test))
        XCTAssertEqual(Vorschlagsregeln.quelle(sensor: nil, fingertest: test, jetzt: jetzt), .fingertest(test))
        XCTAssertEqual(Vorschlagsregeln.quelle(sensor: nil, fingertest: test, jetzt: jetzt.addingTimeInterval(1)), .sensor)
        XCTAssertEqual(Vorschlagsregeln.quelle(sensor: nil, fingertest: nil, jetzt: jetzt), .sensor)
    }

    func testGruende() {
        XCTAssertEqual(Vorschlagsregeln.grund(.zuckerZuAlt, sensorVerbunden: true), .keine(grund: .alt, fehler: "glucoseTooOld"))
        XCTAssertEqual(Vorschlagsregeln.grund(.keinZucker, sensorVerbunden: false), .keine(grund: .keinsensor, fehler: "missingDataError glucose"))
        XCTAssertEqual(Vorschlagsregeln.grund(.anderes("x"), sensorVerbunden: false), .keine(grund: .unklar, fehler: "x"))
        let test = Vorschlagsregeln.Quelle.fingertest(Fingertest(id: UUID(), zeit: z(0), wert: 90, eingabe: z(0), geloescht: nil))
        XCTAssertNil(Vorschlagsregeln.stoert(.zuckerZuAlt, test))
        XCTAssertNil(Vorschlagsregeln.stoert(.keinZucker, test))
        XCTAssertEqual(Vorschlagsregeln.stoert(.anderes("x"), test), .anderes("x"))
        XCTAssertEqual(Vorschlagsregeln.stoert(.zuckerZuAlt, .sensor), .zuckerZuAlt)
        XCTAssertNil(Vorschlagsregeln.stoert(nil, .sensor))
        XCTAssertTrue(Vorschlagsregeln.istBegrenzt(5, maximalerBolus: 5))
        XCTAssertFalse(Vorschlagsregeln.istBegrenzt(4.99, maximalerBolus: 5))
        XCTAssertFalse(Vorschlagsregeln.istBrauchbar(.nan, maximalerBolus: 5))
        XCTAssertFalse(Vorschlagsregeln.istBrauchbar(5.1, maximalerBolus: 5))
        XCTAssertFalse(Vorschlagsregeln.istBrauchbar(-0.1, maximalerBolus: 5))
        XCTAssertFalse(Vorschlagsregeln.istBrauchbar(1, maximalerBolus: nil))
    }

    // MARK: Reihe und Fristen

    func testImmerNurEinesZugleichUndDerReiheNach() async {
        let reihe = Arbeitsreihe(), liste = Merkliste()
        await withCheckedContinuation { (weiter: CheckedContinuation<Void, Never>) in
            for n in 0..<20 {
                reihe.stelleAn(frist: 60, sonst: ()) { _ in
                    liste.merke("an \(n)")
                    try? await Task.sleep(nanoseconds: UInt64((n * 7) % 5) * 1_000_000)
                    liste.merke("ab \(n)")
                } fertig: { _ in
                    if n == 19 { weiter.resume() }
                }
            }
        }
        XCTAssertEqual(liste.alle, (0..<20).flatMap { ["an \($0)", "ab \($0)"] })
    }

    func testGenauEineAntwortAuchWennLoopNieZurueckkommt() async throws {
        let reihe = Arbeitsreihe(aufgabe: 1), liste = Merkliste(), losgelassen = Merkliste()
        reihe.stelleAn(frist: 0.1, sonst: "zu spaet") { lauf in
            // Haengt, bis der Test es loslaesst
            while losgelassen.alle.isEmpty {
                try? await Task.sleep(nanoseconds: 5_000_000)
            }
            liste.merke("erste vorbei: \(lauf.istVorbei)")
            return "da"
        } fertig: { liste.merke("erste \($0)") }
        // Verfaellt, bevor sie drankommt, und faengt darum nie an.
        reihe.stelleAn(frist: 0.2, sonst: "zu spaet") { _ in
            liste.merke("darf nicht laufen")
            return "da"
        } fertig: { liste.merke("zweite \($0)") }
        // Werte verfallen nie.
        reihe.stelleAn(frist: 0.2, sonst: "zu spaet", verfaellt: false) { _ in
            liste.merke("dritte laeuft")
            return "da"
        } fertig: { liste.merke("dritte \($0)") }
        reihe.stelleAn(frist: 60, sonst: "zu spaet") { _ in "da" } fertig: { liste.merke("vierte \($0)") }
        let weiter = await warte { liste.alle.count >= 5 }
        XCTAssertTrue(weiter)
        XCTAssertEqual(Set(liste.alle.prefix(3)), ["erste zu spaet", "zweite zu spaet", "dritte zu spaet"])
        XCTAssertEqual(Array(liste.alle.dropFirst(3)), ["dritte laeuft", "vierte da"])
        losgelassen.merke("los")
        let zurueck = await warte { liste.alle.count >= 6 }
        XCTAssertTrue(zurueck)
        // Zeit fuer eine zweite Antwort, die es nicht geben darf
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(liste.alle.last, "erste vorbei: true")
        XCTAssertEqual(liste.alle.count, 6)
    }

    func testFristenAusDemVertrag() {
        XCTAssertEqual(Loopspeicher.rechenfrist, 10)
        XCTAssertGreaterThan(Loopspeicher.abgleichfrist, 5)
    }
}
