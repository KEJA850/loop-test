import Foundation
import HealthKit
@testable import Kern
@testable import Loop
import LoopKit
import XCTest

/// Loops Durchgaenge in den Tagesdateien (Bauplan T10), mit Loops echtem Speicher und dem echten Schreiber der Huelle.
final class MitschriftTests: XCTestCase {
    private let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("mitschrift-\(UUID().uuidString)", isDirectory: true)
    private let einstellungen = "mitschrift-\(UUID().uuidString)"
    private let meldungen = Merkliste()
    /// Nie Loops eigene: Die Tests laufen in der echten App. Eine gestellte Meldung weckt dort alles, was mithoert, und eine ohne
    /// Inhalt beendet sie (SettingsManager.swift:76).
    private let zentrale = NotificationCenter()
    private let zuerich = TimeZone(identifier: "Europe/Zurich")!
    private lazy var speicher = neuerSpeicher()

    override func tearDown() {
        UserDefaults.standard.removePersistentDomain(forName: einstellungen)
        try? FileManager.default.removeItem(at: ordner)
        super.tearDown()
    }

    // MARK: Helfer

    /// Loop behaelt 7 Tage. Fuer Zeiten weit weg von heute darf der Test mehr behalten.
    private func neuerSpeicher(tage: Double = 100_000) -> DosingDecisionStore {
        DosingDecisionStore(store: Probewelt.neueDatenbank(), expireAfter: tage * 86_400)
    }

    private var merker: UserDefaults {
        UserDefaults(suiteName: einstellungen)!
    }

    private var ablage: MitschriftAblage {
        MitschriftAblage(ordner: ordner) { [meldungen] in meldungen.merke($0) }
    }

    /// Wie nach einem App-Start: neues Objekt, dieselben Dateien und Merker.
    private func mitschrift(
        _ anders: (any Durchgangsablage)? = nil, aus quelle: (any Durchgangsquelle)? = nil, hoert: NotificationCenter? = nil
    ) -> MitschriftDurchgang {
        MitschriftDurchgang(quelle: quelle ?? speicher, ablage: anders ?? ablage, merker: merker, zentrale: hoert ?? zentrale) { [meldungen] in
            meldungen.merke($0)
        }
    }

    private func lege(_ alle: [StoredDosingDecision]) async {
        for eine in alle {
            await withCheckedContinuation { weiter in
                speicher.storeDosingDecision(eine) { weiter.resume() }
            }
        }
    }

    private func melde(_ art: LoopDataManager.LoopUpdateContext = .loopFinished) {
        zentrale.post(name: .LoopDataUpdated, object: nil, userInfo: [LoopDataManager.LoopUpdateContextKey: art.rawValue])
    }

    /// Ein Durchgang von Loop: zuerst speichern, dann melden (LoopDataManager.swift:898-909).
    private func durchgang(_ m: MitschriftDurchgang, _ alle: StoredDosingDecision...) async {
        await lege(alle)
        melde()
        await fertig(m)
    }

    private func fertig(_ m: MitschriftDurchgang) async {
        await withCheckedContinuation { weiter in m.wennFertig { weiter.resume() } }
    }

    /// Loop meldet sich bei uns und beim Test zugleich, und unter Linux ist offen, wer es zuerst erfaehrt. Fragt der Test dann schon
    /// `fertig`, weiss die Mitschrift noch von nichts. Darum erst warten, bis so viele Zeilen dastehen.
    private func durchgang(_ w: Probewelt, _ m: MitschriftDurchgang, bis anzahl: Int, file: StaticString = #filePath, line: UInt = #line) async throws {
        await w.durchgang()
        _ = await warte { zeilen.count >= anzahl }
        await fertig(m)
        guard zeilen.count == anzahl else {
            XCTFail("\(zeilen.count) Zeilen statt \(anzahl)", file: file, line: line)
            throw CocoaError(.fileReadUnknown)
        }
    }

    private func starte(_ m: MitschriftDurchgang) async {
        m.beginne()
        await fertig(m)
    }

    private var zeilen: [String] {
        Tagesdateien(ordner: ordner).alle().zeilen
    }

    private func datei(_ tag: String) -> URL {
        ordner.appendingPathComponent("durchgaenge/\(tag).txt")
    }

    private func um(_ text: String) -> Date {
        Zeitpunkt(text: text)!.datum
    }

    private func punkte(_ ab: Date, _ werte: [Double]) -> [PredictedGlucoseValue] {
        werte.enumerated().map {
            PredictedGlucoseValue(startDate: ab.addingTimeInterval(Double($0.offset) * 300), quantity: HKQuantity(unit: .milligramsPerDeciliter, doubleValue: $0.element))
        }
    }

    /// Ein gewoehnlicher Durchgang mit drei bekannten Werten.
    private func gerechnet(_ zeit: Date, _ inZone: TimeZone? = nil, aendere: (inout StoredDosingDecision) -> Void = { _ in }) -> StoredDosingDecision {
        var d = StoredDosingDecision(date: zeit, controllerTimeZone: inZone ?? zuerich, reason: "loop")
        d.historicalGlucose = punkte(zeit.addingTimeInterval(-605.206), [120, 118, 115])
        d.predictedGlucose = punkte(zeit, [115, 71.84, 90, 104.16])
        d.insulinOnBoard = InsulinValue(startDate: zeit, value: 1.35)
        d.carbsOnBoard = CarbValue(startDate: zeit, value: 0)
        d.automaticDoseRecommendation = AutomaticDoseRecommendation(basalAdjustment: TempBasalRecommendation(unitsPerHour: 0.45123, duration: 1800))
        aendere(&d)
        return d
    }

