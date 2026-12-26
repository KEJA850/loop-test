import Foundation
import HealthKit
@testable import Kern
import LoopCore
@testable import Loop
import LoopKit
import XCTest

/// Der ganze Weg mit Loops echten Speichern: Protokoll, Soll-Liste, Abgleich, Rechnung (Bauplan T13 bis T18).
final class LoopspeicherTests: XCTestCase {
    private let genau = 1e-6

    /// Gleichmaessiger Zucker, alle 5 Minuten ein Wert, der letzte vor `alter` Minuten.
    private func zuckerreihe(_ jetzt: Date, _ wert: Double, alter: Double = 1, stunden: Double = 25, steigung: Double = 0) -> [(zeit: Date, wert: Double)] {
        (0..<Int(stunden * 12)).reversed().map { n in
            let minuten = alter + Double(n) * 5
            return (jetzt.addingTimeInterval(-minuten * 60), wert - Double(n) * steigung)
        }
    }

    private func welt(_ werte: Probewerte = Probewerte(), zucker: Double? = 160, alter: Double = 1, _ fuelle: (inout Protokoll, Date) -> Void = { _, _ in }) async throws -> Probewelt {
        let jetzt = Date()
        var p = Protokoll.probe(werte, jetzt: jetzt)
        fuelle(&p, jetzt)
        let welt = Probewelt(p)
        if let zucker {
            try await welt.gib(zuckerreihe(jetzt, zucker, alter: alter))
        }
        try welt.setzeWerte()
        return welt
    }

    // MARK: Vorschlag

    func testOhnePumpeKommtEineZahl() async throws {
        let jetzt = Date()
        let w = try await welt()
        let id = w.protokoll.trageEin(zeitpunkt(jetzt), dosis: 4, gramm: 50)
        let ergebnis = await w.rechne(id)
        let zahl = try XCTUnwrap(ergebnis.zahl, "\(ergebnis)")
        // 50 g durch 10 sind 5 IE, dazu 160 auf 105 bei Faktor 45. Gleichmaessiger Zucker, sonst nichts.
        XCTAssertEqual(zahl.ieGenau, 5 + 55.0 / 45, accuracy: 0.2)
        XCTAssertFalse(zahl.begrenzt)
        XCTAssertEqual(zahl.zucker, 160)
        XCTAssertNil(zahl.fingertestId)
        XCTAssertEqual(zahl.zuckerZeit?.datum.timeIntervalSince(jetzt) ?? 0, -60, accuracy: 0.01)
        XCTAssertEqual(zahl.berechnet.datum.timeIntervalSinceNow, 0, accuracy: 5)
        XCTAssertEqual(zahl.insulinAktiv, 0, accuracy: genau)
        XCTAssertEqual(zahl.essenAktiv, 0, accuracy: genau)
    }

    func testOhneFrischenStempelGaebeEsKeineZahl() async throws {
        // Belegt, wofuer T11 da ist: Loop lehnt ohne Stempel ab.
        let w = try await welt()
        await w.gleicheAb()
        w.dosen.addPumpEvents([], lastReconciliation: Date().addingTimeInterval(-16 * 60)) { _ in }
        let fehler: LoopError? = await withCheckedContinuation { weiter in
            w.rechner.mitlaufStand(alles: true) { _, fehler in weiter.resume(returning: fehler) }
        }
        guard case .pumpDataTooOld = fehler else {
            return XCTFail("\(String(describing: fehler))")
        }
    }

    func testDieEigeneDosisFehltInLoopsZahlUndStehtDanachDrin() async throws {
        let jetzt = Date()
        let w = try await welt()
        let erste = w.protokoll.trageEin(zeitpunkt(jetzt), dosis: 4, gramm: 50)
        let vorher = await w.rechne(erste).zahl
        XCTAssertEqual(try XCTUnwrap(vorher).insulinAktiv, 0, accuracy: genau)
        var gespeichert = try await w.gespeicherteDosen()
        XCTAssertEqual(gespeichert.count, 0, "Loop darf die Dosis erst nach der Rechnung kennen")

        await w.gleicheAb()
        gespeichert = try await w.gespeicherteDosen()
        XCTAssertEqual(gespeichert.count, 1)
        // Zweite Dosis in derselben Minute: Sie kennt die erste und ihr Essen.
        let zweite = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
        let danach = try await w.zahl(zweite)
        XCTAssertEqual(danach.insulinAktiv, 4, accuracy: 0.01)
        XCTAssertEqual(danach.essenAktiv, 50, accuracy: 0.5)
        XCTAssertLessThan(danach.ieGenau, vorher!.ieGenau - 3.5)
    }

