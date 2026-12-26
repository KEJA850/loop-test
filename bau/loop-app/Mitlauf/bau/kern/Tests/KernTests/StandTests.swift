import Foundation
import XCTest
@testable import Kern

/// Was im Stand fuer die Seite steht (bruecke.md 4.1). Jeder Stand wird dabei auch gegen das Schema geprueft.
final class StandTests: XCTestCase {
    private func zeitUm(_ uhr: String) throws -> Zeitpunkt {
        try zeit("2027-02-03T\(uhr)+01:00")
    }

    private func bau(_ aendere: (inout Umwelt) throws -> Void = { _ in }, wirkung: Wirkung? = nil, jetzt: String = "12:41:33.412") throws -> Standbau {
        var lage = Lage(jetzt: try zeitUm(jetzt), zone: try testzone("Europe/Zurich"))
        try aendere(&lage.umwelt)
        return Standbau(lage: lage, eigenes: .abWerk(aussen: true), gesendet: .nie, sendestand: nil, wirkung: wirkung)
    }

    private func protokoll(_ name: String = "normal") throws -> Protokoll {
        let alles = try BeispieleDerBrueckeTests.objekt("lage/\(name).json")
        return try Protokoll(daten: JSONSerialization.data(withJSONObject: XCTUnwrap(alles["protokoll"])), format: 1)
    }

    private func stand(
        _ bau: Standbau, _ p: Protokoll? = nil, anlass: Anlass = .eigene, antwort: Antwort? = nil, ereignis: Ereignis? = nil
    ) throws -> Post {
        let p = try p ?? protokoll()
        var mitDaten = bau
        if p.einrichtung == nil {
            mitDaten = Standbau(lage: bau.lage, eigenes: bau.eigenes, gesendet: bau.gesendet, sendestand: Sendestand(p), wirkung: bau.wirkung)
        }
        let nachricht = mitDaten.nachricht(
            .bereit(p), laufend: 3, anlass: anlass, antwort: antwort, ereignis: ereignis, sicherung: OffeneEingabe(folge: 1, inhalt: nil, erledigt: []))
        return try Post(String(decoding: Form.schreibe(nachricht), as: UTF8.self))
    }

    // MARK: Zucker und Sensor

    func testZuckerzustaende() throws {
        let gemessen = try zeitUm("12:39:00.000")
        func feld(_ zucker: Zucker) throws -> JSONWert? {
            try stand(bau { $0.zucker = zucker })["zucker"]
        }
        func erwartet(_ zustand: String, wert: JSONWert = .null, pfeil: JSONWert = .null, wort: JSONWert = .null, zeit: JSONWert = .null, letzter: JSONWert = .null) -> JSONWert {
            .felder(["zustand": .text(zustand), "wert": wert, "pfeil": pfeil, "wort": wort, "zeit": zeit, "letzter": letzter])
        }
        func messwert(_ art: Messwert.Art, _ zeit: Zeitpunkt? = nil) -> Messwert {
            Messwert(zeit: zeit ?? gemessen, art: art)
        }
        let um = JSONWert.text(gemessen.text)
        XCTAssertEqual(
            try feld(.frisch(messwert(.zahl(122)), pfeil: "→", wort: "stabil")), erwartet("wert", wert: .zahl(122), pfeil: .text("→"), wort: .text("stabil"), zeit: um))
        XCTAssertEqual(try feld(.frisch(messwert(.zahl(40)), pfeil: nil, wort: nil)), erwartet("wert", wert: .zahl(40), wort: .text(""), zeit: um))
        XCTAssertEqual(try feld(.frisch(messwert(.zahl(400)), pfeil: nil, wort: nil)), erwartet("wert", wert: .zahl(400), wort: .text(""), zeit: um))
        // Ausserhalb des Messbereichs steht nie eine Zahl da.
        XCTAssertEqual(try feld(.frisch(messwert(.zahl(39)), pfeil: "→", wort: "stabil")), erwartet("tief", zeit: um))
        XCTAssertEqual(try feld(.frisch(messwert(.zahl(401)), pfeil: nil, wort: nil)), erwartet("hoch", zeit: um))
        XCTAssertEqual(try feld(.frisch(messwert(.tief), pfeil: nil, wort: nil)), erwartet("tief", zeit: um))
        XCTAssertEqual(try feld(.frisch(messwert(.hoch), pfeil: nil, wort: nil)), erwartet("hoch", zeit: um))
        func letzter(_ art: String, _ wert: JSONWert) -> JSONWert {
            .felder(["art": .text(art), "wert": wert, "zeit": um])
        }
        XCTAssertEqual(try feld(.alt(letzter: messwert(.zahl(100)))), erwartet("alt", letzter: letzter("wert", .zahl(100))))
        // Die Raender des Messbereichs sind noch gemessen, daneben steht keine Zahl.
        for (zahl, art) in [(40, "wert"), (400, "wert"), (39, "tief"), (401, "hoch")] {
            XCTAssertEqual(try feld(.alt(letzter: messwert(.zahl(zahl)))), erwartet("alt", letzter: letzter(art, art == "wert" ? .zahl(Double(zahl)) : .null)))
        }
        XCTAssertEqual(try feld(.alt(letzter: messwert(.tief))), erwartet("alt", letzter: letzter("tief", .null)))
        XCTAssertEqual(try feld(.alt(letzter: messwert(.hoch))), erwartet("alt", letzter: letzter("hoch", .null)))
        XCTAssertEqual(try feld(.waermt(letzter: messwert(.zahl(100)))), erwartet("waermt", letzter: letzter("wert", .zahl(100))))
        XCTAssertEqual(try feld(.waermt(letzter: nil)), erwartet("waermt"))
        XCTAssertEqual(try feld(.alt(letzter: nil)), erwartet("kein_sensor"), "`alt` gibt es nur mit einem letzten Wert")
        // Jemand stellte die Uhr zurueck: Mehr als eine Minute in der Zukunft gilt nicht als frisch.
        XCTAssertEqual(try feld(.frisch(messwert(.zahl(122), zeitUm("12:42:33.412")), pfeil: nil, wort: nil)).flatMap { $0.stelle("zustand") }, .text("wert"))
        XCTAssertEqual(try feld(.frisch(messwert(.zahl(122), zeitUm("12:42:33.413")), pfeil: nil, wort: nil)).flatMap { $0.stelle("zustand") }, .text("alt"))
    }

