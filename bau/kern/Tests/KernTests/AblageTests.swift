import Foundation
import XCTest
@testable import Kern

final class AblageTests: XCTestCase {

    private let namen = ["zettel.json", "zettel-1.json", "zettel-2.json", "zettel-3.json"]

    private func jetzt() throws -> Zeitpunkt {
        try zeit("2027-03-28T14:05:37.412+02:00")
    }

    private func ablage(_ platte: MerkPlatte) -> Ablage<Zettel> {
        Ablage(platte: platte, name: "zettel", fruehereStaende: 3, ohneLesbarenStand: .nichtsAnfassen)
    }

    private func gut(_ text: String) throws -> Data {
        try Zettel([text]).daten()
    }

    /// Eine Platte nach so vielen gelungenen Speichervorgaengen: "s1", "s2" und so weiter.
    private func gefuellt(_ anzahl: Int) throws -> MerkPlatte {
        let platte = MerkPlatte()
        var ablage = ablage(platte)
        _ = ablage.lies(jetzt: try jetzt())
        for nummer in 0..<anzahl {
            XCTAssertEqual(ablage.schreibe(Zettel(["s\(nummer + 1)"]), jetzt: try jetzt()), .gespeichert)
        }
        return platte
    }

    // MARK: Normalfall

    func testErsterStart() throws {
        let platte = MerkPlatte()
        var erste = ablage(platte)
        let gelesen = erste.lies(jetzt: try jetzt())
        XCTAssertEqual(gelesen.ergebnis, .neu)
        XCTAssertEqual(gelesen.meldungen, [])
        XCTAssertEqual(platte.dateien.count, 0, "Lesen schreibt nichts")
        XCTAssertEqual(erste.schreibe(Zettel(["eins"]), jetzt: try jetzt()), .gespeichert)
        XCTAssertEqual(Set(platte.dateien.keys), ["zettel.json"])
        var zweite = ablage(platte)
        XCTAssertEqual(zweite.lies(jetzt: try jetzt()).ergebnis, .da(Zettel(["eins"]), letzteAenderungFehlt: false))
    }

    func testDieLetztenDreiStaendeBleiben() throws {
        let platte = try gefuellt(6)
        XCTAssertEqual(Set(platte.dateien.keys), Set(namen))
        XCTAssertEqual(platte.dateien["zettel.json"], try gut("s6"))
        XCTAssertEqual(platte.dateien["zettel-1.json"], try gut("s5"))
        XCTAssertEqual(platte.dateien["zettel-2.json"], try gut("s4"))
        XCTAssertEqual(platte.dateien["zettel-3.json"], try gut("s3"))
        XCTAssertEqual(ablage(platte).dateinamen, namen)
        // Auch nach einem Neustart kommt keine weitere Datei dazu.
        var danach = ablage(platte)
        _ = danach.lies(jetzt: try jetzt())
        XCTAssertEqual(danach.schreibe(Zettel(["s7"]), jetzt: try jetzt()), .gespeichert)
        XCTAssertEqual(Set(platte.dateien.keys), Set(namen))
    }

