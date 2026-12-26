import Foundation
import XCTest
@testable import Kern

/// Jeder Auftrag aus bruecke.md 3.4 an seinen Grenzen, ohne Platte und ohne Warteschlange.
final class HandlungTests: XCTestCase {
    /// Mittwoch, 12:41:33.412. Der Test begann vor vier Tagen.
    private let jetzt = "2027-02-03T12:41:33.412+01:00"
    private let beginn = "2027-01-30T09:10:22.500+01:00"
    private var naechste = 40_000

    private func id(_ nummer: Int) -> String {
        Beispiel.kennung(nummer).uuidString
    }

    private func um(_ uhr: String) -> String {
        "2027-02-03T\(uhr)+01:00"
    }

    private func lage(_ jetzt: String? = nil, _ ort: String = "Europe/Zurich") throws -> Lage {
        var lage = Lage(jetzt: try zeit(jetzt ?? self.jetzt), zone: try testzone(ort))
        lage.umwelt.zucker = .frisch(Messwert(zeit: lage.jetzt, art: .zahl(122)), pfeil: "→", wort: "stabil")
        lage.umwelt.sensorVerbunden = true
        return lage
    }

    private func protokoll() throws -> Protokoll {
        let ab = try zeit(beginn)
        let zeitzonen = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Europe/Zurich"), jetzt: ab.datum))
        var p = Protokoll.leer(jetzt: ab, zeitzonen: zeitzonen)
        p.stand = 7
        p.einrichtung = nil
        p.testBeginn = ab
        p.werte = Wertname.alle.map { Wertstand(name: $0, ab: ab, eingabe: ab, zeilen: [Wertzeile(ab: "00:00", zahlen: $0 == .korrekturbereich ? [100, 110] : [1])], nur: false) }
        p.insulin = [Insulinstand(name: .lyumjev, ab: ab, eingabe: ab, nur: false)]
        p.pumpenuhr = [Pumpenuhrstand(abstand: 60, ab: ab, eingabe: ab, nur: false)]
        p.merker.uhrAntwort = Merker.UhrAntwort(um: ab, iphoneAbstand: 60, vomHinweis: false, nachgefragt: false)
        return p
    }

    private func buche(_ name: String, _ inhalt: String, _ p: Protokoll, _ lage: Lage) throws -> Buchung {
        naechste += 1
        do throws(Ablehnung) {
            let auftrag = try Auftrag(
                daten: auftragstext(name, nummer: naechste, jetzt: lage.jetzt.text, basis: p.stand, inhalt: inhalt), handlungen: .alle)
            return Buchung.buche(auftrag, in: p, lage: lage)
        } catch {
            return .abgelehnt(error)
        }
    }

    /// Muss gehen. Gibt den neuen Stand zurueck.
    private func neu(_ name: String, _ inhalt: String, _ p: Protokoll, _ lage: Lage? = nil, line: UInt = #line) throws -> Protokoll {
        let ergebnis = try buche(name, inhalt, p, lage ?? self.lage())
        guard case .neu(let neu, _) = ergebnis else {
            XCTFail("\(ergebnis)", line: line)
            throw CocoaError(.coderInvalidValue)
        }
        return neu
    }

    /// Muss abgelehnt werden, und zwar genau deswegen. `nil`: Es muss gehen.
    private func pruefe(
        _ grund: Ablehnungsgrund?, _ was: String? = nil, _ name: String, _ inhalt: String, _ p: Protokoll, _ lage: Lage? = nil, line: UInt = #line
    ) throws {
        let ergebnis = try buche(name, inhalt, p, lage ?? self.lage())
        if let grund {
            XCTAssertEqual(ergebnis, .abgelehnt(Ablehnung(grund, was)), inhalt, line: line)
        } else if case .abgelehnt(let ablehnung) = ergebnis {
            XCTFail("\(ablehnung) \(inhalt)", line: line)
        }
    }

    // MARK: Eintragen

    private func mahlzeit(_ zeit: String, dosis: Double = 4, abstand: Int = 0, womit: String = "pumpe", verz: String = "null", gramm: Int = 45) -> String {
        """
        {"id":"\(id(1))","art":"mahlzeit","zeit":"\(zeit)","gramm":\(gramm),"tempo":"normal","essen_abstand":\(abstand),
         "gegen_unterzucker":false,"dosis":\(dosis),"womit":"\(womit)","verzoegert":\(verz)}
        """
    }

    private func korrektur(_ zeit: String) -> String {
        """
        {"id":"\(id(1))","art":"korrektur","zeit":"\(zeit)","gramm":null,"tempo":null,"essen_abstand":null,
         "gegen_unterzucker":false,"dosis":1,"womit":"pumpe","verzoegert":null}
        """
    }

    func testAnlegenAnDenGrenzenDerZeit() throws {
        let p = try protokoll()
        let name = "eintrag_anlegen"
        try pruefe(nil, nil, name, mahlzeit("2027-02-02T00:41:33.412+01:00"), p)
        try pruefe(.zuAlt, "zeit", name, mahlzeit("2027-02-02T00:41:33.411+01:00"), p)
        try pruefe(.zukunft, "zeit", name, mahlzeit(um("12:42:33.413")), p)
        // Bis zu einer Minute voraus gilt als jetzt.
        XCTAssertEqual(try neu(name, mahlzeit(um("12:42:33.412")), p).eintraege.last?.jetzt.zeit.text, jetzt)
        try pruefe(.veraltet, "zeitzone", name, mahlzeit("2027-02-03T12:00:00.000+02:00"), p)
        try pruefe(.gibtEsSchon, "id", name, mahlzeit(um("12:00:00.000")), try neu(name, mahlzeit(um("12:10:00.000")), p), lage())
    }