    private func reihe(_ anzahl: Int, ab: String = "2027-02-03T12:25:06.318+01:00") -> [StoredDosingDecision] {
        (0..<anzahl).map { gerechnet(um(ab).addingTimeInterval(Double($0) * 300)) }
    }

    /// Jeder genau einmal, in dieser Reihenfolge.
    private func pruefe(_ alle: [StoredDosingDecision], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(zeilen, alle.compactMap { Durchgang($0)?.zeile }, file: file, line: line)
        XCTAssertEqual(Set(zeilen).count, alle.count, file: file, line: line)
        XCTAssertEqual(zeilen.compactMap(Durchgangszeile.init).count, zeilen.count, "der Kern kann eine nicht lesen", file: file, line: line)
    }

    // MARK: Die zehn Stellen

    func testZehnStellen() {
        let zeit = um("2027-02-03T12:25:06.318+01:00"), anfang = "[\"2027-02-03T12:25:06.318+01:00\",\"2027-02-03T12:25:01.112+01:00\","
        func zeile(_ aendere: (inout StoredDosingDecision) -> Void = { _ in }) -> String? {
            Durchgang(gerechnet(zeit, aendere: aendere))?.zeile
        }
        func automatik(_ rate: Double, _ dauer: TimeInterval) -> AutomaticDoseRecommendation {
            AutomaticDoseRecommendation(basalAdjustment: TempBasalRecommendation(unitsPerHour: rate, duration: dauer))
        }
        XCTAssertEqual(zeile(), anfang + "null,0.4512,30,104.2,71.8,1.35,0,3]")
        XCTAssertEqual(zeile { $0.automaticDoseRecommendation = automatik(0, 0) }, anfang + "null,0,0,104.2,71.8,1.35,0,3]", "zurueck zum Plan")
        XCTAssertEqual(zeile { $0.automaticDoseRecommendation = automatik(-1.20006, 1800) }, anfang + "null,-1.2001,30,104.2,71.8,1.35,0,3]", "unter 0")
        XCTAssertEqual(zeile { $0.automaticDoseRecommendation = automatik(-0.00001, 1800) }, anfang + "null,0,30,104.2,71.8,1.35,0,3]", "nie -0")
        XCTAssertEqual(zeile { $0.automaticDoseRecommendation = automatik(0.0001, 1800) }, anfang + "null,0.0001,30,104.2,71.8,1.35,0,3]", "nie 1e-04")
        XCTAssertEqual(zeile { $0.automaticDoseRecommendation = nil }, anfang + "null,null,null,104.2,71.8,1.35,0,3]", "was laeuft, passt")
        XCTAssertEqual(zeile { $0.automaticDoseRecommendation = AutomaticDoseRecommendation(basalAdjustment: nil, bolusUnits: 0.3) }, anfang + "null,null,null,104.2,71.8,1.35,0,3]")
        XCTAssertEqual(zeile { $0.insulinOnBoard = InsulinValue(startDate: zeit, value: -0.12345); $0.carbsOnBoard = CarbValue(startDate: zeit, value: 17.06) }, anfang + "null,0.4512,30,104.2,71.8,-0.123,17.1,3]")
    }

    func testGruende() {
        let zeit = um("2027-02-03T12:25:06.318+01:00"), anfang = "[\"2027-02-03T12:25:06.318+01:00\",\"2027-02-03T12:25:01.112+01:00\","
        func zeile(_ aendere: (inout StoredDosingDecision) -> Void) -> String? {
            Durchgang(gerechnet(zeit, aendere: aendere))?.zeile
        }
        // Loop schreibt den Fehler zweimal hinein. Vorhersage und Empfehlung sind dann noch die von davor.
        XCTAssertEqual(zeile { $0.appendErrors([.glucoseTooOld(date: zeit), .pumpDataTooOld(date: zeit)]); $0.appendError(.glucoseTooOld(date: zeit)) }, anfang + "\"glucoseTooOld\",null,null,null,null,1.35,0,3]")
        XCTAssertEqual(zeile { $0.appendError(.configurationError(.basalRateSchedule)) }, anfang + "\"configurationError:basalRateSchedule\",null,null,null,null,1.35,0,3]")
        XCTAssertEqual(zeile { $0.appendWarning(.bolusInProgress); $0.automaticDoseRecommendation = nil }, anfang + "\"bolusInProgress\",null,null,104.2,71.8,1.35,0,3]")
        XCTAssertEqual(zeile { $0.appendWarning(.fetchDataWarning(.carbEffect(error: CocoaError(.fileNoSuchFile)))) }, anfang + "null,0.4512,30,104.2,71.8,1.35,0,3]", "haelt Loop nicht auf")
        // Kein Wert aus zwei Stunden: Loop hoert auf, bevor es irgendetwas eintraegt (LoopDataManager.swift:1006-1010).
        var leer = StoredDosingDecision(date: zeit, controllerTimeZone: zuerich, reason: "loop")
        leer.appendErrors([.missingDataError(.glucose), .missingDataError(.glucose)])
        XCTAssertEqual(Durchgang(leer)?.zeile, "[\"2027-02-03T12:25:06.318+01:00\",null,\"missingDataError:glucose\",null,null,null,null,null,null,null]")
        XCTAssertEqual(zeile { $0.historicalGlucose = [] }, "[\"2027-02-03T12:25:06.318+01:00\",null,null,0.4512,30,104.2,71.8,1.35,0,null]")
    }

