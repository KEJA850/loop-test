import Foundation
import XCTest
@testable import Kern

/// Eine Dosis nur fuer die Tests. Den richtigen Auftrag `eintrag_anlegen` mit allen Regeln baut Teil 2.
struct Testdosis: Handlung {
    static let name = "test_dosis"
    static let phase = Phase.bereit

    let id: UUID
    let zeit: Zeitpunkt
    let dosis: Double

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        try p.pruefeNeueKennung(id)
        let zeit = try lage.geprueft(zeit, feld: "zeit", nichtVor: lage.aeltesterEintrag)
        p.eintraege.append(Eintrag(
            jetzt: Eintragsstand(
                id: id, art: .korrektur, zeit: zeit, eingabe: lage.jetzt, gramm: nil, essenZeit: nil, tempo: nil,
                gegenUnterzucker: false, dosis: dosis, womit: .pumpe, verzoegert: nil, vergleich: .rechnet, loop: nil,
                ohneVergleich: .unklar, loopFehler: nil, bewertungen: [], geloescht: nil),
            frueher: []))
        return id
    }
}

/// Dieselben Felder, anderer Name.
struct Zweitdosis: Handlung {
    static let name = "test_dosis_zwei"
    static let phase = Phase.bereit

    let id: UUID
    let zeit: Zeitpunkt
    let dosis: Double

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        nil
    }
}

/// Ein Auftrag mit einem Fehler darin: Er verliert Eintraege.
struct Verlierer: Handlung {
    static let name = "test_verlierer"
    static let phase = Phase.bereit

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        p.eintraege = []
        return nil
    }
}

struct Einrichter: Handlung {
    static let name = "test_einrichten"
    static let phase = Phase.einrichtung

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        p.einrichtung = nil
        p.testBeginn = lage.jetzt
        return nil
    }
}

extension Handlungen {
    static let fuerTests = Handlungen([
        Testdosis.self, Zweitdosis.self, Verlierer.self, Einrichter.self, HinweisWeg.self, BesondererTagSetzen.self, EintragLoeschen.self,
        FingertestAnlegen.self,
    ])
}

/// Schreibt einen Auftrag so, wie die Seite ihn schickt.
func auftragstext(
    _ name: String, nummer: Int, jetzt: String, basis: Int, inhalt: String, folge: Int = 1, bruecke: Int = 1
) -> Data {
    Data("""
        {"bruecke":\(bruecke),"auftrag":"\(name)","nummer":"\(Beispiel.kennung(nummer).uuidString)","jetzt":"\(jetzt)",
         "basis":\(basis),"danach":{"folge":\(folge),"inhalt":null},"inhalt":\(inhalt)}
        """.utf8)
}

final class AuftragTests: XCTestCase {

    private let uhr = "2027-02-03T12:00:00.000+01:00"

    private func lage() throws -> Lage {
        Lage(jetzt: try zeit(uhr), zone: try testzone("Europe/Zurich"))
    }

    private func alt() throws -> Protokoll {
        try Beispiel.protokoll(jetzt: zeit("2027-02-03T11:00:00.000+01:00"))
    }

    private func dosis(
        _ id: Int, nummer: Int = 100, zeit: String = "2027-02-03T11:30:00.000+01:00", jetzt: String? = nil, basis: Int = 7,
        menge: String = "4.05"
    ) -> Data {
        auftragstext(
            "test_dosis", nummer: nummer, jetzt: jetzt ?? uhr, basis: basis,
            inhalt: "{\"id\":\"\(Beispiel.kennung(id).uuidString)\",\"zeit\":\"\(zeit)\",\"dosis\":\(menge)}")
    }

    private func buche(_ daten: Data, in p: Protokoll) throws -> Buchung {
        let lage = try lage()
        do throws(Ablehnung) {
            return Buchung.buche(try Auftrag(daten: daten, handlungen: .fuerTests), in: p, lage: lage)
        } catch {
            return .abgelehnt(error)
        }
    }

    private func abgelehnt(
        _ daten: Data, _ grund: Ablehnungsgrund, _ was: String?, in p: Protokoll? = nil, file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let ergebnis = try buche(daten, in: p ?? alt())
        XCTAssertEqual(ergebnis, .abgelehnt(Ablehnung(grund, was)), file: file, line: line)
    }

    // MARK: Lesen eines Auftrags

    func testAuftragLesen() throws {
        let auftrag = try Auftrag(daten: dosis(11), handlungen: .fuerTests)
        XCTAssertEqual(auftrag.name, "test_dosis")
        XCTAssertEqual(auftrag.nummer, Beispiel.kennung(100))
        XCTAssertEqual(auftrag.jetzt.text, uhr)
        XCTAssertEqual(auftrag.basis, 7)
        XCTAssertEqual(auftrag.danach, Rest(folge: 1, inhalt: nil))
    }