    func testSuche() throws {
        func felder(_ vorSekunden: Double, _ zucker: Zucker = .alt(letzter: nil), lagen: Set<Huellenlage> = []) throws -> [JSONWert?] {
            let post = try stand(bau {
                $0.zucker = zucker
                $0.sucheSeit = try zeitUm("12:41:33.412").datum - vorSekunden
                $0.lagen = lagen
                $0.sensorVerbunden = true
            })
            return [post["zucker.zustand"], post["sensor.suche"], post["sensor.nicht_gefunden"]]
        }
        let (ja, nein) = (JSONWert.wahrheit(true), JSONWert.wahrheit(false))
        XCTAssertEqual(try felder(900), [.text("suche"), ja, nein], "genau 15 Minuten")
        XCTAssertEqual(try felder(900.001), [.text("kein_sensor"), nein, ja])
        XCTAssertEqual(try felder(10, lagen: [.bluetoothAus]), [.text("kein_sensor"), nein, ja])
        XCTAssertEqual(try felder(10, lagen: [.bluetoothVerboten]), [.text("kein_sensor"), nein, ja])
        XCTAssertEqual(try felder(10, lagen: [.senden]), [.text("suche"), ja, nein])
        let alter = Messwert(zeit: try zeitUm("11:00:00.000"), art: .zahl(100))
        XCTAssertEqual(try felder(10, .alt(letzter: alter)), [.text("suche"), ja, nein])
        XCTAssertEqual(try felder(1000, .alt(letzter: alter)), [.text("alt"), nein, ja])
        // Kommt spaeter doch ein Wert, sind beide sofort nein.
        XCTAssertEqual(try felder(1000, .frisch(Messwert(zeit: zeitUm("12:41:00.000"), art: .zahl(100)), pfeil: nil, wort: nil)), [.text("wert"), nein, nein])
        XCTAssertEqual(try felder(1000, .waermt(letzter: nil)), [.text("waermt"), nein, nein])
        let ohne = try stand(bau { $0.ersterWertGegen = try zeitUm("13:00:00.000").datum })
        XCTAssertEqual([ohne["sensor.verbunden"], ohne["sensor.suche"], ohne["sensor.nicht_gefunden"]], [nein, nein, nein])
        XCTAssertEqual(ohne["sensor.erster_wert_gegen"], .text("2027-02-03T13:00:00.000+01:00"))
    }

