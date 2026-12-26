import Foundation
import XCTest
@testable import Kern

/// Uhr und Zeitzone eines gespielten iPhones.
final class Spieluhr: @unchecked Sendable {
    private let schloss = NSLock()
    private var datum: Date
    private var ort: TimeZone

    init(_ datum: Date, _ ort: TimeZone) {
        self.datum = datum
        self.ort = ort
    }

    var jetzt: Date {
        get { schloss.withLock { datum } }
        set { schloss.withLock { datum = newValue } }
    }

    var zone: TimeZone {
        get { schloss.withLock { ort } }
        set { schloss.withLock { ort = newValue } }
    }

    var text: String {
        Zeitpunkt(datum: jetzt, zone: zone)?.text ?? ""
    }

    /// Fristen laufen mit dieser Uhr mit, solange ein Test sie nicht einzeln verstellt.
    private var versatz: TimeInterval = 0

    /// Verstellt nur die sichtbare Uhr. Die Zeit seit dem Einschalten geht weiter wie zuvor.
    func verstelle(um sekunden: TimeInterval) {
        schloss.withLock {
            datum += sekunden
            versatz -= sekunden
        }
    }

    var uhr: Uhr {
        Uhr(jetzt: { self.jetzt }, zone: { self.zone }, laufzeit: {
            let laufzeit = self.schloss.withLock { self.datum.timeIntervalSince1970 + self.versatz }
            return .tausendstel(Int((laufzeit * 1000).rounded()))
        })
    }
}

final class Zettelkasten: @unchecked Sendable {
    private let schloss = NSLock()
    private var inhalt: [String] = []

    func rein(_ text: String) {
        schloss.withLock { inhalt.append(text) }
    }

    var alles: [String] {
        schloss.withLock { inhalt }
    }
}

final class BuchhalterTests: XCTestCase {

    private func spieluhr() throws -> Spieluhr {
        Spieluhr(try moment(2027, 2, 3, 11, 0), try testzone("Europe/Zurich"))
    }

    private func buchhalter(_ platte: MerkPlatte, _ uhr: Spieluhr, _ kasten: Zettelkasten = Zettelkasten()) -> Buchhalter {
        Buchhalter(platte: platte, uhr: uhr.uhr, handlungen: .fuerTests, melde: { kasten.rein($0) })
    }

    private func eingerichtet(_ platte: MerkPlatte, _ uhr: Spieluhr) throws -> Buchhalter {
        let buch = buchhalter(platte, uhr)
        let antwort = buch.nimm(auftragstext("test_einrichten", nummer: 1, jetzt: uhr.text, basis: 1, inhalt: "{}"))
        XCTAssertTrue(antwort.antwort.ok)
        return buch
    }

    private func dosis(_ id: Int, nummer: Int, basis: Int, uhr: Spieluhr, menge: Double = 4) -> Data {
        Self.dosis(id, nummer: nummer, basis: basis, uhr: uhr, menge: menge)
    }

    private static func dosis(_ id: Int, nummer: Int, basis: Int, uhr: Spieluhr, menge: Double = 4) -> Data {
        auftragstext(
            "test_dosis", nummer: nummer, jetzt: uhr.text, basis: basis,
            inhalt: "{\"id\":\"\(Beispiel.kennung(id).uuidString)\",\"zeit\":\"\(uhr.text)\",\"dosis\":\(menge)}", folge: nummer)
    }

    private func protokoll(_ zustand: Kernzustand, file: StaticString = #filePath, line: UInt = #line) throws -> Protokoll {
        guard case .bereit(let p) = zustand else {
            XCTFail("kein Protokoll", file: file, line: line)
            throw CocoaError(.fileReadUnknown)
        }
        return p
    }

    private func aufDerPlatte(_ platte: MerkPlatte) throws -> Protokoll {
        try Protokoll(daten: XCTUnwrap(platte.dateien["protokoll.json"]), format: 1)
    }

    // MARK: Start

    func testDieEchteUhr() throws {
        let lage = try XCTUnwrap(Uhr.iPhone.lage)
        XCTAssertLessThan(abs(lage.jetzt.datum.timeIntervalSinceNow), 5)
        XCTAssertEqual(lage.zone, TimeZone.current)
        XCTAssertEqual(lage.jetzt.abstand.sekunden, TimeZone.current.secondsFromGMT(for: lage.jetzt.datum))
    }