    func testAnlegenVerzoegert() throws {
        let p = try protokoll()
        let name = "eintrag_anlegen"
        try pruefe(.passtNicht, "womit", name, mahlzeit(jetzt, womit: "pen", verz: #"{"spaeter":1,"dauer_h":2}"#), p)
        try pruefe(.grenze, "verzoegert.spaeter", name, mahlzeit(jetzt, dosis: 2, verz: #"{"spaeter":2.05,"dauer_h":2}"#), p)
        let alles = try neu(name, mahlzeit(jetzt, dosis: 2, verz: #"{"spaeter":2,"dauer_h":2}"#), p).eintraege.last?.jetzt
        XCTAssertEqual(alles?.verzoegert, Verzoegert(spaeter: 2, dauerH: 2, abgebrochen: nil, geplant: nil))
        XCTAssertEqual(alles?.vergleich, .keiner)
        XCTAssertEqual(alles?.ohneVergleich, .verz)
    }

    func testAnlegenRechnetDieEssenszeit() throws {
        let p = try protokoll()
        let essen = try neu("eintrag_anlegen", mahlzeit(jetzt, abstand: -15), p).eintraege.last?.jetzt
        XCTAssertEqual(essen?.essenZeit?.text, um("12:26:33.412"))
        XCTAssertEqual(essen?.essenAbstand, -15)
        XCTAssertNil(try neu("eintrag_anlegen", korrektur(jetzt), p).eintraege.last?.jetzt.essenZeit)
        // Ueber die Zeitumstellung: Das Essen bekommt den Abstand, der dann in derselben Zeitzone gilt.
        let nacht = try neu("eintrag_anlegen", mahlzeit("2027-03-28T01:50:00.000+01:00", abstand: 30), p, lage("2027-03-28T01:51:00.000+01:00"))
        XCTAssertEqual(nacht.eintraege.last?.jetzt.essenZeit?.text, "2027-03-28T03:20:00.000+02:00")
        let nurEssen = """
            {"id":"\(id(1))","art":"nur_essen","zeit":"\(um("12:00:00.000"))","gramm":15,"tempo":"schnell","essen_abstand":null,
             "gegen_unterzucker":true,"dosis":null,"womit":null,"verzoegert":null}
            """
        let ohne = try neu("eintrag_anlegen", nurEssen, p).eintraege.last?.jetzt
        XCTAssertEqual(ohne?.essenZeit?.text, um("12:00:00.000"))
        XCTAssertNil(ohne?.essenAbstand, "nur eine Mahlzeit hat beides")
        XCTAssertNil(ohne?.vergleich)
        XCTAssertNil(ohne?.ohneVergleich)
        XCTAssertTrue(ohne?.gegenUnterzucker ?? false)
    }

    func testWarumEsKeinenVergleichGibt() throws {
        func grund(_ zeit: String, _ aendere: (inout Protokoll, inout Lage) throws -> Void = { _, _ in }) throws -> OhneVergleich? {
            var p = try protokoll()
            var lage = try lage()
            try aendere(&p, &lage)
            let eintrag = try XCTUnwrap(neu("eintrag_anlegen", mahlzeit(zeit), p, lage).eintraege.last?.jetzt)
            XCTAssertEqual(eintrag.vergleich == .rechnet, eintrag.ohneVergleich == .unklar && !lage.umwelt.uhrFalsch)
            return eintrag.vergleich == .rechnet ? nil : eintrag.ohneVergleich
        }
        // Ganze Minuten: 12:26 ist 15 Minuten vor 12:41, egal bei welcher Sekunde.
        XCTAssertNil(try grund(um("12:26:00.000")))
        XCTAssertEqual(try grund(um("12:25:59.999")), .nachtrag)
        XCTAssertEqual(try grund(jetzt) { $1.umwelt.zucker = .alt(letzter: nil) }, .alt)
        XCTAssertEqual(try grund(jetzt) { $1.umwelt.zucker = .waermt(letzter: nil) }, .alt)
        XCTAssertEqual(try grund(jetzt) { lage, umwelt in
            umwelt.umwelt.zucker = .alt(letzter: nil)
            umwelt.umwelt.sensorVerbunden = false
        }, .keinsensor)
        XCTAssertNil(try grund(jetzt) { $1.umwelt.zucker = .frisch(Messwert(zeit: $1.jetzt, art: .tief), pfeil: nil, wort: nil) })
        // Ein Fingertest rettet es, 15 ganze Minuten lang.
        for (test, erwartet) in [("12:26:00.000", nil), ("12:25:59.999", OhneVergleich.alt), ("12:41:33.412", nil)] {
            XCTAssertEqual(try grund(jetzt) { p, lage in
                lage.umwelt.zucker = .alt(letzter: nil)
                p.fingertests = [Beispiel.fingertest(5, zeit: try zeit(self.um(test)), eingabe: lage.jetzt)]
            }, erwartet, test)
        }
        XCTAssertEqual(try grund(jetzt) { p, lage in
            lage.umwelt.zucker = .alt(letzter: nil)
            var geloescht = Beispiel.fingertest(5, zeit: lage.jetzt, eingabe: lage.jetzt)
            geloescht.geloescht = lage.jetzt
            p.fingertests = [geloescht]
        }, .alt)
        // Am ersten Tag lernt Loop noch, auf die Tausendstelsekunde 24 Stunden lang.
        XCTAssertNil(try grund(jetzt) { p, _ in p.testBeginn = try zeit("2027-02-02T12:41:33.412+01:00") })
        XCTAssertEqual(try grund(jetzt) { p, _ in p.testBeginn = try zeit("2027-02-02T12:41:33.413+01:00") }, .lernt)
        XCTAssertEqual(try grund(jetzt) { $1.umwelt.uhrFalsch = true }, .unklar)
        // Feste Reihenfolge: Der erste Grund zaehlt.
        XCTAssertEqual(try grund(um("12:00:00.000")) { p, lage in
            lage.umwelt.zucker = .alt(letzter: nil)
            lage.umwelt.uhrFalsch = true
            p.testBeginn = lage.jetzt
        }, .nachtrag)
        XCTAssertEqual(try grund(jetzt) { p, lage in
            lage.umwelt.uhrFalsch = true
            p.testBeginn = lage.jetzt
        }, .lernt)
    }

    // MARK: Aendern

    /// Eine Mahlzeit um 10:42 mit Loops Zahl und einer Bewertung.
    private func mitVergleich(_ aendere: (inout Eintragsstand) throws -> Void = { _ in }) throws -> Protokoll {
        var p = try protokoll()
        let zeit = try zeit(um("10:42:19.250"))
        var stand = Eintragsstand(
            id: Beispiel.kennung(1), art: .mahlzeit, zeit: zeit, eingabe: zeit, gramm: 45, essenZeit: zeit, tempo: .normal, gegenUnterzucker: false,
            dosis: 4, womit: .pumpe, verzoegert: nil, vergleich: .da,
            loop: Loopzahl(ie: 3.4, ieGenau: 3.41, begrenzt: false, nullGrund: nil, berechnet: zeit, zucker: 122, zuckerZeit: zeit, insulinAktiv: 1, essenAktiv: 0, fingertest: nil, fingertestId: nil),
            ohneVergleich: nil, loopFehler: nil, bewertungen: [Bewertung(zeit: zeit, note: .passend)], geloescht: nil)
        try aendere(&stand)
        p.eintraege = [Eintrag(jetzt: stand, frueher: [])]
        return p
    }

    private func aendern(_ neu: String, weg: Bool = false, staende: Int = 0) -> String {
        #"{"id":"\#(id(1))","beim_oeffnen":{"alte_staende":\#(staende)},"neu":\#(neu),"angekuendigt":{"vergleich_weg":\#(weg)}}"#
    }

    func testAendernMitUndOhneVergleich() throws {
        let p = try mitVergleich()
        // (neu, faellt der Vergleich weg?)
        for (felder, weg) in [
            (#"{"dosis":5}"#, false), (#"{"gramm":50}"#, true), (#"{"tempo":"langsam"}"#, true), (#"{"essen_abstand":5}"#, true),
            (#"{"zeit":"\#(um("10:57:59.999"))"}"#, false), (#"{"zeit":"\#(um("10:58:00.000"))"}"#, true), (#"{"zeit":"\#(um("10:27:00.000"))"}"#, false),
            (#"{"zeit":"\#(um("10:26:59.999"))"}"#, true), (#"{"verzoegert":{"spaeter":1,"dauer_h":2}}"#, true), (#"{"art":"korrektur"}"#, true), (#"{"art":"nur_essen"}"#, true),
        ] {
            try pruefe(.ankuendigung, "vergleich_weg", "eintrag_aendern", aendern(felder, weg: !weg), p)
            let danach = try XCTUnwrap(neu("eintrag_aendern", aendern(felder, weg: weg), p).eintraege.first)
            XCTAssertEqual(danach.frueher, [FruehererStand(bis: try zeit(jetzt), stand: try XCTUnwrap(p.eintraege.first).jetzt)], felder)
            XCTAssertEqual(danach.jetzt.eingabe, p.eintraege.first?.jetzt.eingabe)
            XCTAssertEqual(danach.jetzt.loop == nil, weg, felder)
            XCTAssertEqual(danach.jetzt.bewertungen.count, weg ? 2 : 1, felder)
            XCTAssertEqual(danach.jetzt.bewertungen.last?.note, weg ? nil : .passend, felder)
            let grund: OhneVergleich? = !weg || felder.contains("nur_essen") ? nil : felder.contains("spaeter") ? .verz : .geaendert
            XCTAssertEqual(danach.jetzt.ohneVergleich, grund, felder)
        }
        // Dasselbe noch einmal ist keine Aenderung.
        XCTAssertEqual(try buche("eintrag_aendern", aendern(#"{"dosis":4}"#), p, lage()), .nichtsGeaendert(id: Beispiel.kennung(1)))
    }

    func testVergleichGiltFuerDieErsteUhrzeit() throws {
        // Zweimal um 10 Minuten verschoben sind 20. Es zaehlt die Uhrzeit, zu der Loop gerechnet hat.
        let einmal = try neu("eintrag_aendern", aendern(#"{"zeit":"\#(um("10:52:00.000"))"}"#), try mitVergleich())
        try pruefe(.ankuendigung, "vergleich_weg", "eintrag_aendern", aendern(#"{"zeit":"\#(um("11:02:00.000"))"}"#, staende: 1), einmal)
        try pruefe(nil, nil, "eintrag_aendern", aendern(#"{"zeit":"\#(um("11:02:00.000"))"}"#, weg: true, staende: 1), einmal)
        XCTAssertEqual(einmal.eintraege.first?.vergleichZeit.text, um("10:42:19.250"))
        // Ohne Vergleich gibt es nichts zu verlieren, auch die Bewertung nicht.
        let ohne = try mitVergleich {
            $0.vergleich = .keiner
            $0.ohneVergleich = .nachtrag
            $0.loop = nil
            $0.bewertungen = []
        }
        let danach = try neu("eintrag_aendern", aendern(#"{"gramm":50}"#), ohne).eintraege.first?.jetzt
        XCTAssertEqual(danach?.ohneVergleich, .nachtrag)
        XCTAssertEqual(danach?.bewertungen, [])
        // Ist die letzte Bewertung schon zurueckgenommen, kommt kein zweites `null` dazu.
        let zurueck = try mitVergleich { $0.bewertungen.append(Bewertung(zeit: $0.zeit, note: nil)) }
        XCTAssertEqual(try neu("eintrag_aendern", aendern(#"{"gramm":50}"#, weg: true), zurueck).eintraege.first?.jetzt.bewertungen.count, 2)
    }

    func testAendernWasBeiDerArtNichtGeht() throws {
        let p = try mitVergleich()
        let name = "eintrag_aendern"
        try pruefe(.gibtEsNicht, "id", name, aendern(#"{"dosis":5}"#), try protokoll())
        try pruefe(.passtNicht, "beim_oeffnen", name, aendern(#"{"dosis":5}"#, staende: 1), p)
        try pruefe(.passtNicht, "neu.gegen_unterzucker", name, aendern(#"{"gegen_unterzucker":true}"#), p)
        try pruefe(.passtNicht, "neu.gramm", name, aendern(#"{"art":"korrektur","gramm":30}"#), p)
        try pruefe(.passtNicht, "neu.gramm", name, aendern(#"{"art":"korrektur","tempo":"normal","gramm":30}"#), p)
        try pruefe(.passtNicht, "neu.tempo", name, aendern(#"{"art":"korrektur","tempo":"normal"}"#), p)
        try pruefe(.passtNicht, "neu.essen_abstand", name, aendern(#"{"art":"nur_essen","essen_abstand":5}"#), p)
        try pruefe(.passtNicht, "neu.dosis", name, aendern(#"{"art":"nur_essen","dosis":5}"#), p)
        try pruefe(.passtNicht, "neu.verzoegert", name, aendern(#"{"art":"nur_essen","verzoegert":null}"#), p)
        let korrektur = try mitVergleich {
            $0.art = .korrektur
            $0.gramm = nil
            $0.tempo = nil
            $0.essenZeit = nil
        }
        try pruefe(.passtNicht, "neu.art", name, aendern(#"{"art":"nur_essen"}"#), korrektur)
        try pruefe(nil, nil, name, aendern(#"{"dosis":5}"#), korrektur)
        var geloescht = p
        geloescht.eintraege[0].jetzt.geloescht = try zeit(jetzt)
        try pruefe(.gibtEsNicht, "id", name, aendern(#"{"dosis":5}"#), geloescht)
        // Vom Pen gibt es keinen verzoegerten Bolus. Wegnehmen geht immer.
        let pen = try mitVergleich { $0.womit = .pen }
        try pruefe(.passtNicht, "neu.verzoegert", name, aendern(#"{"verzoegert":{"spaeter":1,"dauer_h":2}}"#, weg: true), pen)
        try pruefe(nil, nil, name, aendern(#"{"verzoegert":null}"#), pen)
        try pruefe(.grenze, "neu.verzoegert.spaeter", name, aendern(#"{"verzoegert":{"spaeter":4.05,"dauer_h":2}}"#, weg: true), p)
        try pruefe(nil, nil, name, aendern(#"{"verzoegert":{"spaeter":4,"dauer_h":2}}"#, weg: true), p)
    }

    func testAufNurEssen() throws {
        let gegessen = try mitVergleich { $0.essenZeit = try zeit(self.um("10:57:19.250")) }
        // Auf dem Bildschirm steht dann eine andere Uhrzeit. Ohne sie weiss der Kern nicht, welche gemeint ist.
        try pruefe(.feld, "neu.zeit", "eintrag_aendern", aendern(#"{"art":"nur_essen"}"#, weg: true), gegessen)
        let danach = try neu("eintrag_aendern", aendern(#"{"art":"nur_essen","zeit":"\#(um("10:57:19.250"))","gegen_unterzucker":true}"#, weg: true), gegessen).eintraege.first?.jetzt
        XCTAssertEqual(danach?.zeit.text, um("10:57:19.250"))
        XCTAssertEqual(danach?.essenZeit, danach?.zeit)
        XCTAssertEqual(try neu("eintrag_aendern", aendern(#"{"art":"nur_essen","zeit":"\#(um("11:10:00.000"))"}"#, weg: true), gegessen).eintraege.first?.jetzt.essenZeit?.text, um("11:10:00.000"))
        XCTAssertEqual([danach?.dosis, danach?.gramm.map(Double.init)], [nil, 45])
        XCTAssertNil(danach?.womit)
        XCTAssertNil(danach?.vergleich)
        XCTAssertNil(danach?.loop)
        XCTAssertTrue(danach?.gegenUnterzucker ?? false)
        // Ein verzoegerter Bolus faellt dabei ganz weg.
        let bolus = try mitVergleich { $0.verzoegert = Verzoegert(spaeter: 1, dauerH: 2, abgebrochen: nil, geplant: nil) }
        XCTAssertNil(try neu("eintrag_aendern", aendern(#"{"art":"nur_essen"}"#, weg: true), bolus).eintraege.first?.jetzt.verzoegert)
        let korrektur = try neu("eintrag_aendern", aendern(#"{"art":"korrektur"}"#, weg: true), gegessen).eintraege.first?.jetzt
        XCTAssertNil(korrektur?.gramm)
        XCTAssertNil(korrektur?.tempo)
        XCTAssertNil(korrektur?.essenZeit)
        XCTAssertEqual(korrektur?.dosis, 4)
    }

    func testEssenszeitWandertMitDerDosis() throws {
        let gegessen = try mitVergleich { $0.essenZeit = try zeit(self.um("10:57:19.250")) }
        func essen(_ felder: String, _ weg: Bool) throws -> String? {
            try neu("eintrag_aendern", aendern(felder, weg: weg), gegessen).eintraege.first?.jetzt.essenZeit?.text
        }
        XCTAssertEqual(try essen(#"{"dosis":5}"#, false), um("10:57:19.250"))
        XCTAssertEqual(try essen(#"{"zeit":"\#(um("10:50:00.000"))"}"#, false), um("11:05:00.000"))
        XCTAssertEqual(try essen(#"{"essen_abstand":-20}"#, true), um("10:22:19.250"))
        XCTAssertEqual(try essen(#"{"zeit":"\#(um("10:50:00.000"))","essen_abstand":0}"#, true), um("10:50:00.000"))
    }

    func testWieWeitZurueckBeimAendern() throws {
        // Der Eintrag ist 40 Stunden alt. 6 Stunden davor geht trotzdem, in ganzen Minuten.
        let alt = try mitVergleich {
            $0.zeit = try zeit("2027-02-01T20:41:33.000+01:00")
            $0.essenZeit = $0.zeit
        }
        try pruefe(nil, nil, "eintrag_aendern", aendern(#"{"zeit":"2027-02-01T14:41:00.000+01:00"}"#, weg: true), alt)
        try pruefe(.zuAlt, "neu.zeit", "eintrag_aendern", aendern(#"{"zeit":"2027-02-01T14:40:59.999+01:00"}"#, weg: true), alt)
        // Ist er jung, reichen 36 Stunden weiter zurueck.
        try pruefe(nil, nil, "eintrag_aendern", aendern(#"{"zeit":"2027-02-02T00:41:33.412+01:00"}"#, weg: true), try mitVergleich())
        try pruefe(.zuAlt, "neu.zeit", "eintrag_aendern", aendern(#"{"zeit":"2027-02-02T00:41:33.411+01:00"}"#, weg: true), try mitVergleich())
        try pruefe(.zukunft, "neu.zeit", "eintrag_aendern", aendern(#"{"zeit":"\#(um("12:42:33.413"))"}"#, weg: true), alt)
    }

    // MARK: Verzoegerter Bolus

    /// 6 IE um 10:00:20, davon 3 ueber 2 Stunden.
    private func verzoegert(_ abgebrochen: String? = nil) throws -> Protokoll {
        try mitVergleich {
            $0.art = .korrektur
            $0.gramm = nil
            $0.tempo = nil
            $0.essenZeit = nil
            $0.zeit = try zeit(self.um("10:00:20.000"))
            $0.dosis = 6
            $0.vergleich = .keiner
            $0.loop = nil
            $0.ohneVergleich = .verz
            $0.bewertungen = []
            $0.verzoegert = Verzoegert(spaeter: 3, dauerH: 2, abgebrochen: nil, geplant: nil)
            if let abgebrochen {
                $0.dosis = 4
                $0.verzoegert = Verzoegert(
                    spaeter: 1, dauerH: 0.67, abgebrochen: try zeit(abgebrochen), geplant: Verzoegert.Geplant(dosis: 6, spaeter: 3, dauerH: 2))
            }
        }
    }

    private func abbrechen(_ zeit: String, _ menge: Double, staende: Int = 0) -> String {
        #"{"id":"\#(id(1))","beim_oeffnen":{"alte_staende":\#(staende)},"abgebrochen":"\#(zeit)","menge":\#(menge)}"#
    }

    func testAbbrechen() throws {
        let p = try verzoegert()
        let name = "eintrag_abbrechen"
        func danach(_ zeit: String, _ menge: Double, _ lage: Lage? = nil) throws -> Verzoegert? {
            let eintrag = try neu(name, abbrechen(zeit, menge), p, lage).eintraege.first?.jetzt
            XCTAssertEqual(eintrag?.dosis, menge)
            return eintrag?.verzoegert
        }
        let geplant = Verzoegert.Geplant(dosis: 6, spaeter: 3, dauerH: 2)
        XCTAssertEqual(try danach(um("10:40:20.000"), 4), Verzoegert(spaeter: 1, dauerH: 0.67, abgebrochen: try zeit(um("10:40:20.000")), geplant: geplant))
        // Weniger als der Sofortteil: Der Rest ist 0, nie weniger.
        XCTAssertEqual(try danach(um("10:01:20.000"), 2.5)?.spaeter, 0)
        // Dieselbe Minute wie der Beginn ist der Beginn. Davor geht nichts.
        XCTAssertEqual(try danach(um("10:00:00.000"), 3)?.abgebrochen?.text, um("10:00:20.000"))
        XCTAssertEqual(try danach(um("10:00:00.000"), 3)?.dauerH, 0)
        try pruefe(.reihenfolge, "abgebrochen", name, abbrechen(um("09:59:59.999"), 3), p)
        // Mit weniger als allem liegt es vor dem geplanten Ende, 12:00:20, in ganzen Minuten.
        XCTAssertEqual(try danach(um("11:59:59.999"), 5.95)?.dauerH, 1.99)
        try pruefe(.reihenfolge, "abgebrochen", name, abbrechen(um("12:00:00.000"), 5.95), p)
        try pruefe(.reihenfolge, "abgebrochen", name, abbrechen(um("12:30:00.000"), 5.95), p)
        // Mit der ganzen Menge zaehlt hoechstens das geplante Ende.
        for zeit in ["12:00:00.000", "12:00:59.000", "12:30:00.000"] {
            XCTAssertEqual(try danach(um(zeit), 6)?.abgebrochen?.text, um("12:00:20.000"), zeit)
        }
        XCTAssertEqual(try danach(um("11:59:00.000"), 6)?.abgebrochen?.text, um("11:59:00.000"))
        XCTAssertEqual(try danach(um("12:00:00.000"), 6, lage(um("12:00:05.000")))?.abgebrochen?.text, um("12:00:05.000"), "nie in der Zukunft")
        try pruefe(.grenze, "menge", name, abbrechen(um("11:00:00.000"), 6.05), p)
        try pruefe(.grenze, "menge", name, abbrechen(um("12:00:00.000"), 6.05), p)
        try pruefe(.reihenfolge, "abgebrochen", name, abbrechen(um("12:01:00.000"), 6.05), p)
        try pruefe(.passtNicht, "beim_oeffnen", name, abbrechen(um("11:00:00.000"), 4, staende: 1), p)
        try pruefe(.passtNicht, "id", name, abbrechen(um("11:00:00.000"), 4), try mitVergleich())
        try pruefe(.zukunft, "abgebrochen", name, abbrechen(um("12:43:00.000"), 6), p)
    }

    /// Waehrend Loop rechnete, hat sie den Eintrag geloescht, oder es gibt keinen Vergleich mehr.
    func testEineZahlDieNiemandMehrBrauchtAendertNichts() throws {
        let zahl = Spielloop.zahl(3, um: try zeit(um("10:42:20.000")))
        let rechnet = try mitVergleich {
            $0.vergleich = .rechnet
            $0.ohneVergleich = .unklar
            $0.loop = nil
            $0.bewertungen = []
        }
        var geloescht = rechnet
        geloescht.eintraege[0].jetzt.geloescht = try zeit(um("11:00:00.000"))
        var geaendert = rechnet
        geaendert.eintraege[0].jetzt.vergleich = .keiner
        geaendert.eintraege[0].jetzt.ohneVergleich = .geaendert
        for (davor, aendert) in [(rechnet, true), (geloescht, false), (geaendert, false), (try mitVergleich(), false)] {
            var p = davor
            XCTAssertEqual(try ZahlEintragen(id: Beispiel.kennung(1), zahl).wende(auf: &p, lage: lage(um("12:00:00.000"))), Beispiel.kennung(1))
            XCTAssertEqual(p != davor, aendert)
        }
    }

    func testAbbruchBerichtigenRechnetAusDemGeplanten() throws {
        let p = try verzoegert(um("10:40:20.000"))
        XCTAssertEqual(try buche("eintrag_abbrechen", abbrechen(um("10:40:20.000"), 4), p, lage()), .nichtsGeaendert(id: Beispiel.kennung(1)))
        let danach = try neu("eintrag_abbrechen", abbrechen(um("11:00:20.000"), 5), p).eintraege.first?.jetzt
        XCTAssertEqual(danach?.verzoegert, Verzoegert(
            spaeter: 2, dauerH: 1, abgebrochen: try zeit(um("11:00:20.000")), geplant: Verzoegert.Geplant(dosis: 6, spaeter: 3, dauerH: 2)))
        // Mehr als jetzt eingetragen, aber nicht mehr als geplant.
        try pruefe(nil, nil, "eintrag_abbrechen", abbrechen(um("11:59:00.000"), 6), p)
        // Menge und Dauer stehen nach einem Abbruch fest.
        try pruefe(.passtNicht, "neu.dosis", "eintrag_aendern", aendern(#"{"dosis":5}"#), p)
        try pruefe(.passtNicht, "neu.verzoegert", "eintrag_aendern", aendern(#"{"verzoegert":null}"#), p)
    }

    func testBeginnEinesAbgebrochenenBolusVerschieben() throws {
        let p = try verzoegert(um("10:40:20.000"))
        func danach(_ zeit: String) throws -> Double? {
            try neu("eintrag_aendern", aendern(#"{"zeit":"\#(zeit)"}"#), p).eintraege.first?.jetzt.verzoegert?.dauerH
        }
        XCTAssertEqual(try danach(um("10:10:20.000")), 0.5)
        XCTAssertEqual(try danach(um("10:40:20.000")), 0)
        try pruefe(.reihenfolge, "neu.zeit", "eintrag_aendern", aendern(#"{"zeit":"\#(um("10:40:20.001"))"}"#), p)
        // Hoechstens 8 Stunden, in ganzen Minuten.
        XCTAssertEqual(try danach(um("02:40:00.000")), 8.01)
        try pruefe(.reihenfolge, "neu.zeit", "eintrag_aendern", aendern(#"{"zeit":"\#(um("02:39:59.999"))"}"#), p)
        // Nicht mehr verzoegert: Der Grund ist ein anderer, der Vergleich kommt nicht wieder.
        let ohne = try neu("eintrag_aendern", aendern(#"{"verzoegert":null}"#), try verzoegert()).eintraege.first?.jetzt
        XCTAssertEqual(ohne?.ohneVergleich, .geaendert)
        XCTAssertNil(ohne?.verzoegert)
    }

    // MARK: Bewerten

    func testBewerten() throws {
        let p = try mitVergleich()
        func bewerte(_ note: String) -> String {
            #"{"id":"\#(id(1))","note":\#(note)}"#
        }
        XCTAssertEqual(try buche("bewerten", bewerte(#""passend""#), p, lage()), .nichtsGeaendert(id: Beispiel.kennung(1)))
        XCTAssertEqual(try neu("bewerten", bewerte("null"), p).eintraege.first?.jetzt.bewertungen.last, Bewertung(zeit: try zeit(jetzt), note: nil))
        XCTAssertEqual(try neu("bewerten", bewerte(#""zu viel""#), p).eintraege.first?.frueher, [], "das ueberschreibt nichts")
        let null = try mitVergleich { $0.loop?.ie = 0 }
        try pruefe(.passtNicht, "note", "bewerten", bewerte(#""zu viel""#), null)
        try pruefe(nil, nil, "bewerten", bewerte(#""zu wenig""#), null)
        try pruefe(nil, nil, "bewerten", bewerte(#""zu viel""#), try mitVergleich { $0.loop?.ie = 0.05 })
        try pruefe(.passtNicht, "note", "bewerten", bewerte(#""zu wenig""#), try mitVergleich { $0.loop?.begrenzt = true })
        try pruefe(.passtNicht, "note", "bewerten", bewerte(#""zu wenig""#), try mitVergleich { $0.vergleich = .keiner })
        try pruefe(.gibtEsNicht, "id", "bewerten", bewerte("null"), try protokoll())
        // Ohne eine Bewertung ist auch nichts zurueckzunehmen.
        XCTAssertEqual(try buche("bewerten", bewerte("null"), try mitVergleich { $0.bewertungen = [] }, lage()), .nichtsGeaendert(id: Beispiel.kennung(1)))
    }

    // MARK: Pumpe

    private func anlegen(_ nummer: Int, _ art: String, _ beginn: String, dauer: Double? = nil, rate: Double? = nil, prozent: Int? = nil) -> String {
        func text(_ zahl: Double?) -> String {
            zahl.map { "\($0)" } ?? "null"
        }
        return #"{"id":"\#(id(nummer))","art":"\#(art)","beginn":"\#(beginn)","dauer_h":\#(text(dauer)),"rate":\#(text(rate)),"prozent":\#(prozent.map(String.init) ?? "null")}"#
    }

    /// „Weniger“ von 08:00:30 bis 10:00:30.
    private func weniger() throws -> Protokoll {
        try neu("pumpe_anlegen", anlegen(1, "weniger", um("08:00:30.000"), dauer: 2, prozent: 50), try protokoll())
    }

    func testPumpeAnlegen() throws {
        let p = try weniger()
        let zeile = try XCTUnwrap(p.pumpe.first)
        XCTAssertEqual(zeile.ende?.text, um("10:00:30.000"))
        XCTAssertEqual(zeile.geplant, zeile.ende)
        XCTAssertNil(zeile.endeEingabe)
        XCTAssertEqual(zeile.eingabe.text, jetzt)
        let pause = try XCTUnwrap(neu("pumpe_anlegen", anlegen(2, "pausiert", um("11:00:00.000")), p).pumpe.last)
        XCTAssertNil(pause.ende)
        XCTAssertNil(pause.geplant)
        // Zwei in derselben Minute: Es zaehlen die Sekunden der neueren, sonst loeste die dritte sie nicht ab.
        var zwei = try neu("pumpe_anlegen", anlegen(3, "pausiert", um("11:00:10.000")), try protokoll())
        zwei = try neu("pumpe_anlegen", anlegen(4, "weniger", um("11:00:40.000"), dauer: 1, prozent: 50), zwei)
        XCTAssertEqual(try neu("pumpe_anlegen", anlegen(5, "pausiert", um("11:00:00.000")), zwei).pumpe.last?.beginn.text, um("11:00:40.000"))
        try pruefe(.feld, "rate", "pumpe_anlegen", anlegen(2, "mehr", um("11:00:00.000"), dauer: 1), p)
        try pruefe(.feld, "rate", "pumpe_anlegen", anlegen(2, "mehr", um("11:00:00.000"), dauer: 1, rate: 1, prozent: 10), p)
        try pruefe(.zuAlt, "beginn", "pumpe_anlegen", anlegen(2, "pausiert", "2027-02-02T00:41:33.411+01:00"), try protokoll())
        try pruefe(.gibtEsSchon, "id", "pumpe_anlegen", anlegen(1, "pausiert", um("11:00:00.000")), p)
        XCTAssertEqual(p.pumpe.first?.beginn.text, um("08:00:30.000"))
    }

    func testUeberschneiden() throws {
        let p = try weniger()
        func neue(_ beginn: String, dauer: Double? = nil) -> String {
            anlegen(2, dauer == nil ? "pausiert" : "mehr", um(beginn), dauer: dauer, rate: dauer == nil ? nil : 1)
        }
        // Beginnt sie, waehrend die andere laeuft, loest sie die ab.
        try pruefe(nil, nil, "pumpe_anlegen", neue("09:00:00.000"), p)
        // Beginnt sie davor: hoechstens 5 Minuten zusammen, auf die Tausendstelsekunde.
        try pruefe(nil, nil, "pumpe_anlegen", neue("07:35:30.000", dauer: 0.5), p)
        try pruefe(.ueberschneidet, id(1), "pumpe_anlegen", neue("07:35:30.001", dauer: 0.5), p)
        try pruefe(.ueberschneidet, id(1), "pumpe_anlegen", neue("07:00:00.000"), p)
        // Hat sie das Ende selbst eingetragen, loest keine andere sie mehr ab.
        let beendet = try neu("pumpe_beenden", #"{"id":"\#(id(1))","ende":"\#(um("09:30:30.000"))"}"#, p)
        try pruefe(nil, nil, "pumpe_anlegen", neue("09:25:30.000"), beendet)
        try pruefe(.ueberschneidet, id(1), "pumpe_anlegen", neue("09:25:29.999"), beendet)
        // Ausser es ist die, die jetzt noch laeuft: Dann hat sie ein Ende eingetragen, das noch kommt.
        let laufend = try neu("pumpe_beenden", #"{"id":"\#(id(1))","ende":"\#(um("09:30:30.000"))"}"#, p, lage(um("09:29:50.000")))
        XCTAssertEqual(laufend.pumpe.first?.ende?.text, um("09:29:50.000"), "bis zu einer Minute voraus gilt als jetzt")
        // Geloeschte zaehlen nicht.
        let geloescht = try neu("pumpe_loeschen", #"{"id":"\#(id(1))"}"#, p)
        try pruefe(nil, nil, "pumpe_anlegen", neue("07:00:00.000"), geloescht)
    }

    func testNachtragenZwischenZweiUmstellungen() throws {
        // „Weniger“ bis 10:00:30, dann eine Pause ab 11:00. Dazwischen passt nur, was vor ihr zu Ende ist.
        let p = try neu("pumpe_anlegen", anlegen(2, "pausiert", um("11:00:00.000")), try weniger())
        try pruefe(nil, nil, "pumpe_anlegen", anlegen(3, "mehr", um("10:30:00.000"), dauer: 0.5, rate: 1), p)
        try pruefe(.ueberschneidet, id(2), "pumpe_anlegen", anlegen(3, "mehr", um("10:30:00.000"), dauer: 1, rate: 1), p)
        try pruefe(.ueberschneidet, id(2), "pumpe_anlegen", anlegen(3, "pausiert", um("10:30:00.000")), p)
        XCTAssertEqual(p.ende(von: try XCTUnwrap(p.pumpe.first))?.text, um("10:00:30.000"))
    }

    func testDieselbeMinuteWieEineAndere() throws {
        // Gewaehlt ist 08:00:00, die andere begann 08:00:30. Gemeint ist dieselbe Zeit, dann loest sie die sofort ab.
        let p = try neu("pumpe_anlegen", anlegen(2, "pausiert", um("08:00:00.000")), try weniger())
        XCTAssertEqual(p.pumpe.last?.beginn.text, um("08:00:30.000"))
        XCTAssertEqual(p.ende(von: try XCTUnwrap(p.pumpe.first))?.text, um("08:00:30.000"))
        XCTAssertEqual(p.umstellung(um: try zeit(um("08:00:30.000")))?.id, Beispiel.kennung(2), "bei gleichem Beginn gilt die spaeter eingetragene")
        let danach = try neu("pumpe_anlegen", anlegen(2, "pausiert", um("08:00:40.000")), try weniger())
        XCTAssertEqual(danach.pumpe.last?.beginn.text, um("08:00:40.000"), "nur wenn sie davor laege")
    }

    func testBeenden() throws {
        let p = try weniger()
        func beende(_ ende: String, _ nummer: Int = 1) -> String {
            #"{"id":"\#(id(nummer))","ende":"\#(um(ende))"}"#
        }
        let danach = try XCTUnwrap(neu("pumpe_beenden", beende("09:00:00.000"), p).pumpe.first)
        XCTAssertEqual(danach.ende?.text, um("09:00:00.000"))
        XCTAssertEqual(danach.endeEingabe?.text, jetzt)
        XCTAssertEqual(danach.geplant?.text, um("10:00:30.000"), "bleibt stehen")
        XCTAssertEqual(try neu("pumpe_beenden", beende("08:00:00.000"), p).pumpe.first?.ende?.text, um("08:00:30.000"), "dieselbe Minute wie der Beginn")
        try pruefe(.reihenfolge, "ende", "pumpe_beenden", beende("07:59:59.999"), p)
        try pruefe(nil, nil, "pumpe_beenden", beende("09:59:59.999"), p)
        try pruefe(.reihenfolge, "ende", "pumpe_beenden", beende("10:00:00.000"), p)
        try pruefe(.gibtEsNicht, "id", "pumpe_beenden", beende("09:00:00.000", 9), p)
        // Ein zweites Mal geht nicht.
        try pruefe(.passtNicht, "id", "pumpe_beenden", beende("08:30:00.000"), try neu("pumpe_beenden", beende("09:00:00.000"), p))
        // Hat eine andere sie um hoechstens 4 ganze Minuten gekuerzt, gibt es den Knopf noch.
        for (beginn, geht) in [("09:56:00.000", true), ("09:55:59.999", false)] {
            let gekuerzt = try neu("pumpe_anlegen", anlegen(2, "mehr", um(beginn), dauer: 0.5, rate: 1), p)
            try pruefe(geht ? nil : .passtNicht, geht ? nil : "id", "pumpe_beenden", beende("09:00:00.000"), gekuerzt)
        }
        // Eine Pause nur, solange sie laeuft. Dann aber auch bis jetzt.
        let pause = try neu("pumpe_anlegen", anlegen(2, "pausiert", um("11:00:00.000")), p)
        XCTAssertEqual(try neu("pumpe_beenden", beende("12:41:33.412", 2), pause).pumpe.last?.ende?.text, jetzt)
        let abgeloest = try neu("pumpe_anlegen", anlegen(3, "mehr", um("12:00:00.000"), dauer: 0.5, rate: 1), pause)
        try pruefe(.passtNicht, "id", "pumpe_beenden", beende("11:30:00.000", 2), abgeloest)
        // Wird die neue geloescht, laeuft die Pause weiter.
        let wieder = try neu("pumpe_loeschen", #"{"id":"\#(id(3))"}"#, abgeloest)
        try pruefe(nil, nil, "pumpe_beenden", beende("11:30:00.000", 2), wieder)
        XCTAssertEqual(try buche("pumpe_loeschen", #"{"id":"\#(id(3))"}"#, wieder, lage()), .nichtsGeaendert(id: Beispiel.kennung(3)))
        try pruefe(.gibtEsNicht, "id", "pumpe_loeschen", #"{"id":"\#(id(77))"}"#, wieder)
        try pruefe(.gibtEsNicht, "id", "pumpe_beenden", beende("12:10:00.000", 3), wieder)
    }

    // MARK: Fingertest

    func testFingertestLoeschen() throws {
        var p = try mitVergleich { $0.loop?.fingertestId = Beispiel.kennung(5) }
        p.fingertests = [Beispiel.fingertest(5, zeit: try zeit(um("10:40:00.000")), eingabe: try zeit(um("10:40:00.000")))]
        func loesche(_ weg: [Int]) -> String {
            #"{"id":"\#(id(5))","angekuendigt":{"vergleich_weg":[\#(weg.map { "\"\(id($0))\"" }.joined(separator: ","))]}}"#
        }
        try pruefe(.ankuendigung, "vergleich_weg", "fingertest_loeschen", loesche([]), p)
        try pruefe(.ankuendigung, "vergleich_weg", "fingertest_loeschen", loesche([1, 2]), p)
        let danach = try neu("fingertest_loeschen", loesche([1]), p)
        XCTAssertEqual(danach.fingertests.first?.geloescht?.text, jetzt)
        XCTAssertEqual(danach.eintraege.first?.jetzt.ohneVergleich, .finger)
        XCTAssertNil(danach.eintraege.first?.jetzt.loop)
        XCTAssertEqual(danach.eintraege.first?.jetzt.bewertungen.last?.note, nil)
        XCTAssertEqual(danach.eintraege.first?.frueher.first?.stand, p.eintraege.first?.jetzt)
        var geloescht = p
        geloescht.eintraege[0].jetzt.geloescht = try zeit(jetzt)
        try pruefe(nil, nil, "fingertest_loeschen", loesche([]), geloescht)
        try pruefe(.gibtEsNicht, "id", "fingertest_loeschen", #"{"id":"\#(id(6))","angekuendigt":{"vergleich_weg":[]}}"#, p)
    }

    // MARK: Werte

    private func wert(_ zahl: Double, _ ab: String, wieder: [(String, Double)] = []) -> String {
        let davor = wieder.map { #"{"ab":"\#($0.0)","zeilen":[["00:00",\#($0.1)]]}"# }.joined(separator: ",")
        return #"{"name":"Basalrate","ab":"\#(ab)","zeilen":[["00:00",\#(zahl)]],"angekuendigt":{"gilt_wieder":[\#(davor)]}}"#
    }

    private func basal(_ p: Protokoll) -> [String] {
        p.werte.filter { $0.name == .basalrate }.map { "\($0.ab.text.dropFirst(8).prefix(8)) \($0.zeilen.first?.zahlen.first ?? 0)\($0.nur ? " nur" : "")" }
    }

    func testWertSetzen() throws {
        let p = try protokoll()
        let neuer = try neu("wert_setzen", wert(1.2, um("08:00:00.000")), p)
        XCTAssertEqual(basal(neuer), ["30T09:10 1.0", "03T08:00 1.2"])
        XCTAssertEqual(neuer.werte.last?.eingabe.text, jetzt)
        XCTAssertEqual(neuer.werte.prefix(7).map(\.name), p.werte.map(\.name), "die uebrigen bleiben an ihrem Platz")
        // Derselbe Wert ab derselben Zeit, auch wenn nur die Minute stimmt.
        for ab in ["08:00:00.000", "08:00:59.000"] {
            XCTAssertEqual(try buche("wert_setzen", wert(1.2, um(ab)), neuer, lage()), .nichtsGeaendert(id: nil))
        }
        // Der richtige Beginn war frueher: ein neuer Stand reicht.
        XCTAssertEqual(basal(try neu("wert_setzen", wert(1.2, um("07:00:00.000")), neuer)), ["30T09:10 1.0", "03T08:00 1.2", "03T07:00 1.2"])
        // Er war spaeter: Davor gilt wieder, was vorher galt, und die Rueckfrage hat es angekuendigt.
        try pruefe(.ankuendigung, "gilt_wieder", "wert_setzen", wert(1.2, um("09:00:00.000")), neuer)
        let berichtigt = try neu("wert_setzen", wert(1.2, um("09:00:00.000"), wieder: [(um("08:00:00.000"), 1)]), neuer)
        XCTAssertEqual(basal(berichtigt), ["30T09:10 1.0", "03T08:00 1.2 nur", "03T08:00 1.0 nur", "03T09:00 1.2"])
        // Ein zweites Mal: Es zaehlt nur, was wirklich galt.
        let nochmal = try neu("wert_setzen", wert(1.2, um("10:00:00.000"), wieder: [(um("09:00:00.000"), 1)]), berichtigt)
        XCTAssertEqual(basal(nochmal), ["30T09:10 1.0", "03T08:00 1.2 nur", "03T08:00 1.0 nur", "03T09:00 1.2 nur", "03T09:00 1.0 nur", "03T10:00 1.2"])
    }

    func testBerichtigenHoltJedenAltenStandZurueck() throws {
        // 1,0, ab 06:00 1,1, ab 08:00 1,2, ab 04:00 1,5. Die 1,5 galt aber erst ab 10:00.
        var p = try protokoll()
        for (zahl, ab) in [(1.1, "06:00:00.000"), (1.2, "08:00:00.000"), (1.5, "04:00:00.000")] {
            p = try neu("wert_setzen", wert(zahl, um(ab)), p)
        }
        let wieder = [(um("04:00:00.000"), 1.0), (um("06:00:00.000"), 1.1), (um("08:00:00.000"), 1.2)]
        let danach = try neu("wert_setzen", wert(1.5, um("10:00:00.000"), wieder: wieder), p)
        XCTAssertEqual(basal(danach).suffix(4), ["03T04:00 1.0 nur", "03T06:00 1.1 nur", "03T08:00 1.2 nur", "03T10:00 1.5"])
        for (zeit, zahl) in [("05:00:00.000", 1.0), ("07:00:00.000", 1.1), ("09:00:00.000", 1.2), ("11:00:00.000", 1.5)] {
            XCTAssertEqual(Staende.gilt(danach.werte.filter { $0.name == .basalrate }, um: try KernTests.zeit(um(zeit)))?.zeilen.first?.zahlen, [zahl], zeit)
        }
    }

    func testDerAllerersteStandBehaeltKeinenMerker() throws {
        // Seit Testbeginn falsch eingetragen: Ab wann auch immer sie es berichtigt, ab Testbeginn muss etwas gelten.
        let p = try neu("wert_setzen", wert(1, um("08:00:00.000")), try protokoll())
        XCTAssertEqual(basal(p), ["30T09:10 1.0", "03T08:00 1.0"])
        // Zwei gleiche zur selben Zeit: Es gilt der spaeter eingetragene.
        var zwei = try neu("wert_setzen", wert(1.3, um("08:00:00.000")), try protokoll())
        zwei = try neu("wert_setzen", wert(1.4, um("08:00:00.000")), zwei)
        zwei = try neu("wert_setzen", wert(1.6, um("07:00:00.000")), zwei)
        let danach = try neu("wert_setzen", wert(1.6, um("09:00:00.000"), wieder: [(um("07:00:00.000"), 1), (um("08:00:00.000"), 1.4)]), zwei)
        XCTAssertEqual(basal(danach).suffix(3), ["03T07:00 1.0 nur", "03T08:00 1.4 nur", "03T09:00 1.6"])
    }

    func testFalschAbTestbeginnOderZurSelbenZeit() throws {
        // Ab Testbeginn falsch eingetragen: Davor gilt wieder, was in der Einrichtung stand.
        let p = try neu("wert_setzen", wert(1.2, beginn), try protokoll())
        XCTAssertEqual(basal(p), ["30T09:10 1.0", "30T09:10 1.2"])
        XCTAssertEqual(basal(try neu("wert_setzen", wert(1.2, um("08:00:00.000"), wieder: [(beginn, 1)]), p)), ["30T09:10 1.0", "30T09:10 1.2 nur", "30T09:10 1.0 nur", "03T08:00 1.2"])
        // Zwei ab 08:00, und der zweite galt erst ab 09:00. Der erste ab 08:00 kommt nicht wieder, er war schon ueberschrieben.
        var zwei = try neu("wert_setzen", wert(1.3, um("08:00:00.000")), try protokoll())
        zwei = try neu("wert_setzen", wert(1.4, um("08:00:00.000")), zwei)
        XCTAssertEqual(basal(try neu("wert_setzen", wert(1.4, um("09:00:00.000"), wieder: [(um("08:00:00.000"), 1)]), zwei)).suffix(2), ["03T08:00 1.0 nur", "03T09:00 1.4"])
    }

    func testWertAbTestbeginn() throws {
        let p = try protokoll()
        XCTAssertEqual(try neu("wert_setzen", wert(2, "2027-01-30T09:10:00.000+01:00"), p).werte.last?.ab.text, beginn, "dieselbe Minute")
        try pruefe(.zuAlt, "ab", "wert_setzen", wert(2, "2027-01-30T09:09:59.999+01:00"), p)
        try pruefe(.zukunft, "ab", "wert_setzen", wert(2, um("12:42:33.413")), p)
        for (zeilen, grund) in [
            (#"[["01:00",1]]"#, Ablehnungsgrund.reihenfolge), (#"[["00:00",1],["06:00",1],["06:00",2]]"#, .reihenfolge), (#"[["00:00",1],["07:00",1],["06:00",2]]"#, .reihenfolge),
        ] {
            try pruefe(grund, "zeilen", "wert_setzen", #"{"name":"Basalrate","ab":"\#(jetzt)","zeilen":\#(zeilen),"angekuendigt":{"gilt_wieder":[]}}"#, p)
        }
        let bereich = #"{"name":"Korrekturbereich","ab":"\#(jetzt)","zeilen":[["00:00",ZWEI]],"angekuendigt":{"gilt_wieder":[]}}"#
        try pruefe(nil, nil, "wert_setzen", bereich.replacingOccurrences(of: "ZWEI", with: "110,110"), p)
        try pruefe(.grenze, "zeilen", "wert_setzen", bereich.replacingOccurrences(of: "ZWEI", with: "111,110"), p)
        XCTAssertThrowsError(try [Wertzeile(ab: "00:00", zahlen: [0])].pruefe(.maximalerBolus))
        XCTAssertNoThrow(try [Wertzeile(ab: "00:00", zahlen: [0.05])].pruefe(.maximalerBolus))
    }

    // MARK: Uhr der Pumpe

    private func uhr(_ abstand: Int, ab: String? = nil, beantwortet: String? = nil, _ weg: String) -> String {
        #"{"abstand":\#(abstand),"ab":\#(ab.map { "\"\($0)\"" } ?? "null"),"beantwortet":"\#(beantwortet ?? jetzt)","weg":"\#(weg)"}"#
    }

    func testPumpenuhr() throws {
        let p = try protokoll()
        try pruefe(nil, nil, "pumpenuhr_setzen", uhr(780, "hinweis"), p)
        try pruefe(.grenze, "abstand", "pumpenuhr_setzen", uhr(781, "hinweis"), p)
        try pruefe(nil, nil, "pumpenuhr_setzen", uhr(-660, "hinweis"), p)
        try pruefe(.grenze, "abstand", "pumpenuhr_setzen", uhr(-661, "hinweis"), p)
        // Ohne `ab` gilt es ab der Antwort, nicht ab dem Speichern.
        XCTAssertEqual(try neu("pumpenuhr_setzen", uhr(90, beantwortet: um("08:00:12.000"), "hinweis"), p).pumpenuhr.last?.ab.text, um("08:00:12.000"))
        XCTAssertEqual(try neu("pumpenuhr_setzen", uhr(90, ab: um("07:00:00.000"), beantwortet: um("08:00:12.000"), "einstellungen"), p).pumpenuhr.last?.ab.text, um("07:00:00.000"))
        try pruefe(.zukunft, "beantwortet", "pumpenuhr_setzen", uhr(90, ab: um("07:00:00.000"), beantwortet: um("12:43:00.000"), "hinweis"), p)
        // Vom Hinweis nie eine Berichtigung: Derselbe Abstand schreibt keinen Stand.
        let anders = try neu("pumpenuhr_setzen", uhr(90, ab: um("07:00:00.000"), "einstellungen"), p)
        XCTAssertEqual(try neu("pumpenuhr_setzen", uhr(90, ab: um("09:00:00.000"), "hinweis"), anders).pumpenuhr, anders.pumpenuhr)
        XCTAssertEqual(try neu("pumpenuhr_setzen", uhr(90, ab: um("09:00:00.000"), "einstellungen"), anders).pumpenuhr.map(\.abstand), [60, 90, 60, 90])
    }

    func testMerkerNachDerAntwort() throws {
        let p = try protokoll()
        func merker(_ inhalt: String, _ p: Protokoll, _ lage: Lage? = nil) throws -> Merker.UhrAntwort? {
            try neu("pumpenuhr_setzen", inhalt, p, lage).merker.uhrAntwort
        }
        // In den Einstellungen nur nachgesehen: Der ganze Merker bleibt, wie er war.
        XCTAssertEqual(try buche("pumpenuhr_setzen", uhr(60, ab: beginn, "einstellungen"), p, lage()), .nichtsGeaendert(id: nil))
        let geaendert = Merker.UhrAntwort(um: try zeit(jetzt), iphoneAbstand: 60, vomHinweis: false, nachgefragt: false)
        XCTAssertEqual(try merker(uhr(90, "einstellungen"), p), geaendert)
        let ersterHinweis = try neu("pumpenuhr_setzen", uhr(60, "hinweis"), p)
        XCTAssertEqual(ersterHinweis.merker.uhrAntwort, Merker.UhrAntwort(um: try zeit(jetzt), iphoneAbstand: 60, vomHinweis: true, nachgefragt: false))
        var nieGefragt = p
        nieGefragt.merker.uhrAntwort = nil
        XCTAssertEqual(try merker(uhr(60, "hinweis"), nieGefragt)?.nachgefragt, false)
        let spaeter = try lage("2027-02-04T13:00:00.000+01:00")
        XCTAssertEqual(try merker(uhr(60, beantwortet: "2027-02-04T13:00:00.000+01:00", "hinweis"), ersterHinweis, spaeter)?.nachgefragt, true, "zum zweiten Mal vom Hinweis, bei demselben Abstand")
        // Es zaehlt der Abstand bei der Antwort. Sprang das iPhone dazwischen, steht der Hinweis danach wieder da.
        var reise = p
        reise.zeitzonen = try XCTUnwrap(p.zeitzonen.ergaenzt(zone: testzone("Europe/London"), jetzt: zeit(jetzt).datum))
        let london = try lage("2027-02-03T11:41:33.412+00:00", "Europe/London")
        let danach = try neu("pumpenuhr_setzen", uhr(60, beantwortet: jetzt, "hinweis"), reise, london)
        XCTAssertEqual(danach.merker.uhrAntwort?.iphoneAbstand, 60)
        XCTAssertTrue(danach.uhrNeu(london))
        // Steht der Hinweis gerade da, ist auch dieselbe Uhrzeit aus den Einstellungen eine Antwort, und er ist weg.
        let nachgesehen = try neu("pumpenuhr_setzen", uhr(60, ab: beginn, beantwortet: "2027-02-03T11:41:33.412+00:00", "einstellungen"), reise, london)
        XCTAssertEqual(nachgesehen.merker.uhrAntwort?.iphoneAbstand, 0)
        XCTAssertFalse(nachgesehen.uhrNeu(london))
    }

    func testWannDerHinweisDasteht() throws {
        var p = try protokoll()
        let jetzt = try lage()
        XCTAssertFalse(p.uhrNeu(jetzt))
        p.merker.uhrAntwort?.iphoneAbstand = 0
        XCTAssertTrue(p.uhrNeu(jetzt))
        // Noch genau einmal: vom Hinweis, 24 Stunden her, und die Pumpe geht 15 Minuten anders.
        func neu(_ um: String, abstand: Int, vomHinweis: Bool = true, nachgefragt: Bool = false) throws -> Bool {
            p.merker.uhrAntwort = Merker.UhrAntwort(um: try zeit(um), iphoneAbstand: 60, vomHinweis: vomHinweis, nachgefragt: nachgefragt)
            p.pumpenuhr[0].abstand = abstand
            return p.uhrNeu(jetzt)
        }
        let gestern = "2027-02-02T12:41:33.412+01:00"
        XCTAssertTrue(try neu(gestern, abstand: 75))
        XCTAssertTrue(try neu(gestern, abstand: 45))
        XCTAssertFalse(try neu(gestern, abstand: 74))
        XCTAssertFalse(try neu(gestern, abstand: 46))
        XCTAssertFalse(try neu("2027-02-02T12:41:33.413+01:00", abstand: 75))
        // Es zaehlt, wie die Pumpe jetzt geht, nicht wie am Anfang.
        p.pumpenuhr.append(Pumpenuhrstand(abstand: 60, ab: p.geschrieben, eingabe: p.geschrieben, nur: false))
        XCTAssertFalse(try neu(gestern, abstand: 75))
        p.pumpenuhr.removeLast()
        XCTAssertFalse(try neu(gestern, abstand: 75, vomHinweis: false))
        XCTAssertFalse(try neu(gestern, abstand: 75, nachgefragt: true))
        p.merker.uhrAntwort = nil
        XCTAssertTrue(p.uhrNeu(jetzt), "nie gefragt")
    }

    func testInsulin() throws {
        let p = try protokoll()
        let danach = try neu("insulin_setzen", #"{"name":"Fiasp","ab":"\#(um("08:00:00.000"))"}"#, p)
        XCTAssertEqual(danach.insulin.map(\.name), [.lyumjev, .fiasp])
        XCTAssertEqual(danach.insulin.last?.eingabe.text, jetzt)
        XCTAssertEqual(try neu("insulin_setzen", #"{"name":"Fiasp","ab":"\#(um("09:00:00.000"))"}"#, danach).insulin.map(\.name), [.lyumjev, .fiasp, .lyumjev, .fiasp])
    }

    // MARK: Notizen

    private func notiz(_ zeit: String, text: String = "Laufen", _ umstand: String = "null") -> String {
        #"{"id":"\#(id(10))","zeit":"\#(zeit)","seite":"Heute","text":"\#(text)","umstand":\#(umstand)}"#
    }

    private func umstand(_ art: String, _ ende: String? = nil, nummer: Int = 11) -> String {
        #"{"id":"\#(id(nummer))","art":"\#(art)","ende":\#(ende.map { "\"\($0)\"" } ?? "null")}"#
    }

    func testNotizAnlegen() throws {
        let p = try protokoll()
        let name = "notiz_anlegen"
        let danach = try neu(name, notiz(um("10:00:30.000"), text: "  Laufen \\n", umstand("sport", um("10:05:00.000"))), p)
        XCTAssertEqual(danach.notizen.last?.text, "Laufen")
        XCTAssertEqual(danach.notizen.last?.umstand, Beispiel.kennung(11))
        XCTAssertEqual(danach.umstaende.last, Umstand(
            id: Beispiel.kennung(11), art: .sport, beginn: try zeit(um("10:00:30.000")), ende: try zeit(um("10:05:00.000")), eingabe: try zeit(jetzt), geloescht: nil))
        // Fuenf ganze Minuten: 10:00 bis 10:05.
        try pruefe(.reihenfolge, "umstand.ende", name, notiz(um("10:00:30.000"), umstand("sport", um("10:04:59.999"))), p)
        for art in ["schwer", "pod"] {
            try pruefe(.passtNicht, "umstand.ende", name, notiz(um("10:00:30.000"), umstand(art, um("11:00:00.000"))), p)
            try pruefe(nil, nil, name, notiz(um("10:00:30.000"), text: "", umstand(art)), p)
        }
        try pruefe(.zukunft, "umstand.ende", name, notiz(um("10:00:30.000"), umstand("sport", um("12:43:00.000"))), p)
        try pruefe(.feld, "text", name, notiz(jetzt, text: "  "), p)
        try pruefe(.feld, "text", name, notiz(jetzt, text: "", umstand("eigene")), p)
        try pruefe(nil, nil, name, notiz("2027-01-01T00:00:00.000+01:00"), p)
        try pruefe(.gibtEsSchon, "id", name, notiz(jetzt, umstand("sport", nummer: 10)), p)
        try pruefe(.gibtEsSchon, "id", name, notiz(jetzt), danach)
        try pruefe(.gibtEsSchon, "id", name, notiz(jetzt, umstand("sport", nummer: 1)), try mitVergleich())
    }

    func testZuckerAnDerNotiz() throws {
        let p = try protokoll()
        func zucker(_ zeit: String, _ zucker: Zucker) throws -> String? {
            var lage = try lage()
            lage.umwelt.zucker = zucker
            lage.umwelt.zuckerUm = { zeit in
                zeit.uhrzeit.stunde == 10 ? Messwert(zeit: zeit, art: zeit.uhrzeit.minute == 0 ? .zahl(99) : zeit.uhrzeit.minute == 1 ? .tief : .hoch) : nil
            }
            return try neu("notiz_anlegen", notiz(zeit), p, lage).notizen.last?.zucker
        }
        let jetzt = try zeit(self.jetzt)
        func frisch(_ art: Messwert.Art, _ wort: String? = "sinkt") -> Zucker {
            .frisch(Messwert(zeit: jetzt, art: art), pfeil: nil, wort: wort)
        }
        for (art, wort, text) in [
            (Messwert.Art.zahl(69), "sinkt" as String?, "69, tief, sinkt"), (.zahl(70), "sinkt", "70, sinkt"), (.zahl(180), "", "180"), (.zahl(181), nil, "181, hoch"),
            (.tief, "sinkt", "TIEF"), (.hoch, nil, "HOCH"),
        ] {
            XCTAssertEqual(try zucker(self.jetzt, frisch(art, wort)), text)
        }
        XCTAssertEqual(try zucker(um("12:41:00.000"), frisch(.zahl(100))), "100, sinkt", "dieselbe Minute ist jetzt")
        XCTAssertEqual(try zucker(self.jetzt, .alt(letzter: Messwert(zeit: jetzt, art: .zahl(100)))), "kein Wert")
        XCTAssertEqual(try zucker(self.jetzt, .waermt(letzter: nil)), "kein Wert")
        // Zurueckdatiert: der Messwert von damals.
        XCTAssertEqual(try zucker(um("10:00:00.000"), frisch(.zahl(100))), "99 um diese Zeit")
        XCTAssertEqual(try zucker(um("10:01:00.000"), frisch(.zahl(100))), "TIEF um diese Zeit")
        XCTAssertEqual(try zucker(um("10:02:00.000"), frisch(.zahl(100))), "HOCH um diese Zeit")
        XCTAssertEqual(try zucker(um("12:40:59.999"), frisch(.zahl(100))), "kein Wert")
    }

    func testNotizAendern() throws {
        let p = try neu("notiz_anlegen", notiz(um("10:00:00.000"), umstand("sport")), try protokoll(), lage(um("12:00:00.000")))
        func aendere(_ neu: String, text: String = "Laufen", art: String? = "sport", beginn: String = "10:00:00.000", ende: String? = nil) -> String {
            #"{"id":"\#(id(10))","beim_oeffnen":{"text":"\#(text)","art":\#(art.map { "\"\($0)\"" } ?? "null"),"beginn":"\#(um(beginn))","ende":\#(ende.map { "\"\(um($0))\"" } ?? "null")},"neu":\#(neu)}"#
        }
        let name = "notiz_aendern"
        for falsch in [aendere(#"{"text":"x"}"#, text: "Gehen"), aendere(#"{"text":"x"}"#, art: "krank"), aendere(#"{"text":"x"}"#, beginn: "10:00:01.000"), aendere(#"{"text":"x"}"#, ende: "11:00:00.000")] {
            try pruefe(.passtNicht, "beim_oeffnen", name, falsch, p)
        }
        // Ein erstes Ende ergaenzt die Zeile. Die mitgeschickte Kennung bleibt unbenutzt.
        let beendet = try neu(name, aendere(#"{"umstand":\#(umstand("sport", um("11:00:00.000"), nummer: 12))}"#), p)
        XCTAssertEqual(beendet.umstaende.map(\.id), [Beispiel.kennung(11)])
        XCTAssertEqual(beendet.umstaende.first?.ende?.text, um("11:00:00.000"))
        XCTAssertEqual(beendet.notizen.first?.umstand, Beispiel.kennung(11))
        XCTAssertEqual(beendet.notizen.first?.geaendert?.text, jetzt)
        // Ein anderes Ende, eine andere Art oder eine andere Zeit: alte Zeile weg, neue Zeile dazu.
        for (felder, von) in [
            (#"{"umstand":\#(umstand("sport", um("11:30:00.000"), nummer: 12))}"#, beendet), (#"{"umstand":\#(umstand("krank", um("11:00:00.000"), nummer: 12))}"#, beendet),
            (#"{"zeit":"\#(um("09:00:00.000"))","umstand":\#(umstand("sport", um("11:00:00.000"), nummer: 12))}"#, beendet), (#"{"umstand":\#(umstand("sport", nummer: 12))}"#, beendet),
        ] {
            let danach = try neu(name, aendere(felder, ende: "11:00:00.000"), von)
            XCTAssertEqual(danach.umstaende.map { $0.geloescht == nil }, [false, true], felder)
            XCTAssertEqual(danach.notizen.first?.umstand, Beispiel.kennung(12), felder)
            XCTAssertEqual(danach.umstaende.last?.beginn, danach.notizen.first?.zeit, felder)
        }
        // Keine Art mehr.
        let ohne = try neu(name, aendere(#"{"umstand":null}"#), p)
        XCTAssertNil(ohne.notizen.first?.umstand)
        XCTAssertNotNil(ohne.umstaende.first?.geloescht)
        try pruefe(.feld, "text", name, aendere(#"{"text":"","umstand":null}"#), p)
        try pruefe(nil, nil, name, aendere(#"{"text":""}"#), p)
        // Mit der Zeit kommt immer auch der Umstand.
        try pruefe(.feld, "neu.umstand", name, aendere(#"{"zeit":"\#(um("09:00:00.000"))"}"#), p)
        try pruefe(.feld, "neu.umstand", name, aendere(#"{"zeit":"\#(um("09:00:00.000"))","umstand":null}"#), p)
        try pruefe(.zukunft, "neu.zeit", name, aendere(#"{"zeit":"\#(um("12:43:00.000"))","umstand":\#(umstand("sport", nummer: 12))}"#), p)
        // Der Zucker gehoert zur Uhrzeit. Er wird nur neu geholt, wenn sie sich aendert.
        var lage = try lage()
        lage.umwelt.zuckerUm = { Messwert(zeit: $0, art: .zahl(77)) }
        XCTAssertEqual(try neu(name, aendere(#"{"text":"neu"}"#), p, lage).notizen.first?.zucker, "kein Wert")
        XCTAssertEqual(try neu(name, aendere(#"{"zeit":"\#(um("09:00:00.000"))","umstand":\#(umstand("sport", nummer: 12))}"#), p, lage).notizen.first?.zucker, "77 um diese Zeit")
        // Dasselbe noch einmal ist keine Aenderung, auch nicht mit Leerzeichen dahinter.
        XCTAssertEqual(try buche(name, aendere(#"{"text":"Laufen ","umstand":\#(umstand("sport", nummer: 12))}"#), p, lage), .nichtsGeaendert(id: Beispiel.kennung(10)))
        try pruefe(.gibtEsNicht, "id", name, aendere(#"{"text":"x"}"#), try protokoll())
    }

    func testNotizLoeschen() throws {
        let p = try neu("notiz_anlegen", notiz(um("10:00:00.000"), umstand("sport")), try protokoll())
        let danach = try neu("notiz_loeschen", #"{"id":"\#(id(10))"}"#, p)
        XCTAssertEqual(danach.notizen.first?.text, "", "der Text ist wirklich weg")
        XCTAssertEqual(danach.notizen.first?.geloescht?.text, jetzt)
        XCTAssertEqual(danach.umstaende.first?.geloescht?.text, jetzt)
        XCTAssertEqual(try buche("notiz_loeschen", #"{"id":"\#(id(10))"}"#, danach, lage()), .nichtsGeaendert(id: Beispiel.kennung(10)))
        try pruefe(.gibtEsNicht, "id", "notiz_loeschen", #"{"id":"\#(id(12))"}"#, p)
    }

    // MARK: Einrichtung

    func testEinrichtung() throws {
        var p = Protokoll.leer(jetzt: try zeit(beginn), zeitzonen: try protokoll().zeitzonen)
        func setze(_ inhalt: String, _ grund: Ablehnungsgrund? = nil, _ was: String? = nil, line: UInt = #line) throws {
            guard grund == nil else {
                return try pruefe(grund, was, "einrichtung_setzen", inhalt, p, line: line)
            }
            p = try neu("einrichtung_setzen", inhalt, p, line: line)
        }
        func fehlt(_ was: String, line: UInt = #line) throws {
            try setze(#"{"schritt":4}"#, .unvollstaendig, was, line: line)
            try pruefe(.unvollstaendig, was, "einrichtung_fertig", "{}", p, line: line)
        }
        try fehlt("Insulin")
        try setze(#"{"insulin":"Fiasp"}"#)
        try setze(#"{"insulin":null}"#)
        XCTAssertNil(p.einrichtung?.insulin, "„Meins steht nicht hier“")
        try setze(#"{"insulin":"Lyumjev"}"#)
        XCTAssertEqual(p.einrichtung?.insulin, .lyumjev)
        try setze(#"{"schritt":3}"#)
        XCTAssertEqual(p.einrichtung?.schritt, 3)
        for name in Wertname.alle {
            try fehlt(name.rawValue)
            let zahlen = name == .korrekturbereich ? "100,110" : name == .sicherheitsgrenze ? "80" : "10"
            try setze(#"{"wert":{"name":"\#(name.rawValue)","zeilen":[["00:00",\#(zahlen)]]}}"#)
        }
        try setze(#"{"wert":{"name":"Basalrate","zeilen":[["00:00",0.9]]}}"#)
        XCTAssertEqual(p.einrichtung?.werte.count, 7, "ueberschrieben, nicht dazu")
        XCTAssertEqual(p.einrichtung?.werte.last?.zeilen, [Wertzeile(ab: "00:00", zahlen: [0.9])])
        try setze(#"{"wert":{"name":"Basalrate","zeilen":[["01:00",0.9]]}}"#, .reihenfolge, "zeilen")
        try fehlt("Uhr an der Pumpe")
        try setze(#"{"pumpenuhr":781}"#, .grenze, "pumpenuhr")
        try setze(#"{"pumpenuhr":-661}"#, .grenze, "pumpenuhr")
        try setze(#"{"pumpenuhr":780}"#)
        XCTAssertEqual(p.einrichtung?.pumpenuhr, Einrichtung.Uhr(abstand: 780, um: try zeit(jetzt)))
        try setze(#"{"schritt":4}"#)
        XCTAssertTrue(p.werte.isEmpty && p.insulin.isEmpty && p.pumpenuhr.isEmpty, "eine halbe Einrichtung sieht nie fertig aus")

        // Sie wird erst eine Stunde spaeter in London fertig. Der Merker behaelt den Abstand ihrer Antwort.
        let london = try lage("2027-02-03T12:41:33.412+00:00", "Europe/London")
        let fertig = try neu("einrichtung_fertig", "{}", p, london)
        XCTAssertNil(fertig.einrichtung)
        XCTAssertEqual(fertig.testBeginn, london.jetzt)
        XCTAssertEqual(fertig.werte.map(\.name), Wertname.alle)
        XCTAssertTrue(fertig.werte.allSatisfy { $0.ab == london.jetzt && $0.eingabe == london.jetzt && !$0.nur })
        XCTAssertEqual(fertig.insulin, [Insulinstand(name: .lyumjev, ab: london.jetzt, eingabe: london.jetzt, nur: false)])
        XCTAssertEqual(fertig.pumpenuhr, [Pumpenuhrstand(abstand: 780, ab: london.jetzt, eingabe: london.jetzt, nur: false)])
        XCTAssertEqual(fertig.merker.uhrAntwort, Merker.UhrAntwort(um: try zeit(jetzt), iphoneAbstand: 60, vomHinweis: false, nachgefragt: false))
        XCTAssertTrue(fertig.uhrNeu(london))
        try pruefe(.falschePhase, "fertig", "einrichtung_fertig", "{}", fertig)
        try pruefe(.falschePhase, "einrichtung", "hinweis_weg", #"{"hinweis":"aenderung_fehlt"}"#, p)
    }

    func testWasNachherZuTunIst() {
        let abgleich = Set(["eintrag_anlegen", "eintrag_aendern", "eintrag_abbrechen", "eintrag_loeschen", "pumpe_anlegen", "pumpe_beenden", "pumpe_loeschen"])
        let werte = Set(["wert_setzen", "insulin_setzen", "pumpenuhr_setzen", "einrichtung_fertig"])
        for (name, bucht) in Vertrag.eingebaut?.auftraege ?? [:] {
            let art = Handlungen.alle.art(name)
            XCTAssertEqual(art != nil, bucht, name)
            if let art {
                XCTAssertEqual(art.nachher, abgleich.contains(name) ? .abgleich : werte.contains(name) ? .werte : .nichts, name)
            }
        }
    }
}
