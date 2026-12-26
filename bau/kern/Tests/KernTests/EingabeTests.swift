import Foundation
import XCTest
@testable import Kern

/// Die angefangene Eingabe: eigene kleine Datei und `rest` im Protokoll (bruecke.md 3.2, 6.2 und 6.3 Punkt 2).
final class EingabeTests: XCTestCase {

    private let kaputt = Data("kaputt".utf8)

    private func uhr() throws -> Spieluhr {
        Spieluhr(try moment(2027, 2, 3, 11, 0), try testzone("Europe/Zurich"))
    }

    private func buchhalter(_ platte: MerkPlatte, _ uhr: Spieluhr, _ kasten: Zettelkasten = Zettelkasten()) -> Buchhalter {
        Buchhalter(platte: platte, uhr: uhr.uhr, handlungen: .fuerTests, melde: { kasten.rein($0) })
    }

    /// Eingerichtet, Stand 2, `rest` mit der Folge 5.
    private func platte(_ uhr: Spieluhr) throws -> MerkPlatte {
        let platte = MerkPlatte()
        let antwort = buchhalter(platte, uhr).nimm(
            auftragstext("test_einrichten", nummer: 1, jetzt: uhr.text, basis: 1, inhalt: "{}", folge: 5)).antwort
        XCTAssertTrue(antwort.ok)
        return platte
    }

    private func dosis(_ nummer: Int, basis: Int, folge: Int, uhr: Spieluhr) -> Data {
        auftragstext(
            "test_dosis", nummer: nummer, jetzt: uhr.text, basis: basis,
            inhalt: "{\"id\":\"\(Beispiel.kennung(nummer).uuidString)\",\"zeit\":\"\(uhr.text)\",\"dosis\":4}", folge: folge)
    }

    private func blatt(_ folge: Int, _ gramm: String = "45") -> Rest {
        Rest(folge: folge, inhalt: Beispiel.eingabe(gramm: gramm))
    }

    private func protokoll(_ platte: MerkPlatte) throws -> Protokoll {
        try Protokoll(daten: XCTUnwrap(platte.dateien["protokoll.json"]), format: 1)
    }

    func testDieHoehereFolgeGilt() throws {
        let uhr = try uhr()
        let platte = try platte(uhr)
        let buch = buchhalter(platte, uhr)
        XCTAssertEqual(buch.eingabe, Rest(folge: 5, inhalt: nil))
        XCTAssertTrue(buch.sichere(blatt(5)), "ueberholt ist kein Fehler")
        XCTAssertNil(platte.dateien["sicherung.json"], "gleiche Folge schreibt nichts, der Rest gilt")
        XCTAssertTrue(buch.sichere(blatt(6)))
        XCTAssertEqual(buch.eingabe, blatt(6))
        XCTAssertTrue(buch.sichere(blatt(8, "60")))
        XCTAssertTrue(buch.sichere(blatt(7)), "kommt zu spaet")
        XCTAssertEqual(buch.eingabe, blatt(8, "60"))
        XCTAssertEqual(buchhalter(platte, uhr).eingabe, blatt(8, "60"), "auch nach einem Neustart")
        XCTAssertEqual(platte.dateien.keys.sorted(), ["protokoll-1.json", "protokoll.json", "sicherung.json"].filter { platte.dateien[$0] != nil })
        XCTAssertEqual(try protokoll(platte).stand, 2, "Sichern ist keine Buchung")
    }