    func testKurve() throws {
        let zeiten = try (0..<120).map { try XCTUnwrap(zeitUm("06:00:00.000").verschoben(um: .minuten($0), zone: testzone("Europe/Zurich"))) }
        var arten: [Messwert.Art] = Array(repeating: .zahl(122), count: 120)
        arten.replaceSubrange(116..<120, with: [.tief, .hoch, .zahl(20), .zahl(500)])
        let kurve = zip(zeiten, arten).map { Messwert(zeit: $0, art: $1) }
        let post = try stand(bau {
            $0.kurve = kurve
            $0.zucker = .alt(letzter: kurve.last)
        })
        let punkte = try XCTUnwrap(post["kurve"]).alsListe
        XCTAssertEqual(punkte.count, 100)
        XCTAssertEqual(punkte.first, .liste([.text(try XCTUnwrap(zeiten.dropFirst(20).first).text), .zahl(122)]), "die juengsten")
        XCTAssertEqual(punkte.suffix(4).map { $0.stelle("1") }, [.zahl(40), .zahl(400), .zahl(40), .zahl(400)])
        XCTAssertEqual(try stand(bau { $0.kurve = kurve })["kurve"], .liste([]), "ohne Sensor ist sie leer")
    }

    // MARK: Lagen

    func testLagenUndHinweis() throws {
        let alle = Huellenlage.allCases
        var p = try protokoll()
        // Nach drei Tagen ohne Senden stuende noch etwas anderes da, siehe unten.
        p.testBeginn = try zeit("2027-02-01T12:41:33.412+01:00")
        XCTAssertEqual(try stand(bau(), p)["lagen"], .liste([]))
        XCTAssertEqual(try stand(bau(), p)["hinweis"], .null)
        p.merker.aenderungFehlt = try zeitUm("12:00:00.000")
        p.merker.uhrAntwort?.iphoneAbstand = 0
        p.testBeginn = try zeit("2027-02-02T12:41:33.413+01:00")
        let post = try stand(bau {
            $0.lagen = Set(alle)
            $0.uhrFalsch = true
        }, p)
        XCTAssertEqual(post["lagen"]?.alsListe.compactMap(\.alsText), [
            "bluetooth_aus", "bluetooth_verboten", "uhr_falsch", "aenderung_fehlt", "uhr_neu", "laeuft_bald_ab", "zucker_steigt",
            "update", "mitteilungen_aus", "lernt",
        ])
        XCTAssertEqual(post["hinweis"], .text("bluetooth_aus"))
        p.testBeginn = try zeit("2027-02-02T12:41:33.412+01:00")
        p.merker.uhrAntwort?.iphoneAbstand = 60
        XCTAssertEqual(try stand(bau(), p)["lagen"], .liste([.text("aenderung_fehlt")]), "genau 24 Stunden: Loop hat gelernt")
        p.merker.aenderungFehlt = nil
        XCTAssertEqual(try stand(bau { $0.lagen = [.mitteilungenAus, .update] }, p)["hinweis"], .text("update"))
        XCTAssertEqual(try stand(bau { $0.uhrFalsch = true })["hinweis"], .text("uhr_falsch"))
    }

    /// Bitte Daten senden: drei Tage nach dem letzten Senden, vorher drei Tage nach Testbeginn (Entscheidung 39).
    func testSendenKommtNachDreiTagen() throws {
        var p = try protokoll()
        func lagen(_ zuletzt: String?, _ p: Protokoll) throws -> JSONWert? {
            let gesendet = Gesendet(zuletzt: try zuletzt.map { Gesendet.Zuletzt(um: try zeit($0), inhalt: [:]) }, ende: nil)
            let roh = try bau()
            return try stand(Standbau(lage: roh.lage, eigenes: roh.eigenes, gesendet: gesendet, sendestand: nil, wirkung: nil), p)["lagen"]
        }
        let ja = JSONWert.liste([.text("senden")])
        p.testBeginn = try zeit("2027-01-31T12:41:33.412+01:00")
        XCTAssertEqual(try lagen(nil, p), ja, "genau drei Tage nach Testbeginn")
        p.testBeginn = try zeit("2027-01-31T12:41:33.413+01:00")
        XCTAssertEqual(try lagen(nil, p), .liste([]))
        XCTAssertEqual(try lagen("2027-01-31T17:11:33.412+05:30", p), ja, "die Zeitzone zaehlt nicht, nur der Moment")
        XCTAssertEqual(try lagen("2027-01-31T12:41:33.413+01:00", p), .liste([]))
        p.testBeginn = try zeit("2026-12-01T12:00:00.000+01:00")
        XCTAssertEqual(try lagen("2027-02-03T12:00:00.000+01:00", p), .liste([]), "nach dem Senden ist es weg")
        // Was eine Antwort braucht, steht darueber, was stehen bleibt, darunter.
        let alle = try stand(bau { $0.lagen = [.mitteilungenAus, .update, .zuckerSteigt] }, p)
        XCTAssertEqual(alle["lagen"], .liste(["zucker_steigt", "senden", "update", "mitteilungen_aus"].map(JSONWert.text)))
        // Was die Huelle dazu sagt, zaehlt nicht mehr.
        p.testBeginn = try zeit("2027-02-01T12:00:00.000+01:00")
        XCTAssertEqual(try stand(bau { $0.lagen = [.senden] }, p)["lagen"], .liste([]))
    }

