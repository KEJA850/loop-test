import Foundation
import XCTest
@testable import Kern

final class ProtokollTests: XCTestCase {

    /// Alles, was Swift lesen kann und der Vertrag trotzdem nicht erlaubt.
    func testWerteAusserhalbDerGrenzenSindUnlesbar() throws {
        XCTAssertTrue(Befund<Protokoll>(Data(Self.vollesBeispiel.utf8)).istLesbar)
        let gelesen = try XCTUnwrap(JSONLeser.lies(Data(Self.vollesBeispiel.utf8)))
        func mit(_ liste: String, _ feld: String, _ wert: JSONWert) throws -> Data {
            guard case .felder(var alles) = gelesen, case .liste(var zeilen)? = alles[liste], case .felder(var zeile)? = zeilen.first else {
                throw CocoaError(.coderReadCorrupt)
            }
            zeile[feld] = wert
            zeilen[0] = .felder(zeile)
            alles[liste] = .liste(zeilen)
            return Data(JSONWert.felder(alles).festerText.utf8)
        }
        for (liste, feld, wert) in [("eintraege", "gramm", JSONWert.zahl(251)), ("eintraege", "dosis", .zahl(0.07)), ("fingertests", "wert", .zahl(601)), ("notizen", "seite", .text(""))] {
            XCTAssertFalse(Befund<Protokoll>(try mit(liste, feld, wert)).istLesbar, "\(liste).\(feld)")
        }
        XCTAssertTrue(Befund<Protokoll>(try mit("fingertests", "wert", .zahl(600))).istLesbar)
    }