    func testDerRestIstNieAelterAlsDieDatei() throws {
        let uhr = try uhr()
        let platte = try platte(uhr)
        let buch = buchhalter(platte, uhr)
        XCTAssertTrue(buch.sichere(blatt(120)))
        XCTAssertTrue(buch.nimm(dosis(11, basis: 2, folge: 119, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try protokoll(platte).rest, Rest(folge: 120, inhalt: nil), "sonst kaeme die alte Rueckfrage wieder")
        XCTAssertEqual(buch.eingabe, Rest(folge: 120, inhalt: nil), "bei gleicher Folge gilt der Rest")
        XCTAssertTrue(buch.nimm(dosis(12, basis: 3, folge: 121, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try protokoll(platte).rest.folge, 121)
        // Auch nicht aelter als der bisherige Rest.
        XCTAssertTrue(buch.nimm(dosis(14, basis: 4, folge: 3, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try protokoll(platte).rest.folge, 121)
        // Auch nach einem Neustart kennt er die Folge der Datei.
        XCTAssertTrue(buch.sichere(blatt(130)))
        let danach = buchhalter(platte, uhr)
        let stand = try protokoll(platte).stand
        XCTAssertTrue(danach.nimm(dosis(13, basis: stand, folge: 122, uhr: uhr)).antwort.ok)
        XCTAssertEqual(try protokoll(platte).rest.folge, 130)
    }

    func testSicherungZuEinemGebuchtenBlattWirdNichtGeschrieben() throws {
        // Sie lag nur noch in der Reihe. Was jetzt offen ist, steht im Rest (bruecke.md 3.5).
        let uhr = try uhr()
        let platte = try platte(uhr)
        let buch = buchhalter(platte, uhr)
        XCTAssertTrue(buch.nimm(dosis(11, basis: 2, folge: 6, uhr: uhr)).antwort.ok)
        func blatt(_ folge: Int, haupt: Int, pumpe: Int) -> Rest {
            Rest(folge: folge, inhalt: Beispiel.eingabe(haupt: haupt, pumpe: pumpe))
        }
        XCTAssertTrue(buch.sichere(blatt(9, haupt: 11, pumpe: 99)), "kein Fehler, nur ueberholt")
        XCTAssertNil(platte.dateien["sicherung.json"])
        XCTAssertTrue(buch.sichere(blatt(9, haupt: 99, pumpe: 11)), "nur der Teil „haupt“ zaehlt")
        XCTAssertNotNil(platte.dateien["sicherung.json"])
    }

    func testSichernScheitert() throws {
        let uhr = try uhr()
        let platte = try platte(uhr)
        let buch = buchhalter(platte, uhr)
        XCTAssertTrue(buch.sichere(blatt(6)))
        for stoerung in MerkPlatte.Stoerung.allCases where !stoerung.beendet {
            for schritt in 1...8 {
                let folge = (try XCTUnwrap(buch.eingabe)).folge + 1
                platte.stoere(bei: schritt, mit: stoerung)
                let gesichert = buch.sichere(blatt(folge))
                platte.ohneStoerung()
                let bezeichnung = "\(stoerung), Schritt \(schritt)"
                let nachNeustart = buchhalter(MerkPlatte(platte.dateien), uhr).eingabe
                if gesichert {
                    XCTAssertEqual(nachNeustart, blatt(folge), bezeichnung)
                }
                XCTAssertEqual(buch.eingabe, nachNeustart, bezeichnung)
                XCTAssertTrue(buch.sichere(blatt(folge + 1)), bezeichnung)
                XCTAssertEqual(buch.eingabe, blatt(folge + 1), bezeichnung)
            }
        }
    }

    func testUnlesbareSicherung() throws {
        let uhr = try uhr()
        // Laesst sich nicht einmal die Folge lesen, zaehlt sie als die juengere. Danach geht es ueber beiden weiter.
        let faelle: [(Data, Int)] = [
            (kaputt, 6),
            (Data(#"{"format":1,"folge":9,"inhalt":{"version":2}}"#.utf8), 10),
            (Data(#"{"format":1,"folge":6,"inhalt":{}}"#.utf8), 7),
            (Data(#"{"format":1,"folge":9,"inhalt":null,"fremd":1}"#.utf8), 10),
            (Data(#"{"format":1,"folge":9,"inhalt":[]}"#.utf8), 10),
            (Data(#"{"format":1,"folge":"9","inhalt":null}"#.utf8), 6),
            (Data(#"{"format":1,"inhalt":null}"#.utf8), 6),
            (Data(#"{"format":1,"folge":9e18,"inhalt":null}"#.utf8), 6),
            (Data(#"{"format":1,"folge":1000000001,"inhalt":null}"#.utf8), 6),
            (Data(#"{"format":1,"folge":1000000000,"inhalt":{}}"#.utf8), 1_000_000_000),
        ]
        for (inhalt, folge) in faelle {
            let platte = try platte(uhr)
            platte.lege("sicherung.json", inhalt)
            uhr.jetzt += 60
            let kasten = Zettelkasten()
            let buch = buchhalter(platte, uhr, kasten)
            XCTAssertEqual(buch.eingabe, Rest(folge: folge, inhalt: nil), "Blatt zu")
            XCTAssertEqual(try protokoll(platte).merker.aenderungFehlt?.text, uhr.text, "der Satz auf Heute")
            XCTAssertEqual(platte.dateien.first { $0.key.hasPrefix("sicherung-kaputt-2027-02-03T12-") }?.value, inhalt)
            XCTAssertNil(platte.dateien["sicherung.json"])
            XCTAssertEqual(kasten.alles.count, 1, "\(kasten.alles)")
            XCTAssertEqual(try protokoll(platte).geschrieben.text, uhr.text)
            guard folge < 1_000_000_000 else {
                continue
            }
            XCTAssertTrue(buch.sichere(blatt(folge + 1)))
            XCTAssertTrue(buch.sichere(blatt(folge + 2)))
            XCTAssertEqual(platte.dateien.keys.filter { $0.contains("sicherung") }.count, 2, "keine frueheren Staende")
            // Beim naechsten Start ist es erledigt.
            let stand = try protokoll(platte).stand
            XCTAssertEqual(stand, 3)
            _ = buchhalter(platte, uhr)
            XCTAssertEqual(try protokoll(platte).stand, stand)
        }
    }

    func testUnlesbareSicherungDieLaengstAbgeloestIst() throws {
        // Der Rest ist juenger. Verloren ist nichts, also kommt kein Satz.
        let uhr = try uhr()
        for folge in [-1, 4, 5] {
            let platte = try platte(uhr)
            let inhalt = Data("{\"format\":1,\"folge\":\(folge),\"inhalt\":{\"version\":2}}".utf8)
            platte.lege("sicherung.json", inhalt)
            let buch = buchhalter(platte, uhr)
            XCTAssertEqual(buch.eingabe, Rest(folge: 5, inhalt: nil))
            XCTAssertNil(try protokoll(platte).merker.aenderungFehlt)
            XCTAssertEqual(try protokoll(platte).stand, 2)
            XCTAssertEqual(platte.dateien["sicherung-kaputt-2027-02-03T12-00-00.json"], inhalt)
            XCTAssertTrue(buch.sichere(blatt(6)))
        }
    }

    /// Der Rest im Protokoll passt nicht mehr, zum Beispiel nach einem Update: Alles andere gilt weiter (2.3, 6.3 Nr. 2).
    func testRestAusEinerAnderenVersion() throws {
        let uhr = try uhr()
        let faelle: [(name: String, datei: Data?, satz: Bool, eingabe: Rest)] = [
            ("keine Datei, der Rest haette gegolten", nil, true, Rest(folge: 5, inhalt: nil)),
            ("aeltere Datei", try Sicherung(blatt(4)).daten(), true, Rest(folge: 5, inhalt: nil)),
            ("gleich alte Datei", try Sicherung(blatt(5)).daten(), true, Rest(folge: 5, inhalt: nil)),
            ("juengere Datei", try Sicherung(blatt(6)).daten(), false, blatt(6)),
            ("juengere Datei, auch unlesbar", Data(#"{"folge":6}"#.utf8), true, Rest(folge: 7, inhalt: nil)),
            ("Datei ganz kaputt", kaputt, true, Rest(folge: 6, inhalt: nil)),
        ]
        for (name, datei, satz, eingabe) in faelle {
            let platte = try platte(uhr)
            var p = try protokoll(platte)
            p.rest.inhalt = ["version": .zahl(2)]
            platte.lege("protokoll.json", try p.daten())
            platte.lege("sicherung.json", datei)
            let kasten = Zettelkasten()
            let buch = buchhalter(platte, uhr, kasten)
            XCTAssertEqual(buch.eingabe, eingabe, name)
            let danach = try protokoll(platte)
            XCTAssertNil(danach.rest.inhalt, name)
            XCTAssertEqual(danach.merker.aenderungFehlt != nil, satz, name)
            XCTAssertEqual(danach.testBeginn, p.testBeginn, "das Protokoll selbst ist gut")
            XCTAssertEqual(kasten.alles.contains("Angefangene Eingabe aus einer anderen Fassung"), satz && datei != kaputt && eingabe.folge == 5, "\(name) \(kasten.alles)")
            _ = buchhalter(platte, uhr)
            XCTAssertEqual(try protokoll(platte).stand, danach.stand, "beim naechsten Start ist es erledigt: \(name)")
        }
    }

    func testRestAusEinerAnderenVersionUndAbsturzAnJederStelle() throws {
        let uhr = try uhr()
        for stoerung in MerkPlatte.Stoerung.allCases {
            for schritt in 1...20 {
                let platte = try platte(uhr)
                var p = try protokoll(platte)
                p.rest.inhalt = ["version": .zahl(2)]
                platte.lege("protokoll.json", try p.daten())
                platte.stoere(bei: schritt, mit: stoerung)
                _ = buchhalter(platte, uhr)
                platte.neustart()
                _ = buchhalter(platte, uhr)
                XCTAssertNotNil(try protokoll(platte).merker.aenderungFehlt, "\(stoerung), Schritt \(schritt): niemand sagt es ihr")
                XCTAssertNil(try protokoll(platte).rest.inhalt)
            }
        }
    }

    func testUnlesbareSicherungUndAbsturzAnJederStelle() throws {
        let uhr = try uhr()
        for stoerung in MerkPlatte.Stoerung.allCases {
            for schritt in 1...22 {
                let platte = try platte(uhr)
                platte.lege("sicherung.json", kaputt)
                platte.stoere(bei: schritt, mit: stoerung)
                _ = buchhalter(platte, uhr)
                platte.neustart()
                let danach = buchhalter(platte, uhr)
                XCTAssertNotNil(try protokoll(platte).merker.aenderungFehlt, "\(stoerung), Schritt \(schritt): niemand sagt es ihr")
                XCTAssertTrue(platte.enthaelt(kaputt), "\(stoerung), Schritt \(schritt)")
                XCTAssertTrue(danach.sichere(blatt(50)), "\(stoerung), Schritt \(schritt)")
            }
        }
    }

    func testGesperrteSicherungWirdNichtAngefasst() throws {
        let uhr = try uhr()
        let platte = try platte(uhr)
        let sicherung = try Sicherung(blatt(9)).daten()
        platte.lege("sicherung.json", sicherung)
        platte.gesperrt = ["sicherung.json"]
        let buch = buchhalter(platte, uhr)
        XCTAssertEqual(buch.eingabe, Rest(folge: 5, inhalt: nil))
        XCTAssertFalse(buch.sichere(blatt(10)))
        XCTAssertTrue(buch.nimm(dosis(11, basis: 2, folge: 6, uhr: uhr)).antwort.ok, "Buchen geht trotzdem")
        XCTAssertEqual(platte.dateien["sicherung.json"], sicherung)
        XCTAssertNil(try protokoll(platte).merker.aenderungFehlt)
        platte.gesperrt = []
        XCTAssertEqual(buch.eingabe, blatt(9))
        XCTAssertTrue(buch.sichere(blatt(10)))
    }

    /// Beim Start war noch alles gesperrt. Jeder Weg hinein liest zuerst nach.
    func testErstSpaeterEntsperrt() throws {
        let uhr = try uhr()
        func spaeter() throws -> (MerkPlatte, Buchhalter) {
            let platte = try self.platte(uhr)
            XCTAssertTrue(buchhalter(platte, uhr).sichere(blatt(9)))
            platte.gesperrt = ["protokoll.json"]
            let buch = buchhalter(platte, uhr)
            platte.gesperrt = []
            return (platte, buch)
        }
        XCTAssertEqual(try spaeter().1.eingabe, blatt(9))
        XCTAssertTrue(try spaeter().1.sichere(blatt(10)))
        XCTAssertEqual(try spaeter().1.eingabeFuerDieSeite(versuche: 1, lieblingsessen: []).inhalt, blatt(9).inhalt)
        let (danach, buch) = try spaeter()
        buch.verwirfEingabe()
        XCTAssertNil(danach.dateien["sicherung.json"])
        XCTAssertEqual(buch.eingabe, Rest(folge: 10, inhalt: nil))
    }

    func testOhneProtokollKeineEingabe() throws {
        let uhr = try uhr()
        let platte = try platte(uhr)
        platte.lege("protokoll.json", kaputt)
        platte.lege("protokoll-1.json", nil)
        platte.lege("sicherung.json", kaputt)
        let vorher = platte.dateien
        let buch = buchhalter(platte, uhr)
        XCTAssertNil(buch.eingabe)
        XCTAssertFalse(buch.sichere(blatt(10)))
        XCTAssertEqual(platte.dateien, vorher, "dann bleibt alles liegen, auch die Eingabe")
    }

    func testSoStehtSieInDerDatei() throws {
        XCTAssertEqual(
            String(data: try Sicherung(blatt(6)).daten(), encoding: .utf8),
            "{\"folge\":6,\"format\":1,\"inhalt\":" + JSONWert.felder(Beispiel.eingabe()).festerText + "}")
        XCTAssertEqual(
            String(data: try Sicherung(Rest(folge: 0, inhalt: nil)).daten(), encoding: .utf8), #"{"folge":0,"format":1,"inhalt":null}"#)
        guard case .lesbar(let gelesen, 1) = Befund<Sicherung>(Data(#"{"format":1,"folge":0,"inhalt":null}"#.utf8)) else {
            return XCTFail("Folge 0 ist der Anfang")
        }
        XCTAssertEqual(gelesen, Sicherung(Rest(folge: 0, inhalt: nil)))
        guard case .unlesbar(.neueresFormat(2)) = Befund<Sicherung>(Data(#"{"format":2,"folge":0,"inhalt":null}"#.utf8)) else {
            return XCTFail("Format 2 gibt es noch nicht")
        }
    }

    func testErsterStart() throws {
        let uhr = try uhr()
        let platte = MerkPlatte()
        let buch = buchhalter(platte, uhr)
        XCTAssertEqual(buch.eingabe, Rest(folge: 0, inhalt: nil))
        XCTAssertTrue(buch.sichere(blatt(1)))
        XCTAssertEqual(buchhalter(platte, uhr).eingabe, blatt(1))
    }
}