    func testInDerEinrichtung() throws {
        let post = try stand(bau {
            $0.lagen = [.bluetoothAus]
            $0.zucker = .waermt(letzter: nil)
        }, wirkungEgal(), anlass: .minute)
        XCTAssertEqual(post["zustand"], .text("einrichtung"))
        XCTAssertEqual(post["protokoll"], .null, "nie eine leere Liste, sonst stuende da „Noch keine Eintraege“")
        XCTAssertEqual(post["daten"], .null)
        XCTAssertEqual(post["test_beginn"], .null)
        XCTAssertEqual(post["wirkt"], .null)
        XCTAssertEqual(post["einrichtung.schritt"], .zahl(3))
        XCTAssertEqual(post["zucker.zustand"], .text("waermt"))
    }

    private func wirkungEgal() throws -> Protokoll {
        try protokoll("einrichtung")
    }

    func testUnlesbar() throws {
        let nachricht = try bau().nachricht(
            .unlesbar, laufend: 1, anlass: .minute, antwort: nil, ereignis: nil, sicherung: OffeneEingabe(folge: 0, inhalt: nil, erledigt: []))
        let post = try Post(String(decoding: Form.schreibe(nachricht), as: UTF8.self))
        XCTAssertEqual(post["stand"], .null)
        XCTAssertEqual(post["zucker"], .null)
        XCTAssertEqual(post["eigenes"], .null)
        XCTAssertEqual(post["uhr.zonen"]?.alsListe.count, 1)
    }

    // MARK: Protokoll

    func testNurUngeloeschtesUndWasDieSeiteNichtHabenDarf() throws {
        var p = try protokoll()
        let vorher = try stand(bau(), p)
        XCTAssertEqual(vorher["protokoll.eintraege"]?.alsListe.count, p.eintraege.count)
        let jetzt = try zeitUm("12:41:33.412")
        p.eintraege[0].jetzt.geloescht = jetzt
        p.pumpe[0].geloescht = jetzt
        p.fingertests[0].geloescht = jetzt
        p.notizen[0].geloescht = jetzt
        p.umstaende[0].geloescht = jetzt
        let nachher = try stand(bau(), p)
        for name in ["eintraege", "pumpe", "fingertests", "notizen", "umstaende"] {
            XCTAssertEqual(nachher["protokoll.\(name)"]?.alsListe.count, (vorher["protokoll.\(name)"]?.alsListe.count ?? 0) - 1, name)
        }
        XCTAssertEqual(nachher["protokoll.tage"], .liste([.text("2027-01-31")]))
        XCTAssertEqual(nachher["protokoll.werte"]?.alsListe.count, p.werte.count)
        XCTAssertEqual(nachher["test_beginn"], .text("2027-01-30T09:10:22.500+01:00"))
        XCTAssertEqual(nachher["stand"], .zahl(412))
    }