    /// Ein Stand, in dem jedes Feld einmal gefuellt und, wo es geht, einmal leer ist. Von Hand geschrieben,
    /// nicht vom Kern erzeugt.
    static let vollesBeispiel = """
        {"format":1,"stand":42,"geschrieben":"2027-02-03T13:01:05.061+01:00","test_beginn":"2027-02-01T09:00:00.000+01:00",
         "einrichtung":null,
         "eintraege":[
          {"id":"5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11","art":"mahlzeit","zeit":"2027-02-03T12:30:12.412+01:00",
           "eingabe":"2027-02-03T12:33:40.285+01:00","gramm":60,"essen_zeit":"2027-02-03T12:45:12.412+01:00","tempo":"langsam",
           "gegen_unterzucker":false,"dosis":3.7,"womit":"pumpe",
           "verzoegert":{"spaeter":0.7,"dauer_h":0.5,"abgebrochen":"2027-02-03T13:00:12.412+01:00",
                         "geplant":{"dosis":6,"spaeter":3,"dauer_h":2}},
           "vergleich":"keiner","loop":null,"ohne_vergleich":"verz","loop_fehler":null,
           "bewertungen":[{"zeit":"2027-02-03T12:50:00.000+01:00","note":"zu viel"},{"zeit":"2027-02-03T13:01:05.061+01:00","note":null}],
           "geloescht":null,
           "frueher":[{"bis":"2027-02-03T13:01:05.061+01:00","stand":
            {"id":"5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11","art":"mahlzeit","zeit":"2027-02-03T12:30:12.412+01:00",
             "eingabe":"2027-02-03T12:33:40.285+01:00","gramm":60,"essen_zeit":"2027-02-03T12:45:12.412+01:00","tempo":"normal",
             "gegen_unterzucker":false,"dosis":6,"womit":"pumpe",
             "verzoegert":{"spaeter":3,"dauer_h":2,"abgebrochen":null,"geplant":null},
             "vergleich":"da","ohne_vergleich":null,"loop_fehler":null,
             "loop":{"ie":3.35,"ie_genau":3.3701,"begrenzt":false,"null_grund":null,"berechnet":"2027-02-03T12:33:41.100+01:00",
                     "zucker":122,"zucker_zeit":null,"insulin_aktiv":1.302,"essen_aktiv":0,
                     "fingertest":["2027-02-03T12:29:00.000+01:00",122],"fingertest_id":"00000000-0000-4000-8000-00000000000A"},
             "bewertungen":[],"geloescht":null}}]},
          {"id":"5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A12","art":"nur_essen","zeit":"2027-02-03T12:55:00.000+05:30",
           "eingabe":"2027-02-03T12:56:00.000+05:30","gramm":20,"essen_zeit":"2027-02-03T12:55:00.000+05:30","tempo":"schnell",
           "gegen_unterzucker":true,"dosis":null,"womit":null,"verzoegert":null,"vergleich":null,"loop":null,"ohne_vergleich":null,
           "loop_fehler":null,"bewertungen":[],"geloescht":"2027-02-03T13:00:00.000+05:30","frueher":[]}],
         "pumpe":[
          {"id":"00000000-0000-4000-8000-0000000000A1","art":"weniger","beginn":"2027-02-03T16:00:00.000+01:00",
           "ende":"2027-02-03T17:10:00.000+01:00","ende_eingabe":"2027-02-03T17:12:30.507+01:00",
           "geplant":"2027-02-03T18:00:00.000+01:00","rate":null,"prozent":30,"eingabe":"2027-02-03T16:02:11.118+01:00","geloescht":null},
          {"id":"00000000-0000-4000-8000-0000000000A2","art":"pausiert","beginn":"2027-02-03T19:00:00.000+01:00","ende":null,
           "ende_eingabe":null,"geplant":null,"rate":null,"prozent":null,"eingabe":"2027-02-03T19:00:00.000+01:00","geloescht":null},
          {"id":"00000000-0000-4000-8000-0000000000A3","art":"mehr","beginn":"2027-02-03T10:00:00.000+01:00",
           "ende":"2027-02-03T11:00:00.000+01:00","ende_eingabe":null,"geplant":"2027-02-03T11:00:00.000+01:00","rate":1.25,
           "prozent":null,"eingabe":"2027-02-03T10:00:00.000+01:00","geloescht":"2027-02-03T10:05:00.000+01:00"}],
         "fingertests":[{"id":"00000000-0000-4000-8000-00000000000A","zeit":"2027-02-03T12:29:00.000+01:00","wert":122,
                         "eingabe":"2027-02-03T12:29:30.000+01:00","geloescht":null}],
         "werte":[
          {"name":"Basalrate","ab":"2027-02-01T09:00:00.000+01:00","eingabe":"2027-02-01T09:00:00.000+01:00","zeilen":[["00:00",0.95],["06:30",1.1]],"nur":false},
          {"name":"Korrekturbereich","ab":"2027-02-01T09:00:00.000+01:00","eingabe":"2027-02-01T09:00:00.000+01:00","zeilen":[["00:00",100,120]],"nur":true},
          {"name":"Kohlenhydrate zu Insulin","ab":"2027-02-01T09:00:00.000+01:00","eingabe":"2027-02-01T09:00:00.000+01:00","zeilen":[["00:00",10]],"nur":false},
          {"name":"Korrekturfaktor","ab":"2027-02-01T09:00:00.000+01:00","eingabe":"2027-02-01T09:00:00.000+01:00","zeilen":[["00:00",45]],"nur":false},
          {"name":"Sicherheitsgrenze","ab":"2027-02-01T09:00:00.000+01:00","eingabe":"2027-02-01T09:00:00.000+01:00","zeilen":[["00:00",80]],"nur":false},
          {"name":"Maximaler Bolus","ab":"2027-02-01T09:00:00.000+01:00","eingabe":"2027-02-01T09:00:00.000+01:00","zeilen":[["00:00",10]],"nur":false},
          {"name":"Maximale Basalrate","ab":"2027-02-01T09:00:00.000+01:00","eingabe":"2027-02-01T09:00:00.000+01:00","zeilen":[["00:00",3.5]],"nur":false}],
         "insulin":[{"name":"Fiasp","ab":"2027-02-01T09:00:00.000+01:00","eingabe":"2027-02-01T09:00:00.000+01:00","nur":false}],
         "pumpenuhr":[{"abstand":60,"ab":"2027-02-01T09:00:00.000+01:00","eingabe":"2027-02-01T09:00:00.000+01:00","nur":false}],
         "umstaende":[{"id":"00000000-0000-4000-8000-0000000000B1","art":"auswaerts","beginn":"2027-02-03T17:00:00.000+01:00",
                       "ende":"2027-02-03T18:15:00.000+01:00","eingabe":"2027-02-03T18:20:31.550+01:00","geloescht":null}],
         "notizen":[{"id":"00000000-0000-4000-8000-0000000000C1","zeit":"2027-02-03T17:00:00.000+01:00","seite":"Heute",
                     "text":"Zeile 1\\nZeile \\"2\\" / ü","zucker":"122, stabil","umstand":"00000000-0000-4000-8000-0000000000B1",
                     "eingabe":"2027-02-03T18:20:31.550+01:00","geaendert":null,"geloescht":null}],
         "tage":[{"datum":"2027-01-30","besonders":true}],
         "zeitzonen":[{"ab":"2027-02-01T09:00:00.000+01:00","zone":"Europe/Zurich"}],
         "merker":{"uhr_antwort":{"um":"2027-02-01T09:00:00.000+01:00","iphone_abstand":60,"vom_hinweis":false,"nachgefragt":true},
                   "aenderung_fehlt":"2027-02-02T09:00:00.000+01:00"},
         "gebucht":[{"nummer":"00000000-0000-4000-8000-0000000000D1","abdruck":"cbf29ce484222325","auftrag":"eintrag_anlegen",
                     "id":"5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11","um":"2027-02-03T12:33:40.285+01:00"}],
         "rest":{"folge":3,"inhalt":{"beim_oeffnen":{"alteStaende":2,"alte_staende":1.5},"liste":[true,false,null,"x",[]]}}}
        """