    /// Eine Zahl, die niemand lesen kann, macht nie die ganze Zeile unlesbar.
    func testUnmoeglicheZahlen() throws {
        for zahl in [Double.nan, .infinity, -.infinity, 1e5, -1e9] {
            let zeile = try XCTUnwrap(Durchgang(gerechnet(um("2027-02-03T12:25:06.318+01:00")) {
                $0.insulinOnBoard = InsulinValue(startDate: $0.date, value: zahl)
                $0.predictedGlucose = self.punkte($0.date, [zahl])
                $0.automaticDoseRecommendation = AutomaticDoseRecommendation(basalAdjustment: TempBasalRecommendation(unitsPerHour: zahl, duration: 1800))
            })?.zeile)
            XCTAssertNotNil(Durchgangszeile(zeile), zeile)
        }
    }

    // MARK: Abholen

    func testFuenfzigDavonDreiMitFehler() async {
        let m = mitschrift()
        await starte(m)
        var alle = reihe(50)
        for stelle in [7, 8, 31] {
            alle[stelle].appendErrors([.missingDataError(.glucose), .missingDataError(.glucose)])
        }
        for eine in alle {
            // Dazwischen zeichnet Loop auch anderes auf, das gehoert nicht hierher
            await durchgang(m, eine, StoredDosingDecision(date: eine.date, reason: "getLoopState"), StoredDosingDecision(date: eine.date, reason: "normalBolus"))
        }
        pruefe(alle)
        XCTAssertEqual(meldungen.alle, [])
    }

    func testNurNachLoopFinished() async {
        let m = mitschrift()
        await starte(m)
        await lege(reihe(1))
        for art in [LoopDataManager.LoopUpdateContext.insulin, .carbs, .glucose, .preferences] {
            melde(art)
        }
        zentrale.post(name: .LoopDataUpdated, object: nil)
        await fertig(m)
        XCTAssertEqual(zeilen, [])
        melde()
        await fertig(m)
        pruefe(reihe(1))
    }

    /// Beim App-Start kommt nach, was gespeichert wurde, kurz bevor iOS die App beendet hat. Auch mehr als 20 auf einmal.
    func testAppStartHoltNach() async {
        let alle = reihe(130), quelle = Zaehlquelle(speicher)
        await lege(Array(alle.prefix(65)))
        await starte(mitschrift(aus: quelle))
        pruefe(Array(alle.prefix(65)))
        await lege(Array(alle.dropFirst(65)))
        await starte(mitschrift(aus: quelle))
        pruefe(alle)
        XCTAssertEqual(quelle.groesste, 20)
        XCTAssertEqual(quelle.abNull, 1, "beim zweiten Mal nur, was neu ist")
    }

    func testZweiInEinerSekunde() async {
        let erster = gerechnet(um("2027-02-03T12:25:06.318+01:00"))
        let zweiter = gerechnet(um("2027-02-03T12:25:06.319+01:00")), dritter = gerechnet(um("2027-02-03T12:25:06.990+01:00"))
        let m = mitschrift()
        await starte(m)
        await lege([erster, zweiter, dritter])
        melde()
        melde()
        await fertig(m)
        pruefe([erster, zweiter, dritter])
    }

    // MARK: Zeiten

    /// Ende Oktober gibt es 02:30 zweimal, Ende Maerz gar nicht. Der Tag beginnt um Mitternacht dort, wo das iPhone war.
    func testZeitumstellung() async throws {
        let m = mitschrift()
        await starte(m)
        for (nacht, stunden) in [("2027-03-27T22:00:00.250+00:00", 26), ("2027-10-30T21:00:00.250+00:00", 28)] {
            let ab = um(nacht)
            await durchgangAlle(m, (0..<(stunden * 12)).map { gerechnet(ab.addingTimeInterval(Double($0) * 300)) })
        }
        let je = Dictionary(grouping: zeilen) { String($0.dropFirst(2).prefix(10)) }
        XCTAssertEqual(je.mapValues(\.count), ["2027-03-27": 12, "2027-03-28": 23 * 12, "2027-03-29": 24, "2027-10-30": 12, "2027-10-31": 25 * 12, "2027-11-01": 24])
        for (tag, soll) in je {
            XCTAssertEqual(try String(contentsOf: datei(tag), encoding: .utf8), soll.map { $0 + "\n" }.joined(), tag)
        }
        XCTAssertEqual(zeilen.filter { $0.contains("[\"2027-10-31T02:30:00.250+0") }.count, 2)
        XCTAssertEqual(zeilen.filter { $0.contains("[\"2027-03-28T02:") }.count, 0)
        XCTAssertEqual(Durchgangszeile.liste(zeilen, ab: Zeitpunkt(text: "2027-01-01T00:00:00.000+01:00")!).count, 54 * 12)
    }

    private func durchgangAlle(_ m: MitschriftDurchgang, _ alle: [StoredDosingDecision]) async {
        await lege(alle)
        melde()
        await fertig(m)
    }

    /// Auf Reisen gilt die Zeitzone aus Loops Aufzeichnung, nicht die beim Abholen. Sonst staende derselbe zweimal da.
    func testNochmalGeholtInAndererZeitzone() async {
        let davor = NSTimeZone.default
        defer { NSTimeZone.default = davor }
        let lissabon = TimeZone(identifier: "Europe/Lisbon")!
        let alle = [gerechnet(um("2027-02-03T23:58:00.000+01:00")), gerechnet(um("2027-02-04T00:03:00.000+01:00"), lissabon), gerechnet(um("2027-02-04T01:08:00.000+01:00"), lissabon)]
        await lege(alle)
        for jetzt in ["Europe/Zurich", "Asia/Tokyo", "America/St_Johns"] {
            NSTimeZone.default = TimeZone(identifier: jetzt)!
            merker.removePersistentDomain(forName: einstellungen)
            await starte(mitschrift())
            pruefe(alle)
        }
        XCTAssertEqual(zeilen.map { $0.dropFirst(2).prefix(29) }, ["2027-02-03T23:58:00.000+01:00", "2027-02-03T23:03:00.000+00:00", "2027-02-04T00:08:00.000+00:00"])
        XCTAssertEqual(meldungen.alle, [], "ein fehlender Merker ist keine neue Datenbank")
    }