    func testEintragFuerDieSeite() throws {
        var p = try protokoll()
        func zeile(_ nummer: Int, _ rechnungen: Set<UUID> = []) throws -> JSONWert? {
            var lage = Lage(jetzt: try zeitUm("12:41:33.412"), zone: try testzone("Europe/Zurich"))
            lage.umwelt.rechnungen = rechnungen
            return try stand(Standbau(lage: lage, eigenes: .abWerk(aussen: true), gesendet: .nie, sendestand: nil, wirkung: nil), p)["protokoll.eintraege.\(nummer)"]
        }
        // „zu viel“ bei 38 g, dazu ein alter Stand mit einer anderen Uhrzeit.
        XCTAssertEqual(try zeile(2)?.stelle("note"), .text("zu viel"))
        XCTAssertEqual(try zeile(2)?.stelle("alte_staende"), .zahl(0))
        var alter = p.eintraege[2].jetzt
        alter.zeit = try zeitUm("07:00:00.000")
        p.eintraege[2].frueher = [FruehererStand(bis: alter.eingabe, stand: alter)]
        XCTAssertEqual(try zeile(2)?.stelle("alte_staende"), .zahl(1))
        XCTAssertEqual(try zeile(2)?.stelle("vergleich_zeit"), .text("2027-02-03T07:00:00.000+01:00"))
        // Bei mehreren zaehlt der allererste, fuer den hat Loop gerechnet.
        var noch = alter
        noch.zeit = try zeitUm("08:00:00.000")
        p.eintraege[2].frueher.append(FruehererStand(bis: noch.eingabe, stand: noch))
        XCTAssertEqual(try zeile(2)?.stelle("vergleich_zeit"), .text("2027-02-03T07:00:00.000+01:00"))
        XCTAssertEqual(try zeile(3)?.stelle("loop.fingertest_id"), .text("00000301-7A52-4C0B-9A57-0D1E5B7C2A11"))
        XCTAssertNil(try zeile(2)?.stelle("loop.ie_genau"))
        // Ohne Vergleich zeigt die Seite keine Bewertung mehr.
        p.eintraege[2].jetzt.vergleich = .keiner
        p.eintraege[2].jetzt.ohneVergleich = .geaendert
        p.eintraege[2].jetzt.loop = nil
        XCTAssertEqual(try zeile(2)?.stelle("note"), .null)
        XCTAssertEqual(try zeile(2)?.stelle("ohne_vergleich"), .text("geaendert"))
        // `rechnet` gilt nur, solange wirklich jemand rechnet.
        p.eintraege[2].jetzt.vergleich = .rechnet
        p.eintraege[2].jetzt.ohneVergleich = .unklar
        XCTAssertEqual(try zeile(2)?.stelle("vergleich"), .text("keiner"))
        XCTAssertEqual(try zeile(2)?.stelle("ohne_vergleich"), .text("unklar"))
        XCTAssertEqual(try zeile(2, [p.eintraege[2].jetzt.id])?.stelle("vergleich"), .text("rechnet"))
        XCTAssertEqual(try zeile(2, [p.eintraege[2].jetzt.id])?.stelle("ohne_vergleich"), .null)
    }