    /// Zwei JSON-Texte vergleichen, ohne den Kern zu benutzen.
    private func gleich(_ links: Data, _ rechts: Data) throws -> Bool {
        let a = try XCTUnwrap(JSONSerialization.jsonObject(with: links) as? NSDictionary)
        let b = try XCTUnwrap(JSONSerialization.jsonObject(with: rechts) as? NSDictionary)
        return a == b
    }

    func testJedesFeldKommtGenauSoZurueck() throws {
        let daten = Data(Self.vollesBeispiel.utf8)
        let gelesen = try Protokoll(daten: daten, format: 1)
        let geschrieben = try gelesen.daten()
        XCTAssertTrue(try gleich(daten, geschrieben), String(data: geschrieben, encoding: .utf8) ?? "")
        XCTAssertEqual(try Protokoll(daten: geschrieben, format: 1), gelesen)
        XCTAssertEqual(try gelesen.daten(), geschrieben, "derselbe Stand gibt immer dieselbe Datei")
        // Ein paar Stellen einzeln, damit nichts am falschen Ort landet.
        XCTAssertEqual(gelesen.stand, 42)
        XCTAssertEqual(gelesen.eintraege.first?.jetzt.dosis, 3.7)
        XCTAssertEqual(gelesen.eintraege.first?.frueher.first?.stand.loop?.fingertest?.wert, 122)
        XCTAssertEqual(gelesen.eintraege.last?.jetzt.dosis, nil)
        XCTAssertEqual(gelesen.werte.first?.zeilen.last, Wertzeile(ab: "06:30", zahlen: [1.1]))
        XCTAssertEqual(gelesen.pumpe.first?.prozent, 30)
        XCTAssertEqual(gelesen.notizen.first?.text, "Zeile 1\nZeile \"2\" / ü")
    }