    // MARK: Was schiefgeht

    /// Die App stirbt mitten im Schreiben, an jeder Stelle einmal: Der Merker ist noch alt, die letzte Zeile halb da.
    func testHalbeZeile() async throws {
        let alle = reihe(3)
        let laenge = try XCTUnwrap(Durchgang(alle[1])).zeile.utf8.count + 1
        for bis in 0...laenge {
            try? FileManager.default.removeItem(at: ordner)
            merker.removePersistentDomain(forName: einstellungen)
            speicher = neuerSpeicher()
            await lege([alle[0]])
            await starte(mitschrift())
            await lege([alle[1]])
            let halb = Data((Durchgang(alle[1])!.zeile + "\n").utf8.prefix(bis))
            let griff = try FileHandle(forWritingTo: datei("2027-02-03"))
            try griff.seekToEnd()
            try griff.write(contentsOf: halb)
            try griff.close()

            let m = mitschrift()
            await starte(m)
            await durchgang(m, alle[2])
            let gelesen = zeilen.compactMap(Durchgangszeile.init)
            XCTAssertEqual(gelesen.map(\.zeit), alle.map { Zeitpunkt(datum: $0.date, zone: zuerich)! }, "nach \(bis) Byte")
            XCTAssertEqual(zeilen.count, (1..<(laenge - 1)).contains(bis) ? 4 : 3, "nach \(bis) Byte")
        }
    }

    /// Schreibt nur die Haelfte und meldet dann „voll“, solange `voll` gilt.
    private final class VolleAblage: Durchgangsablage, @unchecked Sendable {
        let echte: MitschriftAblage
        var voll: Bool
        var gesperrt = false
        var versuche = 0

        init(_ echte: MitschriftAblage, voll: Bool = true) {
            self.echte = echte
            self.voll = voll
        }

        func zeilen(am tag: Tag) -> [String]? {
            gesperrt ? nil : echte.zeilen(am: tag)
        }

        func haengeAn(_ zeilen: [String], am tag: Tag) -> Plattenfehler? {
            versuche += 1
            guard voll else {
                return echte.haengeAn(zeilen, am: tag)
            }
            _ = echte.haengeAn(Array(zeilen.prefix(zeilen.count / 2)), am: tag)
            return Plattenfehler(art: .voll, nummer: 28)
        }
    }

    func testVollePlatte() async {
        let volle = VolleAblage(ablage), m = mitschrift(volle), alle = reihe(45)
        await starte(m)
        for eine in alle.prefix(44) {
            await durchgang(m, eine)
        }
        XCTAssertEqual(volle.versuche, 44, "jeder Durchgang versucht es genau einmal")
        volle.voll = false
        await durchgang(m, alle[44])
        XCTAssertEqual(zeilen.count, 45, "nichts fehlt, nichts steht doppelt da")
        XCTAssertEqual(Set(zeilen), Set(alle.map { Durchgang($0)!.zeile }))
        XCTAssertEqual(meldungen.alle, [], "nirgends zu sehen")
    }

    /// Gesperrt ist nicht weg: nichts schreiben, nichts umbenennen, nicht von vorn anfangen, spaeter nachholen.
    func testGesperrt() async {
        let alle = reihe(9), quelle = Zaehlquelle(speicher), dateien = VolleAblage(ablage, voll: false)
        await lege(Array(alle.prefix(3)))
        await starte(mitschrift(dateien, aus: quelle))
        dateien.gesperrt = true
        let m = mitschrift(dateien, aus: quelle)
        await starte(m)
        for eine in alle[3..<8] {
            await durchgang(m, eine)
        }
        XCTAssertEqual(dateien.versuche, 1)
        dateien.gesperrt = false
        pruefe(Array(alle.prefix(3)))
        await durchgang(m, alle[8])
        pruefe(alle)
        XCTAssertEqual(quelle.abNull, 1)
        XCTAssertEqual(meldungen.alle, [])
    }

    /// Eine wirklich volle Platte: `pruefung/volle_platte.sh` legt in Ubuntu eine mit 64 KB an.
    func testWirklichVoll() async throws {
        guard let klein = ProcessInfo.processInfo.environment["LOOP_VOLLE_PLATTE"] else {
            throw XCTSkip("nur mit LOOP_VOLLE_PLATTE")
        }
        let hier = URL(fileURLWithPath: klein), stopfen = hier.appendingPathComponent("stopfen")
        let m = mitschrift(MitschriftAblage(ordner: hier) { [meldungen] in meldungen.merke($0) })
        await starte(m)
        let alle = reihe(120)
        for eine in alle.prefix(20) {
            await durchgang(m, eine)
        }
        // Bis auf ein paar Byte vollschreiben, dann passt mitten in einer Zeile nichts mehr hinein
        let griff = open(stopfen.path, O_WRONLY | O_CREAT, 0o600)
        while write(griff, [UInt8](repeating: 1, count: 512), 512) > 0 {}
        close(griff)
        for eine in alle.dropFirst(20).prefix(90) {
            await durchgang(m, eine)
        }
        let mitten = Tagesdateien(ordner: hier).alle().zeilen
        XCTAssertLessThan(mitten.compactMap(Durchgangszeile.init).count, 110, "die Platte war gar nicht voll")
        try FileManager.default.removeItem(at: stopfen)
        for eine in alle.dropFirst(110) {
            await durchgang(m, eine)
        }
        let danach = Tagesdateien(ordner: hier).alle().zeilen
        XCTAssertEqual(danach.compactMap(Durchgangszeile.init).map(\.text).sorted(), alle.map { Durchgangszeile(Durchgang($0)!.zeile)!.text }.sorted())
        XCTAssertEqual(danach.count - 120, 1, "eine halbe Zeile bleibt stehen")
        XCTAssertEqual(meldungen.alle, [])
    }