    func testNochmalGelesenUndNichtLesbarDannAuchNichtSchreiben() throws {
        let platte = try gefuellt(3)
        var ablage = ablage(platte)
        _ = ablage.lies(jetzt: try jetzt())
        platte.gesperrt = ["zettel.json"]
        XCTAssertEqual(ablage.lies(jetzt: try jetzt()).ergebnis, .nichtLesbar(vorlaeufig: true))
        platte.gesperrt = []
        XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: try jetzt()), .nichtGespeichert(.nichtGelesen))
    }

    func testStillHalbGeschriebenFaelltAuf() throws {
        let platte = try gefuellt(3)
        let vorher = platte.dateien
        var ablage = ablage(platte)
        _ = ablage.lies(jetzt: try jetzt())
        platte.stoere(bei: 2, mit: .halbOhneMeldung)
        XCTAssertEqual(
            ablage.schreibe(Zettel(["neu"]), jetzt: try jetzt()),
            .nichtGespeichert(.platte(Plattenfehler(art: .anderer, nummer: 0))))
        for name in namen {
            XCTAssertEqual(platte.dateien[name], vorher[name])
        }
    }

    func testFruehererStandWirdWaehrenddessenKaputt() throws {
        for platz in 1...3 {
            let platte = try gefuellt(6)
            var ablage = ablage(platte)
            _ = ablage.lies(jetzt: try jetzt())
            platte.lege(namen[platz], Data("kaputt".utf8))
            for nummer in 0..<4 {
                XCTAssertEqual(ablage.schreibe(Zettel(["n\(nummer)"]), jetzt: try jetzt()), .gespeichert)
                XCTAssertTrue(platte.enthaelt(Data("kaputt".utf8)), "Platz \(platz), beim Weiterruecken verloren")
            }
        }
    }

    func testAlleHundertNamenVergeben() throws {
        let zeit = try jetzt()
        let stamm = "zettel-kaputt-2027-03-28T14-05-37"
        let platte = MerkPlatte(["zettel.json": Data("kaputt".utf8), "zettel-1.json": try gut("s1")])
        platte.lege(stamm + ".json", Data("1".utf8))
        for nummer in 2...99 {
            platte.lege("\(stamm)-\(nummer).json", Data("\(nummer)".utf8))
        }
        let voll = MerkPlatte(platte.dateien)
        voll.lege(stamm + "-100.json", Data("100".utf8))

        var geht = ablage(platte)
        XCTAssertEqual(geht.lies(jetzt: zeit).meldungen.first?.liegtJetztUnter, stamm + "-100.json")
        XCTAssertEqual(geht.schreibe(Zettel(["neu"]), jetzt: zeit), .gespeichert)

        var gehtNicht = ablage(voll)
        XCTAssertEqual(gehtNicht.lies(jetzt: zeit).ergebnis, .da(Zettel(["s1"]), letzteAenderungFehlt: true))
        let vorher = voll.dateien
        XCTAssertEqual(
            gehtNicht.schreibe(Zettel(["neu"]), jetzt: zeit),
            .nichtGespeichert(.platte(Plattenfehler(art: .gibtEsSchon, nummer: 0))))
        XCTAssertEqual(voll.dateien, vorher)
    }

    func testAlleHundertKopienDesAltenFormatsVergeben() throws {
        let zeit = try jetzt()
        let alt = Zettel.altesFormat(["alt"])
        let platte = MerkPlatte(["zettel.json": alt, "zettel-format-1.json": Data("1".utf8)])
        for nummer in 2...99 {
            platte.lege("zettel-format-1-\(nummer).json", Data("\(nummer)".utf8))
        }
        let voll = MerkPlatte(platte.dateien)
        voll.lege("zettel-format-1-100.json", Data("100".utf8))
        var geht = ablage(platte)
        _ = geht.lies(jetzt: zeit)
        XCTAssertEqual(geht.schreibe(Zettel(["neu"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(platte.dateien["zettel-format-1-100.json"], alt)
        var gehtNicht = ablage(voll)
        _ = gehtNicht.lies(jetzt: zeit)
        XCTAssertEqual(
            gehtNicht.schreibe(Zettel(["neu"]), jetzt: zeit),
            .nichtGespeichert(.platte(Plattenfehler(art: .gibtEsSchon, nummer: 0))))
        XCTAssertEqual(voll.dateien["zettel.json"], alt, "ohne Kopie wird nicht im neuen Format geschrieben")
    }

    func testDasAlteFormatVonVorhinZaehltNichtMehr() throws {
        let zeit = try jetzt()
        let platte = MerkPlatte(["zettel.json": Zettel.altesFormat(["alt"])])
        var ablage = ablage(platte)
        _ = ablage.lies(jetzt: zeit)
        platte.lege("zettel.json", try gut("neues Format"))
        _ = ablage.lies(jetzt: zeit)
        XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(Set(platte.dateien.keys), ["zettel.json", "zettel-1.json"])
    }

    func testVorDemLesenWirdNichtsGeschrieben() throws {
        let platte = try gefuellt(2)
        let vorher = platte.dateien
        var frisch = ablage(platte)
        XCTAssertEqual(frisch.schreibe(Zettel(["neu"]), jetzt: try jetzt()), .nichtGespeichert(.nichtGelesen))
        XCTAssertEqual(platte.dateien, vorher)
    }

    // MARK: Alle Kombinationen aus vier Dateien

    private enum Lage: CaseIterable {
        case gut, fehlt, kaputt, halb, leer, fremd, neueresFormat, falschesFeld, gesperrt
    }

    private func inhalt(_ lage: Lage, platz: Int) throws -> Data? {
        switch lage {
        case .gut, .gesperrt: return try gut("stand\(platz)")
        case .fehlt: return nil
        case .kaputt: return Data([0xFF, 0x00, 0x7B, UInt8(platz)])
        case .halb: return try gut("stand\(platz)").prefix(17 + platz)
        case .leer: return Data()
        case .fremd: return Data(#"{"farbe":"rot","platz":\#(platz)}"#.utf8)
        case .neueresFormat: return Data(#"{"format":3,"zeilen":["\#(platz)"],"farbe":"rot"}"#.utf8)
        case .falschesFeld: return Data(#"{"format":2,"zeilen":\#(platz)}"#.utf8)
        }
    }

    func testAlleKombinationenAusVierDateien() throws {
        let zeit = try jetzt()
        var geprueft = 0
        for lagen in alleLagen() {
            let platte = MerkPlatte()
            var kaputte: [Data] = []
            var gute: [Data] = []
            var gesperrtePlaetze = 0
            for (platz, lage) in lagen.enumerated() {
                let daten = try inhalt(lage, platz: platz)
                platte.lege(namen[platz], daten)
                switch lage {
                case .gut:
                    gute.append(try XCTUnwrap(daten))
                case .gesperrt:
                    platte.gesperrt.insert(namen[platz])
                    gesperrtePlaetze += platz > 0 ? 1 : 0
                case .fehlt:
                    break
                default:
                    kaputte.append(try XCTUnwrap(daten))
                }
            }
            let vorher = platte.dateien
            let bezeichnung = "\(lagen)"

            // Was herauskommen muss, hier unabhaengig vom Kern ausgerechnet.
            let ersteGute = lagen.firstIndex(of: .gut) ?? 9
            let ersteGesperrte = lagen.firstIndex(of: .gesperrt) ?? 9
            let erwartet: Gelesen<Zettel>.Ergebnis
            if ersteGesperrte < ersteGute {
                erwartet = .nichtLesbar(vorlaeufig: true)
            } else if ersteGute < 9 {
                erwartet = .da(Zettel(["stand\(ersteGute)"]), letzteAenderungFehlt: ersteGute > 0)
            } else if kaputte.isEmpty {
                erwartet = .neu
            } else {
                erwartet = .nichtLesbar(vorlaeufig: false)
            }

            var ablage = ablage(platte)
            let gelesen = ablage.lies(jetzt: zeit)
            XCTAssertEqual(gelesen.ergebnis, erwartet, bezeichnung)

            if case .nichtLesbar = erwartet {
                XCTAssertEqual(platte.dateien, vorher, "nichts anfassen: \(bezeichnung)")
                XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .nichtGespeichert(.nichtGelesen), bezeichnung)
                XCTAssertEqual(platte.dateien, vorher, "auch danach nichts anfassen: \(bezeichnung)")
                XCTAssertEqual(platte.schreibende, 0, bezeichnung)
                geprueft += 1
                continue
            }

            pruefeUmbenannte(platte, lagen: lagen, vorher: vorher, bezeichnung)
            XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .gespeichert, bezeichnung)
            pruefeUmbenannte(platte, lagen: lagen, vorher: vorher, bezeichnung)
            XCTAssertEqual(platte.dateien["zettel.json"], try gut("neu"), bezeichnung)

            // Die freien Plaetze tragen die juengsten guten Staende, in der richtigen Reihenfolge.
            var aeltere: [Data] = []
            for name in namen.dropFirst() where !platte.gesperrt.contains(name) {
                if let daten = platte.dateien[name] {
                    aeltere.append(daten)
                }
            }
            XCTAssertEqual(aeltere, Array(gute.prefix(3 - gesperrtePlaetze)), bezeichnung)
            geprueft += 1
        }
        XCTAssertEqual(geprueft, 9 * 9 * 9 * 9)
    }

    private func alleLagen() -> [[Lage]] {
        var ergebnis: [[Lage]] = [[]]
        for _ in 0..<4 {
            ergebnis = ergebnis.flatMap { anfang in Lage.allCases.map { anfang + [$0] } }
        }
        return ergebnis
    }

    /// Alles Unlesbare liegt Wort fuer Wort unter einem Namen mit "-kaputt-" da, alles Gesperrte unberuehrt.
    private func pruefeUmbenannte(_ platte: MerkPlatte, lagen: [Lage], vorher: [String: Data], _ bezeichnung: String) {
        for (platz, lage) in lagen.enumerated() {
            switch lage {
            case .gut, .fehlt:
                break
            case .gesperrt:
                XCTAssertEqual(platte.dateien[namen[platz]], vorher[namen[platz]], bezeichnung)
            default:
                let stamm = namen[platz].replacingOccurrences(of: ".json", with: "")
                let neuerName = "\(stamm)-kaputt-2027-03-28T14-05-37.json"
                XCTAssertEqual(platte.dateien[neuerName], vorher[namen[platz]], bezeichnung)
            }
        }
    }

    // MARK: Fehler und Absturz an jeder Stelle

    /// Verschiedene Ausgangslagen, jede als Bauanleitung, damit jeder Versuch frisch beginnt.
    private func ausgangslagen() throws -> [(name: String, bau: () throws -> MerkPlatte, alt: Zettel?)] {
        let kaputt = Data("kaputt".utf8)
        return [
            ("leer", { MerkPlatte() }, nil),
            ("ein Stand", { try self.gefuellt(1) }, Zettel(["s1"])),
            ("zwei Staende", { try self.gefuellt(2) }, Zettel(["s2"])),
            ("alle Plaetze voll", { try self.gefuellt(6) }, Zettel(["s6"])),
            ("Hauptdatei kaputt", {
                let platte = try self.gefuellt(5)
                platte.lege("zettel.json", kaputt)
                return platte
            }, Zettel(["s4"])),
            ("Hauptdatei fehlt", {
                let platte = try self.gefuellt(5)
                platte.lege("zettel.json", nil)
                return platte
            }, Zettel(["s4"])),
            ("letzter Platz kaputt", {
                let platte = try self.gefuellt(5)
                platte.lege("zettel-3.json", kaputt)
                return platte
            }, Zettel(["s5"])),
            ("altes Format", {
                let platte = MerkPlatte()
                platte.lege("zettel.json", Zettel.altesFormat(["alt"]))
                platte.lege("zettel-1.json", Zettel.altesFormat(["aelter"]))
                return platte
            }, Zettel(["alt"])),
        ]
    }

    func testStoerungAnJederStelleBeimSchreiben() throws {
        let zeit = try jetzt()
        let neu = Zettel(["neu"])
        var faelle = 0
        for lage in try ausgangslagen() {
            for stoerung in MerkPlatte.Stoerung.allCases {
                var schritt = 0
                var getroffen = true
                while getroffen {
                    schritt += 1
                    let platte = try lage.bau()
                    let kaputteVorher = platte.dateien.values.filter { $0 == Data("kaputt".utf8) }.count
                    var ablage = ablage(platte)
                    _ = ablage.lies(jetzt: zeit)
                    let davor = platte.schritte
                    platte.stoere(bei: schritt, mit: stoerung)
                    let ergebnis = ablage.schreibe(neu, jetzt: zeit)
                    getroffen = platte.schritte - davor >= schritt
                    let bezeichnung = "\(lage.name), \(stoerung), Schritt \(schritt)"
                    faelle += 1

                    // Nach dem Neustart ist der alte oder der neue Stand ganz da.
                    platte.neustart()
                    let kopie = MerkPlatte(platte.dateien)
                    var danach = self.ablage(kopie)
                    let gelesen = danach.lies(jetzt: zeit).ergebnis
                    pruefeAltOderNeu(gelesen, alt: lage.alt, neu: neu, gespeichert: ergebnis == .gespeichert, bezeichnung)
                    XCTAssertEqual(
                        kopie.dateien.values.filter { $0 == Data("kaputt".utf8) }.count, kaputteVorher,
                        "kaputte Datei verloren: \(bezeichnung)")
                    if !getroffen {
                        XCTAssertEqual(ergebnis, .gespeichert, bezeichnung)
                    }

                    // Dieselbe App macht nach einem Fehler weiter: Beim naechsten Mal klappt es.
                    if !stoerung.beendet {
                        if case .nichtGespeichert(let grund) = ergebnis, grund == .ungewiss || grund == .fremderStand {
                            _ = ablage.lies(jetzt: zeit)
                        }
                        XCTAssertEqual(ablage.schreibe(Zettel(["spaeter"]), jetzt: zeit), .gespeichert, bezeichnung)
                        var ende = self.ablage(platte)
                        XCTAssertEqual(
                            ende.lies(jetzt: zeit).ergebnis, .da(Zettel(["spaeter"]), letzteAenderungFehlt: false), bezeichnung)
                    }
                }
                XCTAssertGreaterThan(schritt, 5, "zu wenige Schritte: \(lage.name)")
            }
        }
        XCTAssertGreaterThan(faelle, 400)
    }

    private func pruefeAltOderNeu(
        _ gelesen: Gelesen<Zettel>.Ergebnis, alt: Zettel?, neu: Zettel, gespeichert: Bool, _ bezeichnung: String
    ) {
        switch gelesen {
        case .neu:
            XCTAssertNil(alt, "alles weg: \(bezeichnung)")
            XCTAssertFalse(gespeichert, "gespeichert gemeldet, aber weg: \(bezeichnung)")
        case .da(let inhalt, _):
            if gespeichert {
                XCTAssertEqual(inhalt, neu, "gespeichert gemeldet, aber alter Stand: \(bezeichnung)")
            }
            XCTAssertTrue(inhalt == neu || inhalt == alt, "weder alt noch neu: \(bezeichnung) \(inhalt)")
        case .nichtLesbar:
            XCTFail("nicht mehr lesbar: \(bezeichnung)")
        }
    }

    func testStoerungAnJederStelleBeimLesen() throws {
        let zeit = try jetzt()
        for lage in try ausgangslagen() {
            for stoerung in MerkPlatte.Stoerung.allCases {
                for schritt in 1...12 {
                    let platte = try lage.bau()
                    let inhalte = platte.dateien.values.sorted { $0.lexicographicallyPrecedes($1) }
                    platte.stoere(bei: schritt, mit: stoerung)
                    var ablage = ablage(platte)
                    let gelesen = ablage.lies(jetzt: zeit).ergebnis
                    let bezeichnung = "\(lage.name), \(stoerung), Schritt \(schritt)"
                    if case .da(let inhalt, _) = gelesen {
                        XCTAssertEqual(inhalt, lage.alt, bezeichnung)
                    }
                    if gelesen == .neu {
                        XCTAssertNil(lage.alt, bezeichnung)
                    }
                    XCTAssertEqual(
                        platte.dateien.values.sorted { $0.lexicographicallyPrecedes($1) }, inhalte,
                        "Lesen hat Inhalt veraendert: \(bezeichnung)")
                    platte.neustart()
                    var danach = self.ablage(platte)
                    let nochmal = danach.lies(jetzt: zeit).ergebnis
                    if let alt = lage.alt {
                        guard case .da(alt, _) = nochmal else {
                            XCTFail("\(bezeichnung): \(nochmal)")
                            continue
                        }
                    } else {
                        XCTAssertEqual(nochmal, .neu, bezeichnung)
                    }
                    XCTAssertEqual(danach.schreibe(Zettel(["neu"]), jetzt: zeit), .gespeichert, bezeichnung)
                }
            }
        }
    }

    func testVieleGescheiterteVersucheSchiebenNichtsHinaus() throws {
        // Immer an derselben Stelle gescheitert: Der jetzige und zwei Staende davor bleiben trotzdem da.
        let zeit = try jetzt()
        for stoerung in MerkPlatte.Stoerung.allCases {
            for schritt in 1...16 {
                let platte = try gefuellt(6)
                for _ in 0..<8 {
                    platte.neustart()
                    var ablage = ablage(platte)
                    _ = ablage.lies(jetzt: zeit)
                    platte.stoere(bei: schritt, mit: stoerung)
                    if ablage.schreibe(Zettel(["neu"]), jetzt: zeit) == .gespeichert {
                        break
                    }
                    if platte.dateien["zettel.json"] != (try gut("s6")) {
                        break
                    }
                    for stand in ["s6", "s5", "s4"] {
                        XCTAssertTrue(platte.enthaelt(try gut(stand)), "\(stand) fehlt: \(stoerung), Schritt \(schritt)")
                    }
                }
            }
        }
    }

    func testVollerSpeicherAendertGarNichts() throws {
        let platte = try gefuellt(5)
        let vorher = platte.dateien
        var ablage = ablage(platte)
        _ = ablage.lies(jetzt: try jetzt())
        platte.stoere(bei: 2, mit: .scheitertHalb)
        XCTAssertEqual(
            ablage.schreibe(Zettel(["neu"]), jetzt: try jetzt()),
            .nichtGespeichert(.platte(Plattenfehler(art: .anderer, nummer: 5))))
        for name in namen {
            XCTAssertEqual(platte.dateien[name], vorher[name])
        }
    }

    // MARK: Einzelne Regeln

    func testFormatnummer() {
        func grund(_ text: String) -> Lesegrund? {
            guard case .unlesbar(let grund) = Befund<Zettel>(Data(text.utf8)) else {
                return nil
            }
            return grund
        }
        XCTAssertNil(grund(#"{"format":1,"zeilen":[]}"#))
        XCTAssertNil(grund(#"{"format":2,"zeilen":[],"farbe":"rot"}"#))
        XCTAssertEqual(grund(#"{"format":0,"zeilen":[]}"#), .keinFormat)
        XCTAssertEqual(grund(#"{"format":-1,"zeilen":[]}"#), .keinFormat)
        XCTAssertEqual(grund(#"{"format":3,"zeilen":[]}"#), .neueresFormat(3))
        XCTAssertEqual(grund(#"{"format":"1","zeilen":[]}"#), .keinFormat)
        XCTAssertEqual(grund(#"{"format":2,"zeilen":[]}"#), .kaputt)
    }

    func testUngewissWennNachDemTauschNichtsMehrLesbarIst() throws {
        let zeit = try jetzt()
        let platte = try gefuellt(2)
        var ablage = ablage(platte)
        _ = ablage.lies(jetzt: zeit)
        // Den Schritt suchen, der die Hauptdatei ersetzt, und danach alles scheitern lassen.
        let probe = MerkPlatte(platte.dateien)
        var probeAblage = self.ablage(probe)
        _ = probeAblage.lies(jetzt: zeit)
        let davor = probe.schritte
        _ = probeAblage.schreibe(Zettel(["neu"]), jetzt: zeit)
        let letzter = probe.schritte - davor
        platte.stoere(bei: letzter, mit: .scheitertVorher)
        platte.stoere(bei: letzter + 1, mit: .scheitertVorher)
        XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .nichtGespeichert(.ungewiss))
        platte.ohneStoerung()
        XCTAssertEqual(ablage.schreibe(Zettel(["x"]), jetzt: zeit), .nichtGespeichert(.nichtGelesen), "zuerst neu lesen")
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .da(Zettel(["neu"]), letzteAenderungFehlt: false))
        XCTAssertEqual(ablage.schreibe(Zettel(["x"]), jetzt: zeit), .gespeichert)
    }

    func testFehlerBeimTauschNachsehenWasWirklichDasteht() throws {
        let zeit = try jetzt()
        let fehler = Schreibergebnis.nichtGespeichert(.platte(Plattenfehler(art: .anderer, nummer: 5)))
        for anzahl in [0, 1, 4] {
            // Zaehlen, wie viele Schritte es sind: Der vorletzte tauscht, der letzte haelt den Namen fest.
            let probe = try gefuellt(anzahl)
            var probeAblage = ablage(probe)
            _ = probeAblage.lies(jetzt: zeit)
            let davor = probe.schritte
            _ = probeAblage.schreibe(Zettel(["neu"]), jetzt: zeit)
            let tausch = probe.schritte - davor - 1

            for (schritt, stoerung, erwartet) in [
                (tausch, MerkPlatte.Stoerung.scheitertVorher, fehler), (tausch, .scheitertNachher, .gespeichert),
                (tausch + 1, .scheitertVorher, .gespeichert), (tausch + 1, .scheitertNachher, .gespeichert),
            ] {
                let platte = try gefuellt(anzahl)
                var ablage = ablage(platte)
                _ = ablage.lies(jetzt: zeit)
                platte.stoere(bei: schritt, mit: stoerung)
                XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), erwartet, "\(anzahl), \(schritt), \(stoerung)")
                XCTAssertEqual(platte.dateien["zettel.json"] == (try gut("neu")), erwartet == .gespeichert)
                XCTAssertEqual(ablage.schreibe(Zettel(["danach"]), jetzt: zeit), .gespeichert, "ohne neu zu lesen")
            }
        }
    }

    func testEinFremderStandWirdNieUeberschrieben() throws {
        let zeit = try jetzt()
        let platte = try gefuellt(3)
        var ablage = ablage(platte)
        _ = ablage.lies(jetzt: zeit)
        platte.lege("zettel.json", try gut("von woanders"))
        let vorher = platte.dateien
        XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .nichtGespeichert(.fremderStand))
        XCTAssertEqual(platte.dateien, vorher)
        XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .nichtGespeichert(.nichtGelesen))
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .da(Zettel(["von woanders"]), letzteAenderungFehlt: false))
    }

    func testHauptdateiWirdWaehrenddessenKaputtOderGesperrt() throws {
        let zeit = try jetzt()
        let platte = try gefuellt(3)
        var ablage = ablage(platte)
        _ = ablage.lies(jetzt: zeit)
        platte.gesperrt = ["zettel.json"]
        let vorher = platte.dateien
        XCTAssertEqual(
            ablage.schreibe(Zettel(["neu"]), jetzt: zeit),
            .nichtGespeichert(.platte(Plattenfehler(art: .gesperrt, nummer: 1))))
        XCTAssertEqual(platte.dateien, vorher)
        platte.gesperrt = []
        platte.lege("zettel.json", Data("kaputt".utf8))
        XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .gespeichert)
        XCTAssertTrue(platte.enthaelt(Data("kaputt".utf8)))
        XCTAssertEqual(platte.dateien["zettel.json"], try gut("neu"))
        XCTAssertEqual(platte.dateien["zettel-1.json"], try gut("s2"))
        // Verschwindet sie ganz, geht es mit dem Stand im Kopf weiter.
        platte.lege("zettel.json", nil)
        XCTAssertEqual(ablage.schreibe(Zettel(["neuer"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(platte.dateien["zettel-1.json"], try gut("s2"))
    }

    func testAltesFormatBekommtEineKopieDieNieUeberschriebenWird() throws {
        let zeit = try jetzt()
        let alt = Zettel.altesFormat(["alt"])
        let platte = MerkPlatte(["zettel.json": alt])
        var ablage = ablage(platte)
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .da(Zettel(["alt"]), letzteAenderungFehlt: false))
        XCTAssertEqual(platte.dateien, ["zettel.json": alt], "Lesen allein legt nichts ab")
        for nummer in 0..<5 {
            XCTAssertEqual(ablage.schreibe(Zettel(["n\(nummer)"]), jetzt: zeit), .gespeichert)
        }
        XCTAssertEqual(platte.dateien["zettel-format-1.json"], alt)
        XCTAssertEqual(platte.dateien.count, 5)

        // Noch einmal ein altes Format, mit anderem Inhalt: eigener Name.
        let anderes = Zettel.altesFormat(["anderes"])
        platte.lege("zettel.json", anderes)
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .da(Zettel(["anderes"]), letzteAenderungFehlt: false))
        XCTAssertEqual(ablage.schreibe(Zettel(["n9"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(platte.dateien["zettel-format-1.json"], alt)
        XCTAssertEqual(platte.dateien["zettel-format-1-2.json"], anderes)

        // Dasselbe alte Format ein zweites Mal: Die Kopie gibt es schon.
        platte.lege("zettel.json", anderes)
        _ = ablage.lies(jetzt: zeit)
        XCTAssertEqual(ablage.schreibe(Zettel(["n10"]), jetzt: zeit), .gespeichert)
        XCTAssertNil(platte.dateien["zettel-format-1-3.json"])
    }

    func testAltesFormatNurAusEinemFrueherenStand() throws {
        let zeit = try jetzt()
        let alt = Zettel.altesFormat(["alt"])
        let platte = MerkPlatte(["zettel.json": Data("kaputt".utf8), "zettel-1.json": alt])
        var ablage = ablage(platte)
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .da(Zettel(["alt"]), letzteAenderungFehlt: true))
        XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(platte.dateien["zettel-format-1.json"], alt)
    }

    func testGesperrteKopieDesAltenFormatsHaeltDasSchreibenAuf() throws {
        let zeit = try jetzt()
        let platte = MerkPlatte(["zettel.json": Zettel.altesFormat(["alt"]), "zettel-format-1.json": Data("x".utf8)])
        platte.gesperrt = ["zettel-format-1.json"]
        var ablage = ablage(platte)
        _ = ablage.lies(jetzt: zeit)
        XCTAssertNotEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(platte.dateien["zettel.json"], Zettel.altesFormat(["alt"]))
        platte.gesperrt = []
        XCTAssertEqual(ablage.schreibe(Zettel(["neu"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(platte.dateien["zettel-format-1-2.json"], Zettel.altesFormat(["alt"]))
    }

    func testZweiKaputteZurSelbenZeitBekommenZweiNamen() throws {
        let zeit = try jetzt()
        let platte = try gefuellt(3)
        for inhalt in ["erste", "zweite", "dritte"] {
            platte.lege("zettel.json", Data(inhalt.utf8))
            var ablage = ablage(platte)
            _ = ablage.lies(jetzt: zeit)
        }
        XCTAssertEqual(platte.dateien["zettel-kaputt-2027-03-28T14-05-37.json"], Data("erste".utf8))
        XCTAssertEqual(platte.dateien["zettel-kaputt-2027-03-28T14-05-37-2.json"], Data("zweite".utf8))
        XCTAssertEqual(platte.dateien["zettel-kaputt-2027-03-28T14-05-37-3.json"], Data("dritte".utf8))
    }

    func testMeldungenFuerDasStartprotokoll() throws {
        let zeit = try jetzt()
        let platte = try gefuellt(4)
        platte.lege("zettel.json", nil)
        platte.lege("zettel-1.json", Data())
        platte.lege("zettel-3.json", try inhalt(.neueresFormat, platz: 3))
        platte.gesperrt = []
        var ablage = ablage(platte)
        let gelesen = ablage.lies(jetzt: zeit)
        XCTAssertEqual(gelesen.ergebnis, .da(Zettel(["s2"]), letzteAenderungFehlt: true))
        XCTAssertEqual(gelesen.meldungen, [
            Dateimeldung(datei: "zettel.json", grund: .fehlt, liegtJetztUnter: nil),
            Dateimeldung(datei: "zettel-1.json", grund: .kaputt, liegtJetztUnter: "zettel-1-kaputt-2027-03-28T14-05-37.json"),
            Dateimeldung(datei: "zettel-3.json", grund: .neueresFormat(3), liegtJetztUnter: "zettel-3-kaputt-2027-03-28T14-05-37.json"),
        ])
    }

    func testMeldungenWennNichtsLesbarIst() throws {
        let zeit = try jetzt()
        let platte = MerkPlatte([
            "zettel.json": Data(), "zettel-1.json": Data("{}".utf8), "zettel-2.json": try gut("x"),
        ])
        platte.gesperrt = ["zettel-2.json"]
        var ablage = ablage(platte)
        let gelesen = ablage.lies(jetzt: zeit)
        XCTAssertEqual(gelesen.ergebnis, .nichtLesbar(vorlaeufig: true))
        XCTAssertEqual(gelesen.meldungen, [
            Dateimeldung(datei: "zettel.json", grund: .kaputt, liegtJetztUnter: nil),
            Dateimeldung(datei: "zettel-1.json", grund: .keinFormat, liegtJetztUnter: nil),
            Dateimeldung(
                datei: "zettel-2.json", grund: .nichtZuOeffnen(Plattenfehler(art: .gesperrt, nummer: 1)), liegtJetztUnter: nil),
        ])
    }

    func testWasSichNichtZuruecklesenLaesstWirdNieGeschrieben() throws {
        struct Luegner: Speicherbar {
            static let format = 1
            var wert: Double
            init(wert: Double) { self.wert = wert }
            init(daten: Data, felder: [String: JSONWert], format: Int) throws { wert = 1 }
            func daten() throws -> Data {
                if wert == 7 {
                    throw CocoaError(.coderInvalidValue)
                }
                return wert == 8 ? Data("kein JSON".utf8) : Data(#"{"format":1}"#.utf8)
            }
        }
        let platte = MerkPlatte()
        var ablage = Ablage<Luegner>(platte: platte, name: "l", fruehereStaende: 3, ohneLesbarenStand: .nichtsAnfassen)
        _ = ablage.lies(jetzt: try jetzt())
        for wert in [2.0, 7, 8] {
            XCTAssertEqual(ablage.schreibe(Luegner(wert: wert), jetzt: try jetzt()), .nichtGespeichert(.nichtDarstellbar))
        }
        XCTAssertEqual(platte.dateien.count, 0)
        XCTAssertEqual(ablage.schreibe(Luegner(wert: 1), jetzt: try jetzt()), .gespeichert)
    }

    // MARK: Kleine Dateien ohne fruehere Staende (zweite Tabelle in T13)

    func testKleineDateiKaputtWirdUmbenanntUndBeginntNeu() throws {
        let zeit = try jetzt()
        let platte = MerkPlatte(["eingabe.json": Data("kaputt".utf8)])
        var ablage = Ablage<Zettel>(platte: platte, name: "eingabe", fruehereStaende: 0, ohneLesbarenStand: .neuBeginnen)
        let gelesen = ablage.lies(jetzt: zeit)
        XCTAssertEqual(gelesen.ergebnis, .neu)
        XCTAssertEqual(gelesen.meldungen.count, 1, "daran erkennt der Aufrufer, dass etwas fehlt")
        XCTAssertEqual(ablage.dateinamen, ["eingabe.json"])
        XCTAssertEqual(ablage.schreibe(Zettel(["a"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(ablage.schreibe(Zettel(["b"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(platte.dateien, [
            "eingabe.json": try gut("b"), "eingabe-kaputt-2027-03-28T14-05-37.json": Data("kaputt".utf8),
        ])
    }

    func testKleineDateiGesperrtBleibtLiegen() throws {
        let zeit = try jetzt()
        let platte = MerkPlatte(["eingabe.json": try gut("a")])
        platte.gesperrt = ["eingabe.json"]
        var ablage = Ablage<Zettel>(platte: platte, name: "eingabe", fruehereStaende: 0, ohneLesbarenStand: .neuBeginnen)
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .nichtLesbar(vorlaeufig: true))
        XCTAssertEqual(ablage.schreibe(Zettel(["b"]), jetzt: zeit), .nichtGespeichert(.nichtGelesen))
        platte.gesperrt = []
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .da(Zettel(["a"]), letzteAenderungFehlt: false))
    }

    func testUmbenennenScheitertDannWirdAuchNichtUeberschrieben() throws {
        let zeit = try jetzt()
        let platte = MerkPlatte(["eingabe.json": Data("kaputt".utf8)])
        var ablage = Ablage<Zettel>(platte: platte, name: "eingabe", fruehereStaende: 0, ohneLesbarenStand: .neuBeginnen)
        platte.stoere(bei: 2, mit: .scheitertVorher)
        let gelesen = ablage.lies(jetzt: zeit)
        XCTAssertEqual(gelesen.ergebnis, .neu)
        XCTAssertEqual(gelesen.meldungen, [Dateimeldung(datei: "eingabe.json", grund: .kaputt, liegtJetztUnter: nil)])
        platte.stoere(bei: 2, mit: .scheitertVorher)
        XCTAssertNotEqual(ablage.schreibe(Zettel(["b"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(platte.dateien, ["eingabe.json": Data("kaputt".utf8)])
        XCTAssertEqual(ablage.schreibe(Zettel(["b"]), jetzt: zeit), .gespeichert)
        XCTAssertTrue(platte.enthaelt(Data("kaputt".utf8)))
    }
}