    func testEinFehlendesFeldFaelltAuf() throws {
        // Jedes Feld an jeder Stelle einmal weglassen: Kein Fall darf still durchgehen.
        let wurzel = try JSONSerialization.jsonObject(with: Data(Self.vollesBeispiel.utf8))
        var geprueft = 0
        for pfad in alleFelder(wurzel, pfad: []) where pfad.first as? String != "rest" || pfad.count == 2 {
            let ohne = ohneFeld(wurzel, pfad: pfad[...])
            let daten = try JSONSerialization.data(withJSONObject: ohne)
            guard case .unlesbar(let grund) = Befund<Protokoll>(daten) else {
                XCTFail("fehlt und niemand merkt es: \(pfad)")
                continue
            }
            XCTAssertEqual(grund, pfad.count == 1 && pfad.first as? String == "format" ? .keinFormat : .kaputt)
            geprueft += 1
        }
        XCTAssertGreaterThan(geprueft, 150)
    }

    private func alleFelder(_ wert: Any, pfad: [Any]) -> [[Any]] {
        if let felder = wert as? [String: Any] {
            return felder.flatMap { [pfad + [$0.key]] + alleFelder($0.value, pfad: pfad + [$0.key]) }
        }
        if let liste = wert as? [Any] {
            return liste.enumerated().flatMap { alleFelder($0.element, pfad: pfad + [$0.offset]) }
        }
        return []
    }

    private func ohneFeld(_ wert: Any, pfad: ArraySlice<Any>) -> Any {
        guard let erstes = pfad.first else {
            return wert
        }
        let rest = pfad.dropFirst()
        if var felder = wert as? [String: Any], let name = erstes as? String {
            felder[name] = rest.isEmpty ? nil : felder[name].map { ohneFeld($0, pfad: rest) }
            return felder
        }
        if var liste = wert as? [Any], let stelle = erstes as? Int {
            liste[stelle] = ohneFeld(liste[stelle], pfad: rest)
            return liste
        }
        return wert
    }

    func testWasNichtVorkommenDarfIstUnlesbar() throws {
        let jetzt = try zeit("2027-02-03T12:00:00.000+01:00")
        let gut = try Beispiel.protokoll(jetzt: jetzt)
        XCTAssertNoThrow(try Protokoll(daten: gut.daten(), format: 1))
        let faelle: [(String, (inout Protokoll) -> Void)] = [
            ("Stand 0", { $0.stand = 0 }),
            // Mit so einer Nummer stuerzte das Weiterzaehlen ab, und zwar bei jedem Start wieder.
            ("Stand riesig", { $0.stand = .max }),
            ("Stand ueber der Grenze", { $0.stand = 1_000_000_001 }),
            ("Folge unter 0", { $0.rest.folge = -1 }),
            ("Folge riesig", { $0.rest.folge = .max }),
            ("Folge ueber der Grenze", { $0.rest.folge = 1_000_000_001 }),
            ("keine Zeitzone", { $0.zeitzonen = Zeitzonenliste() }),
            ("Eintrag doppelt", { $0.eintraege.append(contentsOf: $0.eintraege.prefix(1)) }),
            ("Kennung in zwei Listen", { $0.pumpe = [Beispiel.pause(1, beginn: jetzt, eingabe: jetzt)] }),
            ("Fingertest wie Eintrag", { $0.fingertests = [Beispiel.fingertest(1, zeit: jetzt, eingabe: jetzt)] }),
            ("Umstand wie Eintrag", { $0.umstaende = [Beispiel.umstand(1, beginn: jetzt, eingabe: jetzt)] }),
            ("Notiz wie Eintrag", { $0.notizen = [Beispiel.notiz(1, zeit: jetzt, eingabe: jetzt)] }),
            ("Tag doppelt", { $0.tage += $0.tage }),
            ("Auftrag doppelt", {
                let auftrag = GebuchterAuftrag(nummer: Beispiel.kennung(9), abdruck: "0000000000000000", auftrag: "besonderer_tag", id: nil, um: jetzt)
                $0.gebucht = [auftrag, auftrag]
            }),
        ]
        for (name, kaputt) in faelle {
            var p = gut
            kaputt(&p)
            XCTAssertThrowsError(try Protokoll(daten: p.daten(), format: 1), name)
        }
        for (stand, folge) in [(1, 0), (1_000_000_000, 1_000_000_000)] {
            var rand = gut
            rand.stand = stand
            rand.rest.folge = folge
            XCTAssertNoThrow(try Protokoll(daten: rand.daten(), format: 1))
        }
    }