    func testErsterStartSchreibtNochNichts() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = buchhalter(platte, uhr)
        let p = try protokoll(buch.zustand)
        XCTAssertEqual(p.stand, 1)
        XCTAssertEqual(p.einrichtung?.schritt, 1)
        XCTAssertEqual(p.zeitzonen.staende.map(\.zone), ["Europe/Zurich"])
        XCTAssertEqual(platte.dateien.count, 0)
    }

    func testBuchenUndNeuStarten() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        let antwort = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        XCTAssertEqual(antwort.antwort, Antwort(
            nummer: Beispiel.kennung(2), auftrag: "test_dosis", ok: true, schonGebucht: false, geschrieben: true, grund: nil, was: nil,
            id: Beispiel.kennung(11)))
        let p = try protokoll(antwort.zustand)
        XCTAssertEqual(p.stand, 3)
        XCTAssertEqual(try aufDerPlatte(platte), p, "was gilt, steht genau so auf der Platte")

        // Nach dem Neustart: derselbe Auftrag, dieselbe Antwort, nichts doppelt.
        uhr.jetzt += 7 * 3600
        let danach = buchhalter(platte, uhr)
        let schreibend = platte.schreibende
        var nochmal = danach.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        XCTAssertFalse(nochmal.antwort.ok, "die Zeit im Inhalt ist eine andere, also ein anderer Inhalt")
        uhr.jetzt -= 7 * 3600
        nochmal = danach.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        XCTAssertEqual(nochmal.antwort, Antwort(
            nummer: Beispiel.kennung(2), auftrag: "test_dosis", ok: true, schonGebucht: true, geschrieben: false, grund: nil, was: nil,
            id: Beispiel.kennung(11)))
        let anders = danach.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr, menge: 5))
        XCTAssertEqual(anders.antwort, Antwort(
            nummer: Beispiel.kennung(2), auftrag: "test_dosis", ok: false, schonGebucht: false, geschrieben: false,
            grund: .nummerVergeben, was: Beispiel.kennung(11).uuidString, id: nil))
        XCTAssertEqual(try protokoll(danach.zustand).eintraege.count, 1)
        XCTAssertEqual(platte.schreibende, schreibend + 0, "keine dieser Antworten schreibt")
    }

    func testBeimStartRechnetNiemandMehr() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        _ = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.first?.jetzt.vergleich, .rechnet)
        let danach = buchhalter(platte, uhr)
        XCTAssertEqual(try protokoll(danach.zustand).eintraege.first?.jetzt.vergleich, .keiner)
        XCTAssertEqual(try protokoll(danach.zustand).eintraege.first?.jetzt.ohneVergleich, .unklar)
        XCTAssertEqual(try aufDerPlatte(platte), try protokoll(danach.zustand))
        XCTAssertEqual(try aufDerPlatte(platte).stand, 4)
        // Geht das Schreiben beim Start nicht, nimmt es der naechste Auftrag mit. Gezeigt wird bis dahin schon `keiner`.
        _ = danach.nimm(dosis(12, nummer: 3, basis: 4, uhr: uhr))
        platte.stoere(bei: 6, mit: .scheitertVorher)
        let nochmal = buchhalter(platte, uhr)
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.last?.jetzt.vergleich, .rechnet, "die Stoerung hat getroffen")
        let p = try protokoll(nochmal.zustand)
        XCTAssertEqual(p, try aufDerPlatte(platte), "es gilt nur, was auf der Platte steht")
        XCTAssertEqual(p.ohneHaengende([]).eintraege.last?.jetzt.vergleich, .keiner)
        platte.ohneStoerung()
        XCTAssertTrue(nochmal.nimm(dosis(13, nummer: 4, basis: p.stand, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.map(\.jetzt.vergleich), [.keiner, .keiner, .rechnet])
    }

    func testKaputteHauptdatei() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        _ = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        _ = buch.nimm(dosis(12, nummer: 3, basis: 3, uhr: uhr))
        platte.lege("protokoll.json", Data("kaputt".utf8))
        uhr.jetzt += 60
        let kasten = Zettelkasten()
        let danach = buchhalter(platte, uhr, kasten)
        let p = try protokoll(danach.zustand)
        XCTAssertEqual(p.eintraege.map(\.jetzt.id), [Beispiel.kennung(11)], "nur die letzte Aenderung fehlt")
        XCTAssertEqual(p.merker.aenderungFehlt?.text, uhr.text)
        XCTAssertEqual(p.stand, 104, "nie zwei verschiedene Inhalte mit derselben Nummer: 3 plus 100, dann geschrieben")
        XCTAssertEqual(try aufDerPlatte(platte), p, "sofort steht wieder eine lesbare neueste Datei da")
        XCTAssertTrue(platte.enthaelt(Data("kaputt".utf8)))
        XCTAssertEqual(kasten.alles.count, 1)
        XCTAssertTrue(kasten.alles.first?.contains("protokoll.json") ?? false)
        XCTAssertTrue(kasten.alles.first?.contains("-kaputt-") ?? false, "\(kasten.alles)")
        // Der verlorene Auftrag kommt noch einmal: Er zaehlt, denn er fehlt ja.
        uhr.jetzt -= 60
        XCTAssertTrue(danach.nimm(dosis(12, nummer: 3, basis: p.stand, uhr: uhr)).antwort.geschrieben)
        XCTAssertNotNil(try aufDerPlatte(platte).merker.aenderungFehlt, "der Satz bleibt bis Verstanden")
    }

    func testKaputteHauptdateiUndDasSchreibenGehtNicht() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        _ = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        platte.lege("protokoll.json", Data("kaputt".utf8))
        // Vier Mal lesen, einmal umbenennen, die Hauptdatei ansehen, dann schreiben.
        platte.stoere(bei: 7, mit: .scheitertVorher)
        let danach = buchhalter(platte, uhr)
        XCTAssertNil(platte.dateien["protokoll.json"], "die Stoerung hat getroffen")
        let p = try protokoll(danach.zustand)
        XCTAssertEqual(p.stand, 102)
        XCTAssertNotNil(p.merker.aenderungFehlt)
        XCTAssertTrue(danach.nimm(dosis(11, nummer: 2, basis: p.stand, uhr: uhr)).antwort.geschrieben)
        XCTAssertEqual(try aufDerPlatte(platte).stand, 103)
        XCTAssertNotNil(try aufDerPlatte(platte).merker.aenderungFehlt)
    }

    func testKaputteHauptdateiInDerEinrichtung() throws {
        let uhr = try spieluhr()
        let platte = MerkPlatte()
        let zeitzonen = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: uhr.zone, jetzt: uhr.jetzt))
        platte.lege("protokoll-1.json", try Protokoll.leer(jetzt: zeit(uhr.text), zeitzonen: zeitzonen).daten())
        platte.lege("protokoll.json", Data())
        let p = try protokoll(buchhalter(platte, uhr).zustand)
        XCTAssertEqual(p.stand, 102)
        XCTAssertEqual(try aufDerPlatte(platte), p)
        // Ohne Schaden schreibt der Start nichts, ausser einer neuen Zeitzone.
        let schreibend = platte.schreibende
        _ = buchhalter(platte, uhr)
        XCTAssertEqual(platte.schreibende, schreibend)
        uhr.zone = try testzone("Asia/Kolkata")
        _ = buchhalter(platte, uhr)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 2)
    }

    func testAlleVierKaputt() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        _ = try eingerichtet(platte, uhr)
        for name in ["protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json"] {
            platte.lege(name, Data("kaputt \(name)".utf8))
        }
        let vorher = platte.dateien
        let kasten = Zettelkasten()
        let buch = buchhalter(platte, uhr, kasten)
        XCTAssertEqual(buch.zustand, .unlesbar)
        let antwort = buch.nimm(dosis(11, nummer: 2, basis: 1, uhr: uhr))
        XCTAssertEqual(antwort.antwort.grund, .falschePhase)
        XCTAssertEqual(antwort.antwort.was, "unlesbar")
        XCTAssertEqual(antwort.zustand, .unlesbar)
        buch.pruefeZeitzone()
        XCTAssertEqual(platte.dateien, vorher, "keine Datei ist veraendert")
        XCTAssertEqual(kasten.alles.count, 4)
        XCTAssertEqual(buch.dateinamen, ["protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json"])
    }

    func testGesperrtWirdBeimNaechstenMalWiederVersucht() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let erstes = try eingerichtet(platte, uhr)
        _ = erstes.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        platte.gesperrt = ["protokoll.json"]
        let vorher = platte.dateien
        let buch = buchhalter(platte, uhr)
        XCTAssertEqual(buch.zustand, .unlesbar)
        XCTAssertEqual(buch.nimm(dosis(12, nummer: 3, basis: 3, uhr: uhr)).antwort.grund, .falschePhase)
        XCTAssertEqual(platte.dateien, vorher)
        platte.gesperrt = []
        let p = try protokoll(buch.zustand)
        XCTAssertEqual(p.eintraege.count, 1)
        XCTAssertNil(p.merker.aenderungFehlt)
        XCTAssertTrue(buch.nimm(dosis(12, nummer: 3, basis: p.stand, uhr: uhr)).antwort.ok)
    }

    func testUnmoeglicheUhr() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        _ = try eingerichtet(platte, uhr)
        let gut = uhr.jetzt
        uhr.jetzt = Date(timeIntervalSince1970: 1e12)
        let buch = buchhalter(platte, uhr)
        XCTAssertEqual(buch.zustand, .unlesbar)
        uhr.jetzt = gut
        XCTAssertEqual(try protokoll(buch.zustand).stand, 2)
        let auftrag = dosis(11, nummer: 2, basis: 2, uhr: uhr)
        uhr.jetzt = Date(timeIntervalSince1970: 1e12)
        let antwort = buch.nimm(auftrag)
        XCTAssertEqual(antwort.antwort.grund, .veraltet)
        XCTAssertEqual(antwort.antwort.was, "uhr")
    }

    // MARK: Speichern scheitert

    func testNichtGespeichertHeisstNichtGebucht() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let kasten = Zettelkasten()
        _ = try eingerichtet(platte, uhr)
        let buch = buchhalter(platte, uhr, kasten)
        platte.stoere(bei: 2, mit: .scheitertHalb)
        let antwort = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        XCTAssertEqual(antwort.antwort, Antwort(
            nummer: Beispiel.kennung(2), auftrag: "test_dosis", ok: false, schonGebucht: false, geschrieben: false, grund: .speichern,
            was: nil, id: nil))
        XCTAssertEqual(try protokoll(antwort.zustand).eintraege.count, 0)
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.count, 0)
        XCTAssertEqual(kasten.alles.count, 1, "eine Zeile fuers Startprotokoll")
        // „Nochmal speichern“ schickt genau denselben Auftrag.
        XCTAssertTrue(buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr)).antwort.geschrieben)
        XCTAssertTrue(buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr)).antwort.schonGebucht)
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.count, 1)
    }

    func testFremderStandAufDerPlatteGewinnt() throws {
        // Ein zweiter Buchhalter im selben Ordner: verboten, aber es darf nichts verloren gehen.
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let erster = try eingerichtet(platte, uhr)
        let zweiter = buchhalter(platte, uhr)
        XCTAssertTrue(zweiter.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr)).antwort.ok)
        let antwort = erster.nimm(dosis(12, nummer: 3, basis: 2, uhr: uhr))
        XCTAssertEqual(antwort.antwort.grund, .speichern)
        let p = try protokoll(antwort.zustand)
        XCTAssertEqual(p.eintraege.map(\.jetzt.id), [Beispiel.kennung(11)])
        XCTAssertGreaterThan(p.stand, 2)
        XCTAssertTrue(erster.nimm(dosis(12, nummer: 3, basis: p.stand, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.count, 2)
    }

    /// Mitten in einer Buchung geschieht etwas mit den Dateien, und der Schritt scheitert.
    /// Durchprobiert an jeder Stelle: Nichts Bestaetigtes geht verloren, danach geht es weiter.
    func testMittenDrinVerschwindetOderVerdirbtDieHauptdatei() throws {
        let vorlage = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(vorlage, uhr)
        for nummer in 2...5 {
            XCTAssertTrue(buch.nimm(dosis(10 + nummer, nummer: nummer, basis: nummer, uhr: uhr)).antwort.ok)
        }
        let start = try protokoll(buchhalter(vorlage, uhr).zustand)
        var ungewisse = 0
        let kaputt = Data("kaputt".utf8)
        for (betroffen, ersatz) in [(1, nil), (1, kaputt), (2, nil), (2, kaputt)] as [(Int, Data?)] {
            for schritt in 1...20 {
                let platte = MerkPlatte(vorlage.dateien)
                let kasten = Zettelkasten()
                let proband = buchhalter(platte, uhr, kasten)
                XCTAssertEqual(try protokoll(proband.zustand), start)
                let ziel = platte.schritte + schritt
                platte.stoere(bei: schritt, mit: .scheitertVorher)
                platte.beiSchritt = { [unowned platte] jetzt in
                    if jetzt == ziel {
                        for name in ["protokoll.json", "protokoll-1.json"].prefix(betroffen) {
                            platte.lege(name, ersatz)
                        }
                    }
                }
                _ = proband.nimm(dosis(50, nummer: 50, basis: start.stand, uhr: uhr))
                platte.beiSchritt = nil
                platte.ohneStoerung()
                ungewisse += kasten.alles.contains { $0.contains("ungewiss") } ? 1 : 0
                let danach = try protokoll(proband.zustand)
                let bestaetigte = danach.eintraege.filter { $0.jetzt.id != Beispiel.kennung(50) }
                XCTAssertEqual(bestaetigte, start.eintraege, "Schritt \(schritt)")
                XCTAssertNil(danach.merker.aenderungFehlt, "im Kopf ist noch alles da")
                XCTAssertLessThan(danach.stand, start.stand + 2, "kein Sprung, es ist derselbe Stand")
                XCTAssertTrue(proband.nimm(dosis(50, nummer: 50, basis: danach.stand, uhr: uhr)).antwort.ok, "Schritt \(schritt)")
                XCTAssertEqual(try aufDerPlatte(platte).eintraege.count, 5, "Schritt \(schritt)")
            }
        }
        XCTAssertGreaterThan(ungewisse, 0, "der heikle Fall kam gar nicht vor")
    }

    func testMittenDrinWirdAllesUnlesbar() throws {
        let uhr = try spieluhr()
        var unlesbare = 0
        for schritt in 1...20 {
            let platte = MerkPlatte()
            let buch = try eingerichtet(platte, uhr)
            XCTAssertTrue(buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr)).antwort.ok)
            let ziel = platte.schritte + schritt
            platte.stoere(bei: schritt, mit: .scheitertVorher)
            platte.beiSchritt = { [unowned platte] jetzt in
                if jetzt == ziel {
                    for name in ["protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json"] {
                        platte.lege(name, Data("kaputt".utf8))
                    }
                }
            }
            _ = buch.nimm(dosis(12, nummer: 3, basis: 3, uhr: uhr))
            platte.beiSchritt = nil
            platte.ohneStoerung()
            if buch.zustand == .unlesbar {
                unlesbare += 1
                let vorher = platte.dateien
                XCTAssertEqual(buch.nimm(dosis(12, nummer: 3, basis: 3, uhr: uhr)).antwort.grund, .falschePhase)
                XCTAssertEqual(platte.dateien, vorher)
            }
        }
        XCTAssertGreaterThan(unlesbare, 0, "der heikle Fall kam gar nicht vor")
    }

    func testAndererInhaltMitKleinererOderGleicherNummer() throws {
        for nummer in [1, 2, 3] {
            let platte = MerkPlatte()
            let uhr = try spieluhr()
            let buch = try eingerichtet(platte, uhr)
            XCTAssertTrue(buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr)).antwort.ok)
            var fremd = try aufDerPlatte(platte)
            fremd.stand = nummer
            fremd.rest = Rest(folge: 77, inhalt: nil)
            platte.lege("protokoll.json", try fremd.daten())
            let antwort = buch.nimm(dosis(12, nummer: 3, basis: 3, uhr: uhr))
            XCTAssertEqual(antwort.antwort.grund, .speichern)
            let p = try protokoll(antwort.zustand)
            XCTAssertEqual(p.rest.folge, 77)
            XCTAssertEqual(p.stand, 103, "die Seite kennt schon einen anderen Stand 3")
            XCTAssertTrue(buch.nimm(dosis(12, nummer: 3, basis: 103, uhr: uhr)).antwort.ok)
        }
    }

    func testBeimTauschGesperrt() throws {
        // Der Tausch scheitert, und die Hauptdatei laesst sich danach nicht einmal ansehen.
        let uhr = try spieluhr()
        let vorlage = MerkPlatte()
        XCTAssertTrue(try eingerichtet(vorlage, uhr).nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr)).antwort.ok)
        let probe = MerkPlatte(vorlage.dateien)
        let probebuch = buchhalter(probe, uhr)
        let stand = try protokoll(probebuch.zustand).stand
        let davor = probe.schritte
        XCTAssertTrue(probebuch.nimm(dosis(12, nummer: 3, basis: stand, uhr: uhr)).antwort.ok)
        let tausch = probe.schritte - davor - 1

        let platte = MerkPlatte(vorlage.dateien)
        let buch = buchhalter(platte, uhr)
        let ziel = platte.schritte + tausch
        platte.stoere(bei: tausch, mit: .scheitertVorher)
        platte.beiSchritt = { [unowned platte] jetzt in
            if jetzt == ziel {
                platte.gesperrt = ["protokoll.json"]
            }
        }
        let antwort = buch.nimm(dosis(12, nummer: 3, basis: stand, uhr: uhr))
        XCTAssertEqual(antwort.antwort.grund, .speichern)
        XCTAssertEqual(antwort.zustand, .unlesbar, "ob gebucht ist, weiss gerade niemand")
        XCTAssertEqual(buch.zustand, .unlesbar)
        platte.gesperrt = []
        XCTAssertEqual(try protokoll(buch.zustand).stand, stand)
        XCTAssertTrue(buch.nimm(dosis(12, nummer: 3, basis: stand, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.count, 2)
    }

    func testEineGesperrteDateiErgibtNurEineZeile() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        _ = try eingerichtet(platte, uhr)
        platte.gesperrt = ["protokoll.json"]
        let kasten = Zettelkasten()
        let buch = buchhalter(platte, uhr, kasten)
        for _ in 0..<5 {
            XCTAssertEqual(buch.zustand, .unlesbar)
        }
        XCTAssertEqual(kasten.alles, ["protokoll.json nicht lesbar: gesperrt (1)"])
    }

    func testWaehrenddessenGesperrtBleibtDerStandStehen() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        platte.gesperrt = ["protokoll.json"]
        let antwort = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        XCTAssertEqual(antwort.antwort.grund, .speichern)
        XCTAssertEqual(try protokoll(antwort.zustand).stand, 2, "was im Kopf steht, gilt weiter")
        platte.gesperrt = []
        XCTAssertTrue(buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr)).antwort.ok)
    }

    func testNachDemEntsperrenLiestJederWegVonSelbst() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        _ = try eingerichtet(platte, uhr)
        func gesperrter() -> Buchhalter {
            platte.gesperrt = ["protokoll.json"]
            let buch = buchhalter(platte, uhr)
            platte.gesperrt = []
            return buch
        }
        XCTAssertEqual(try protokoll(gesperrter().nimm(Data("Unsinn".utf8)).zustand).stand, 2)
        XCTAssertTrue(gesperrter().nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr)).antwort.ok)
        uhr.zone = try testzone("Asia/Kolkata")
        gesperrter().pruefeZeitzone()
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 2)
    }

    // MARK: Zeitzone

    func testZeitzoneWirdMitgefuehrt() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        let schreibend = platte.schreibende
        buch.pruefeZeitzone()
        XCTAssertEqual(platte.schreibende, schreibend, "gleiche Zone, nichts zu schreiben")
        uhr.jetzt += 3600
        uhr.zone = try testzone("Asia/Kolkata")
        buch.pruefeZeitzone()
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.map(\.zone), ["Europe/Zurich", "Asia/Kolkata"])
        XCTAssertEqual(try aufDerPlatte(platte).stand, 3)
        XCTAssertEqual(try aufDerPlatte(platte).geschrieben.text, uhr.text)
        // Scheitert das Schreiben, kommt sie mit der naechsten Buchung, und zwar mit der richtigen Zeit.
        uhr.zone = try testzone("America/St_Johns")
        platte.stoere(bei: 2, mit: .scheitertVorher)
        let gewechselt = uhr.text
        buch.pruefeZeitzone()
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 2)
        uhr.jetzt += 60
        XCTAssertTrue(buch.nimm(dosis(11, nummer: 2, basis: 3, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.last?.ab.text, gewechselt)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 3)
        // Auch ein App-Start sieht nach.
        uhr.zone = try testzone("Europe/Zurich")
        let danach = buchhalter(platte, uhr)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 4)
        XCTAssertEqual(try protokoll(danach.zustand), try aufDerPlatte(platte))
    }

    func testHinUndZurueckVergisstDenErstenWechsel() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        // Kurz in einer anderen Zone, gespeichert ist es nicht. Dann wieder daheim, und spaeter noch einmal hin.
        uhr.zone = try testzone("Asia/Kolkata")
        platte.stoere(bei: 2, mit: .scheitertVorher)
        buch.pruefeZeitzone()
        uhr.jetzt += 600
        uhr.zone = try testzone("Europe/Zurich")
        buch.pruefeZeitzone()
        uhr.jetzt += 600
        uhr.zone = try testzone("Asia/Kolkata")
        buch.pruefeZeitzone()
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 2)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.last?.ab.text, uhr.text, "der zweite Wechsel, nicht der erste")
    }

    func testVergessenerWechselKommtMitDemNaechstenAuftrag() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        uhr.zone = try testzone("Asia/Kolkata")
        XCTAssertTrue(buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 2)
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.first?.jetzt.zeit.text, "2027-02-03T16:30:00.000+05:30")
    }

    func testEinAbgelehnterAuftragMerktSichDieZeitDesWechsels() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        uhr.zone = try testzone("Asia/Kolkata")
        let gewechselt = uhr.text
        let abgelehnt = buch.nimm(dosis(11, nummer: 2, basis: 9, uhr: uhr))
        XCTAssertFalse(abgelehnt.antwort.ok)
        XCTAssertFalse(abgelehnt.antwort.geschrieben, "die Zeitzone gehoert nicht zum Auftrag")
        XCTAssertEqual(try aufDerPlatte(platte), try protokoll(abgelehnt.zustand), "steht schon auf der Platte")
        uhr.jetzt += 3600
        XCTAssertTrue(buch.nimm(dosis(11, nummer: 2, basis: 3, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.last?.ab.text, gewechselt)
        // Auch wenn das Speichern scheitert, bleibt die Zeit gemerkt.
        uhr.zone = try testzone("Europe/Zurich")
        let zurueck = uhr.text
        platte.stoere(bei: 2, mit: .scheitertVorher)
        XCTAssertEqual(buch.nimm(dosis(21, nummer: 21, basis: 4, uhr: uhr)).antwort.grund, .speichern)
        XCTAssertEqual(try aufDerPlatte(platte).stand, 5, "die Zeitzone kommt gleich danach fuer sich")
        uhr.jetzt += 60
        XCTAssertTrue(buch.nimm(dosis(21, nummer: 21, basis: 5, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.last?.ab.text, zurueck)
        // Ebenso, wenn es nichts zu buchen gibt.
        uhr.zone = try testzone("America/St_Johns")
        let nichts = buch.nimm(auftragstext("hinweis_weg", nummer: 9, jetzt: uhr.text, basis: 6, inhalt: #"{"hinweis":"aenderung_fehlt"}"#))
        XCTAssertTrue(nichts.antwort.ok)
        XCTAssertFalse(nichts.antwort.geschrieben)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 4)
        // Bei „schon gebucht“ schreibt er die Zeitzone gleich danach fuer sich (bruecke.md 2.3).
        let auftrag = dosis(12, nummer: 3, basis: 7, uhr: uhr)
        XCTAssertTrue(buch.nimm(auftrag).antwort.geschrieben)
        uhr.zone = try testzone("Europe/Zurich")
        let schon = buch.nimm(auftrag)
        XCTAssertTrue(schon.antwort.schonGebucht)
        XCTAssertFalse(schon.antwort.geschrieben)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 5)
        XCTAssertEqual(try aufDerPlatte(platte), try protokoll(schon.zustand))
    }

    func testEineLaufendeRechnungUeberlebtDenWechselDerZeitzone() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        _ = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        uhr.zone = try testzone("Asia/Kolkata")
        var umwelt = Umwelt()
        umwelt.rechnungen = [Beispiel.kennung(11)]
        buch.pruefeZeitzone(umwelt: umwelt)
        XCTAssertEqual(try aufDerPlatte(platte).zeitzonen.staende.count, 2)
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.first?.jetzt.vergleich, .rechnet, "Loop rechnet ja noch")
        // Rechnet niemand mehr, schreibt er es beim naechsten Mal gleich mit.
        uhr.zone = try testzone("Europe/Zurich")
        buch.pruefeZeitzone()
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.first?.jetzt.vergleich, .keiner)
    }

    func testErstSpaeterEntsperrtRechnetAuchNiemandMehr() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        _ = try eingerichtet(platte, uhr).nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        platte.gesperrt = ["protokoll.json"]
        let danach = buchhalter(platte, uhr)
        XCTAssertEqual(danach.zustand, .unlesbar)
        platte.gesperrt = []
        XCTAssertEqual(try protokoll(danach.zustand).eintraege.first?.jetzt.vergleich, .keiner)
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.first?.jetzt.vergleich, .keiner)
    }

    func testZeilenFuersStartprotokoll() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        _ = try eingerichtet(platte, uhr)
        let kasten = Zettelkasten()
        let buch = buchhalter(platte, uhr, kasten)
        _ = buch.nimm(dosis(11, nummer: 2, basis: 9, uhr: uhr))
        XCTAssertEqual(kasten.alles, [], "veraltet ist Alltag und keine Zeile wert")
        _ = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        _ = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr, menge: 9))
        _ = buch.nimm(Data("Unsinn".utf8))
        _ = buch.nimm(auftragstext("test_verlierer", nummer: 3, jetzt: uhr.text, basis: 3, inhalt: "{}"))
        platte.stoere(bei: 2, mit: .scheitertVorher)
        _ = buch.nimm(dosis(12, nummer: 4, basis: 3, uhr: uhr))
        XCTAssertEqual(kasten.alles, [
            "Auftrag test_dosis abgelehnt: nummer_vergeben \(Beispiel.kennung(11).uuidString)",
            "Auftrag  abgelehnt: feld",
            "Auftrag test_verlierer abgelehnt: speichern waechter: eintraege: etwas fehlt",
            "Protokoll nicht gespeichert: anderer (5)",
        ])
    }

    // MARK: Aus der App selbst

    func testInterneHandlung() throws {
        struct Zahl: Handlung {
            static let name = "zahl_eintragen"
            static let phase = Phase.bereit
            var id = Beispiel.kennung(11)

            func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
                guard let stelle = p.eintraege.firstIndex(where: { $0.jetzt.id == id }) else {
                    throw Ablehnung(.gibtEsNicht, "id")
                }
                p.eintraege[stelle].jetzt.vergleich = .da
                p.eintraege[stelle].jetzt.ohneVergleich = nil
                return id
            }
        }
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        XCTAssertEqual(buch.bucheAusDerApp(Zahl()).antwort.grund, .gibtEsNicht)
        _ = buch.nimm(dosis(11, nummer: 2, basis: 2, uhr: uhr))
        let vorher = try aufDerPlatte(platte)
        var umwelt = Umwelt()
        umwelt.rechnungen = [Beispiel.kennung(11)]
        let antwort = buch.bucheAusDerApp(Zahl(), umwelt: umwelt)
        XCTAssertEqual(antwort.antwort, Antwort(
            nummer: nil, auftrag: "zahl_eintragen", ok: true, schonGebucht: false, geschrieben: true, grund: nil, was: nil,
            id: Beispiel.kennung(11)))
        let nachher = try aufDerPlatte(platte)
        XCTAssertEqual(nachher.stand, vorher.stand + 1)
        XCTAssertEqual(nachher.gebucht, vorher.gebucht)
        XCTAssertEqual(nachher.rest, vorher.rest, "die angefangene Eingabe bleibt")
        XCTAssertEqual(nachher.eintraege.first?.jetzt.vergleich, .da)
        let nochmal = buch.bucheAusDerApp(Zahl())
        XCTAssertTrue(nochmal.antwort.ok)
        XCTAssertFalse(nochmal.antwort.geschrieben)
        platte.stoere(bei: 2, mit: .scheitertVorher)
        XCTAssertEqual(buch.bucheAusDerApp(Einrichter()).antwort.grund, .falschePhase)
        platte.lege("protokoll.json", Data())
        for nummer in 1...3 {
            platte.lege("protokoll-\(nummer).json", nil)
        }
        XCTAssertEqual(buchhalter(platte, uhr).bucheAusDerApp(Zahl()).antwort.grund, .falschePhase)
    }

    // MARK: Nacheinander

    func testVieleAuftraegeGleichzeitig() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        let anzahl = Laenge.anzahl(200, kurz: 24)
        let gescheitert = Zettelkasten()
        DispatchQueue.concurrentPerform(iterations: anzahl) { stelle in
            // Jeder versucht es mit dem neuesten Stand, bis es klappt, wie die Seite bei „veraltet“.
            for _ in 0..<10_000 {
                guard case .bereit(let p) = buch.zustand else {
                    continue
                }
                let antwort = buch.nimm(Self.dosis(1000 + stelle, nummer: 5000 + stelle, basis: p.stand, uhr: uhr)).antwort
                if antwort.ok {
                    return
                }
            }
            gescheitert.rein("\(stelle)")
        }
        XCTAssertEqual(gescheitert.alles, [])
        let p = try aufDerPlatte(platte)
        XCTAssertEqual(p.eintraege.count, anzahl)
        XCTAssertEqual(Set(p.eintraege.map(\.jetzt.id)).count, anzahl)
        XCTAssertEqual(p.stand, anzahl + 2)
    }

    func testReihenfolgeBleibtUndDieAntwortDarfWiederFragen() throws {
        let platte = MerkPlatte()
        let uhr = try spieluhr()
        let buch = try eingerichtet(platte, uhr)
        let kasten = Zettelkasten()
        let fertig = expectation(description: "alle Antworten")
        fertig.expectedFulfillmentCount = 30
        for nummer in 0..<30 {
            buch.nimm(dosis(100 + nummer, nummer: 100 + nummer, basis: 2 + nummer, uhr: uhr)) { rueckmeldung in
                // Aus der Antwort heraus wieder fragen darf nicht haengen bleiben.
                if case .bereit(let p) = buch.zustand, p.stand >= 3 + nummer, rueckmeldung.antwort.ok {
                    kasten.rein("\(nummer)")
                }
                fertig.fulfill()
            }
        }
        wait(for: [fertig], timeout: 20)
        XCTAssertEqual(kasten.alles, (0..<30).map { "\($0)" })
        XCTAssertEqual(try aufDerPlatte(platte).eintraege.map(\.jetzt.id), (0..<30).map { Beispiel.kennung(100 + $0) })
    }

    // MARK: Zufall gegen ein einfaches Gegenstueck

    /// Tausend Folgen aus Auftraegen, Wiederholungen, Fehlern und Abstuerzen. Das Gegenstueck fuehrt im Kopf nur
    /// eine Liste: was der Seite als gespeichert gemeldet wurde.
    func testTausendZufaelligeFolgen() throws {
        let faeden = 4
        let anzahl = Laenge.anzahl(1000, kurz: 40)
        let orte = try ["Europe/Zurich", "Asia/Kolkata", "America/St_Johns"].map { try testzone($0) }
        let beginn = try moment(2027, 2, 3, 11, 0)
        let sammlung = Sammlung()
        DispatchQueue.concurrentPerform(iterations: faeden) { faden in
            for startzahl in stride(from: faden, to: anzahl, by: faeden) {
                var folge = Folge(startzahl: UInt64(startzahl), beginn: beginn, orte: orte)
                folge.laufe()
                sammlung.nimm(folge)
            }
        }
        let bilanz = sammlung.bilanz
        XCTAssertEqual(sammlung.fehler.count, 0, "\(sammlung.fehler.prefix(3))")
        // Der Test taugt nur, wenn wirklich alles vorkam.
        for was in ["gebucht", "schon gebucht", "speichern", "veraltet", "nummer_vergeben", "Absturz", "geloescht", "Zeitzone", "nach Absturz da", "nach Absturz weg"] {
            XCTAssertGreaterThan(bilanz[was] ?? 0, Laenge.anzahl(100, kurz: 1), "\(was): \(bilanz)")
        }
        print("Zufallsfolgen: \(bilanz.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" })")
    }

    private final class Sammlung: @unchecked Sendable {
        private let schloss = NSLock()
        private(set) var fehler: [String] = []
        private(set) var bilanz: [String: Int] = [:]

        func nimm(_ folge: Folge) {
            schloss.withLock {
                fehler += folge.fehler
                bilanz.merge(folge.bilanz, uniquingKeysWith: +)
            }
        }
    }

    private struct Soll: Equatable {
        let id: UUID
        let dosis: Double
        let zeit: String
        var geloescht = false
    }

    /// Eine zufaellige Folge. Jede Startzahl gibt immer dieselbe.
    private struct Folge {
        let startzahl: UInt64
        let orte: [TimeZone]
        private(set) var fehler: [String] = []
        private(set) var bilanz: [String: Int] = [:]

        private var wuerfel: Wuerfel
        private let platte = MerkPlatte()
        private let uhr: Spieluhr
        private var buch: Buchhalter
        private var soll: [Soll] = []
        private var alte: [(daten: Data, id: UUID)] = []
        private var nummer = 10

        init(startzahl: UInt64, beginn: Date, orte: [TimeZone]) {
            self.startzahl = startzahl
            self.orte = orte
            wuerfel = Wuerfel(startzahl)
            uhr = Spieluhr(beginn, orte[0])
            buch = Self.neuerBuchhalter(platte, uhr)
            _ = buch.nimm(auftragstext("test_einrichten", nummer: 1, jetzt: uhr.text, basis: 1, inhalt: "{}"))
        }

        private static func neuerBuchhalter(_ platte: MerkPlatte, _ uhr: Spieluhr) -> Buchhalter {
            Buchhalter(platte: platte, uhr: uhr.uhr, handlungen: .fuerTests, melde: { _ in })
        }

        private mutating func zaehle(_ was: String) {
            bilanz[was, default: 0] += 1
        }

        private mutating func pruefe(_ stimmt: Bool, _ was: String) {
            if !stimmt {
                fehler.append("Folge \(startzahl): \(was)")
            }
        }

        private mutating func starteNeu() {
            platte.neustart()
            buch = Self.neuerBuchhalter(platte, uhr)
        }

        mutating func laufe() {
            for _ in 0..<wuerfel.zahl(10...30) where fehler.isEmpty {
                uhr.jetzt += Double(wuerfel.zahl(0...40_000_000)) / 1000
                if wuerfel.trifft(einsVon: 12) {
                    uhr.zone = orte[wuerfel.zahl(0...2)]
                    buch.pruefeZeitzone()
                    zaehle("Zeitzone")
                }
                if wuerfel.trifft(einsVon: 3) {
                    let alle = MerkPlatte.Stoerung.allCases
                    platte.stoere(bei: wuerfel.zahl(1...16), mit: alle[wuerfel.zahl(0...alle.count - 1)])
                }
                nummer += 1
                einSchritt()
                if platte.aus {
                    starteNeu()
                }
                platte.ohneStoerung()
                let ist = BuchhalterTests.eintraege(buch)
                pruefe(ist == soll, "\(ist.count) statt \(soll.count) Eintraege")
            }
            // Am Ende noch einmal neu starten: Alles Gemeldete ist genau einmal da, in der richtigen Reihenfolge.
            pruefe(BuchhalterTests.eintraege(Self.neuerBuchhalter(platte, uhr)) == soll, "nach dem Neustart anders")
            pruefe(!platte.dateien.keys.contains { $0.contains("kaputt") }, "ein eigener Stand war unlesbar")
        }

        private mutating func einSchritt() {
            let basis = BuchhalterTests.stand(buch)
            switch wuerfel.zahl(1...10) {
            case 1...6:
                let dosis = Double(wuerfel.zahl(1...400)) / 20
                let daten = BuchhalterTests.dosis(nummer, nummer: nummer, basis: basis, uhr: uhr, menge: dosis)
                let neues = Soll(id: Beispiel.kennung(nummer), dosis: dosis, zeit: uhr.text)
                if schicke(daten, basis: basis, neu: neues.id) {
                    soll.append(neues)
                    alte.append((daten, neues.id))
                }
            case 7...8:
                let lebende = soll.indices.filter { !soll[$0].geloescht }
                guard !lebende.isEmpty else {
                    return
                }
                let stelle = lebende[wuerfel.zahl(0...lebende.count - 1)]
                let daten = auftragstext(
                    "eintrag_loeschen", nummer: nummer, jetzt: uhr.text, basis: basis,
                    inhalt: "{\"id\":\"\(soll[stelle].id.uuidString)\"}")
                if schicke(daten, basis: basis, neu: nil) {
                    soll[stelle].geloescht = true
                    alte.append((daten, soll[stelle].id))
                    zaehle("geloescht")
                }
            case 9:
                let antwort = buch.nimm(BuchhalterTests.dosis(nummer, nummer: nummer, basis: basis + 1, uhr: uhr)).antwort
                pruefe(!antwort.ok, "veralteter Stand angenommen")
                if antwort.grund == .veraltet {
                    zaehle("veraltet")
                }
            default:
                wiederhole()
            }
        }

        /// Wie die Seite: Bei „Nicht gespeichert“ oder nach einem Absturz denselben Auftrag noch einmal.
        private mutating func schicke(_ daten: Data, basis: Int, neu: UUID?) -> Bool {
            var antwort = buch.nimm(daten).antwort
            for _ in 0..<6 {
                if antwort.ok, !platte.aus {
                    zaehle("gebucht")
                    return true
                }
                if platte.aus {
                    starteNeu()
                    zaehle("Absturz")
                    if let neu {
                        let istDa = BuchhalterTests.eintraege(buch).contains { $0.id == neu }
                        zaehle(istDa ? "nach Absturz da" : "nach Absturz weg")
                        pruefe(istDa || !antwort.ok, "gespeichert gemeldet, nach dem Absturz weg")
                    }
                } else {
                    let grund = antwort.grund ?? .unbekannt
                    pruefe([.speichern, .falschePhase, .veraltet].contains(grund), "\(antwort)")
                    zaehle(grund.rawValue)
                }
                let mitNeuerBasis = String(decoding: daten, as: UTF8.self)
                    .replacingOccurrences(of: "\"basis\":\(basis),", with: "\"basis\":\(BuchhalterTests.stand(buch)),")
                antwort = buch.nimm(Data(mitNeuerBasis.utf8)).antwort
            }
            pruefe(false, "kommt nie an: \(antwort)")
            return false
        }

        /// Ein alter Auftrag kommt noch einmal, genau gleich und danach mit anderem Inhalt.
        private mutating func wiederhole() {
            let letzte = alte.suffix(20)
            guard !letzte.isEmpty else {
                return
            }
            let alter = letzte[letzte.startIndex + wuerfel.zahl(0...letzte.count - 1)]
            let gleich = buch.nimm(alter.daten).antwort
            let text = String(decoding: alter.daten, as: UTF8.self)
            let andererInhalt = text.replacingOccurrences(of: "\"inhalt\":{\"id\":\"0", with: "\"inhalt\":{\"id\":\"1")
            let anders = buch.nimm(Data(andererInhalt.utf8)).antwort
            guard !platte.aus, gleich.grund != .falschePhase, anders.grund != .falschePhase else {
                return
            }
            pruefe(gleich.ok && gleich.schonGebucht && !gleich.geschrieben && gleich.id == alter.id, "\(gleich)")
            pruefe(anders.grund == .nummerVergeben, "\(anders)")
            zaehle("schon gebucht")
            zaehle("nummer_vergeben")
        }
    }

    private static func stand(_ buch: Buchhalter) -> Int {
        guard case .bereit(let p) = buch.zustand else {
            return 1
        }
        return p.stand
    }

    private static func eintraege(_ buch: Buchhalter) -> [Soll] {
        guard case .bereit(let p) = buch.zustand else {
            return []
        }
        return p.eintraege.map {
            Soll(id: $0.jetzt.id, dosis: $0.jetzt.dosis ?? -1, zeit: $0.jetzt.zeit.text, geloescht: $0.jetzt.geloescht != nil)
        }
    }

    // MARK: Tempo

    func testAuchAmEndeDesTestsSchnellGenug() throws {
        let uhr = try spieluhr()
        func dauer(_ anzahl: Int) throws -> TimeInterval {
            let platte = MerkPlatte()
            var p = try Beispiel.protokoll(jetzt: zeit(uhr.text))
            p.eintraege = try (0..<anzahl).map {
                let wann = try XCTUnwrap(Zeitpunkt(datum: uhr.jetzt.addingTimeInterval(Double(-$0 * 600)), zone: uhr.zone))
                return Beispiel.eintrag(10_000 + $0, zeit: wann, eingabe: wann)
            }
            platte.lege("protokoll.json", try p.daten())
            let buch = buchhalter(platte, uhr)
            let stand = Self.stand(buch)
            // Die schnellste von fuenf zaehlt, denn auf dem Rechner laeuft vielleicht noch anderes.
            var schnellste = TimeInterval.infinity
            for nummer in 0..<5 {
                // Nicht mit der Uhrzeit messen, die springt auf dem PC manchmal zurueck.
                let start = DispatchTime.now().uptimeNanoseconds
                XCTAssertTrue(buch.nimm(dosis(100 + nummer, nummer: 100 + nummer, basis: stand + nummer, uhr: uhr)).antwort.ok)
                schnellste = min(schnellste, Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9)
            }
            return schnellste
        }
        _ = try dauer(10)
        let einMonat = Laenge.anzahl(300, kurz: 60)
        let monat = try dauer(einMonat)
        let dreiMonate = try dauer(einMonat * 3)
        print("Buchen dauert mit \(einMonat) Eintraegen \(Int(monat * 1000)) ms, mit dreimal so vielen \(Int(dreiMonate * 1000)) ms")
        XCTAssertLessThan(dreiMonate, max(monat * 6, 0.05), "dreimal so viele Tage duerfen nicht viel mehr als dreimal so lang dauern")
        XCTAssertLessThan(dreiMonate, 3)
    }
}