    func testMaximalerBolusDeckelt() async throws {
        var werte = Probewerte()
        werte.maximalerBolus = 3
        let w = try await welt(werte)
        let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 3, gramm: 50)
        let zahl = try await w.zahl(id)
        XCTAssertEqual(zahl.ieGenau, 3)
        XCTAssertTrue(zahl.begrenzt)
    }

    func testDieVierGruendeFuerNull() async throws {
        for (zucker, soll) in [(70.0, NullGrund.tief), (90, .unterBereich), (105, .bereich)] {
            let w = try await welt(zucker: zucker)
            let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
            let zahl = try await w.zahl(id)
            XCTAssertEqual(zahl.ieGenau, 0, "\(zucker)")
            XCTAssertEqual(zahl.nullGrund, soll, "\(zucker)")
        }
        let w = try await welt(zucker: 111)
        let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
        let zahl = try await w.zahl(id)
        XCTAssertGreaterThan(zahl.ieGenau, 0)
        XCTAssertEqual(zahl.nullGrund, .klein)
    }

    // MARK: Kein Vorschlag

    func testZuAlterZucker() async throws {
        let w = try await welt(alter: 16)
        let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
        let ergebnis = await w.rechne(id)
        XCTAssertEqual(ergebnis, .keine(grund: .alt, fehler: "glucoseTooOld"))
    }

    func testGarKeinZucker() async throws {
        let w = try await welt(zucker: nil)
        let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
        let ergebnis = await w.rechne(id)
        XCTAssertEqual(ergebnis, .keine(grund: .alt, fehler: "missingDataError glucose"))
    }

    func testOhneWerteRechnetLoopNicht() async throws {
        let w = Probewelt(Protokoll.probe(jetzt: Date()))
        try await w.gib(zuckerreihe(Date(), 160))
        let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
        let ergebnis = await w.rechne(id)
        XCTAssertEqual(ergebnis, .keine(grund: .unklar, fehler: "Werte fehlen in Loop"))
        let wirkung = await w.gleicheAb()
        XCTAssertNil(wirkung)
        XCTAssertFalse(w.speicher.istBereit)
    }

    func testFalscheWerteKommenNieAnLoop() async throws {
        let w = try await welt()
        await w.gleicheAb()
        XCTAssertTrue(w.speicher.istBereit)
        let vorher = w.rechner.settings
        var kaputt = try XCTUnwrap(w.protokoll.loopwerte(jetzt: w.jetzt)).werte
        kaputt[.korrekturfaktor] = [Wertzeile(ab: "06:00", zahlen: [45])]
        w.speicher.setze(Loopwerte(werte: kaputt, insulin: .fiasp, pumpenuhr: 60))
        let wirkung = await w.gleicheAb()
        XCTAssertNil(wirkung, "mit den alten Werten waere die Zahl falsch")
        XCTAssertEqual(w.rechner.settings, vorher)
        XCTAssertEqual(w.meldungen.alle, ["Werte passen nicht, Loop bekommt keine"])
        let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
        let ergebnis = await w.rechne(id)
        XCTAssertEqual(ergebnis.grund, .unklar)
    }

    // MARK: Fingertest

    func testFingertestZaehltNurWennDerSensorZuAltIst() async throws {
        let jetzt = Date()
        for alter in [5.0, 20] {
            let w = try await welt(alter: alter)
            let test = Fingertest(id: UUID(), zeit: vor(2, jetzt), wert: 200, eingabe: vor(2, jetzt), geloescht: nil)
            w.protokoll.fingertests = [test]
            let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
            let zahl = try await w.zahl(id)
            XCTAssertEqual(zahl.zucker, alter == 5 ? 160 : 200)
            XCTAssertEqual(zahl.fingertestId, alter == 5 ? nil : test.id)
            XCTAssertEqual(zahl.zuckerZeit == nil, alter == 20)
        }
    }

    // MARK: Abgleich

    func testAendernLoeschenUndAndereSorte() async throws {
        let jetzt = Date()
        var id = UUID()
        let w = try await welt { p, jetzt in id = p.trageEin(vor(60, jetzt), dosis: 4, gramm: 45) }
        await w.gleicheAb()
        var dosen = try await w.gespeicherteDosen()
        XCTAssertEqual(dosen.map(\.syncIdentifier), ["test-\(id.uuidString)-sofort"])
        XCTAssertEqual(dosen.first?.programmedUnits, 4)
        XCTAssertEqual(dosen.first?.insulinType, .lyumjev)

        // Dosis und Uhrzeit berichtigt: dieselbe Kennung, neue Angaben.
        w.protokoll.eintraege[0].jetzt.dosis = 5.5
        w.protokoll.eintraege[0].jetzt.zeit = vor(50, jetzt)
        w.protokoll.eintraege[0].jetzt.gramm = 30
        await w.gleicheAb()
        dosen = try await w.gespeicherteDosen()
        var essen = try await w.gespeichertesEssen()
        XCTAssertEqual(dosen.count, 1)
        XCTAssertEqual(dosen.first?.programmedUnits, 5.5)
        XCTAssertEqual(dosen.first?.startDate, vor(50, jetzt).datum)
        XCTAssertEqual(essen.map { $0.quantity.doubleValue(for: .gram()) }, [30])

        // „Nur Essen“: Das Insulin kam nie an. Das Essen bleibt.
        w.protokoll.eintraege[0].jetzt.dosis = nil
        await w.gleicheAb()
        dosen = try await w.gespeicherteDosen()
        essen = try await w.gespeichertesEssen()
        XCTAssertEqual(dosen.count, 0)
        XCTAssertEqual(essen.count, 1)

        // Wieder da, mit derselben Kennung, und danach ganz geloescht.
        w.protokoll.eintraege[0].jetzt.dosis = 2
        await w.gleicheAb()
        dosen = try await w.gespeicherteDosen()
        XCTAssertEqual(dosen.map(\.programmedUnits), [2])
        w.protokoll.eintraege[0].jetzt.geloescht = w.jetzt
        let wirkung = await w.gleicheAb()
        dosen = try await w.gespeicherteDosen()
        essen = try await w.gespeichertesEssen()
        XCTAssertEqual(dosen.count, 0)
        XCTAssertEqual(essen.count, 0)
        XCTAssertEqual(try XCTUnwrap(wirkung).insulin, 0, accuracy: genau)
        XCTAssertEqual(try XCTUnwrap(wirkung).essen, 0, accuracy: genau)
        XCTAssertEqual(w.meldungen.alle, [])
    }

    func testFremdeEintraegeBleiben() async throws {
        let w = try await welt()
        let fremd = DoseEntry(type: .bolus, startDate: Date().addingTimeInterval(-3600), value: 1, unit: .units, syncIdentifier: "fremd", insulinType: .lyumjev)
        try await w.dosen.syncDoseEntries([fremd])
        await w.gleicheAb()
        let dosen = try await w.gespeicherteDosen()
        XCTAssertEqual(dosen.map(\.syncIdentifier), ["fremd"])
    }

    func testVerzoegerterBolus() async throws {
        // 6 IE, davon 3 ueber 2 Stunden, nach 2 Stunden: rund 3,3 IE statt 2,2 (Bauplan T13). Loop nimmt den groesseren
        // von zwei Nachbarn im 5-Minuten-Raster, darum schwankt es je nach Uhrzeit um 0,15 IE.
        let ganz = try await welt { p, jetzt in p.trageEin(vor(120, jetzt), dosis: 6, verzoegert: Verzoegert(spaeter: 3, dauerH: 2, abgebrochen: nil, geplant: nil)) }
        let wirkung = try await ganz.wirkung()
        XCTAssertEqual(wirkung.insulin, 3.34, accuracy: 0.11)
        XCTAssertEqual(wirkung.insulinKurve.count, 25)
        XCTAssertEqual(wirkung.insulinKurve[0], wirkung.insulin, accuracy: genau)
        XCTAssertEqual(wirkung.insulinKurve[24], 0, accuracy: 0.05)

        // Abbruch nach 40 Minuten: Es kamen 3 + 1 IE, rund 1,6 IE wirken noch.
        let abbruch = try await welt { p, jetzt in
            p.trageEin(vor(120, jetzt), dosis: 4, verzoegert: Verzoegert(
                spaeter: 1, dauerH: 0.67, abgebrochen: vor(80, jetzt), geplant: Verzoegert.Geplant(dosis: 6, spaeter: 3, dauerH: 2)
            ))
        }
        let rest = try await abbruch.wirkung()
        XCTAssertEqual(rest.insulin, 1.61, accuracy: 0.08)
    }

    // MARK: Pause, Weniger, Mehr

    func testLaufendePauseWaechstMitUndStehtNurEinmalDa() async throws {
        var werte = Probewerte()
        werte.basalrate = [Wertzeile(ab: "00:00", zahlen: [0.9])]
        let w = try await welt(werte) { p, jetzt in p.stelleUm(.pausiert, vor(180, jetzt)) }
        let erste = try await w.wirkung()
        // 3 Stunden Pause bei 0,9 IE/h: Mit Lyumjev fehlen rund 1,5 IE (Bauplan T18).
        XCTAssertEqual(erste.insulin, -1.47, accuracy: 0.1)
        XCTAssertNil(w.rechner.basalDeliveryState)
        try await Task.sleep(nanoseconds: 50_000_000)
        let davor = Date()
        await w.gleicheAb()
        let danach = Date()
        let dosen = try await w.gespeicherteDosen()
        XCTAssertTrue(dosen.allSatisfy { $0.type == .suspend && $0.insulinType == .lyumjev && $0.endDate > $0.startDate })
        // Sie reicht genau bis zu diesem Abgleich, auf Tausendstel abgeschnitten.
        let ende = try XCTUnwrap(dosen.last).endDate
        XCTAssertGreaterThanOrEqual(ende, davor.addingTimeInterval(-0.002))
        XCTAssertLessThanOrEqual(ende, danach)
    }

    func testPauseMitEndeGenauBeimBeginnZaehltNicht() async throws {
        let ohne = try await welt()
        let mit = try await welt { p, jetzt in p.stelleUm(.pausiert, vor(180, jetzt), ende: vor(180, jetzt)) }
        let a = try await ohne.zahl(ohne.protokoll.trageEin(zeitpunkt(Date()), dosis: 1))
        let b = try await mit.zahl(mit.protokoll.trageEin(zeitpunkt(Date()), dosis: 1))
        XCTAssertEqual(a.ieGenau, b.ieGenau, accuracy: 0.001)
        XCTAssertEqual(b.insulinAktiv, 0, accuracy: genau)
        let dosen = try await mit.gespeicherteDosen()
        XCTAssertEqual(dosen.count, 0)
    }

    func testLaufendesMehrZaehltMitSeinemRestAuchNachEinemNeustart() async throws {
        // Zucker 200, „Mehr“ 1,6 statt 0,8 IE/h noch 3 Stunden: 0 IE (Bauplan T15).
        var werte = Probewerte()
        werte.korrekturfaktor = [Wertzeile(ab: "00:00", zahlen: [50])]
        let w = try await welt(werte, zucker: 200) { p, jetzt in p.stelleUm(.mehr, vor(60, jetzt), geplant: vor(-180, jetzt), rate: 1.6) }
        let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
        let zahl = try await w.zahl(id)
        guard case .tempBasal(let laufend) = w.rechner.basalDeliveryState else {
            return XCTFail("laufende Rate fehlt")
        }
        XCTAssertEqual(laufend.automatic, false, "leer zaehlt bei Loop als automatisch")
        XCTAssertEqual(laufend.unitsPerHour, 1.6)

        let neu = w.neuGestartet()
        try neu.setzeWerte()
        let danach = try await neu.zahl(id)
        XCTAssertEqual(danach.ieGenau, zahl.ieGenau, accuracy: 0.01)
        XCTAssertLessThan(zahl.ieGenau, 0.3)

        // Beendet: Der Rest zaehlt nicht mehr, und Loop schlaegt mehr vor.
        w.protokoll.pumpe[0].ende = w.jetzt
        w.protokoll.pumpe[0].endeEingabe = w.jetzt
        let ohneRest = try await w.zahl(id)
        XCTAssertNil(w.rechner.basalDeliveryState)
        XCTAssertGreaterThan(ohneRest.ieGenau, zahl.ieGenau + 0.8)
    }

    // MARK: Lange ohne Sensor

    func testDreiStundenOhneSensorKennenDosisUndEssenTrotzdem() async throws {
        // Loops Durchgang bricht da vorher ab, darum wird nie aus `LoopState` gelesen (T16).
        let w = try await welt(alter: 180) { p, jetzt in
            p.trageEin(vor(60, jetzt), dosis: 5)
            p.trageEin(vor(30, jetzt), gramm: 40)
        }
        let jetzt = Date()
        w.protokoll.fingertests = [Fingertest(id: UUID(), zeit: vor(1, jetzt), wert: 150, eingabe: vor(1, jetzt), geloescht: nil)]
        let zahl = try await w.zahl(w.protokoll.trageEin(zeitpunkt(jetzt), dosis: 1))
        XCTAssertGreaterThan(zahl.insulinAktiv, 3)
        XCTAssertGreaterThan(zahl.essenAktiv, 30)
        XCTAssertEqual(zahl.zucker, 150)
    }

    func testPauseOhneSensorZaehltWieEineVonHandBeendete() async throws {
        // Pause seit 3 Stunden, seitdem kein Sensorwert, dann ein Fingertest (T18).
        var werte = Probewerte()
        werte.basalrate = [Wertzeile(ab: "00:00", zahlen: [0.9])]
        var zahlen: [Rechenergebnis.Zahl] = []
        for ende in [false, true] {
            let w = try await welt(werte, alter: 180) { p, jetzt in p.stelleUm(.pausiert, vor(180, jetzt), ende: ende ? zeitpunkt(jetzt) : nil) }
            let jetzt = Date()
            w.protokoll.fingertests = [Fingertest(id: UUID(), zeit: vor(1, jetzt), wert: 180, eingabe: vor(1, jetzt), geloescht: nil)]
            zahlen.append(try await w.zahl(w.protokoll.trageEin(zeitpunkt(jetzt), dosis: 1)))
        }
        XCTAssertEqual(zahlen[0].ieGenau, zahlen[1].ieGenau, accuracy: 0.01)
        XCTAssertEqual(zahlen[0].insulinAktiv, -1.47, accuracy: 0.1)
        XCTAssertGreaterThan(zahlen[0].ieGenau, 1)
    }

    func testEineLangePauseSpringtNicht() async throws {
        // Nach 8 Stunden Pause bei 0,9 IE/h fehlen gleichbleibend rund 1,6 IE, mit NovoRapid 2,0 (T14). Loop nimmt den
        // groesseren von zwei Nachbarn im Raster, bei einer Pause also den, bei dem weniger fehlt.
        for (sorte, soll) in [(Insulinname.lyumjev, -1.6), (.novoRapid, -2.0)] {
            var werte = Probewerte()
            werte.basalrate = [Wertzeile(ab: "00:00", zahlen: [0.9])]
            werte.insulin = sorte
            for stunden in [7.0, 8, 12] {
                let w = try await welt(werte) { p, jetzt in p.stelleUm(.pausiert, vor(stunden * 60, jetzt)) }
                let wirkung = try await w.wirkung()
                XCTAssertEqual(wirkung.insulin, soll + 0.06, accuracy: 0.11, "\(sorte) \(stunden)")
            }
        }
    }

    // MARK: Werte

    func testWerteKommenAlleAnUndMitDerUhrDerPumpe() async throws {
        var werte = Probewerte()
        werte.basalrate = [Wertzeile(ab: "00:00", zahlen: [0.8]), Wertzeile(ab: "06:30", zahlen: [0.95])]
        werte.pumpenuhr = 125
        let w = try await welt(werte)
        await w.gleicheAb()
        let s = w.rechner.settings
        XCTAssertEqual(s.basalRateSchedule?.items.map(\.startTime), [0, 23400])
        XCTAssertEqual(s.basalRateSchedule?.items.map(\.value), [0.8, 0.95])
        for zone in [s.basalRateSchedule?.timeZone, s.carbRatioSchedule?.timeZone, s.insulinSensitivitySchedule?.timeZone, s.glucoseTargetRangeSchedule?.timeZone] {
            XCTAssertEqual(zone?.secondsFromGMT(), 125 * 60)
        }
        XCTAssertEqual(s.maximumBolus, 10)
        XCTAssertEqual(s.maximumBasalRatePerHour, 2)
        XCTAssertEqual(s.suspendThreshold?.quantity, HKQuantity(unit: .milligramsPerDeciliter, doubleValue: 75))
        XCTAssertFalse(s.dosingEnabled)
        XCTAssertEqual(w.rechner.pumpInsulinType, .lyumjev)
        XCTAssertEqual(w.dosen.basalProfile, s.basalRateSchedule)
        XCTAssertEqual(w.essen.carbRatioSchedule, s.carbRatioSchedule)
    }

    func testKeineVoreinstellungUndKeineAutomatikEgalWerFragt() async throws {
        let w = try await welt()
        await w.gleicheAb()
        w.rechner.mutateSettings { settings in
            settings.dosingEnabled = true
            settings.scheduleOverride = TemporaryScheduleOverride(
                context: .custom, settings: TemporaryScheduleOverrideSettings(unit: .milligramsPerDeciliter, targetRange: nil, insulinNeedsScaleFactor: 2),
                startDate: Date(), duration: .indefinite, enactTrigger: .remote("Probe"), syncIdentifier: UUID()
            )
        }
        XCTAssertNil(w.rechner.settings.scheduleOverride, "Sperre 18")
        XCTAssertFalse(w.rechner.settings.dosingEnabled, "Sperre 08")
    }

    // MARK: Neue Dosis nach einer Aenderung

    func testNachJederAenderungKommtDieselbeZahlWieNachEinemNeustart() async throws {
        // T15: Ohne Leeren rechnet Loop mit alten Zwischenwerten weiter.
        let jetzt = Date()
        let w = try await welt { p, jetzt in
            p.trageEin(vor(240, jetzt), dosis: 5, gramm: 40)
            p.trageEin(vor(100, jetzt), dosis: 2)
        }
        await w.gleicheAb()
        let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 3, gramm: 30)
        _ = await w.rechne(id)
        let schritte: [(String, (inout Protokoll) -> Void)] = [
            ("nachgetragen", { $0.trageEin(vor(200, jetzt), dosis: 3) }),
            ("geaendert", { $0.eintraege[0].jetzt.dosis = 1 }),
            ("geloescht", { $0.eintraege[1].jetzt.geloescht = zeitpunkt(Date()) }),
            ("Pause", { $0.stelleUm(.pausiert, vor(180, jetzt), ende: vor(5, jetzt)) }),
        ]
        var alte: Double?
        for (name, tu) in schritte {
            // Der neue Eintrag steht hinten, darum die Reihenfolge nicht anfassen.
            tu(&w.protokoll)
            let zahl = try await w.zahl(id).ieGenau
            let neu = w.neuGestartet()
            try neu.setzeWerte()
            let frisch = try await neu.zahl(id).ieGenau
            XCTAssertEqual(zahl, frisch, accuracy: 0.01, name)
            // „Wirkt noch“ liest ohne Vorschlag davor. Auch das Essen haengt an allen Dosen, denn Loop schaetzt es aus dem Zucker.
            let wirkt = try await w.wirkung(), wirktFrisch = try await neu.wirkung()
            XCTAssertEqual(wirkt.essen, wirktFrisch.essen, accuracy: 0.05, name)
            XCTAssertEqual(wirkt.insulin, wirktFrisch.insulin, accuracy: 0.01, name)
            XCTAssertNotEqual(zahl, alte ?? -1, name)
            alte = zahl
        }
    }

    func testWirktNochRechnetNachEinerAenderungNeu() async throws {
        let jetzt = Date()
        let w = try await welt { p, jetzt in
            // Ohne eine fruehere Dosis haette Loop beim ersten Lesen noch nichts, das es sich merken koennte.
            p.trageEin(vor(300, jetzt), dosis: 1)
            p.trageEin(vor(90, jetzt), gramm: 50)
        }
        let vorher = try await w.wirkung()
        w.protokoll.trageEin(vor(150, jetzt), dosis: 6)
        let wirkt = try await w.wirkung()
        let neu = w.neuGestartet()
        try neu.setzeWerte()
        let frisch = try await neu.wirkung()
        XCTAssertEqual(wirkt.essen, frisch.essen, accuracy: 0.05)
        XCTAssertLessThan(wirkt.essen, vorher.essen - 1, "mit der Dosis hat das Essen mehr gewirkt, als der Zucker allein zeigt")
    }

    func testGescheitertesSchreibenGibtKeineZahlUndHoltEsNach() async throws {
        #if os(Linux)
        let w = try await welt()
        await w.gleicheAb()
        w.protokoll.trageEin(vor(30, Date()), dosis: 2)
        let id = w.protokoll.trageEin(zeitpunkt(Date()), dosis: 1)
        w.cache.managedObjectContext.scheitertNoch = 1
        let ergebnis = await w.rechne(id)
        XCTAssertEqual(ergebnis, .keine(grund: .unklar, fehler: "Abgleich gescheitert"))
        let danach = await w.rechne(id)
        XCTAssertNotNil(danach.zahl)
        #endif
    }
}