    func testJedesWortAusDemVertragIstBekannt() {
        func pruefe<Wort: RawRepresentable>(_ art: Wort.Type, _ worte: [String]) where Wort.RawValue == String {
            for wort in worte {
                XCTAssertEqual(art.init(rawValue: wort)?.rawValue, wort, "\(art)")
            }
            XCTAssertNil(art.init(rawValue: "unbekannt"))
        }
        pruefe(Eintragsart.self, ["mahlzeit", "korrektur", "nur_essen"])
        pruefe(Tempo.self, ["schnell", "normal", "langsam"])
        pruefe(Womit.self, ["pumpe", "pen"])
        pruefe(Vergleichszustand.self, ["rechnet", "da", "keiner"])
        pruefe(OhneVergleich.self, ["nachtrag", "verz", "geaendert", "finger", "alt", "keinsensor", "lernt", "unklar"])
        pruefe(NullGrund.self, ["tief", "unter_bereich", "bereich", "klein"])
        pruefe(Note.self, ["zu wenig", "passend", "zu viel"])
        pruefe(Pumpenart.self, ["pausiert", "weniger", "mehr"])
        pruefe(Wertname.self, [
            "Basalrate", "Kohlenhydrate zu Insulin", "Korrekturfaktor", "Korrekturbereich", "Sicherheitsgrenze", "Maximaler Bolus",
            "Maximale Basalrate",
        ])
        pruefe(Insulinname.self, ["NovoRapid", "Humalog", "Apidra", "Fiasp", "Lyumjev"])
        pruefe(Umstandsart.self, ["sport", "krank", "auswaerts", "periode", "stress", "alkohol", "schwer", "pod", "eigene"])
        for wort in [
            "speichern", "veraltet", "nummer_vergeben", "gibt_es_schon", "gibt_es_nicht", "feld", "grenze", "zukunft", "zu_alt",
            "reihenfolge", "ueberschneidet", "passt_nicht", "ankuendigung", "unvollstaendig", "nur_kern", "unbekannt", "falsche_phase", "beschaeftigt",
        ] {
            XCTAssertNotNil(Ablehnungsgrund(rawValue: wort), wort)
        }
    }

    func testEinUnbekanntesFeldIstUnlesbar() throws {
        // Sonst liesse der Kern es beim naechsten Schreiben still weg (bruecke.md 2.1).
        let wurzel = try JSONSerialization.jsonObject(with: Data(Self.vollesBeispiel.utf8))
        var geprueft = 0
        for pfad in [[]] + alleFelder(wurzel, pfad: []) where pfad.first as? String != "rest" || pfad.count == 1 {
            guard let mit = mitFremdemFeld(wurzel, pfad: pfad[...]) else {
                continue
            }
            guard case .unlesbar(.kaputt) = Befund<Protokoll>(try JSONSerialization.data(withJSONObject: mit)) else {
                XCTFail("fremdes Feld in \(pfad) und niemand merkt es")
                continue
            }
            geprueft += 1
        }
        XCTAssertGreaterThan(geprueft, 8)
    }