    func testKaputteAuftraege() throws {
        let gut = String(data: dosis(11), encoding: .utf8) ?? ""
        func ersetzt(_ alt: String, _ neu: String) -> Data {
            XCTAssertTrue(gut.contains(alt), alt)
            return Data(gut.replacingOccurrences(of: alt, with: neu).utf8)
        }
        try abgelehnt(Data("kein JSON".utf8), .feld, nil)
        try abgelehnt(Data("[]".utf8), .feld, nil)
        try abgelehnt(ersetzt("\"bruecke\":1", "\"bruecke\":2"), .unbekannt, "bruecke")
        try abgelehnt(ersetzt("\"bruecke\":1,", ""), .unbekannt, "bruecke")
        try abgelehnt(ersetzt("test_dosis", "gibt_es_nicht"), .unbekannt, "auftrag")
        try abgelehnt(ersetzt("test_dosis", "zahl_eintragen"), .nurKern, "auftrag")
        try abgelehnt(ersetzt("\"auftrag\":\"test_dosis\",", ""), .unbekannt, "auftrag")
        try abgelehnt(ersetzt("\"basis\":7", "\"basis\":\"7\""), .feld, "basis")
        try abgelehnt(ersetzt("\"basis\":7", "\"basis\":0"), .grenze, "basis")
        try abgelehnt(ersetzt(uhr, "12:00"), .feld, "jetzt")
        try abgelehnt(ersetzt("\"folge\":1,", ""), .feld, "danach.folge")
        try abgelehnt(ersetzt("\"folge\":1", "\"folge\":-1"), .grenze, "danach.folge")
        try abgelehnt(ersetzt("\"folge\":1", "\"folge\":1000000001"), .grenze, "danach.folge")
        try abgelehnt(ersetzt("\"folge\":1", "\"folge\":9223372036854775807"), .grenze, "danach.folge")
        try abgelehnt(ersetzt(Beispiel.kennung(100).uuidString, "17"), .feld, "nummer")
        try abgelehnt(ersetzt("\"dosis\":4.05", "\"dosis\":\"4\""), .feld, "inhalt.dosis")
        try abgelehnt(ersetzt(",\"dosis\":4.05", ""), .feld, "inhalt.dosis")
        try abgelehnt(ersetzt("+01:00\",\"dosis\"", "Z\",\"dosis\""), .feld, "inhalt.zeit")
        try abgelehnt(ersetzt("\"dosis\":4.05", "\"dosis\":4.05,\"farbe\":1"), .feld, "inhalt.farbe")
        try abgelehnt(ersetzt("\"dosis\":4.05", "\"dosis\":4.05,\"eingabe\":1"), .nurKern, "eingabe")
        try abgelehnt(ersetzt("\"dosis\":4.05", "\"dosis\":4.05,\"neu\":{\"ie\":1}"), .nurKern, "ie")
        try abgelehnt(ersetzt("\"dosis\":4.05", "\"dosis\":4.05,\"neu\":{\"x\":1}"), .feld, "inhalt.neu")
        try abgelehnt(ersetzt("\"folge\":1", "\"folge\":1,\"farbe\":1"), .feld, "danach.farbe")
        try abgelehnt(ersetzt(",\"inhalt\":null", ""), .feld, "danach.inhalt")
        try abgelehnt(ersetzt(Beispiel.kennung(11).uuidString, "aaaaaaaa-0000-4000-8000-000000000001"), .feld, "inhalt.id")
        try abgelehnt(ersetzt(Beispiel.kennung(100).uuidString, "aaaaaaaa-0000-4000-8000-000000000001"), .feld, "nummer")
        try abgelehnt(ersetzt("\"inhalt\":{", "\"inhalt\":[{"), .feld, nil)
        try abgelehnt(auftragstext("test_dosis", nummer: 100, jetzt: uhr, basis: 7, inhalt: "[]"), .feld, "inhalt")
        try abgelehnt(ersetzt("\"dosis\":4.05", "\"dosis\":4.05,\"stand\":1,\"eingabe\":1"), .nurKern, "eingabe")
        guard case .neu(let erster, _) = try buche(ersetzt("\"folge\":1", "\"folge\":0"), in: alt()) else {
            return XCTFail("Folge 0 ist der Anfang und muss gehen")
        }
        XCTAssertEqual(erster.rest.folge, 0)
        try abgelehnt(ersetzt("\"folge\":1,\"inhalt\":null", "\"folge\":1,\"inhalt\":[]"), .feld, "danach.inhalt")
        try abgelehnt(ersetzt("\"folge\":1,\"inhalt\":null", "\"folge\":1,\"inhalt\":{}"), .feld, "danach.inhalt.version")
        func danach(_ inhalt: [String: JSONWert]) -> Data {
            ersetzt("\"folge\":1,\"inhalt\":null", "\"folge\":1,\"inhalt\":" + JSONWert.felder(inhalt).festerText)
        }
        try abgelehnt(danach(Beispiel.eingabe(version: 2)), .feld, "danach.inhalt.version")
        var krumm = Beispiel.eingabe()
        krumm["ansicht"] = .text("morgen")
        try abgelehnt(danach(krumm), .feld, "danach.inhalt.ansicht")
        guard case .neu(let mitRest, _) = try buche(
            danach(Beispiel.eingabe()), in: alt())
        else {
            return XCTFail("was offen bleibt, muss mitgehen")
        }
        XCTAssertEqual(mitRest.rest, Rest(folge: 1, inhalt: Beispiel.eingabe()))
        let langerName = "a" + String(repeating: "x", count: 39) + "zu_lang"
        XCTAssertEqual(Auftrag.name(ersetzt("test_dosis", langerName)), "a" + String(repeating: "x", count: 39))
        XCTAssertNil(Auftrag.nummer(ersetzt(Beispiel.kennung(100).uuidString, "aaaaaaaa-0000-4000-8000-000000000001")))
        XCTAssertEqual(Auftrag.nummer(dosis(11)), Beispiel.kennung(100))
        try abgelehnt(Data(gut.replacingOccurrences(of: "\"danach\"", with: "\"farbe\":1,\"danach\"").utf8), .feld, "farbe")
    }