    /// Loops Datenbank ist neu, ihre Nummern beginnen bei 1. Mit der gemerkten kaeme nie mehr etwas.
    func testDatenbankNeu() async {
        let alte = reihe(30), neue = reihe(6, ab: "2027-02-04T08:00:00.000+01:00")
        await lege(alte)
        await starte(mitschrift())
        for runde in 1...2 {
            speicher = neuerSpeicher()
            let m = mitschrift()
            await starte(m)
            for eine in neue.dropFirst((runde - 1) * 3).prefix(3) {
                await durchgang(m, eine)
            }
            pruefe(alte + neue.prefix(runde * 3))
            XCTAssertEqual(meldungen.alle, Array(repeating: "Loops Datenbank neu angefangen", count: runde), "genau einmal je Neuanfang")
        }
        await starte(mitschrift())
        pruefe(alte + neue)
        XCTAssertEqual(meldungen.alle.count, 2)
    }

    /// Kann Loop selbst nichts mehr speichern, ist das keine neue Datenbank. Und die App sieht nur einmal ganz von vorn nach.
    func testLoopSpeichertNichts() async {
        let zaehler = Zaehlquelle(speicher)
        await lege(reihe(30))
        let m = mitschrift(aus: zaehler)
        await starte(m)
        zaehler.abNull = 0
        for _ in 0..<12 {
            await durchgang(m)
        }
        XCTAssertEqual(zaehler.abNull, 1)
        pruefe(reihe(30))
        XCTAssertEqual(meldungen.alle, [])
    }

    private func beschaedige(_ tag: String, _ wie: (URL) throws -> Void) async throws {
        let alle = reihe(30, ab: "2027-02-03T23:00:00.000+01:00")
        await lege(alle)
        await starte(mitschrift())
        try wie(datei(tag))
        let m = mitschrift()
        await starte(m)
        XCTAssertEqual(Set(zeilen.compactMap(Durchgangszeile.init).map(\.text)), Set(alle.map { Durchgangszeile(Durchgang($0)!.zeile)!.text }))
        XCTAssertEqual(Tagesdateien(ordner: ordner).alle().unlesbar, [])
        // Danach ist wieder Ruhe
        let vorher = zeilen
        await starte(mitschrift())
        XCTAssertEqual(zeilen, vorher)
    }

    func testTagesdateiFehlt() async throws {
        try await beschaedige("2027-02-03") { try FileManager.default.removeItem(at: $0) }
        XCTAssertEqual(meldungen.alle, [])
    }

    func testAlleTagesdateienFehlen() async throws {
        try await beschaedige("2027-02-03") { try FileManager.default.removeItem(at: $0.deletingLastPathComponent()) }
        XCTAssertEqual(meldungen.alle, [])
    }

    func testTagesdateiVollerUnsinn() async throws {
        try await beschaedige("2027-02-04") { try Data((0..<4000).map { UInt8($0 % 251) }).write(to: $0) }
    }

    /// Laesst sich eine nicht lesen, wird sie umbenannt, nie geloescht, und der Tag kommt noch einmal.
    func testTagesdateiUnlesbar() async throws {
        try await beschaedige("2027-02-04") {
            try FileManager.default.removeItem(at: $0)
            try FileManager.default.createDirectory(at: $0, withIntermediateDirectories: false)
        }
        let da = try FileManager.default.contentsOfDirectory(atPath: datei("x").deletingLastPathComponent().path).sorted()
        XCTAssertEqual(da.count, 3)
        XCTAssertTrue(da.contains { $0.hasPrefix("2027-02-04-kaputt-") }, "\(da)")
        XCTAssertEqual(meldungen.alle, ["Durchgänge vom 2027-02-04 waren unlesbar, die Datei liegt daneben"])
    }

    func testMerkerMitFalschemTyp() async {
        let alle = reihe(3)
        await lege(alle)
        await starte(mitschrift())
        for name in merker.dictionaryRepresentation().keys where name.hasPrefix("mitlauf.") {
            merker.set("Unsinn", forKey: name)
        }
        await starte(mitschrift())
        pruefe(alle)
        XCTAssertEqual(meldungen.alle, [])
    }

    /// Jede Abfrage nimmt hoechstens 20, denn Loops Datenbank hat nur einen Zugang fuer alle.
    private final class Zaehlquelle: Durchgangsquelle, @unchecked Sendable {
        let echte: DosingDecisionStore
        var abNull = 0
        var groesste = 0
        var scheitertNoch = 0

        init(_ echte: DosingDecisionStore) {
            self.echte = echte
        }