    /// Dasselbe mit einem Feld mehr an dieser Stelle. `nil`, wenn dort keine Felder stehen.
    private func mitFremdemFeld(_ wert: Any, pfad: ArraySlice<Any>) -> Any? {
        guard let erstes = pfad.first else {
            guard var felder = wert as? [String: Any] else {
                return nil
            }
            felder["fremd"] = 1
            return felder
        }
        if var felder = wert as? [String: Any], let name = erstes as? String, let innen = felder[name] {
            guard let neu = mitFremdemFeld(innen, pfad: pfad.dropFirst()) else {
                return nil
            }
            felder[name] = neu
            return felder
        }
        if var liste = wert as? [Any], let stelle = erstes as? Int {
            guard let neu = mitFremdemFeld(liste[stelle], pfad: pfad.dropFirst()) else {
                return nil
            }
            liste[stelle] = neu
            return liste
        }
        return nil
    }

    func testUnbekanntesWortIstUnlesbar() throws {
        for (alt, neu) in [
            ("\"art\":\"mahlzeit\"", "\"art\":\"snack\""),
            ("\"tempo\":\"langsam\"", "\"tempo\":\"\""),
            ("+05:30", "Z"),
            ("\"2027-01-30\"", "\"30. Januar\""),
            ("5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A12", "5f0c3b1e-7a52-4c0b-9a57-0d1e5b7c2a12"),
            ("\"rest\":{\"folge\":3,\"inhalt\":{", "\"rest\":{\"folge\":3,\"inhalt\":[],\"fremd\":{"),
            ("[\"2027-02-03T12:29:00.000+01:00\",122]", "[\"2027-02-03T12:29:00.000+01:00\",122,1]"),
        ] {
            let text = Self.vollesBeispiel.replacingOccurrences(of: alt, with: neu)
            XCTAssertNotEqual(text, Self.vollesBeispiel, alt)
            guard case .unlesbar(.kaputt) = Befund<Protokoll>(Data(text.utf8)) else {
                XCTFail("gelesen: \(neu)")
                continue
            }
        }
    }

    func testEineUnmoeglicheZahlWirdNieGeschrieben() throws {
        let jetzt = try zeit("2027-02-03T12:00:00.000+01:00")
        var p = try Beispiel.protokoll(jetzt: jetzt)
        p.eintraege = [Beispiel.eintrag(1, zeit: jetzt, eingabe: jetzt, dosis: .nan)]
        XCTAssertThrowsError(try p.daten())
    }

    func testInDerEinrichtung() throws {
        let text = """
            {"schritt":3,"insulin":"Lyumjev","werte":[{"name":"Korrekturbereich","zeilen":[["00:00",100,110]]}],
             "pumpenuhr":{"abstand":60,"um":"2027-02-03T12:00:00.000+01:00"}}
            """
        let einrichtung = try Form.lies(Einrichtung.self, aus: Data(text.utf8))
        XCTAssertEqual(einrichtung.pumpenuhr, Einrichtung.Uhr(abstand: 60, um: try zeit("2027-02-03T12:00:00.000+01:00")))
        XCTAssertEqual(einrichtung.werte.first?.zeilen.first?.zahlen, [100, 110])
        XCTAssertThrowsError(try Form.lies(Einrichtung.self, aus: Data(text.replacingOccurrences(of: "\"abstand\":60,", with: "").utf8)))
    }

    func testLeeresProtokoll() throws {
        let jetzt = try zeit("2027-02-03T12:00:00.000+01:00")
        let zeitzonen = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Europe/Zurich"), jetzt: jetzt.datum))
        let p = Protokoll.leer(jetzt: jetzt, zeitzonen: zeitzonen)
        XCTAssertEqual(p.stand, 1)
        XCTAssertEqual(p.einrichtung?.schritt, 1)
        XCTAssertNil(p.testBeginn)
        XCTAssertEqual(p.rest.folge, 0)
        XCTAssertEqual(try Protokoll(daten: p.daten(), format: 1), p)
    }
}