    func testAntwortUndEreignis() throws {
        func antwort(_ auftrag: String, was: String?) throws -> JSONWert? {
            try stand(bau(), anlass: .antwort, antwort: Antwort(
                nummer: Beispiel.kennung(1), auftrag: auftrag, ok: false, schonGebucht: false, geschrieben: false, grund: .feld, was: was, id: nil))["antwort"]
        }
        XCTAssertEqual(try antwort("x", was: "")?.stelle("was"), .null)
        XCTAssertEqual(try antwort("", was: "a")?.stelle("auftrag"), .text("?"))
        XCTAssertEqual(try antwort("x", was: String(repeating: "a", count: 200) + "b")?.stelle("was"), .text(String(repeating: "a", count: 200)))
        for (ereignis, text) in [
            (Ereignis.teilen(.menueOffen), #"{"art":"teilen","ergebnis":"menue_offen","mit":null}"#), (.teilen(.gesendet(mit: .nachrichten, ausEnde: false)), #"{"art":"teilen","ergebnis":"gesendet","mit":"Nachrichten"}"#),
            (.teilen(.nurGesichert), #"{"art":"teilen","ergebnis":"nur_gesichert","mit":null}"#), (.teilen(.anderesZiel), #"{"art":"teilen","ergebnis":"anderes_ziel","mit":null}"#),
            (.teilen(.abgebrochen), #"{"art":"teilen","ergebnis":"abgebrochen","mit":null}"#), (.teilen(.kaputt), #"{"art":"teilen","ergebnis":"kaputt","mit":null}"#),
            (.fotoDa(Beispiel.kennung(1)), #"{"art":"foto","ergebnis":"da"}"#), (.fotoAbgebrochen, #"{"art":"foto","ergebnis":"abgebrochen"}"#), (.fotoGehtNicht, #"{"art":"foto","ergebnis":"geht_nicht"}"#),
            (.sensorVerbunden(erst: true), #"{"art":"sensor","ergebnis":"verbunden","erst":true}"#), (.sensorNichtGefunden(erst: false), #"{"art":"sensor","ergebnis":"nicht_gefunden","erst":false}"#),
        ] {
            XCTAssertEqual(try stand(bau(), anlass: .ereignis, ereignis: ereignis)["ereignis"], JSONLeser.lies(Data(text.utf8)), text)
        }
    }

    func testAppUndDaten() throws {
        let post = try stand(bau {
            $0.fassung = String(repeating: "x", count: 40) + "y"
            $0.laeuftAb = Tag(text: "2027-04-28")
            $0.zuckerwerte = 12
        })
        XCTAssertEqual(post["app.fassung"], .text(String(repeating: "x", count: 40)))
        // Gleich nach dem Testbeginn nach Westen geflogen: Heute ist dort noch gestern.
        var west = try protokoll()
        west.testBeginn = try zeit("2027-02-04T01:00:00.000+13:00")
        XCTAssertEqual(try stand(bau(), west)["daten.tage_im_test"], .zahl(0))
        XCTAssertEqual(post["app.laeuft_ab"], .text("2027-04-28"))
        XCTAssertEqual(post["daten.zuckerwerte"], .zahl(12))
        XCTAssertEqual(post["daten.tage_im_test"], .zahl(5), "30.1. bis 3.2.")
        XCTAssertEqual(try stand(bau { $0.zuckerwerte = -1 })["daten.zuckerwerte"], .zahl(0))
        XCTAssertEqual(try stand(bau())["app.laeuft_ab"], .text("2027-02-03"), "unbekannt: heute, dann faellt es auf")
        let jetzt = try zeitUm("12:41:33.412").datum
        let mit = try stand(bau(wirkung: Spielloop.wirkung(um: jetzt - 60, insulin: -0.35)))
        XCTAssertEqual(mit["wirkt.um"], .text("2027-02-03T12:40:33.412+01:00"))
        XCTAssertEqual(mit["wirkt.insulin"], .zahl(-0.4))
        XCTAssertEqual(mit["wirkt.essen_kurve"]?.alsListe.count, 25)
    }

    // MARK: Zeitzonen

    func testZonenMitUmstellung() throws {
        func zeilen(_ ort: String, _ von: String, _ bis: String) throws -> [String] {
            let zeile = try XCTUnwrap(Zonenzeile(testzone(ort), von: zeit(von).datum, bis: zeit(bis).datum))
            XCTAssertEqual(zeile.zone, ort)
            return zeile.abstaende.map { "\($0.ab.text) \($0.abstand)" }
        }
        XCTAssertEqual(try zeilen("Europe/Zurich", "2027-03-27T12:00:00.000+01:00", "2027-03-29T12:00:00.000+02:00"), [
            "2027-03-27T12:00:00.000+01:00 60", "2027-03-28T03:00:00.000+02:00 120",
        ])
        // Bis genau zur Umstellung, und eine Tausendstelsekunde davor.
        XCTAssertEqual(try zeilen("Europe/Zurich", "2027-03-28T01:59:59.998+01:00", "2027-03-28T03:00:00.000+02:00").count, 2)
        XCTAssertEqual(try zeilen("Europe/Zurich", "2027-03-28T01:59:59.998+01:00", "2027-03-28T01:59:59.999+01:00").count, 1)
        XCTAssertEqual(try zeilen("Asia/Kolkata", "2027-01-01T00:00:00.000+05:30", "2027-12-31T00:00:00.000+05:30"), ["2027-01-01T00:00:00.000+05:30 330"])
        XCTAssertEqual(try zeilen("Europe/Zurich", "2027-01-01T00:00:00.000+01:00", "2027-12-31T00:00:00.000+01:00"), [
            "2027-01-01T00:00:00.000+01:00 60", "2027-03-28T03:00:00.000+02:00 120", "2027-10-31T02:00:00.000+01:00 60",
        ])
        // Eine halbe Stunde, ein halbes Jahr versetzt und mitten in der Weltzeit-Nacht.
        XCTAssertEqual(try zeilen("Australia/Lord_Howe", "2027-01-01T00:00:00.000+11:00", "2027-12-31T00:00:00.000+11:00"), [
            "2027-01-01T00:00:00.000+11:00 660", "2027-04-04T01:30:00.000+10:30 630", "2027-10-03T02:30:00.000+11:00 660",
        ])
    }

    func testZoneAusserhalbDerZeit() throws {
        XCTAssertNil(Zonenzeile(try testzone("Europe/Zurich"), von: Date(timeIntervalSince1970: -90_000), bis: Date(timeIntervalSince1970: 10)))
    }

    func testVorgabenDerUmwelt() throws {
        let umwelt = Umwelt()
        XCTAssertTrue(umwelt.liveAnzeige)
        XCTAssertTrue(umwelt.bildDa(UUID()))
        XCTAssertNil(umwelt.zuckerUm(try zeitUm("12:00:00.000")))
        XCTAssertFalse(umwelt.sensorVerbunden)
        XCTAssertFalse(umwelt.uhrFalsch)
        XCTAssertEqual(umwelt.zucker, .alt(letzter: nil))
        XCTAssertEqual(umwelt.zuckerwerte, 0)
    }

    /// Loop liefert ungerundet. So steht „2,1 IE, 18 g“ da und nie „1,35 IE, 23,47 g“ (bruecke.md 4.1).
    func testWirktNochIstGerundet() throws {
        let jetzt = try zeitUm("12:41:33.412").datum
        for (insulin, essen, gerundet) in [(1.3547, 23.47, (1.4, 23.0)), (-0.04, 0.4, (0, 0)), (-1.26, 17.5, (-1.3, 18)), (2.1, 18, (2.1, 18)), (0.05, 0.5, (0.1, 1))] {
            var wirkung = Spielloop.wirkung(um: jetzt, insulin: insulin)
            wirkung.essen = essen
            wirkung.insulinKurve[0] = 1.23456
            wirkung.insulinKurve[1] = -0.004
            wirkung.essenKurve[0] = 17.999
            wirkung.essenKurve[1] = 12.3456
            let post = try stand(bau(wirkung: wirkung))
            XCTAssertEqual(post["wirkt.insulin"], .zahl(gerundet.0), "\(insulin)")
            XCTAssertEqual(post["wirkt.essen"], .zahl(gerundet.1), "\(essen)")
            XCTAssertEqual(post["wirkt.insulin_kurve.0"], .zahl(1.23))
            XCTAssertEqual(post["wirkt.insulin_kurve.1"]?.festerText, "0", "nie „-0“")
            XCTAssertEqual(post["wirkt.essen_kurve.0"], .zahl(18))
            XCTAssertEqual(post["wirkt.essen_kurve.1"], .zahl(12.35))
            XCTAssertFalse(post["wirkt"]?.festerText.contains("-0,") ?? true)
        }
    }

    func testWieLangeWirkungGilt() {
        let jetzt = Date(timeIntervalSince1970: 1_800_000_000)
        for (sekunden, frisch) in [(-60.0, true), (-60.001, false), (120, true), (120.001, false), (0, true)] {
            XCTAssertEqual(Spielloop.wirkung(um: jetzt - sekunden).istFrisch(jetzt), frisch, "\(sekunden)")
        }
    }

    func testLaufzeitLaeuftGleichmaessig() {
        // Dieselbe Uhr davor und danach gelesen. So darf der Rechner dazwischen stehenbleiben, so lange er will.
        func tausendstel() -> Int {
            var zeit = timespec()
            XCTAssertEqual(clock_gettime(CLOCK_MONOTONIC, &zeit), 0)
            return Int((Double(zeit.tv_sec) + Double(zeit.tv_nsec) / 1_000_000_000) * 1000)
        }
        let beginn = tausendstel()
        // Ueber eine volle Sekunde hinaus, dort springen die Bruchteile auf 0 zurueck.
        while tausendstel() - beginn < 1_200 {
            let davor = tausendstel()
            let gelesen = Uhr.seitDemEinschalten().tausendstel
            XCTAssertGreaterThanOrEqual(gelesen, davor - 1)
            XCTAssertLessThanOrEqual(gelesen, tausendstel() + 1)
        }
    }

    func testReihenfolgeUndFensterDerZonen() throws {
        var p = try protokoll()
        for (ort, um) in [("Asia/Kolkata", "2027-02-01T12:00:00.000+01:00"), ("Europe/London", "2027-02-02T12:00:00.000+01:00"), ("Asia/Kolkata", "2027-02-03T10:00:00.000+01:00")] {
            p.zeitzonen = try XCTUnwrap(p.zeitzonen.ergaenzt(zone: testzone(ort), jetzt: zeit(um).datum))
        }
        let lage = Lage(jetzt: try zeitUm("12:41:33.412"), zone: try testzone("Europe/Zurich"))
        let zonen = Zonenzeile.liste(lage, p)
        XCTAssertEqual(zonen.map(\.zone), ["Europe/Zurich", "Asia/Kolkata", "Europe/London"], "die jetzige zuerst, dann die juengste, jede einmal")
        XCTAssertEqual(zonen.first?.abstaende.first?.ab.text, "2027-01-29T09:10:22.500+01:00", "ab Testbeginn minus 24 Stunden")
        XCTAssertEqual(Zonenzeile.liste(lage, nil).first?.abstaende.first?.ab.text, "2027-02-02T12:41:33.412+01:00")
        // Morgen stellt die Uhr um: Das steht schon da.
        let abend = Lage(jetzt: try zeit("2027-03-27T03:00:00.000+01:00"), zone: try testzone("Europe/Zurich"))
        XCTAssertEqual(Zonenzeile.liste(abend, nil).first?.abstaende.map(\.abstand), [60, 120])
        let frueher = Lage(jetzt: try zeit("2027-03-27T01:59:59.999+01:00"), zone: try testzone("Europe/Zurich"))
        XCTAssertEqual(Zonenzeile.liste(frueher, nil).first?.abstaende.map(\.abstand), [60])
    }

    // MARK: Gesendet

    func testSendestandKenntNurWasInDieDateiGehoert() throws {
        var p = try protokoll()
        let davor = Sendestand(p)
        XCTAssertEqual(Set(davor.inhalt.keys), ["eintraege", "zucker", "pumpe", "umstaende", "tage", "werte", "insulin", "pumpenuhr", "notizen"])
        let text = JSONWert.felder(davor.inhalt).festerText
        for verboten in ["\"vergleich\"", "loop_fehler", "fingertest_id", "\"nur\"", "geschrieben\"", "merker"] {
            XCTAssertFalse(text.contains(verboten), verboten)
        }
        // Was nie in die Datei kommt, macht auch nichts neu.
        p.stand += 1
        p.eintraege[0].jetzt.loopFehler = "x"
        p.merker.aenderungFehlt = p.geschrieben
        XCTAssertEqual(Sendestand(p), davor)
        p.werte[0].nur = true
        XCTAssertEqual(Sendestand(p), davor)
        p.fingertests[0].geloescht = p.geschrieben
        XCTAssertNotEqual(Sendestand(p).abdruck, davor.abdruck)
        // Auch ein alter Stand gehoert dazu.
        p = try protokoll()
        p.eintraege[0].frueher = [FruehererStand(bis: p.geschrieben, stand: p.eintraege[0].jetzt)]
        XCTAssertNotEqual(Sendestand(p).abdruck, davor.abdruck)
    }

    func testNeuSeitdem() throws {
        let p = try protokoll()
        let gesendet = Gesendet.Zuletzt(um: p.geschrieben, inhalt: Sendestand(p).inhalt)
        XCTAssertEqual(Sendestand(p).neuSeit(gesendet), NeuSeitdem(alles: false, eintraege: 0, notizen: 0, sonst: false))
        var neu = p
        neu.eintraege[0].jetzt.dosis = 5
        neu.pumpe[0].rate = 0.5
        neu.fingertests[0].wert = 100
        neu.notizen[1].text = "anders"
        XCTAssertEqual(Sendestand(neu).neuSeit(gesendet), NeuSeitdem(alles: false, eintraege: 3, notizen: 1, sonst: false))
        // Geloeschtes zaehlt nicht als neuer Eintrag. Es ist aber eine Aenderung.
        neu = p
        neu.eintraege[0].jetzt.geloescht = p.geschrieben
        XCTAssertEqual(Sendestand(neu).neuSeit(gesendet), NeuSeitdem(alles: false, eintraege: 0, notizen: 0, sonst: true))
        neu.eintraege[1].jetzt.dosis = 5
        XCTAssertEqual(Sendestand(neu).neuSeit(gesendet), NeuSeitdem(alles: false, eintraege: 1, notizen: 0, sonst: false))
        XCTAssertEqual(Sendestand(p).neuSeit(nil), NeuSeitdem(alles: true, eintraege: 9, notizen: 2, sonst: false))
    }
}