        func executeDosingDecisionQuery(
            fromQueryAnchor anker: DosingDecisionStore.QueryAnchor?, limit: Int, completion: @escaping (DosingDecisionStore.DosingDecisionQueryResult) -> Void
        ) {
            abNull += (anker ?? DosingDecisionStore.QueryAnchor()) == DosingDecisionStore.QueryAnchor() ? 1 : 0
            groesste = max(groesste, limit)
            guard scheitertNoch == 0 else {
                scheitertNoch -= 1
                completion(.failure(CocoaError(.fileReadUnknown)))
                return
            }
            echte.executeDosingDecisionQuery(fromQueryAnchor: anker, limit: limit, completion: completion)
        }
    }

    /// Scheitert die Abfrage, auch mitten beim Nachholen, kommt alles beim naechsten Durchgang.
    func testAbfrageScheitert() async {
        let quelle = Zaehlquelle(speicher), m = mitschrift(aus: quelle), alle = reihe(50)
        await lege(Array(alle.prefix(48)))
        quelle.scheitertNoch = 1
        await starte(m)
        XCTAssertEqual(zeilen, [])
        await durchgang(m, alle[48])
        pruefe(Array(alle.prefix(49)))
        quelle.scheitertNoch = 1
        await durchgang(m, alle[49])
        await durchgang(m)
        pruefe(alle)
        XCTAssertEqual(meldungen.alle, [])
    }

    // MARK: Loop merkt nichts davon

    /// Loop mit einer Stunde Zucker. Seine Aufzeichnungen liegen wie in der App in derselben Datenbank wie alles andere.
    private func loop() async throws -> Probewelt {
        let jetzt = Date(), datenbank = Probewelt.neueDatenbank()
        speicher = DosingDecisionStore(store: datenbank, expireAfter: 7 * 86_400)
        let w = Probewelt(Protokoll.probe(jetzt: jetzt), cache: datenbank, aufzeichnung: speicher)
        try await w.gib((0..<60).reversed().map { (jetzt.addingTimeInterval(-60 - Double($0) * 300), 130 + Double($0)) })
        try w.setzeWerte()
        await w.gleicheAb()
        return w
    }

    /// Bleibt haengen, bis der Test sie loslaesst.
    private final class HaengendeAblage: Durchgangsablage, @unchecked Sendable {
        private let echte: MitschriftAblage
        private let schranke = DispatchSemaphore(value: 0)
        let betreten = Merkliste()

        init(_ echte: MitschriftAblage) {
            self.echte = echte
        }

        func zeilen(am tag: Tag) -> [String]? {
            betreten.merke(tag.text)
            schranke.wait()
            schranke.signal()
            return echte.zeilen(am: tag)
        }

        func haengeAn(_ zeilen: [String], am tag: Tag) -> Plattenfehler? {
            echte.haengeAn(zeilen, am: tag)
        }

        func lassLos() {
            schranke.signal()
        }
    }

    /// Ohne Stoppuhr, damit eine langsame Maschine nichts verfaelscht: Das Schreiben haengt fest. Wartete Loop darauf, kaeme
    /// sein zweiter Durchgang nie zu Ende.
    func testBremstLoopNie() async throws {
        let w = try await loop(), ablage = HaengendeAblage(ablage), m = mitschrift(ablage, hoert: .default)
        m.beginne()
        defer { ablage.lassLos() }
        for nummer in 1...5 {
            let ende = Merkliste()
            Task {
                await w.durchgang()
                ende.merke("fertig")
            }
            let ging = await warte { !ende.alle.isEmpty }
            guard ging else {
                XCTFail("Loop wartet bei Durchgang \(nummer) auf das Mitschreiben")
                return
            }
        }
        let haengt = await warte { !ablage.betreten.alle.isEmpty }
        XCTAssertTrue(haengt, "das Schreiben hing gar nicht")
        XCTAssertEqual(zeilen, [])
        ablage.lassLos()
        await fertig(m)
        XCTAssertEqual(zeilen.count, 5, "danach steht alles da")
    }

    /// Alle Speicher von Loop teilen sich einen Zugang zur Datenbank. Holen wir gerade eine ganze Woche nach, der laengste Fall,
    /// darf Loop daneben kaum laenger rechnen. Abwechselnd gemessen, sonst zaehlt mit, was sich in der App ansammelt.
    func testNachholenBremstLoopKaum() async throws {
        let w = try await loop(), jetzt = Date()
        _ = await withCheckedContinuation { weiter in
            speicher.addStoredDosingDecisions(dosingDecisions: (1...2000).map { gerechnet(jetzt.addingTimeInterval(-Double($0) * 300)) }) { weiter.resume(returning: $0) }
        }
        await starte(mitschrift())
        var allein: [TimeInterval] = [], daneben: [TimeInterval] = []
        for _ in 0..<7 {
            allein.append(await w.rechenzeit())
            merker.removePersistentDomain(forName: einstellungen)
            let m = mitschrift()
            m.beginne()
            daneben.append(await w.rechenzeit())
            await fertig(m)
        }
        print("Loop rechnet allein \(allein.sorted()), neben dem Nachholen \(daneben.sorted())")
        XCTAssertLessThan(daneben.sorted()[3], allein.sorted()[3] + 0.25, "allein \(allein), daneben \(daneben)")
    }

    // MARK: Loop selbst