    func testAbweichung() {
        func felder(_ text: String) -> JSONWert {
            (try? JSONDecoder().decode(JSONWert.self, from: Data(text.utf8))) ?? .null
        }
        func pruefe(_ links: String, _ rechts: String, _ erwartet: String?, line: UInt = #line) {
            XCTAssertEqual(felder(links).abweichung(von: felder(rechts)), erwartet, line: line)
            XCTAssertEqual(felder(rechts).abweichung(von: felder(links)), erwartet, line: line)
        }
        pruefe("{}", "{}", nil)
        pruefe(#"{"a":[1,{"b":2.0}],"c":null}"#, #"{"c":null,"a":[1.0,{"b":2}]}"#, nil)
        pruefe(#"{"a":1}"#, #"{"a":2}"#, ".a")
        pruefe(#"{"a":1}"#, #"{"a":1,"b":null}"#, ".b")
        pruefe(#"{"a":[1,{"b":2,"c":3}]}"#, #"{"a":[1,{"b":2,"c":4}]}"#, ".a[1].c")
        pruefe(#"{"a":[1,2]}"#, #"{"a":[1]}"#, ".a")
        pruefe(#"{"a":[1,2]}"#, #"{"a":[2,2]}"#, ".a[0]")
        pruefe(#"{"a":[]}"#, #"{"a":{}}"#, ".a")
        pruefe(#"{"a":true}"#, #"{"a":1}"#, ".a")
        pruefe(#"{"z":1,"b":1}"#, #"{"z":2,"b":2}"#, ".b")
        pruefe("1", "2", "")
    }

    func testAbdruck() throws {
        // Bekannte Werte fuer FNV-1a mit 64 Bit.
        XCTAssertEqual(Abdruck.fnv1a(Data()), "cbf29ce484222325")
        XCTAssertEqual(Abdruck.fnv1a(Data("a".utf8)), "af63dc4c8601ec8c")
        XCTAssertEqual(Abdruck.fnv1a(Data("foobar".utf8)), "85944171f73967e8")
        XCTAssertEqual(Abdruck.fnv1a(Data([0xD5, 0x6B, 0xB9, 0x53, 0x42, 0x87, 0x08, 0x36])), "0000000000000000")

        let einer = try Auftrag(daten: dosis(11), handlungen: .fuerTests)
        // Die Reihenfolge der Felder, Leerzeichen, Nummer und Uhr zaehlen nicht.
        let anders = auftragstext(
            "test_dosis", nummer: 101, jetzt: "2027-02-03T12:01:00.000+01:00", basis: 9,
            inhalt: "{ \"dosis\": 4.050, \"zeit\":\"2027-02-03T11:30:00.000+01:00\", \"id\":\"\(Beispiel.kennung(11).uuidString)\"}",
            folge: 4)
        XCTAssertEqual(einer.abdruck, try Auftrag(daten: anders, handlungen: .fuerTests).abdruck)
        XCTAssertEqual(einer.abdruck.count, 16)
        XCTAssertNotEqual(einer.abdruck, try Auftrag(daten: dosis(11, menge: "4.1"), handlungen: .fuerTests).abdruck)
        XCTAssertNotEqual(einer.abdruck, try Auftrag(daten: dosis(12), handlungen: .fuerTests).abdruck)
        let andererName = auftragstext(
            "test_dosis_zwei", nummer: 100, jetzt: uhr, basis: 7,
            inhalt: "{\"dosis\":4.05,\"zeit\":\"2027-02-03T11:30:00.000+01:00\",\"id\":\"\(Beispiel.kennung(11).uuidString)\"}")
        XCTAssertNotEqual(einer.abdruck, try Auftrag(daten: andererName, handlungen: .fuerTests).abdruck)
    }

    func testFesterTextFuerDenAbdruck() throws {
        let wert = JSONWert.felder([
            "b": .zahl(4), "a": .zahl(0.05), "ä": .text("\"\\\n\r\t\u{8}\u{c}\u{1}ü/"), "c": .liste([.null, .wahrheit(true), .wahrheit(false)]),
            "z": .felder([:]), "B": .zahl(-12.5), "gross": .zahl(1e20), "klein": .zahl(1e-7),
        ])
        // Derselbe Text wie in modell_kern.py: json.dumps(…, sort_keys=True, ensure_ascii=False, separators=(",", ":"))
        XCTAssertEqual(
            wert.festerText,
            #"{"B":-12.5,"a":0.05,"b":4,"c":[null,true,false],"gross":1e+20,"klein":1e-07,"z":{},"ä":"\"\\\n\r\t\b\f\u0001ü/"}"#)
        XCTAssertEqual(JSONWert.zahl(-0.0).festerText, "0")
        XCTAssertEqual(JSONWert.zahl(9_007_199_254_740_991).festerText, "9007199254740991")
        XCTAssertEqual(JSONWert.text("\u{1f}\u{20}").festerText, #""\u001f ""#)
    }

    // MARK: Buchen als reine Funktion

    func testBuchenGibtDenNeuenStandUndLaesstDenAlten() throws {
        let alt = try alt()
        guard case .neu(let neu, let id) = try buche(dosis(11), in: alt) else {
            return XCTFail("nicht gebucht")
        }
        XCTAssertEqual(id, Beispiel.kennung(11))
        XCTAssertEqual(alt, try self.alt(), "der alte Stand bleibt, wie er war")
        XCTAssertEqual(neu.stand, 8)
        XCTAssertEqual(neu.geschrieben.text, uhr)
        XCTAssertEqual(neu.eintraege.count, 3)
        XCTAssertEqual(neu.eintraege.last?.jetzt.dosis, 4.05)
        XCTAssertEqual(neu.eintraege.last?.jetzt.zeit.text, "2027-02-03T11:30:00.000+01:00")
        XCTAssertEqual(neu.eintraege.last?.jetzt.eingabe.text, uhr)
        XCTAssertEqual(neu.rest, Rest(folge: 1, inhalt: nil), "was offen bleibt, steht im selben Schreibvorgang")
        XCTAssertEqual(neu.gebucht, [GebuchterAuftrag(
            nummer: Beispiel.kennung(100), abdruck: try Auftrag(daten: dosis(11), handlungen: .fuerTests).abdruck, auftrag: "test_dosis",
            id: Beispiel.kennung(11), um: try zeit(uhr))])
        XCTAssertEqual(try buche(dosis(11), in: alt), .neu(neu, id: id), "zweimal gerechnet, zweimal dasselbe")
    }

    func testDieselbeNummer() throws {
        guard case .neu(let neu, _) = try buche(dosis(11), in: alt()) else {
            return XCTFail("nicht gebucht")
        }
        XCTAssertEqual(try buche(dosis(11), in: neu), .schonGebucht(id: Beispiel.kennung(11)), "die alte Standnummer stoert nicht")
        // Auch Stunden spaeter und nach einer Reise ist es noch derselbe Auftrag.
        XCTAssertEqual(
            try buche(dosis(11, jetzt: "2027-02-01T01:00:00.000+05:30"), in: neu), .schonGebucht(id: Beispiel.kennung(11)))
        try abgelehnt(dosis(11, menge: "5"), .nummerVergeben, Beispiel.kennung(11).uuidString, in: neu)
        try abgelehnt(dosis(12, basis: 8), .nummerVergeben, Beispiel.kennung(11).uuidString, in: neu)
        // Neue Nummer, aber die Kennung des Eintrags gibt es schon.
        try abgelehnt(dosis(11, nummer: 101, basis: 8), .gibtEsSchon, "id", in: neu)
    }

    func testNurDieLetztenFuenfzigNummernBleiben() throws {
        var p = try alt()
        for nummer in 0..<60 {
            guard case .neu(let neu, _) = try buche(dosis(200 + nummer, nummer: 500 + nummer, basis: p.stand), in: p) else {
                return XCTFail("nicht gebucht: \(nummer)")
            }
            p = neu
        }
        XCTAssertEqual(p.gebucht.count, 50)
        XCTAssertEqual(p.gebucht.first?.nummer, Beispiel.kennung(510))
        XCTAssertEqual(p.gebucht.last?.nummer, Beispiel.kennung(559))
        XCTAssertEqual(p.eintraege.count, 62)
    }

    func testVeraltet() throws {
        try abgelehnt(dosis(11, basis: 6), .veraltet, "stand")
        try abgelehnt(dosis(11, basis: 8), .veraltet, "stand")
        try abgelehnt(dosis(11, jetzt: "2027-02-02T23:59:59.000+01:00"), .veraltet, "tag")
        try abgelehnt(dosis(11, jetzt: "2027-02-03T12:00:00.000+02:00"), .veraltet, "zeitzone")
        try abgelehnt(dosis(11, jetzt: "2027-02-03T11:56:59.999+01:00"), .veraltet, "uhr")
        try abgelehnt(dosis(11, jetzt: "2027-02-03T12:03:00.001+01:00"), .veraltet, "uhr")
        for geht in ["2027-02-03T11:57:00.000+01:00", "2027-02-03T12:03:00.000+01:00"] {
            guard case .neu = try buche(dosis(11, jetzt: geht), in: alt()) else {
                XCTFail(geht)
                continue
            }
        }
    }

    func testPhase() throws {
        let einrichten = auftragstext("test_einrichten", nummer: 100, jetzt: uhr, basis: 7, inhalt: "{}")
        try abgelehnt(einrichten, .falschePhase, "fertig")
        var p = try alt()
        p.einrichtung = Einrichtung(schritt: 4, insulin: nil, werte: [], pumpenuhr: nil)
        p.testBeginn = nil
        try abgelehnt(dosis(11), .falschePhase, "einrichtung", in: p)
        guard case .neu(let neu, _) = try buche(einrichten, in: p) else {
            return XCTFail("nicht gebucht")
        }
        XCTAssertEqual(neu.testBeginn?.text, uhr)
    }

    func testEinFehlerImAuftragVerliertNichts() throws {
        let kaputt = auftragstext("test_verlierer", nummer: 100, jetzt: uhr, basis: 7, inhalt: "{}")
        guard case .abgelehnt(let ablehnung) = try buche(kaputt, in: alt()) else {
            return XCTFail("der Waechter hat geschlafen")
        }
        XCTAssertEqual(ablehnung.grund, .speichern)
        XCTAssertTrue(ablehnung.was?.contains("eintraege") ?? false, ablehnung.was ?? "")
    }

    // MARK: Zeiten pruefen

    func testZeitGeprueft() throws {
        let lage = try lage()
        func pruefe(_ text: String) throws -> Result<String, Ablehnung> {
            let zeit = try zeit(text)
            return Result { () throws(Ablehnung) in try lage.geprueft(zeit, feld: "zeit", nichtVor: lage.aeltesterEintrag).text }
        }
        XCTAssertEqual(try pruefe("2027-02-03T11:30:00.000+01:00"), .success("2027-02-03T11:30:00.000+01:00"))
        XCTAssertEqual(try pruefe(uhr), .success(uhr))
        XCTAssertEqual(try pruefe("2027-02-03T12:01:00.000+01:00"), .success(uhr), "eine Minute voraus heisst jetzt")
        XCTAssertEqual(try pruefe("2027-02-03T12:01:00.001+01:00"), .failure(Ablehnung(.zukunft, "zeit")))
        XCTAssertEqual(try pruefe("2027-02-02T00:00:00.000+01:00"), .success("2027-02-02T00:00:00.000+01:00"))
        XCTAssertEqual(try pruefe("2027-02-01T23:59:59.999+01:00"), .failure(Ablehnung(.zuAlt, "zeit")))
        XCTAssertEqual(try pruefe("2027-02-03T11:30:00.000+02:00"), .failure(Ablehnung(.veraltet, "zeitzone")))
    }

    func testDosisVonGesternNachDerUmstellung() throws {
        // 28.03.2027, 08:00 Sommerzeit, Dosis von gestern 22:30 Winterzeit.
        let lage = Lage(jetzt: try zeit("2027-03-28T08:00:00.000+02:00"), zone: try testzone("Europe/Zurich"))
        let gestern = try zeit("2027-03-27T22:30:00.000+01:00")
        XCTAssertEqual(try lage.geprueft(gestern, feld: "zeit", nichtVor: lage.aeltesterEintrag), gestern)
        let falsch = try zeit("2027-03-27T22:30:00.000+02:00")
        XCTAssertThrowsError(try lage.geprueft(falsch, feld: "zeit", nichtVor: nil))
    }

    func testVorDerLandungGetipptDanachJa() throws {
        // Um 12:21 in Zuerich getippt, nach der Landung in Indien „Ja“: 12:21 +01:00 bleibt stehen (bruecke.md 2.1).
        var p = try alt()
        let landung = try moment(2027, 2, 3, 19, 0)
        p.zeitzonen = try XCTUnwrap(p.zeitzonen.ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: landung))
        let jetzt = try XCTUnwrap(Zeitpunkt(datum: landung.addingTimeInterval(600), zone: testzone("Asia/Kolkata")))
        let lage = Lage(jetzt: jetzt, zone: try testzone("Asia/Kolkata"))
        func buche(_ zeit: String) throws -> Buchung {
            Buchung.buche(try Auftrag(daten: dosis(11, zeit: zeit, jetzt: jetzt.text), handlungen: .fuerTests), in: p, lage: lage)
        }
        guard case .neu(let neu, _) = try buche("2027-02-03T12:21:07.500+01:00") else {
            return XCTFail("laesst sich nicht mehr speichern")
        }
        XCTAssertEqual(neu.eintraege.last?.jetzt.zeit.text, "2027-02-03T12:21:07.500+01:00")
        XCTAssertEqual(neu.eintraege.last?.jetzt.eingabe.text, "2027-02-04T00:40:00.000+05:30")
        // Neu gewaehlt gilt der Abstand der jetzigen Zone, auch fuer eine Zeit vor dem Flug.
        guard case .neu = try buche("2027-02-03T16:51:00.000+05:30") else {
            return XCTFail("neu gewaehlte Zeit abgelehnt")
        }
        // Verstellt sie eine Zeit aus Zuerich, bleibt sie in Zuercher Zeit, auch wenn sie nach der Landung liegt.
        guard case .neu = try buche("2027-02-03T20:05:00.000+01:00") else {
            return XCTFail("verstellte Zeit abgelehnt")
        }
        XCTAssertEqual(try buche("2027-02-03T12:21:00.000+02:00"), .abgelehnt(Ablehnung(.veraltet, "zeitzone")))
    }

    func testJedeZeitzoneAusDerListeGilt() throws {
        // Zuerich, Indien, Neufundland, wieder Zuerich. In Indien wurde eine Zeit von vor dem Flug nachgetragen.
        var zonen = Zeitzonenliste()
        for (name, monat, tag) in [("Europe/Zurich", 3, 1), ("Asia/Kolkata", 3, 10), ("America/St_Johns", 3, 20), ("Europe/Zurich", 4, 1)] {
            zonen = try XCTUnwrap(zonen.ergaenzt(zone: testzone(name), jetzt: moment(2027, monat, tag, 0, 0)))
        }
        var lage = Lage(jetzt: try zeit("2027-04-02T12:00:00.000+02:00"), zone: try testzone("Europe/Zurich"))
        lage.zeitzonen = zonen
        for text in [
            "2027-03-05T12:00:00.000+01:00", "2027-03-05T12:00:00.000+05:30", "2027-03-05T12:00:00.000-03:30",
            "2027-03-25T12:00:00.000-02:30", "2027-04-02T11:00:00.000+02:00", "2027-04-02T11:00:00.000+05:30",
        ] {
            XCTAssertTrue(lage.passtDerAbstand(try zeit(text)), text)
        }
        // Neufundland hatte am 25.03. schon Sommerzeit, und in Tokio war sie nie.
        for text in ["2027-03-25T12:00:00.000-03:30", "2027-04-02T11:00:00.000+09:00", "2027-04-02T11:00:00.000+01:00"] {
            XCTAssertFalse(lage.passtDerAbstand(try zeit(text)), text)
        }
    }

    func testReihenfolgeDerZeitzonenBeiAbgeleitetenZeiten() throws {
        // Zwei Zonen mit +01:00, die nach dem 28.03. verschieden weitergehen: zuerst die jetzige, dann die juengste.
        // Welche damals galt, zaehlt nicht extra, denn die Seite kennt sie nicht (bruecke.md 2.1).
        func liste(_ namen: [(String, Int)]) throws -> Zeitzonenliste {
            var liste = Zeitzonenliste()
            for (name, tag) in namen {
                liste = try XCTUnwrap(liste.ergaenzt(zone: testzone(name), jetzt: moment(2027, 3, tag, 0, 0)))
            }
            return liste
        }
        let von = try zeit("2027-03-28T01:30:00.000+01:00")
        let sommer = "2027-03-28T04:30:00.000+02:00"
        let winter = "2027-03-28T03:30:00.000+01:00"
        for (jetzige, namen, erwartet) in [
            ("Africa/Lagos", [("Europe/Zurich", 1)], winter),
            ("Asia/Kolkata", [("Africa/Lagos", 1), ("Europe/Zurich", 20), ("Asia/Kolkata", 29)], sommer),
            ("Asia/Kolkata", [("Europe/Zurich", 1), ("Africa/Lagos", 20), ("Asia/Kolkata", 29)], winter),
            ("Asia/Tokyo", [("Africa/Lagos", 1), ("Europe/Zurich", 5), ("Asia/Kolkata", 10), ("Asia/Tokyo", 29)], sommer),
            ("Asia/Tokyo", [("Europe/Zurich", 1), ("Africa/Lagos", 5), ("Asia/Kolkata", 10), ("Asia/Tokyo", 29)], winter),
            ("Asia/Kolkata", [("Europe/Zurich", 1), ("Africa/Lagos", 29), ("Asia/Kolkata", 30)], winter),
            ("Asia/Kolkata", [("Africa/Lagos", 1), ("Europe/Zurich", 29), ("Asia/Kolkata", 30)], sommer),
        ] {
            var lage = Lage(jetzt: try XCTUnwrap(Zeitpunkt(datum: moment(2027, 3, 30, 0, 0), zone: testzone(jetzige))), zone: try testzone(jetzige))
            lage.zeitzonen = try liste(namen)
            XCTAssertEqual(lage.abgeleitet(von: von, plus: .stunden(2))?.text, erwartet, "\(jetzige) \(namen)")
        }
    }

    func testAbgeleiteteZeitBleibtInIhrerZone() throws {
        // Dosis in Zuerich, Essen 30 Minuten spaeter. Berichtigt wird in Indien: Das Essen bleibt in Zuercher Zeit.
        var lage = Lage(jetzt: try zeit("2027-03-28T14:00:00.000+05:30"), zone: try testzone("Asia/Kolkata"))
        var zonen = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Europe/Zurich"), jetzt: moment(2027, 3, 1, 0, 0)))
        zonen = try XCTUnwrap(zonen.ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: moment(2027, 3, 28, 7, 0)))
        lage.zeitzonen = zonen
        func pruefe(_ von: String, _ dauer: Dauer, _ erwartet: String, line: UInt = #line) throws {
            XCTAssertEqual(lage.abgeleitet(von: try zeit(von), plus: dauer)?.text, erwartet, line: line)
        }
        try pruefe("2027-03-27T12:00:00.000+01:00", .minuten(30), "2027-03-27T12:30:00.000+01:00")
        try pruefe("2027-03-27T12:00:00.000+01:00", .minuten(-30), "2027-03-27T11:30:00.000+01:00")
        // Ueber die Umstellung hinweg: Es zaehlt die Zone, nicht nur ihr Abstand.
        try pruefe("2027-03-28T01:30:00.000+01:00", .stunden(2), "2027-03-28T04:30:00.000+02:00")
        try pruefe("2027-03-28T13:00:00.000+05:30", .stunden(2), "2027-03-28T15:00:00.000+05:30")
        // Passen beide, gilt die jetzige. In Lagos gibt es keine Sommerzeit.
        lage = Lage(jetzt: try zeit("2027-03-28T09:30:00.000+01:00"), zone: try testzone("Africa/Lagos"))
        lage.zeitzonen = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Europe/Zurich"), jetzt: moment(2027, 3, 1, 0, 0)))
        try pruefe("2027-03-28T01:30:00.000+01:00", .stunden(2), "2027-03-28T03:30:00.000+01:00")
        // Passt keine der beiden Zonen, bleibt der Abstand stehen.
        try pruefe("2027-03-27T12:00:00.000-03:30", .minuten(30), "2027-03-27T12:30:00.000-03:30")
    }

    // MARK: Die ersten echten Auftraege

    func testDieseAuftraegeKenntDerKernSchon() {
        for name in ["besonderer_tag", "eintrag_loeschen", "fingertest_anlegen", "hinweis_weg"] {
            XCTAssertEqual(Handlungen.alle.art(name)?.name, name)
        }
        XCTAssertNil(Handlungen.alle.art("test_dosis"))
    }

    func testHinweisWeg() throws {
        var p = try alt()
        p.merker.aenderungFehlt = try zeit(uhr)
        let weg = auftragstext("hinweis_weg", nummer: 100, jetzt: uhr, basis: 7, inhalt: #"{"hinweis":"aenderung_fehlt"}"#)
        guard case .neu(let neu, nil) = try buche(weg, in: p) else {
            return XCTFail("nicht gebucht")
        }
        XCTAssertNil(neu.merker.aenderungFehlt)
        XCTAssertEqual(try buche(weg, in: alt()), .nichtsGeaendert(id: nil), "kein Schreiben ohne Aenderung")
        let anderer = auftragstext("hinweis_weg", nummer: 100, jetzt: uhr, basis: 7, inhalt: #"{"hinweis":"zucker_steigt"}"#)
        XCTAssertEqual(try buche(anderer, in: p), .nichtsGeaendert(id: nil))
        try abgelehnt(auftragstext("hinweis_weg", nummer: 100, jetzt: uhr, basis: 7, inhalt: #"{"hinweis":"x"}"#), .feld, "inhalt.hinweis")
    }

    func testBesondererTag() throws {
        var p = try alt()
        p.testBeginn = try zeit("2027-01-20T09:00:00.000+01:00")
        p.tage = [BesondererTag(datum: try XCTUnwrap(Tag(text: "2027-01-30")), besonders: true)]
        func tag(_ datum: String, _ besonders: Bool) -> Data {
            auftragstext("besonderer_tag", nummer: 100, jetzt: uhr, basis: 7, inhalt: "{\"datum\":\"\(datum)\",\"besonders\":\(besonders)}")
        }
        func danach(_ daten: Data) throws -> [String]? {
            guard case .neu(let neu, nil) = try buche(daten, in: p) else {
                return nil
            }
            return neu.tage.map(\.datum.text)
        }
        // Der alte Tag darf nie verschwinden, auch wenn er aelter als vorgestern ist.
        XCTAssertEqual(try danach(tag("2027-02-02", true)), ["2027-01-30", "2027-02-02"])
        XCTAssertEqual(try danach(tag("2027-01-20", true)), ["2027-01-20", "2027-01-30"])
        XCTAssertEqual(try danach(tag("2027-02-03", true)), ["2027-01-30", "2027-02-03"])
        XCTAssertEqual(try danach(tag("2027-01-30", false)), [])
        XCTAssertEqual(try buche(tag("2027-01-30", true), in: p), .nichtsGeaendert(id: nil))
        XCTAssertEqual(try buche(tag("2027-01-31", false), in: p), .nichtsGeaendert(id: nil))
        try abgelehnt(tag("2027-02-04", true), .grenze, "datum", in: p)
        try abgelehnt(tag("2027-01-19", true), .grenze, "datum", in: p)
        try abgelehnt(tag("Gestern", true), .feld, "inhalt.datum", in: p)
        // Ein Eintrag oder eine Pause vor dem Testbeginn erweitert den Bereich.
        p.eintraege[0].jetzt.zeit = try zeit("2027-01-19T23:00:00.000+01:00")
        XCTAssertEqual(try danach(tag("2027-01-19", true)), ["2027-01-19", "2027-01-30"])
        XCTAssertEqual(try danach(tag("2027-02-03", true)), ["2027-01-30", "2027-02-03"], "heute geht immer")
        p.pumpe[0].beginn = try zeit("2027-01-18T23:00:00.000+01:00")
        XCTAssertEqual(try danach(tag("2027-01-18", true)), ["2027-01-18", "2027-01-30"])
    }

    func testEintragLoeschen() throws {
        func loeschen(_ id: Int) -> Data {
            auftragstext("eintrag_loeschen", nummer: 100, jetzt: uhr, basis: 7, inhalt: "{\"id\":\"\(Beispiel.kennung(id).uuidString)\"}")
        }
        guard case .neu(let neu, let id) = try buche(loeschen(1), in: alt()) else {
            return XCTFail("nicht gebucht")
        }
        XCTAssertEqual(id, Beispiel.kennung(1))
        XCTAssertEqual(neu.eintraege.count, 2, "geloescht heisst markiert, nicht weg")
        XCTAssertEqual(neu.eintraege.first?.jetzt.geloescht?.text, uhr)
        XCTAssertNil(neu.eintraege.last?.jetzt.geloescht)
        var schonWeg = neu
        schonWeg.stand = 7
        schonWeg.gebucht = []
        XCTAssertEqual(try buche(loeschen(1), in: schonWeg), .nichtsGeaendert(id: Beispiel.kennung(1)))
        try abgelehnt(loeschen(99), .gibtEsNicht, "id")
        try abgelehnt(loeschen(3), .gibtEsNicht, "id")
    }

    func testFingertestAnlegen() throws {
        func finger(_ wert: Int, id: Int = 11, zeit: String = "2027-02-03T11:59:00.000+01:00") -> Data {
            auftragstext(
                "fingertest_anlegen", nummer: 100, jetzt: uhr, basis: 7,
                inhalt: "{\"id\":\"\(Beispiel.kennung(id).uuidString)\",\"zeit\":\"\(zeit)\",\"wert\":\(wert)}")
        }
        guard case .neu(let neu, let id) = try buche(finger(122), in: alt()) else {
            return XCTFail("nicht gebucht")
        }
        XCTAssertEqual(id, Beispiel.kennung(11))
        XCTAssertEqual(neu.fingertests.last, Fingertest(
            id: Beispiel.kennung(11), zeit: try zeit("2027-02-03T11:59:00.000+01:00"), wert: 122, eingabe: try zeit(uhr), geloescht: nil))
        for geht in [10, 600] {
            guard case .neu = try buche(finger(geht), in: alt()) else {
                XCTFail("\(geht)")
                continue
            }
        }
        try abgelehnt(finger(9), .grenze, "inhalt.wert")
        try abgelehnt(finger(601), .grenze, "inhalt.wert")
        try abgelehnt(finger(122, id: 5), .gibtEsSchon, "id")
        try abgelehnt(finger(122, zeit: "2027-02-01T23:59:59.999+01:00"), .zuAlt, "zeit")
        guard case .neu = try buche(finger(122, zeit: "2027-02-02T00:00:00.000+01:00"), in: alt()) else {
            return XCTFail("36 Stunden muessen gehen")
        }
        try abgelehnt(finger(122, zeit: "2027-02-03T12:05:00.000+01:00"), .zukunft, "zeit")
    }
}