    /// Loop rechnet wirklich, mit echten Speichern. Jede Zahl in der Zeile ist die aus seiner Aufzeichnung.
    func testLoopsEigeneDurchgaenge() async throws {
        let jetzt = Date()
        var p = Protokoll.probe(jetzt: jetzt)
        p.trageEin(vor(70, jetzt), dosis: 4, gramm: 45)
        let w = Probewelt(p, aufzeichnung: speicher), m = mitschrift(hoert: .default)
        await starte(m)
        try w.setzeWerte()
        await w.gleicheAb()
        try await durchgang(w, m, bis: 1)
        XCTAssertTrue(zeilen[0].hasSuffix(",null,\"missingDataError:glucose\",null,null,null,null,null,null,null]"), zeilen[0])

        try await w.gib((0..<30).reversed().map { (jetzt.addingTimeInterval(-60 - Double($0) * 300), 180 - Double($0)) })
        try await durchgang(w, m, bis: 2)
        // Gleich danach zeichnet Loop fuer seine Dienste noch etwas auf (LoopDataManager.swift:954), das zaehlt nicht.
        let alles = await withCheckedContinuation { weiter in
            speicher.executeDosingDecisionQuery(fromQueryAnchor: nil, limit: 100) { weiter.resume(returning: $0) }
        }
        guard case .success(_, let aufzeichnungen) = alles, let eine = aufzeichnungen.last(where: { $0.reason == "loop" }) else {
            XCTFail("nichts aufgezeichnet")
            return
        }
        let werte = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(zeilen[1].utf8)) as? [Any])
        XCTAssertEqual(werte.count, 10)
        XCTAssertEqual(werte[1] as? String, Zeitpunkt(datum: jetzt.addingTimeInterval(-60), zone: .current)?.text)
        XCTAssertTrue(werte[2] is NSNull, zeilen[1])
        let vorhersage = try XCTUnwrap(eine.predictedGlucose).map { $0.quantity.doubleValue(for: .milligramsPerDeciliter) }
        XCTAssertEqual(try XCTUnwrap(werte[5] as? Double), try XCTUnwrap(vorhersage.last), accuracy: 0.0501)
        XCTAssertEqual(try XCTUnwrap(werte[6] as? Double), try XCTUnwrap(vorhersage.min()), accuracy: 0.0501)
        XCTAssertEqual(try XCTUnwrap(werte[7] as? Double), try XCTUnwrap(eine.insulinOnBoard).value, accuracy: 0.000501)
        XCTAssertGreaterThan(try XCTUnwrap(werte[7] as? Double), 1)
        XCTAssertGreaterThan(try XCTUnwrap(werte[8] as? Double), 1)
        XCTAssertEqual(werte[9] as? Int, 24)
    }

    // MARK: Drei Monate

    /// 90 Tage, jeden Tag 288 Durchgaenge, und Loop loescht nach 7 Tagen. Zweimal am Tag startet die App neu.
    func testNeunzigTage() async throws {
        let zaehler = Zaehlquelle(speicher), ab = um("2027-02-01T00:02:00.500+01:00")
        for tag in 0..<90 {
            for haelfte in 0..<2 {
                let beginn = ab.addingTimeInterval(Double(tag) * 86_400 + Double(haelfte) * 43_200)
                // In einem Zug, denn einzeln raeumt Loop jedes Mal auf, und das dauert mit der nachgemachten Datenbank ewig
                _ = await withCheckedContinuation { weiter in
                    speicher.addStoredDosingDecisions(dosingDecisions: (0..<144).map { gerechnet(beginn.addingTimeInterval(Double($0) * 300)) }) { weiter.resume(returning: $0) }
                }
                await starte(mitschrift(aus: zaehler))
            }
            await withCheckedContinuation { weiter in
                speicher.purgeDosingDecisions(before: ab.addingTimeInterval(Double(tag - 6) * 86_400)) { _ in weiter.resume() }
            }
        }
        XCTAssertEqual(zaehler.groesste, 20)
        XCTAssertEqual(zaehler.abNull, 1, "nur beim allerersten Mal von vorn")
        let beginn = Date(), alle = Tagesdateien(ordner: ordner).alle()
        XCTAssertEqual(alle.unlesbar, [])
        XCTAssertEqual(alle.zeilen.count, 90 * 288)
        XCTAssertEqual(Set(alle.zeilen).count, 90 * 288)
        XCTAssertEqual(Durchgangszeile.liste(alle.zeilen, ab: Zeitpunkt(text: "2027-01-01T00:00:00.000+01:00")!).count, 90 * 288)
        XCTAssertLessThan(Date().timeIntervalSince(beginn), 60)
        let tage = try FileManager.default.contentsOfDirectory(at: datei("x").deletingLastPathComponent(), includingPropertiesForKeys: [.fileSizeKey])
        XCTAssertEqual(tage.count, 91, "die Zeitumstellung schiebt die letzte Stunde in den naechsten Tag")
        let bytes = try tage.reduce(0) { $0 + (try $1.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) }
        XCTAssertLessThan(bytes, 90 * 288 * 110, "\(bytes)")
        XCTAssertEqual(meldungen.alle, [])
    }

    // MARK: Fuer den PC

    /// Zufaellige Durchgaenge durch Loops Speicher, unsere Tagesdateien und den Kern bis in die Datendatei. Daneben Loops rohe Zahlen,
    /// `pruefung/durchgaenge_vergleichen.py` liest beides mit dem echten PC-Programm.
    func testFuerDenPC() async throws {
        let umgebung = ProcessInfo.processInfo.environment
        guard let ziel = umgebung["LOOP_DURCHGAENGE"] else {
            throw XCTSkip("nur mit LOOP_DURCHGAENGE")
        }
        var zufall = Saatzufall(UInt64(umgebung["LOOP_SAAT"] ?? "1") ?? 1)
        // Ueber beide Zeitumstellungen, unterwegs auch in anderen Zeitzonen
        let schluss = um(Bool.random(using: &zufall) ? "2027-03-29T18:00:00.000+02:00" : "2027-11-01T18:00:00.000+01:00")
        let zonen = ["Europe/Zurich", "Europe/Zurich", "Europe/Lisbon", "America/St_Johns", "Asia/Kathmandu"].map { TimeZone(identifier: $0)! }
        var hier = zonen[0], alle: [StoredDosingDecision] = [], sensor: [Date] = []
        for nummer in 0..<860 {
            let zeit = schluss.addingTimeInterval(Double(nummer - 860) * 300 + Double.random(in: 0..<20, using: &zufall))
            sensor.append(zeit.addingTimeInterval(-Double.random(in: 1..<9, using: &zufall)))
            hier = Int.random(in: 0..<60, using: &zufall) == 0 ? zonen.randomElement(using: &zufall)! : hier
            alle.append(zufaelliger(zeit, hier, Array(sensor.suffix(Int.random(in: 0...24, using: &zufall))), &zufall))
        }
        let m = mitschrift()
        await starte(m)
        for eine in alle {
            await durchgang(m, eine)
        }

        var p = Protokoll.probe(jetzt: schluss)
        p.testBeginn = zeitpunkt(schluss.addingTimeInterval(-4 * 86_400))
        let angaben = Dateiangaben(
            app: Dateiangaben.App(fassung: "Testfassung", loopVersion: "3.14.15", bau: "17", iphone: "iPhone17,3", ios: "27.1"),
            sensorwerte: sensor.map { Sensorwert(zeit: $0, art: .zahl(120)) }, durchgaenge: zeilen, startprotokoll: []
        )
        let dateien = try XCTUnwrap(Festgehalten(protokoll: p, sendestand: Sendestand(p), zuletzt: nil).dateien(angaben, erstellt: zeitpunkt(schluss)))
        try dateien[0].inhalt.write(to: URL(fileURLWithPath: ziel + "/datei.json"))
        try JSONSerialization.data(withJSONObject: alle.map(roh)).write(to: URL(fileURLWithPath: ziel + "/roh.json"))
    }

    private func zufaelliger(_ zeit: Date, _ inZone: TimeZone, _ sensor: [Date], _ zufall: inout Saatzufall) -> StoredDosingDecision {
        var d = StoredDosingDecision(date: zeit, controllerTimeZone: inZone, reason: "loop")
        d.historicalGlucose = sensor.map { HistoricalGlucoseValue(startDate: $0, quantity: HKQuantity(unit: .milligramsPerDeciliter, doubleValue: 120)) }
        d.predictedGlucose = punkte(zeit, (0..<75).map { _ in Double.random(in: -300...600, using: &zufall) })
        d.insulinOnBoard = Int.random(in: 0..<9, using: &zufall) == 0 ? nil : InsulinValue(startDate: zeit, value: .random(in: -2...20, using: &zufall))
        d.carbsOnBoard = Int.random(in: 0..<9, using: &zufall) == 0 ? nil : CarbValue(startDate: zeit, value: [0, .random(in: 0...150, using: &zufall)].randomElement(using: &zufall)!)
        if Int.random(in: 0..<4, using: &zufall) > 0 {
            let rate = [0, .random(in: -9...9, using: &zufall), 0.45, 35].randomElement(using: &zufall)!
            d.automaticDoseRecommendation = AutomaticDoseRecommendation(basalAdjustment: TempBasalRecommendation(unitsPerHour: rate, duration: rate == 0 ? 0 : 1800))
        }
        switch Int.random(in: 0..<12, using: &zufall) {
        case 0:
            d.appendErrors([.glucoseTooOld(date: zeit), .glucoseTooOld(date: zeit)])
        case 1:
            d = StoredDosingDecision(date: zeit, controllerTimeZone: inZone, reason: "loop")
            d.appendErrors([.missingDataError(.glucose), .missingDataError(.glucose)])
        case 2:
            d.appendErrors([.configurationError(.maximumBolus), .missingDataError(.carbEffect), .configurationError(.maximumBolus)])
        case 3:
            d.appendWarning(.fetchDataWarning(.insulinOnBoard(error: CocoaError(.fileNoSuchFile))))
            d.appendWarning(.bolusInProgress)
        default:
            break
        }
        return d
    }

    /// Alles ungerundet, so wie es bei Loop steht. Auch die Zeit in Sekunden seit 2001, umgerechnet fehlte ihr die letzte Stelle.
    private func roh(_ d: StoredDosingDecision) -> [String: Any] {
        func oder(_ wert: Any?) -> Any {
            wert ?? NSNull()
        }
        return [
            "zeit": d.date.timeIntervalSinceReferenceDate, "abstand": d.controllerTimeZone.secondsFromGMT(for: d.date),
            "zucker": (d.historicalGlucose ?? []).map(\.startDate.timeIntervalSinceReferenceDate),
            "fehler": d.errors.map { [$0.id, $0.details?["detail"] ?? ""] }, "warnungen": d.warnings.map(\.id),
            "rate": oder(d.automaticDoseRecommendation?.basalAdjustment?.unitsPerHour), "sekunden": oder(d.automaticDoseRecommendation?.basalAdjustment?.duration),
            "vorhersage": (d.predictedGlucose ?? []).map { $0.quantity.doubleValue(for: .milligramsPerDeciliter) },
            "insulin": oder(d.insulinOnBoard?.value), "essen": oder(d.carbsOnBoard?.quantity.doubleValue(for: .gram())),
        ]
    }

    private struct Saatzufall: RandomNumberGenerator {
        var zustand: UInt64

        init(_ saat: UInt64) {
            zustand = saat
        }

        mutating func next() -> UInt64 {
            zustand &+= 0x9E37_79B9_7F4A_7C15
            var z = zustand
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}
