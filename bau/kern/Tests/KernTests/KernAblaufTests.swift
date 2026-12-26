import Foundation
import XCTest
@testable import Kern

/// Der ganze Kern mit gespielter Huelle: was hinausgeht, in welcher Reihenfolge, und was Loop erfaehrt.
final class KernAblaufTests: XCTestCase {
    private var naechste = 70_000

    private func neueKennung() -> UUID {
        naechste += 1
        return Beispiel.kennung(naechste)
    }

    private func auftrag(_ welt: Spielwelt, _ name: String, _ inhalt: String, nummer: UUID? = nil, danach: Rest? = nil) throws -> Data {
        var felder: [String: JSONWert] = [
            "bruecke": .zahl(1), "auftrag": .text(name), "nummer": .text((nummer ?? neueKennung()).uuidString), "jetzt": .text(welt.uhr.text),
            "inhalt": try XCTUnwrap(JSONLeser.lies(Data(inhalt.utf8)), inhalt),
        ]
        if Vertrag.eingebaut?.auftraege[name] ?? false {
            felder["basis"] = .zahl(Double(try welt.protokoll.stand))
            felder["danach"] = JSONWert(danach ?? Rest(folge: 200 + naechste, inhalt: nil))
        }
        return Data(JSONWert.felder(felder).festerText.utf8)
    }

    @discardableResult
    private func tu(_ welt: Spielwelt, _ name: String, _ inhalt: String = "{}", nummer: UUID? = nil) throws -> [Post] {
        // Was vom App-Start noch da liegt, gehoert nicht dazu.
        _ = try welt.huelle.hole()
        return try welt.schicke(auftrag(welt, name, inhalt, nummer: nummer))
    }

    /// Eine Mahlzeit jetzt, mit der Pumpe. Loop soll dazu rechnen.
    private func mahlzeit(_ welt: Spielwelt, dosis: Double = 4, gramm: Int = 45) throws -> (UUID, [Post]) {
        let id = neueKennung()
        let post = try tu(welt, "eintrag_anlegen", """
            {"id":"\(id.uuidString)","art":"mahlzeit","zeit":"\(welt.uhr.text)","gramm":\(gramm),"tempo":"normal","essen_abstand":15,
             "gegen_unterzucker":false,"dosis":\(dosis),"womit":"pumpe","verzoegert":null}
            """)
        XCTAssertEqual(post.first?["antwort.ok"], .wahrheit(true), "\(post.first?["antwort"]?.festerText ?? "keine Antwort")")
        return (id, post)
    }

    private func eintrag(_ welt: Spielwelt, _ id: UUID) throws -> Eintragsstand {
        try XCTUnwrap(try welt.protokoll.eintraege.first { $0.jetzt.id == id }).jetzt
    }

    private func gezeigt(_ post: Post?, _ id: UUID) -> JSONWert? {
        post?["protokoll.eintraege"]?.alsListe.first { $0.stelle("id") == .text(id.uuidString) }
    }

    private func jetzt(_ welt: Spielwelt) throws -> Zeitpunkt {
        try zeit(welt.uhr.text)
    }

    // MARK: App-Start

    func testAppStartGibtLoopZuerstDieWerteUndGleichtDannAb() throws {
        let welt = try Spielwelt(lage: "normal")
        XCTAssertEqual(welt.loop.verlauf, ["werte", "abgleich"])
        XCTAssertEqual(welt.loop.werte.first?.insulin, .lyumjev)
        XCTAssertEqual(welt.loop.werte.first?.pumpenuhr, 60)
        XCTAssertEqual(welt.loop.abgleiche.first, try welt.protokoll.loopsoll(jetzt: jetzt(welt)))
        XCTAssertEqual(try welt.huelle.hole().map(\.anlass), ["eigene"], "„Wirkt noch“ ist jetzt gefuellt")
    }

    func testVorLoopsDurchgangGiltDiePauseBisJetzt() throws {
        let welt = try Spielwelt(lage: "pause")
        let davor = welt.loop.abgleiche.count
        welt.uhr.jetzt += 240
        XCTAssertEqual(try welt.tu { $0.gleicheVorDemDurchgangAb() }.map(\.anlass), ["eigene", "eigene"], "vom Start und von jetzt")
        XCTAssertEqual(welt.loop.abgleiche.count, davor + 1)
        XCTAssertEqual(welt.loop.abgleiche.last?.dosen.last { $0.art == .pause }?.ende?.text, welt.uhr.text)
    }

    func testGesperrtBeimStartHoltAllesNach() throws {
        let welt = try Spielwelt(lage: "normal")
        welt.platte.gesperrt = ["protokoll.json"]
        welt.neuerKern()
        XCTAssertEqual(welt.loop.verlauf, [], "ohne Protokoll bekommt Loop nichts")
        _ = try welt.huelle.hole()
        var post = try tu(welt, "laden", #"{"seite":"1"}"#)
        XCTAssertEqual(post.map { $0["zustand"] }, [.text("unlesbar")])
        XCTAssertEqual(post.first?["antwort.ok"], .wahrheit(true))
        welt.platte.gesperrt = []
        post = try welt.tu { $0.kehreZurueck() }
        XCTAssertEqual(post.map(\.anlass), ["rueckkehr", "eigene"])
        XCTAssertEqual(post.first?["zustand"], .text("bereit"))
        XCTAssertEqual(welt.loop.verlauf, ["werte", "abgleich", "abgleich"])
    }

    func testAuchEinAuftragHoltDenStartNach() throws {
        let welt = try Spielwelt(lage: "normal")
        welt.platte.gesperrt = ["protokoll.json"]
        welt.neuerKern()
        welt.platte.gesperrt = []
        try tu(welt, "besonderer_tag", #"{"datum":"2027-02-02","besonders":true}"#)
        XCTAssertEqual(welt.loop.verlauf.prefix(2), ["werte", "abgleich"])
    }

    func testJederAnlassHoltDenStartNach() throws {
        let anlaesse: [(String, (Kern) -> Void)] = [
            ("rueckkehr", { $0.kehreZurueck() }), ("minute", { $0.neueMinute() }), ("zucker", { $0.melde(.zucker) }), ("mitternacht", { $0.melde(.mitternacht) }),
        ]
        for (name, anlass) in anlaesse {
            let welt = try Spielwelt(lage: "normal")
            welt.platte.gesperrt = ["protokoll.json"]
            welt.neuerKern()
            welt.platte.gesperrt = []
            _ = try welt.huelle.hole()
            XCTAssertEqual(try welt.tu(anlass).first?.anlass, name)
            XCTAssertEqual(welt.loop.verlauf.prefix(2), ["werte", "abgleich"], name)
        }
    }

    func testUnlesbarLaesstNurDasNoetigsteZu() throws {
        let welt = try Spielwelt(lage: "normal")
        for name in ["protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json"] {
            welt.platte.lege(name, Data("kaputt".utf8))
        }
        let davor = welt.platte.dateien
        welt.neuerKern()
        _ = try welt.huelle.hole()
        for (name, inhalt, geht) in [
            ("stand_holen", #"{"warum":"alt"}"#, true), ("teilen", #"{"was":"rohdateien","aus_ende":false}"#, true), ("teilen_abbrechen", "{}", true),
            ("einstellungen_oeffnen", "{}", true), ("teilen", #"{"was":"daten","aus_ende":false}"#, false), ("sensor_suchen", "{}", false),
            ("foto_waehlen", "{}", false), ("foto_entfernen", "{}", false), ("sicherung_verwerfen", #"{"folge":1,"warum":"feld"}"#, false),
        ] {
            let post = try welt.schicke(auftragOhneProtokoll(welt, name, inhalt))
            XCTAssertEqual(post.first?["antwort.ok"], .wahrheit(geht), name)
            XCTAssertEqual(post.first?["antwort.was"]?.alsText, geht ? nil : name == "teilen" ? "was" : "unlesbar", name)
            XCTAssertEqual(post.first?["zustand"], .text("unlesbar"))
            XCTAssertEqual(post.first?["sicherung.folge"], .zahl(0))
        }
        let geladen = try welt.schicke(auftragOhneProtokoll(welt, "laden", #"{"seite":"1"}"#))
        XCTAssertEqual(geladen.first?["sicherung"], .felder(["folge": .zahl(0), "inhalt": .null, "erledigt": .liste([])]))
        XCTAssertEqual(welt.platte.dateien.filter { $0.key.hasPrefix("protokoll") }, davor.filter { $0.key.hasPrefix("protokoll") })
        XCTAssertEqual(welt.huelle.wuensche, [
            .rohdateienTeilen(dateien: ["protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json"]), .teilenAbbrechen,
            .einstellungenOeffnen,
        ])
        XCTAssertEqual(welt.loop.verlauf, [])
    }

    private func auftragOhneProtokoll(_ welt: Spielwelt, _ name: String, _ inhalt: String) -> Data {
        Data(#"{"bruecke":1,"auftrag":"\#(name)","nummer":"\#(neueKennung().uuidString)","jetzt":"\#(welt.uhr.text)","inhalt":\#(inhalt)}"#.utf8)
    }

    // MARK: Loops Zahl (bruecke.md 5)

    func testDosisAntwortRechnungZahl() throws {
        let welt = try Spielwelt(lage: "normal")
        _ = try welt.huelle.hole()
        let (id, post) = try mahlzeit(welt)
        XCTAssertEqual(post.map(\.anlass), ["antwort"], "die Antwort wartet nicht auf Loop")
        let zeile = try XCTUnwrap(gezeigt(post.first, id))
        XCTAssertEqual(zeile.stelle("vergleich"), .text("rechnet"))
        XCTAssertEqual(zeile.stelle("ohne_vergleich"), .null, "auch der Grund waere schon ein Hinweis")
        XCTAssertEqual(post.first?["wirkt"], .null)
        XCTAssertEqual(try eintrag(welt, id).ohneVergleich, .unklar, "endet die App jetzt, stimmt es trotzdem")

        let auftrag = try XCTUnwrap(welt.loop.rechnungen.last)
        XCTAssertEqual(auftrag.id, id)
        XCTAssertEqual(auftrag.essen?.gramm, 45)
        XCTAssertEqual(auftrag.essen?.zeit, try eintrag(welt, id).essenZeit)
        XCTAssertNil(auftrag.fingertest)
        XCTAssertFalse(auftrag.soll.dosen.contains { $0.kennung.contains(id.uuidString) }, "sonst zaehlt sie schon als gegeben")
        XCTAssertFalse(auftrag.soll.essen.contains { $0.kennung.contains(id.uuidString) }, "sonst zaehlt das Essen doppelt")

        welt.uhr.jetzt += 3
        welt.loop.antworte(Spielloop.zahl(3.4137, um: try jetzt(welt)))
        let danach = try welt.tu { _ in }
        XCTAssertEqual(danach.map(\.anlass), ["zahl"])
        XCTAssertEqual(gezeigt(danach.first, id)?.stelle("loop.ie"), .zahl(3.4))
        XCTAssertNotEqual(danach.first?["wirkt"], .null, "der Abgleich ist schon versucht")
        let gespeichert = try XCTUnwrap(eintrag(welt, id).loop)
        XCTAssertEqual(gespeichert.ieGenau, 3.4137)
        // Alles, womit Loop gerechnet hat. Ohne die Messzeit rechnet der PC anders nach als Loop.
        XCTAssertEqual(gespeichert.zuckerZeit, gespeichert.berechnet)
        XCTAssertEqual(gespeichert.zucker, 122)
        XCTAssertEqual(gespeichert.insulinAktiv, 1.3)
        XCTAssertEqual(gespeichert.essenAktiv, 18)
        XCTAssertNil(gespeichert.nullGrund)
        XCTAssertTrue(try XCTUnwrap(welt.loop.abgleiche.last).dosen.contains { $0.kennung.contains(id.uuidString) })
        XCTAssertEqual(welt.loop.verlauf, ["werte", "abgleich", "rechnung 1", "abgleich"])
    }

    func testAbrunden() throws {
        for (genau, ie, grund) in [(0.0, 0.0, NullGrund.klein), (0.0499, 0, .klein), (0.05, 0.05, nil), (0.1499999999, 0.15, nil), (0.1499, 0.1, nil), (7.77, 7.75, nil)] {
            let welt = try Spielwelt(lage: "normal")
            let (id, _) = try mahlzeit(welt)
            welt.loop.antworte(Spielloop.zahl(genau, um: try jetzt(welt)))
            welt.ruhe()
            XCTAssertEqual(try eintrag(welt, id).loop?.ie, ie, "\(genau)")
            XCTAssertEqual(try eintrag(welt, id).loop?.nullGrund, grund, "\(genau)")
        }
        // Loops eigener Grund geht vor.
        let welt = try Spielwelt(lage: "normal")
        let (id, _) = try mahlzeit(welt)
        welt.loop.antworte(Spielloop.zahl(0.01, um: try jetzt(welt), nullGrund: .tief))
        welt.ruhe()
        XCTAssertEqual(try eintrag(welt, id).loop?.nullGrund, .tief)
    }

    func testKeineZahlMitGrund() throws {
        let welt = try Spielwelt(lage: "normal")
        let (id, _) = try mahlzeit(welt)
        welt.loop.antworte(.keine(grund: .alt, fehler: "a" + String(repeating: "x", count: 300)))
        welt.ruhe()
        XCTAssertEqual(try eintrag(welt, id).vergleich, .keiner)
        XCTAssertEqual(try eintrag(welt, id).ohneVergleich, .alt)
        XCTAssertEqual(try eintrag(welt, id).loopFehler?.count, 200)
        XCTAssertEqual(try eintrag(welt, id).loopFehler?.first, "a", "der Anfang sagt am meisten")
        // Mit einer kaputten Zahl waere das ganze Protokoll nicht mehr zu schreiben.
        for kaputt in [Double.nan, .infinity, -1, 31] {
            let welt = try Spielwelt(lage: "normal")
            let (id, _) = try mahlzeit(welt)
            welt.loop.antworte(Spielloop.zahl(kaputt, um: try jetzt(welt)))
            welt.ruhe()
            XCTAssertEqual(try eintrag(welt, id).ohneVergleich, .unklar)
            XCTAssertEqual(try eintrag(welt, id).loopFehler, "Zahl unbrauchbar")
        }
        let leer = try Spielwelt(lage: "normal")
        let (eine, _) = try mahlzeit(leer)
        leer.loop.antworte(.keine(grund: .unklar, fehler: ""))
        leer.ruhe()
        XCTAssertNil(try eintrag(leer, eine).loopFehler)
        XCTAssertEqual(try eintrag(leer, eine).vergleich, .keiner)
    }

    func testZahlZweimalOderZuSpaetWirdVerworfen() throws {
        let welt = try Spielwelt(lage: "normal")
        let (id, _) = try mahlzeit(welt)
        welt.loop.antworte(Spielloop.zahl(2, um: try jetzt(welt)), behalte: true)
        welt.ruhe()
        let davor = welt.platte.dateien
        _ = try welt.huelle.hole()
        welt.loop.antworte(Spielloop.zahl(9, um: try jetzt(welt)))
        XCTAssertEqual(try welt.tu { _ in }.count, 0)
        XCTAssertEqual(welt.platte.dateien, davor)
        XCTAssertEqual(try eintrag(welt, id).loop?.ie, 2)
    }

    func testNachZehnSekundenIstSchluss() throws {
        let welt = try Spielwelt(lage: "normal")
        let (id, _) = try mahlzeit(welt)
        welt.uhr.jetzt += 10
        XCTAssertEqual(try welt.tu { kern in kern.inDerSchlange { kern.pruefeFristen() } }.count, 0, "genau 10 Sekunden gelten noch")
        // Jemand stellt die Uhr zurueck. Die Frist laeuft trotzdem weiter.
        welt.uhr.verstelle(um: -60)
        welt.uhr.jetzt += 0.001
        let post = try welt.tu { kern in kern.inDerSchlange { kern.pruefeFristen() } }
        XCTAssertEqual(post.map(\.anlass), ["zahl"])
        XCTAssertEqual(gezeigt(post.first, id)?.stelle("ohne_vergleich"), .text("unklar"))
        XCTAssertEqual(try eintrag(welt, id).loopFehler, "zu lange gerechnet")
        welt.loop.antworte(Spielloop.zahl(9, um: try jetzt(welt)))
        welt.ruhe()
        XCTAssertNil(try eintrag(welt, id).loop, "die Zahl kommt zu spaet")
    }

    /// iOS hielt die App mitten in der Rechnung an. Die Antwort kommt vor dem Wecker, aber viel zu spaet.
    func testNachLangemAnhaltenZaehltKeineZahlMehr() throws {
        let welt = try Spielwelt(lage: "normal")
        let (erste, _) = try mahlzeit(welt)
        let (zweite, _) = try mahlzeit(welt, dosis: 3)
        _ = try welt.huelle.hole()
        welt.uhr.jetzt += 1200
        welt.loop.antworte(Spielloop.zahl(9, um: try jetzt(welt)))
        let post = try welt.tu { _ in }
        XCTAssertEqual(try eintrag(welt, erste).loopFehler, "zu lange gerechnet")
        XCTAssertNil(try eintrag(welt, erste).loop)
        XCTAssertEqual(try eintrag(welt, zweite).vergleich, .keiner, "sie wartet seit 20 Minuten, Loop rechnete mit dem Zucker von jetzt")
        XCTAssertEqual(welt.loop.rechnungen.count, 1)
        XCTAssertEqual(post.map(\.anlass), ["zahl"])
        XCTAssertNotEqual(post.last?["wirkt"], .null)
    }

    func testZweiteDosisWartetUndDieErsteZahlStehtSchonDa() throws {
        let welt = try Spielwelt(lage: "normal")
        let (erste, _) = try mahlzeit(welt)
        welt.uhr.jetzt += 2
        let (zweite, _) = try mahlzeit(welt, dosis: 3, gramm: 30)
        XCTAssertEqual(welt.loop.rechnungen.map(\.id), [erste], "immer nur eine zugleich")
        _ = try welt.huelle.hole()
        welt.uhr.jetzt += 7
        welt.loop.antworte(Spielloop.zahl(3, um: try jetzt(welt)))
        let post = try welt.tu { _ in }
        XCTAssertEqual(post.map(\.anlass), ["zahl"])
        XCTAssertEqual(gezeigt(post.first, erste)?.stelle("vergleich"), .text("da"))
        XCTAssertEqual(gezeigt(post.first, zweite)?.stelle("vergleich"), .text("rechnet"))
        XCTAssertEqual(post.first?["wirkt"], .null, "eine Rechnung laeuft noch")
        XCTAssertEqual(welt.loop.verlauf.suffix(3), ["rechnung 1", "abgleich", "rechnung 2"], "der Abgleich kommt vor der naechsten Rechnung")
        let soll = try XCTUnwrap(welt.loop.rechnungen.last).soll
        XCTAssertTrue(soll.dosen.contains { $0.kennung.contains(erste.uuidString) }, "die erste zaehlt jetzt als gegeben")
        XCTAssertFalse(soll.dosen.contains { $0.kennung.contains(zweite.uuidString) })
        // Ihre 10 Sekunden zaehlen ab dem Beginn der Rechnung, nicht ab dem Speichern.
        welt.uhr.jetzt += 9.9
        XCTAssertEqual(try welt.tu { kern in kern.inDerSchlange { kern.pruefeFristen() } }.count, 0)
        welt.loop.antworte(Spielloop.zahl(1, um: try jetzt(welt)))
        welt.ruhe()
        XCTAssertEqual(try eintrag(welt, zweite).loop?.ie, 1)
        XCTAssertNotEqual(try welt.huelle.hole().last?["wirkt"], .null)
    }

    func testNachDreissigSekundenInDerReiheIstSchluss() throws {
        let welt = try Spielwelt(lage: "normal")
        welt.loop.sofort = false
        try welt.tu { $0.neueMinute() }
        XCTAssertEqual(welt.loop.wartendeAbgleiche, 1)
        let (id, _) = try mahlzeit(welt)
        XCTAssertEqual(welt.loop.rechnungen.count, 0, "der Abgleich haengt")
        welt.uhr.jetzt += 30
        XCTAssertEqual(try welt.tu { kern in kern.inDerSchlange { kern.pruefeFristen() } }.count, 0)
        welt.uhr.jetzt += 0.001
        try welt.tu { kern in kern.inDerSchlange { kern.pruefeFristen() } }
        XCTAssertEqual(try eintrag(welt, id).vergleich, .keiner)
        // Kommt der alte Abgleich doch zurueck, geht es ohne diese Rechnung weiter.
        welt.loop.gleicheFertigAb(nil)
        welt.ruhe()
        XCTAssertEqual(welt.loop.rechnungen.count, 0)
        XCTAssertEqual(welt.loop.wartendeAbgleiche, 1, "der Abgleich danach")
    }

    func testAbgleichDauertZuLange() throws {
        let welt = try Spielwelt(lage: "normal")
        let (id, _) = try mahlzeit(welt)
        welt.loop.sofort = false
        _ = try welt.huelle.hole()
        welt.loop.antworte(Spielloop.zahl(3, um: try jetzt(welt)))
        XCTAssertEqual(try welt.tu { _ in }.count, 0, "zuerst der Abgleich")
        XCTAssertEqual(try eintrag(welt, id).vergleich, .da, "auf der Platte steht sie schon")
        welt.uhr.jetzt += 5
        XCTAssertEqual(try welt.tu { kern in kern.inDerSchlange { kern.pruefeFristen() } }.count, 0)
        welt.uhr.jetzt += 0.001
        var post = try welt.tu { kern in kern.inDerSchlange { kern.pruefeFristen() } }
        XCTAssertEqual(post.map(\.anlass), ["zahl"])
        XCTAssertEqual(post.first?["wirkt"], .null)
        XCTAssertEqual(try welt.tu { $0.neueMinute() }.map(\.anlass), ["minute"])
        XCTAssertEqual(welt.loop.wartendeAbgleiche, 1, "wiederholt wird erst, wenn der alte zurueck ist")
        welt.loop.gleicheFertigAb(Spielloop.wirkung(um: welt.uhr.jetzt))
        post = try welt.tu { _ in }
        XCTAssertEqual(post.map(\.anlass), ["eigene"], "die Zahl kommt kein zweites Mal")
        XCTAssertNotEqual(post.first?["wirkt"], .null)
        XCTAssertEqual(welt.loop.wartendeAbgleiche, 1, "jetzt der von der Minute")
    }

    func testAbgleichGelesenVorDerBuchungZaehltNicht() throws {
        let welt = try Spielwelt(lage: "pause")
        welt.loop.sofort = false
        try welt.tu { $0.neueMinute() }
        let id = try XCTUnwrap(welt.protokoll.eintraege.first).jetzt.id
        try tu(welt, "eintrag_loeschen", #"{"id":"\#(id.uuidString)"}"#)
        welt.loop.gleicheFertigAb(Spielloop.wirkung(um: welt.uhr.jetzt))
        XCTAssertEqual(try welt.tu { _ in }.count, 0, "der hat die Aenderung noch nicht gelesen")
        welt.loop.gleicheFertigAb(Spielloop.wirkung(um: welt.uhr.jetzt))
        XCTAssertEqual(try welt.tu { _ in }.map(\.anlass), ["eigene"])
    }

    func testGescheiterterOderKaputterAbgleich() throws {
        var kurz = Spielloop.wirkung(um: Date())
        kurz.essenKurve = [1]
        var viele = Spielloop.wirkung(um: Date())
        viele.essen = 2001
        viele.essen = 2000
        XCTAssertTrue(viele.istBrauchbar)
        viele.essen = 2000.01
        for schlecht in [nil, Spielloop.wirkung(um: Date(), insulin: .nan), kurz, viele] {
            let welt = try Spielwelt(lage: "normal")
            welt.loop.sofort = false
            welt.uhr.jetzt += 180
            _ = try welt.huelle.hole()
            try welt.tu { $0.neueMinute() }
            welt.loop.gleicheFertigAb(schlecht.map { alt in
                var neu = alt
                neu.um = welt.uhr.jetzt
                return neu
            })
            XCTAssertEqual(try welt.tu { _ in }.count, 0)
            XCTAssertEqual(try welt.tu { $0.melde(.eigene) }.first?["wirkt"], .null)
            // Beim naechsten Mal klappt es wieder.
            try welt.tu { $0.neueMinute() }
            welt.loop.gleicheFertigAb(Spielloop.wirkung(um: welt.uhr.jetzt))
            XCTAssertEqual(try welt.tu { _ in }.map(\.anlass), ["eigene"])
        }
    }

    func testWirktIstHoechstensZweiMinutenAlt() throws {
        let welt = try Spielwelt(lage: "normal")
        welt.uhr.jetzt += 120
        XCTAssertNotEqual(try welt.tu { $0.melde(.eigene) }.last?["wirkt"], .null)
        welt.uhr.jetzt += 0.001
        XCTAssertEqual(try welt.tu { $0.melde(.zucker) }.map { $0["wirkt"] }, [.null])
        let post = try welt.tu { $0.kehreZurueck() }
        XCTAssertEqual(post.map(\.anlass), ["rueckkehr", "eigene"], "zuerst „–“, die Zahl kommt gleich danach")
        XCTAssertEqual(post.first?["wirkt"], .null)
        XCTAssertNotEqual(post.last?["wirkt"], .null)
        welt.uhr.jetzt -= 61
        XCTAssertEqual(try welt.tu { $0.melde(.eigene) }.last?["wirkt"], .null, "die Uhr ging zurueck")
    }

    func testNotizUndBewertungAendernAnWirktNichts() throws {
        let welt = try Spielwelt(lage: "normal")
        _ = try welt.huelle.hole()
        let abgleiche = welt.loop.abgleiche.count
        for (name, inhalt) in [
            ("notiz_loeschen", #"{"id":"00000402-7A52-4C0B-9A57-0D1E5B7C2A11"}"#), ("besonderer_tag", #"{"datum":"2027-02-02","besonders":true}"#),
            ("bewerten", #"{"id":"00000100-7A52-4C0B-9A57-0D1E5B7C2A11","note":"passend"}"#),
            ("fingertest_loeschen", #"{"id":"00000301-7A52-4C0B-9A57-0D1E5B7C2A11","angekuendigt":{"vergleich_weg":["00000105-7A52-4C0B-9A57-0D1E5B7C2A11"]}}"#),
        ] {
            let post = try tu(welt, name, inhalt)
            XCTAssertEqual(post.map(\.anlass), ["antwort"], name)
            XCTAssertEqual(post.first?["antwort.geschrieben"], .wahrheit(true), name)
            XCTAssertNotEqual(post.first?["wirkt"], .null, name)
        }
        XCTAssertEqual(welt.loop.abgleiche.count, abgleiche)
    }

    func testEineAenderungVerlangtDenAbgleich() throws {
        let welt = try Spielwelt(lage: "normal")
        _ = try welt.huelle.hole()
        let id = "00000105-7A52-4C0B-9A57-0D1E5B7C2A11"
        let post = try tu(welt, "eintrag_loeschen", #"{"id":"\#(id)"}"#)
        XCTAssertEqual(post.map(\.anlass), ["antwort", "eigene"])
        XCTAssertEqual(post.first?["wirkt"], .null)
        XCTAssertFalse(try XCTUnwrap(welt.loop.abgleiche.last).dosen.contains { $0.kennung.contains(id) })
        // Wer nichts aendert, verlangt nichts.
        XCTAssertEqual(try tu(welt, "eintrag_loeschen", #"{"id":"\#(id)"}"#).map(\.anlass), ["antwort"])
    }

    func testAendernWaehrendLoopRechnet() throws {
        // Nur die Dosis: Die Rechnung laeuft weiter, denn Loops Zahl haengt nicht daran.
        var welt = try Spielwelt(lage: "normal")
        var (id, _) = try mahlzeit(welt)
        func aendere(_ neu: String, weg: Bool) throws -> [Post] {
            let staende = try XCTUnwrap(welt.protokoll.eintraege.first { $0.jetzt.id == id }).frueher.count
            return try tu(welt, "eintrag_aendern", #"{"id":"\#(id.uuidString)","beim_oeffnen":{"alte_staende":\#(staende)},"neu":\#(neu),"angekuendigt":{"vergleich_weg":\#(weg)}}"#)
        }
        var post = try aendere(#"{"dosis":5}"#, weg: false)
        XCTAssertEqual(post.first?["antwort.ok"], .wahrheit(true))
        XCTAssertEqual(gezeigt(post.first, id)?.stelle("vergleich"), .text("rechnet"))
        welt.loop.antworte(Spielloop.zahl(3, um: try jetzt(welt)))
        welt.ruhe()
        XCTAssertEqual(try eintrag(welt, id).loop?.ie, 3)
        XCTAssertEqual(try eintrag(welt, id).dosis, 5)
        // Andere Gramm: Die Zahl wird verworfen. Wer es nicht angekuendigt hat, bekommt eine neue Rueckfrage.
        welt = try Spielwelt(lage: "normal")
        (id, _) = try mahlzeit(welt)
        XCTAssertEqual(try aendere(#"{"gramm":50}"#, weg: false).first?["antwort.grund"], .text("ankuendigung"))
        post = try aendere(#"{"gramm":50}"#, weg: true)
        XCTAssertEqual(gezeigt(post.first, id)?.stelle("ohne_vergleich"), .text("geaendert"))
        welt.loop.antworte(Spielloop.zahl(3, um: try jetzt(welt)))
        XCTAssertEqual(try welt.tu { _ in }.map(\.anlass), ["zahl"])
        XCTAssertNil(try eintrag(welt, id).loop)
        XCTAssertEqual(try eintrag(welt, id).ohneVergleich, .geaendert)
        // Geloescht: ebenso, und in Loops Speicher kommt sie nie.
        welt = try Spielwelt(lage: "normal")
        (id, _) = try mahlzeit(welt)
        try tu(welt, "eintrag_loeschen", #"{"id":"\#(id.uuidString)"}"#)
        welt.loop.antworte(Spielloop.zahl(3, um: try jetzt(welt)))
        welt.ruhe()
        XCTAssertNil(try eintrag(welt, id).loop)
        XCTAssertFalse(try XCTUnwrap(welt.loop.abgleiche.last).dosen.contains { $0.kennung.contains(id.uuidString) })
    }

    func testFingertestFuerDieRechnung() throws {
        let welt = try Spielwelt(lage: "normal")
        func finger(_ vorMinuten: Double, _ wert: Int) throws -> UUID {
            let id = neueKennung()
            let zeit = try XCTUnwrap(Zeitpunkt(datum: welt.uhr.jetzt - vorMinuten * 60, zone: welt.uhr.zone)).text
            XCTAssertEqual(try tu(welt, "fingertest_anlegen", #"{"id":"\#(id.uuidString)","zeit":"\#(zeit)","wert":\#(wert)}"#).first?["antwort.ok"], .wahrheit(true))
            return id
        }
        let neuer = try finger(5, 140)
        _ = try finger(12, 150)
        let (id, _) = try mahlzeit(welt)
        XCTAssertEqual(welt.loop.rechnungen.last?.fingertest?.id, neuer, "der juengste zaehlt, nicht der zuletzt eingetragene")
        welt.loop.antworte(Spielloop.zahl(2, um: try jetzt(welt), fingertest: neuer))
        welt.ruhe()
        XCTAssertEqual(try eintrag(welt, id).loop?.fingertest?.wert, 140)
        XCTAssertEqual(try eintrag(welt, id).loop?.fingertestId, neuer)
        // Wird er geloescht, bevor die Zahl da ist, kommt statt der Zahl der Grund.
        let (zweite, _) = try mahlzeit(welt)
        try tu(welt, "fingertest_loeschen", #"{"id":"\#(neuer.uuidString)","angekuendigt":{"vergleich_weg":["\#(id.uuidString)"]}}"#)
        welt.loop.antworte(Spielloop.zahl(2, um: try jetzt(welt), fingertest: neuer))
        welt.ruhe()
        XCTAssertEqual(try eintrag(welt, zweite).ohneVergleich, .finger)
        XCTAssertNil(try eintrag(welt, zweite).loop)
        XCTAssertEqual(try eintrag(welt, id).ohneVergleich, .finger)
    }

    func testZahlLaesstSichNichtSpeichern() throws {
        let welt = try Spielwelt(lage: "normal")
        let (id, _) = try mahlzeit(welt)
        _ = try welt.huelle.hole()
        welt.platte.beiSchritt = { [weak welt] _ in
            guard let welt else {
                return
            }
            welt.platte.stoere(bei: 0, mit: .scheitertVorher)
        }
        welt.loop.antworte(Spielloop.zahl(3, um: try jetzt(welt)))
        welt.ruhe()
        welt.platte.beiSchritt = nil
        welt.platte.ohneStoerung()
        XCTAssertEqual(try eintrag(welt, id).vergleich, .rechnet, "auf der Platte steht es noch so")
        XCTAssertTrue(welt.huelle.zeilen.contains("Loops Zahl nicht gespeichert, sie wird nie gezeigt"))
        let post = try welt.huelle.hole()
        XCTAssertEqual(post.map(\.anlass), ["zahl"])
        XCTAssertEqual(gezeigt(post.first, id)?.stelle("vergleich"), .text("keiner"))
        XCTAssertEqual(gezeigt(post.first, id)?.stelle("ohne_vergleich"), .text("unklar"))
        XCTAssertTrue(try XCTUnwrap(welt.loop.abgleiche.last).dosen.contains { $0.kennung.contains(id.uuidString) }, "die Dosis ist trotzdem gegeben")
        // Ein Auftrag, der nichts aendert, schreibt es nicht. Der naechste, der bucht, nimmt es mit.
        XCTAssertEqual(try tu(welt, "hinweis_weg", #"{"hinweis":"aenderung_fehlt"}"#).first?["antwort.geschrieben"], .wahrheit(false))
        XCTAssertEqual(try eintrag(welt, id).vergleich, .rechnet)
        try tu(welt, "besonderer_tag", #"{"datum":"2027-02-02","besonders":true}"#)
        XCTAssertEqual(try eintrag(welt, id).vergleich, .keiner)
    }

    // MARK: Werte

    func testNeuerWertGehtVorDemAbgleichAnLoop() throws {
        let welt = try Spielwelt(lage: "normal")
        _ = try welt.huelle.hole()
        let post = try tu(welt, "wert_setzen", """
            {"name":"Basalrate","ab":"\(welt.uhr.text)","zeilen":[["00:00",1.1]],"angekuendigt":{"gilt_wieder":[]}}
            """)
        XCTAssertEqual(post.first?["antwort.ok"], .wahrheit(true))
        XCTAssertEqual(welt.loop.verlauf.suffix(2), ["werte", "abgleich"])
        XCTAssertEqual(welt.loop.werte.last?.werte[.basalrate], [Wertzeile(ab: "00:00", zahlen: [1.1])])
        XCTAssertEqual(welt.loop.werte.last?.werte.count, 7, "immer alle in einem Zug")
        // Auf den Hinweis nur bestaetigt: Der Merker ist neu, fuer Loop ist nichts anders.
        let davor = welt.loop.verlauf.count
        let bestaetigt = try tu(welt, "pumpenuhr_setzen", #"{"abstand":60,"ab":null,"beantwortet":"\#(welt.uhr.text)","weg":"hinweis"}"#)
        XCTAssertEqual(bestaetigt.first?["antwort.geschrieben"], .wahrheit(true))
        XCTAssertEqual(welt.loop.verlauf.count, davor)
        XCTAssertNotEqual(bestaetigt.first?["wirkt"], .null)
        // Eine andere Uhr schon.
        try tu(welt, "pumpenuhr_setzen", #"{"abstand":30,"ab":null,"beantwortet":"\#(welt.uhr.text)","weg":"hinweis"}"#)
        XCTAssertEqual(welt.loop.werte.last?.pumpenuhr, 30)
        try tu(welt, "insulin_setzen", #"{"name":"Fiasp","ab":"\#(welt.uhr.text)"}"#)
        XCTAssertEqual(welt.loop.werte.last?.insulin, .fiasp)
    }

    func testEinrichtungBisZumTest() throws {
        let welt = try Spielwelt(lage: "einrichtung_voll")
        XCTAssertEqual(welt.loop.werte, [], "halb gefuellte Werte lassen Loop abstuerzen")
        XCTAssertEqual(welt.loop.abgleiche.map(\.dosen), [[]])
        XCTAssertEqual(try welt.huelle.hole().count, 0, "„Wirkt noch“ gibt es hier nicht")
        XCTAssertEqual(try Post(XCTUnwrap(welt.kern.stand(.minute))).laufend, 1, "nachsehen zaehlt nicht mit")
        XCTAssertEqual(try tu(welt, "sensor_suchen").first?["antwort.was"], .text("einrichtung"))
        welt.uhr.jetzt += 300
        XCTAssertEqual(try welt.tu { $0.neueMinute() }.map(\.anlass), ["minute"])
        let post = try tu(welt, "einrichtung_fertig")
        XCTAssertEqual(post.first?["antwort.ok"], .wahrheit(true))
        XCTAssertEqual(post.map { $0["zustand"] }, [.text("bereit"), .text("bereit")])
        XCTAssertEqual(post.first?["lagen"], .liste([.text("lernt")]))
        XCTAssertEqual(welt.huelle.wuensche, [.einrichtungFertig])
        XCTAssertEqual(welt.huelle.postBeimWunsch, [1], "erst nach der Antwort")
        XCTAssertEqual(welt.loop.verlauf.suffix(2), ["werte", "abgleich"])
        XCTAssertEqual(try tu(welt, "sensor_suchen").first?["antwort.ok"], .wahrheit(true))
        XCTAssertEqual(welt.huelle.wuensche.last, .sensorSuchen)
    }

    // MARK: Zeitzone

    func testAuchEinFalscherAuftragBringtDieZeitzoneMit() throws {
        let welt = try Spielwelt(lage: "normal")
        welt.uhr.zone = try testzone("Africa/Tunis")
        XCTAssertEqual(try tu(welt, "besonderer_tag", "{}").first?["antwort.grund"], .text("feld"))
        XCTAssertEqual(try welt.protokoll.zeitzonen.staende.last?.zone, "Africa/Tunis")
    }

    func testNeueZeitzone() throws {
        let welt = try Spielwelt(lage: "normal")
        _ = try welt.huelle.hole()
        welt.uhr.zone = try testzone("America/New_York")
        let post = try welt.tu { $0.melde(.zeitzone) }
        XCTAssertEqual(post.map(\.anlass), ["zeitzone"])
        XCTAssertEqual(try welt.protokoll.zeitzonen.staende.last?.zone, "America/New_York")
        XCTAssertEqual(post.first?["stand"], .zahl(Double(try welt.protokoll.stand)))
        XCTAssertEqual(post.first?["uhr.zonen"]?.alsListe.map { $0.stelle("zone") }, [.text("America/New_York"), .text("Europe/Zurich")])
        XCTAssertEqual(post.first?["hinweis"], .text("uhr_neu"))
        welt.uhr.zone = try testzone("Europe/London")
        XCTAssertEqual(try welt.tu { $0.kehreZurueck() }.first?["uhr.zonen.0.zone"], .text("Europe/London"))
        XCTAssertEqual(try welt.protokoll.zeitzonen.staende.count, 3)
        XCTAssertEqual(try welt.tu { $0.melde(.mitternacht) }.map(\.anlass), ["mitternacht"])
    }

    // MARK: Reihenfolge

    func testAuftragOhneNummer() throws {
        let welt = try Spielwelt(lage: "normal")
        _ = try welt.huelle.hole()
        for text in ["Unsinn", "[]", #"{"bruecke":1}"#, #"{"bruecke":1,"auftrag":"laden","nummer":"x"}"#] {
            let post = try welt.schicke(Data(text.utf8))
            XCTAssertEqual(post.map(\.anlass), ["eigene"], text)
        }
        XCTAssertEqual(welt.huelle.zeilen.filter { $0 == "Auftrag ohne Nummer" }.count, 4)
        // Mit Nummer, aber ohne Namen: Die Antwort passt trotzdem zur Form.
        let post = try welt.schicke(Data(#"{"nummer":"\#(neueKennung().uuidString)"}"#.utf8))
        XCTAssertEqual(post.first?["antwort.grund"], .text("unbekannt"))
    }

    func testLaufendSteigtUndEinstellungenErstNachDerAntwort() throws {
        let welt = try Spielwelt(lage: "normal")
        var post = try welt.huelle.hole()
        post += try tu(welt, "stand_holen", #"{"warum":"tag"}"#)
        post += try tu(welt, "einstellungen_oeffnen")
        post += try tu(welt, "foto_waehlen")
        XCTAssertEqual(post.compactMap(\.laufend), Array(1...4))
        XCTAssertEqual(welt.huelle.wuensche, [.einstellungenOeffnen, .fotoWaehlen])
        XCTAssertEqual(welt.huelle.postBeimWunsch, [1, 1])
    }

    func testStilleAuftraege() throws {
        let welt = try Spielwelt(lage: "normal")
        _ = try welt.huelle.hole()
        XCTAssertEqual(try tu(welt, "fehler_melden", #"{"ort":"Heute","text":"kaputt"}"#).count, 0)
        XCTAssertEqual(welt.huelle.zeilen.last, "Seite, Heute: kaputt")
        XCTAssertEqual(try tu(welt, "gezeichnet", #"{"laufend":5,"ok":false,"zeichen":0}"#).count, 0)
        XCTAssertEqual(welt.huelle.wuensche, [.gezeichnet(laufend: 5, ok: false, zeichen: 0)])
        // Ist die Form falsch, gibt es doch eine Antwort. Sonst faende niemand den Fehler.
        XCTAssertEqual(try tu(welt, "fehler_melden", "{}").first?["antwort.grund"], .text("feld"))
        XCTAssertEqual(welt.huelle.zeilen.last, "Auftrag fehler_melden abgelehnt: feld inhalt.ort")
    }

    func testNurDieNeuesteSicherungWirdGeschrieben() throws {
        let welt = try Spielwelt(lage: "normal")
        let folge = try welt.protokoll.rest.folge
        // Drei Tipper liegen schon in der Reihe, bevor der Kern dazu kommt.
        let texte = try (1...3).map { stelle in
            try auftrag(welt, "sichern", #"{"folge":\#(folge + stelle),"inhalt":null}"#)
        }
        let davor = welt.platte.schreibende
        welt.kern.inDerSchlange {
            for text in texte {
                welt.kern.empfange(String(decoding: text, as: UTF8.self))
            }
        }
        welt.ruhe()
        XCTAssertEqual(JSONLeser.lies(try XCTUnwrap(welt.platte.dateien["sicherung.json"]))?.stelle("folge"), .zahl(Double(folge + 3)))
        XCTAssertEqual(welt.platte.schreibende - davor, 2, "ein Entwurf, einmal ersetzt")
    }

    // MARK: Laden (bruecke.md 6.3)

    private func versuche(_ welt: Spielwelt) -> Double? {
        welt.platte.dateien["start.json"].flatMap { JSONLeser.lies($0) }?.stelle("versuche")?.alsZahl
    }

    func testLadeversuche() throws {
        let welt = try Spielwelt(lage: "normal")
        let folge = try welt.protokoll.rest.folge + 10
        var eingabe = Beispiel.eingabe()
        eingabe["um"] = .text(welt.uhr.text)
        try welt.schicke(auftrag(welt, "sichern", JSONWert(Rest(folge: folge, inhalt: eingabe)).festerText))
        let nummer = neueKennung()
        var post = try tu(welt, "laden", #"{"seite":"1"}"#, nummer: nummer)
        XCTAssertEqual(post.map(\.anlass), ["laden"])
        XCTAssertEqual(post.first?["sicherung.inhalt"], .felder(eingabe))
        XCTAssertEqual(versuche(welt), 1)
        // Dieselbe Seite noch einmal: kein neuer Versuch.
        try tu(welt, "laden", #"{"seite":"1"}"#, nummer: nummer)
        XCTAssertEqual(versuche(welt), 1)
        // Ordentlich in den Hintergrund: Es lag nicht an der Eingabe.
        try welt.tu { $0.geheInDenHintergrund() }
        XCTAssertNil(versuche(welt))
        for erwartet in [1.0, 2] {
            welt.neuerKern()
            post = try tu(welt, "laden", #"{"seite":"1"}"#)
            XCTAssertNotEqual(post.last?["sicherung.inhalt"], .null)
            XCTAssertEqual(versuche(welt), erwartet)
        }
        try welt.tu { $0.geheInDenHintergrund() }
        XCTAssertEqual(versuche(welt), 1)
        // Wer in diesem Leben noch gar nicht geladen hat, nimmt auch keinen Versuch zurueck. Und jeder zaehlt nur einmal.
        welt.neuerKern()
        try welt.tu { $0.geheInDenHintergrund() }
        XCTAssertEqual(versuche(welt), 1)
        try tu(welt, "laden", #"{"seite":"1"}"#)
        try welt.tu { $0.geheInDenHintergrund() }
        try welt.tu { $0.geheInDenHintergrund() }
        XCTAssertEqual(versuche(welt), 1)
        try tu(welt, "laden", #"{"seite":"1"}"#)
        // Zweimal geladen, nie gezeichnet: Beim dritten Mal ohne sie, und der Satz steht da.
        post = try tu(welt, "laden", #"{"seite":"1"}"#)
        XCTAssertEqual(post.last?["sicherung.inhalt"], .null)
        XCTAssertEqual(post.last?["sicherung.folge"], .zahl(Double(folge + 1)))
        XCTAssertEqual(post.last?["hinweis"], .text("aenderung_fehlt"))
        XCTAssertNil(welt.platte.dateien["sicherung.json"])
        XCTAssertEqual(welt.platte.dateien.keys.filter { $0.hasPrefix("sicherung-kaputt") }.count, 1, "nie geloescht")
        // Gezeichnet: Der Zaehler ist weg. Mit `ok: false` nicht.
        try tu(welt, "gezeichnet", #"{"laufend":5,"ok":false,"zeichen":0}"#)
        XCTAssertEqual(versuche(welt), 3)
        try tu(welt, "gezeichnet", #"{"laufend":5,"ok":true,"zeichen":100}"#)
        XCTAssertNil(versuche(welt))
        // Laesst er sich nicht schreiben, laedt sie trotzdem. Kevin sieht es im Startprotokoll.
        welt.platte.beiSchritt = { [weak welt] _ in welt?.platte.stoere(bei: 0, mit: .scheitertVorher) }
        XCTAssertEqual(try tu(welt, "laden", #"{"seite":"1"}"#).last?.anlass, "laden")
        welt.platte.beiSchritt = nil
        XCTAssertTrue(welt.huelle.zeilen.contains { $0.hasPrefix("start.json nicht geschrieben") })
        welt.platte.ohneStoerung()
        XCTAssertNil(versuche(welt))
        let schreibend = welt.platte.schreibende
        try tu(welt, "gezeichnet", #"{"laufend":6,"ok":true,"zeichen":100}"#)
        XCTAssertEqual(welt.platte.schreibende, schreibend, "kommt nach jedem Stand und schreibt sonst nichts")
    }

    func testKaputterStartzaehlerGiltAlsNull() throws {
        for inhalt in ["", "[]", #"{"versuche":-5}"#, #"{"versuche":"x"}"#] {
            let welt = try Spielwelt(lage: "normal")
            welt.platte.lege("start.json", Data(inhalt.utf8))
            try tu(welt, "laden", #"{"seite":"1"}"#)
            XCTAssertEqual(versuche(welt), 1, inhalt)
        }
    }

    private func laden(_ welt: Spielwelt, _ aendere: (inout [String: JSONWert]) throws -> Void) throws -> Post {
        // Die Seite davor hat gezeichnet, es ist wieder der erste Versuch.
        try tu(welt, "gezeichnet", #"{"laufend":5,"ok":true,"zeichen":100}"#)
        var eingabe = Beispiel.eingabe(haupt: 88_000, pumpe: 88_010)
        try aendere(&eingabe)
        naechste += 1
        let folge = 1_000 + naechste
        try welt.schicke(auftrag(welt, "sichern", JSONWert(Rest(folge: folge, inhalt: eingabe)).festerText))
        XCTAssertNotNil(welt.platte.dateien["sicherung.json"])
        return try XCTUnwrap(tu(welt, "laden", #"{"seite":"1"}"#).last)
    }

    private func teil(_ name: String, _ nummer: UUID, _ id: UUID?) -> JSONWert {
        .felder(["teil": .text(name), "nummer": .text(nummer.uuidString), "id": id.map { .text($0.uuidString) } ?? .null])
    }

    func testErledigteTeile() throws {
        let welt = try Spielwelt(lage: "normal")
        let schonDa = try XCTUnwrap(welt.protokoll.pumpe.first).id
        let gebucht = try XCTUnwrap(welt.protokoll.gebucht.last).nummer
        // Nur ein Teil ist gebucht: Die Seite leert nur den.
        var post = try laden(welt) { $0["teile"] = .liste([teil("haupt", neueKennung(), neueKennung()), teil("pumpe", neueKennung(), schonDa), teil("umstand", gebucht, nil)]) }
        XCTAssertNotEqual(post["sicherung.inhalt"], .null)
        XCTAssertEqual(post["sicherung.erledigt"], .liste([.text("pumpe"), .text("umstand")]))
        // Das Blatt selbst ist gebucht: still weg, ohne Satz.
        for haupt in [teil("haupt", neueKennung(), schonDa)] {
            post = try laden(welt) { $0["teile"] = .liste([haupt, teil("pumpe", neueKennung(), schonDa)]) }
            XCTAssertEqual(post["sicherung.inhalt"], .null)
            XCTAssertEqual(post["sicherung.erledigt"], .liste([]))
            XCTAssertEqual(post["hinweis"], .text("senden"), "kein Satz ueber etwas Verlorenes")
        }
        // Ein neues Lieblingsessen steht nicht im Protokoll, zaehlt aber genauso.
        let essen = neueKennung()
        try tu(welt, "lieblingsessen_setzen", #"{"id":"\#(essen.uuidString)","name":"Brot","gramm":30,"tempo":"normal"}"#)
        post = try laden(welt) { $0["teile"] = .liste([teil("haupt", neueKennung(), nil), teil("lieblingsessen", neueKennung(), essen)]) }
        XCTAssertEqual(post["sicherung.erledigt"], .liste([.text("lieblingsessen")]))
    }

    func testAenderungSchonGespeichertOderZielVerschwunden() throws {
        func bezug(_ art: String, _ id: String?, _ offen: String, name: String? = nil) throws -> JSONWert {
            var felder: [String: JSONWert] = ["art": .text(art), "beim_oeffnen": try XCTUnwrap(JSONLeser.lies(Data(offen.utf8)))]
            felder["id"] = id.map { .text($0) }
            felder["name"] = name.map { .text($0) }
            return .felder(felder)
        }
        let mahlzeit = "00000100-7A52-4C0B-9A57-0D1E5B7C2A11"
        let pumpe = "00000201-7A52-4C0B-9A57-0D1E5B7C2A11"
        let finger = "00000301-7A52-4C0B-9A57-0D1E5B7C2A11"
        let notiz = "00000401-7A52-4C0B-9A57-0D1E5B7C2A11"
        let unbekannt = "0000FFFF-7A52-4C0B-9A57-0D1E5B7C2A11"
        let damals = #"{"text":"Laufen.","art":"sport","beginn":"2027-02-02T17:00:00.000+01:00","ende":null}"#
        let basalraten = try Spielwelt(lage: "normal").protokoll.werte.filter { $0.name == .basalrate }.count
        let faelle: [(JSONWert, String)] = [
            (try bezug("eintrag", mahlzeit, #"{"alte_staende":0}"#), "offen"), (try bezug("eintrag", mahlzeit, #"{"alte_staende":1}"#), "still"),
            (try bezug("eintrag", mahlzeit, "null"), "offen"), (try bezug("eintrag", unbekannt, #"{"alte_staende":0}"#), "satz"),
            (try bezug("pumpe", pumpe, "null"), "offen"), (try bezug("pumpe", unbekannt, "null"), "satz"),
            (try bezug("fingertest", finger, "null"), "offen"), (try bezug("fingertest", unbekannt, "null"), "satz"),
            (try bezug("notiz", notiz, damals), "offen"), (try bezug("notiz", notiz, damals.replacingOccurrences(of: "Laufen.", with: "Gehen.")), "still"),
            (try bezug("notiz", unbekannt, damals), "satz"),
            (try bezug("wert", nil, #"{"staende":\#(basalraten)}"#, name: "Basalrate"), "offen"),
            (try bezug("wert", nil, #"{"staende":\#(basalraten - 1)}"#, name: "Basalrate"), "still"),
            (try bezug("insulin", nil, #"{"staende":1}"#), "offen"), (try bezug("insulin", nil, #"{"staende":2}"#), "still"),
            (try bezug("pumpenuhr", nil, #"{"staende":1}"#), "offen"), (try bezug("pumpenuhr", nil, #"{"staende":2}"#), "still"),
        ]
        for (ziel, erwartet) in faelle {
            let welt = try Spielwelt(lage: "normal")
            let post = try laden(welt) { $0["bezug"] = ziel }
            XCTAssertEqual(post["sicherung.inhalt"] == .null, erwartet != "offen", "\(ziel.festerText)")
            XCTAssertEqual(post["hinweis"], .text(erwartet == "satz" ? "aenderung_fehlt" : "senden"), "\(ziel.festerText)")
            XCTAssertEqual(welt.platte.dateien["sicherung.json"] == nil, erwartet == "satz", "\(ziel.festerText)")
        }
        // Geloescht oder vorzeitig beendet heisst: Die Aenderung daran war schon gespeichert.
        for (name, inhalt, ziel) in [
            ("eintrag_loeschen", #"{"id":"\#(mahlzeit)"}"#, try bezug("eintrag", mahlzeit, "null")), ("pumpe_loeschen", #"{"id":"\#(pumpe)"}"#, try bezug("pumpe", pumpe, "null")),
            ("pumpe_beenden", #"{"id":"\#(pumpe)","ende":"2027-02-02T17:00:00.000+01:00"}"#, try bezug("pumpe", pumpe, "null")),
            ("notiz_loeschen", #"{"id":"\#(notiz)"}"#, try bezug("notiz", notiz, damals)),
            ("fingertest_loeschen", #"{"id":"\#(finger)","angekuendigt":{"vergleich_weg":["00000105-7A52-4C0B-9A57-0D1E5B7C2A11"]}}"#, try bezug("fingertest", finger, "null")),
        ] {
            let welt = try Spielwelt(lage: "normal")
            XCTAssertEqual(try tu(welt, name, inhalt).first?["antwort.ok"], .wahrheit(true), name)
            let post = try laden(welt) {
                $0["bezug"] = ziel
                $0["blatt"] = .text("zeit")
            }
            XCTAssertEqual(post["sicherung.inhalt"], .null, name)
            XCTAssertEqual(post["hinweis"], .text("senden"), name)
        }
        // Sah sie die beendete Umstellung nur an, steht sie nach dem Neuladen wieder da (Entscheidung 29).
        // Nur in der Uhrzeitwahl heisst das Ende: Es war schon gespeichert.
        let beendet = try Spielwelt(lage: "normal")
        try tu(beendet, "pumpe_beenden", #"{"id":"\#(pumpe)","ende":"2027-02-02T17:00:00.000+01:00"}"#)
        for (blatt, offen) in [("eintrag", true), ("zeit", false)] {
            let post = try laden(beendet) { eingabe in
                eingabe["bezug"] = try bezug("pumpe", pumpe, "null")
                eingabe["blatt"] = .text(blatt)
            }
            XCTAssertEqual(post["sicherung.inhalt"] != .null, offen, blatt)
            XCTAssertEqual(post["hinweis"], .text("senden"), blatt)
        }
        // Geloescht ist geloescht, egal welches Blatt.
        try tu(beendet, "pumpe_loeschen", #"{"id":"\#(pumpe)"}"#)
        let weg = try laden(beendet) { eingabe in
            eingabe["bezug"] = try bezug("pumpe", pumpe, "null")
            eingabe["blatt"] = .text("eintrag")
        }
        XCTAssertEqual(weg["sicherung.inhalt"], .null)
        // Beim Aendern steht die Kennung natuerlich schon da. Das macht den Teil nicht erledigt.
        let welt = try Spielwelt(lage: "normal")
        let post = try laden(welt) { eingabe in
            eingabe["bezug"] = try bezug("eintrag", mahlzeit, #"{"alte_staende":0}"#)
            eingabe["teile"] = .liste([teil("haupt", neueKennung(), UUID(uuidString: mahlzeit))])
        }
        XCTAssertNotEqual(post["sicherung.inhalt"], .null)
    }

    func testVerwerfen() throws {
        let welt = try Spielwelt(lage: "normal")
        _ = try laden(welt) { _ in }
        let folge = try XCTUnwrap(JSONLeser.lies(XCTUnwrap(welt.platte.dateien["sicherung.json"]))?.stelle("folge")?.alsZahl)
        let post = try tu(welt, "sicherung_verwerfen", #"{"folge":1,"warum":"feld"}"#)
        XCTAssertEqual(post.map(\.anlass), ["antwort"])
        XCTAssertEqual(post.first?["sicherung.folge"], .zahl(folge + 1))
        XCTAssertEqual(post.first?["hinweis"], .text("aenderung_fehlt"))
        XCTAssertNil(welt.platte.dateien["sicherung.json"])
        XCTAssertTrue(welt.huelle.zeilen.contains("Angefangene Eingabe passte nicht"))
        // Danach beginnt die Seite mit einer hoeheren Folge neu.
        try tu(welt, "sichern", #"{"folge":\#(Int(folge) + 2),"inhalt":null}"#)
        XCTAssertNotNil(welt.platte.dateien["sicherung.json"])
    }

    // MARK: Eigenes

    private func eigenes(_ welt: Spielwelt) throws -> Eigenes {
        guard case .lesbar(let eigenes, _) = Befund<Eigenes>(try XCTUnwrap(welt.platte.dateien["eigenes.json"])) else {
            throw CocoaError(.coderReadCorrupt)
        }
        return eigenes
    }

    func testAussehenLieblingsessenArten() throws {
        let welt = try Spielwelt(lage: "normal")
        var post = try tu(welt, "aussehen_setzen", #"{"design":"zitrone"}"#)
        XCTAssertEqual(post.last?["eigenes.aussehen.design"], .text("zitrone"))
        XCTAssertEqual(welt.huelle.wuensche, [.aussehenGeaendert])
        try tu(welt, "aussehen_setzen", #"{"modus":"hell"}"#)
        try tu(welt, "aussehen_setzen", #"{"aussen":false}"#)
        XCTAssertEqual(try eigenes(welt).aussehen, Aussehen(design: .zitrone, modus: .hell, aussen: false, bild: nil))
        try tu(welt, "aussehen_setzen", #"{"aussen":false}"#)
        XCTAssertEqual(welt.huelle.wuensche.count, 3, "nichts Neues, nichts zu tun")

        let (brot, reis) = (neueKennung(), neueKennung())
        try tu(welt, "lieblingsessen_setzen", #"{"id":"\#(brot.uuidString)","name":"Brot","gramm":30,"tempo":"normal"}"#)
        try tu(welt, "lieblingsessen_setzen", #"{"id":"\#(reis.uuidString)","name":"Reis","gramm":50,"tempo":"langsam"}"#)
        post = try tu(welt, "lieblingsessen_setzen", #"{"id":"\#(brot.uuidString)","name":"Brot, dick","gramm":35,"tempo":"normal"}"#)
        XCTAssertEqual(post.last?["eigenes.lieblingsessen"]?.alsListe.map { $0.stelle("name") }, [.text("Brot, dick"), .text("Reis")])
        try tu(welt, "lieblingsessen_loeschen", #"{"id":"\#(brot.uuidString)"}"#)
        XCTAssertEqual(try eigenes(welt).lieblingsessen.map(\.id), [reis])

        try tu(welt, "notizart_zeigen", #"{"art":"sport","zeigen":false}"#)
        try tu(welt, "notizart_zeigen", #"{"art":"pod","zeigen":false}"#)
        try tu(welt, "notizart_zeigen", #"{"art":"sport","zeigen":false}"#)
        XCTAssertEqual(try eigenes(welt).artenWeg, [.pod, .sport])
        try tu(welt, "notizart_zeigen", #"{"art":"pod","zeigen":true}"#)
        XCTAssertEqual(try eigenes(welt).artenWeg, [.sport])
        welt.neuerKern()
        XCTAssertEqual(try tu(welt, "stand_holen", #"{"warum":"alt"}"#).last?["eigenes.arten_weg"], .liste([.text("sport")]))
    }

    func testFoto() throws {
        let welt = try Spielwelt(lage: "normal")
        _ = try welt.huelle.hole()
        let (erstes, zweites) = (neueKennung(), neueKennung())
        var post = try welt.tu { $0.melde(.fotoDa(erstes)) }
        XCTAssertEqual(post.map(\.anlass), ["ereignis"])
        XCTAssertEqual(post.first?["ereignis"], .felder(["art": .text("foto"), "ergebnis": .text("da")]))
        XCTAssertEqual(post.first?["eigenes.aussehen.bild"], .text("seite://app/bild/\(erstes.uuidString).jpg"))
        XCTAssertEqual(welt.huelle.wuensche, [.aussehenGeaendert])
        try welt.tu { $0.melde(.fotoDa(zweites)) }
        XCTAssertEqual(welt.huelle.wuensche.last, .bildLoeschen(erstes), "erst wenn das neue auf der Platte steht")
        // Laesst es sich nicht merken, bleibt das alte, und das neue ist wieder weg.
        let drittes = neueKennung()
        welt.platte.stoere(bei: 1, mit: .scheitertVorher)
        welt.platte.stoere(bei: 2, mit: .scheitertVorher)
        post = try welt.tu { $0.melde(.fotoDa(drittes)) }
        welt.platte.ohneStoerung()
        XCTAssertEqual(post.first?["ereignis.ergebnis"], .text("geht_nicht"))
        XCTAssertEqual(welt.huelle.wuensche.last, .bildLoeschen(drittes))
        XCTAssertEqual(try eigenes(welt).bild, zweites)
        post = try tu(welt, "foto_entfernen")
        XCTAssertEqual(post.first?["eigenes.aussehen.bild"], .null)
        XCTAssertEqual(welt.huelle.wuensche.last, .bildLoeschen(zweites))
        XCTAssertEqual(try welt.tu { $0.melde(.fotoAbgebrochen) }.first?["ereignis.ergebnis"], .text("abgebrochen"))
    }

    func testFehlendesUndVerwaistesBild() throws {
        let welt = try Spielwelt(lage: "normal")
        XCTAssertEqual(welt.wuenscheBeimStart, [.bilderAufraeumen(behalte: nil)])
        let bild = neueKennung()
        try welt.tu { $0.melde(.fotoDa(bild)) }
        welt.neuerKern()
        XCTAssertEqual(welt.wuenscheBeimStart, [.bilderAufraeumen(behalte: bild)], "was in eigenes.json nicht steht, braucht niemand mehr")
        // Fehlt die Bilddatei, zeigt die Seite keines. Vergessen wird es nicht, vielleicht ist sie nur gesperrt.
        welt.huelle.umwelt.bildDa = { $0 != bild }
        XCTAssertEqual(try tu(welt, "stand_holen", #"{"warum":"alt"}"#).last?["eigenes.aussehen.bild"], .null)
        XCTAssertEqual(try eigenes(welt).bild, bild)
        // Laesst sich die Datei gerade nicht lesen, raeumt niemand auf.
        welt.platte.gesperrt = ["eigenes.json"]
        welt.neuerKern()
        XCTAssertEqual(welt.wuenscheBeimStart, [])
    }

    // MARK: Mittendrin gesperrt

    func testProtokollMittendrinNichtLesbar() throws {
        let welt = try Spielwelt(lage: "normal")
        var schritte = 0
        for tag in ["2027-01-31", "2027-02-01", "2027-02-02"] {
            let davor = welt.platte.schritte
            try tu(welt, "besonderer_tag", #"{"datum":"\#(tag)","besonders":\#(tag != "2027-01-31")}"#)
            schritte = welt.platte.schritte - davor
        }
        welt.loop.sofort = false
        try welt.tu { $0.neueMinute() }
        try welt.tu { $0.neueMinute() }
        XCTAssertEqual(welt.loop.wartendeAbgleiche, 1, "der zweite steht in der Reihe")
        // Das letzte Ersetzen meldet einen Fehler, und nachsehen geht auch nicht: Niemand weiss, was dort steht.
        let ersetzen = welt.platte.schritte + schritte - 1
        welt.platte.stoere(bei: schritte - 1, mit: .scheitertNachher)
        welt.platte.beiSchritt = { [weak welt] schritt in
            if schritt > ersetzen {
                welt?.platte.gesperrt = ["protokoll.json"]
            }
        }
        let post = try tu(welt, "besonderer_tag", #"{"datum":"2027-02-01","besonders":false}"#)
        XCTAssertEqual(post.first?["antwort.grund"], .text("speichern"))
        XCTAssertEqual(post.first?["zustand"], .text("unlesbar"))
        welt.loop.gleicheFertigAb(Spielloop.wirkung(um: welt.uhr.jetzt))
        welt.ruhe()
        XCTAssertEqual(welt.loop.wartendeAbgleiche, 0, "ohne Protokoll weiss niemand, was Loop bekommen soll")
        // Danach geht alles weiter, auch die Reihe.
        welt.platte.beiSchritt = nil
        welt.platte.gesperrt = []
        // Jeder Auftrag reicht dafuer, auch einer, der nichts bucht.
        XCTAssertEqual(try tu(welt, "stand_holen", #"{"warum":"alt"}"#).last?["zustand"], .text("bereit"))
        XCTAssertEqual(welt.loop.wartendeAbgleiche, 1)
        XCTAssertEqual(try welt.protokoll.tage.map(\.datum.text), ["2027-02-02"], "geschrieben war es doch")
    }

    // MARK: Zeit im Hintergrund

    func testWennFertig() throws {
        let welt = try Spielwelt(lage: "normal")
        let kasten = Zettelkasten()
        welt.kern.wennFertig { kasten.rein("leer") }
        welt.ruhe()
        XCTAssertEqual(kasten.alles, ["leer"], "es war nichts zu tun")
        let (id, _) = try mahlzeit(welt)
        welt.kern.wennFertig { kasten.rein("a") }
        welt.kern.wennFertig { kasten.rein("b") }
        welt.ruhe()
        XCTAssertEqual(kasten.alles, ["leer"], "Loop rechnet noch")
        welt.loop.sofort = false
        welt.loop.antworte(Spielloop.zahl(3, um: try jetzt(welt)))
        welt.ruhe()
        XCTAssertEqual(try eintrag(welt, id).vergleich, .da)
        XCTAssertEqual(kasten.alles, ["leer"], "der Abgleich fehlt noch")
        welt.loop.gleicheFertigAb(Spielloop.wirkung(um: welt.uhr.jetzt))
        welt.ruhe()
        XCTAssertEqual(kasten.alles, ["leer", "a", "b"], "jeder genau einmal")
        // Dahinter liegt noch etwas, auf das keine Antwort kommt. Auch dann meldet er sich.
        let still = try auftrag(welt, "fehler_melden", #"{"ort":"x","text":"y"}"#)
        welt.kern.inDerSchlange {
            welt.kern.wennFertig { kasten.rein("c") }
            welt.kern.empfange(String(decoding: still, as: UTF8.self))
        }
        welt.ruhe()
        XCTAssertEqual(kasten.alles.last, "c")
        // Ohne Protokoll faengt er mit Loop nichts an. Dann darf iOS die App auch anhalten.
        let zu = try Spielwelt(lage: "normal")
        zu.platte.gesperrt = ["protokoll.json"]
        zu.neuerKern()
        try zu.tu { $0.neueMinute() }
        zu.kern.wennFertig { kasten.rein("d") }
        zu.ruhe()
        XCTAssertEqual(kasten.alles.last, "d")
    }

    /// Fuer Live-Anzeige und Startfenster, ohne dass jemand die Datei des Kerns liest.
    func testDieWahlUnterAussehenIstLesbar() throws {
        let welt = try Spielwelt(lage: "normal")
        XCTAssertEqual(welt.kern.aussehen, Eigenes.abWerk(aussen: true).aussehen, "gleich nach dem Start")
        // Mitten im Wunsch gilt schon das Neue, und nichts haengt.
        let kasten = Zettelkasten()
        welt.huelle.beiWunsch = { [weak welt] wunsch in
            if wunsch == .aussehenGeaendert, let aussehen = welt?.kern.aussehen {
                kasten.rein("\(aussehen.design.rawValue) \(aussehen.modus.rawValue) \(aussehen.aussen)")
            }
        }
        try tu(welt, "aussehen_setzen", #"{"design":"zitrone"}"#)
        try tu(welt, "aussehen_setzen", #"{"modus":"dunkel"}"#)
        try tu(welt, "aussehen_setzen", #"{"aussen":false}"#)
        XCTAssertEqual(kasten.alles, ["zitrone auto true", "zitrone dunkel true", "zitrone dunkel false"])
        // Noch einmal dasselbe schreibt nichts, und einen frueheren Stand hebt niemand auf.
        let schreibend = welt.platte.schreibende
        try tu(welt, "aussehen_setzen", #"{"aussen":false}"#)
        XCTAssertEqual(welt.platte.schreibende, schreibend)
        XCTAssertEqual(welt.platte.dateien.keys.filter { $0.hasPrefix("eigenes") }, ["eigenes.json"])
        welt.neuerKern()
        welt.ruhe()
        XCTAssertEqual(welt.kern.aussehen?.aussen, false)
        // Gesperrt: Niemand weiss es, die Live-Anzeige bleibt, wie sie steht. Danach geht es wieder.
        welt.platte.gesperrt = ["eigenes.json"]
        welt.neuerKern()
        welt.ruhe()
        XCTAssertNil(welt.kern.aussehen)
        welt.platte.gesperrt = []
        try welt.tu { $0.neueMinute() }
        XCTAssertEqual(welt.kern.aussehen?.aussen, false)
    }

    func testJedesAussehenLaesstSichWaehlen() throws {
        let welt = try Spielwelt(lage: "normal")
        for design in ["zitrone", "tagebuch", "kontrast", "klar"] {
            XCTAssertEqual(try tu(welt, "aussehen_setzen", #"{"design":"\#(design)"}"#).last?["eigenes.aussehen.design"], .text(design))
        }
        for modus in ["hell", "dunkel", "auto"] {
            XCTAssertEqual(try tu(welt, "aussehen_setzen", #"{"modus":"\#(modus)"}"#).last?["eigenes.aussehen.modus"], .text(modus))
        }
    }

    /// Sonst bekommt „sichern“ keine Antwort. Geht es nicht, muss die Seite es wissen.
    func testSichernOhneProtokollWirdAbgelehnt() throws {
        let welt = try Spielwelt(lage: "normal")
        welt.platte.gesperrt = ["protokoll.json"]
        welt.neuerKern()
        _ = try welt.huelle.hole()
        let post = try welt.schicke(auftragOhneProtokoll(welt, "sichern", #"{"folge":900,"inhalt":null}"#))
        XCTAssertEqual(post.first?["antwort.grund"], .text("falsche_phase"))
        XCTAssertNil(welt.platte.dateien["sicherung.json"])
    }

    func testEigenesNichtGespeichert() throws {
        let welt = try Spielwelt(lage: "normal")
        try tu(welt, "aussehen_setzen", #"{"design":"zitrone"}"#)
        welt.platte.beiSchritt = { [weak welt] _ in welt?.platte.stoere(bei: 0, mit: .scheitertVorher) }
        let post = try welt.schicke(auftragOhneProtokoll(welt, "aussehen_setzen", #"{"design":"kontrast"}"#))
        welt.platte.beiSchritt = nil
        welt.platte.ohneStoerung()
        XCTAssertEqual(post.last?["antwort.grund"], .text("speichern"))
        XCTAssertEqual(try tu(welt, "stand_holen", #"{"warum":"alt"}"#).last?["eigenes.aussehen.design"], .text("zitrone"))
    }

    func testUnlesbaresEigenesLaesstDieLiveAnzeigeWieSieIst() throws {
        for live in [true, false] {
            let welt = try Spielwelt(lage: "normal")
            XCTAssertEqual(welt.huelle.zeilen, [], "bei einem gesunden Start gibt es nichts zu melden")
            welt.platte.lege("eigenes.json", Data("kaputt".utf8))
            welt.huelle.umwelt.liveAnzeige = live
            welt.neuerKern()
            XCTAssertEqual(try tu(welt, "stand_holen", #"{"warum":"alt"}"#).last?["eigenes.aussehen.aussen"], .wahrheit(live))
            XCTAssertTrue(welt.huelle.zeilen.contains("eigenes.json nicht lesbar"))
            XCTAssertEqual(welt.platte.dateien.keys.filter { $0.hasPrefix("eigenes-kaputt") }.count, 1)
        }
        // Fehlt sie nur, ist alles wie ab Werk.
        let welt = try Spielwelt(lage: "normal")
        welt.huelle.umwelt.liveAnzeige = false
        XCTAssertEqual(try tu(welt, "stand_holen", #"{"warum":"alt"}"#).last?["eigenes.aussehen.aussen"], .wahrheit(true))
        // Gerade gesperrt: nichts umbenennen, und beim naechsten Mal geht es.
        let gesperrt = try Spielwelt(lage: "normal")
        try tu(gesperrt, "aussehen_setzen", #"{"design":"zitrone"}"#)
        gesperrt.platte.gesperrt = ["eigenes.json"]
        gesperrt.neuerKern()
        XCTAssertEqual(try tu(gesperrt, "stand_holen", #"{"warum":"alt"}"#).last?["eigenes.aussehen.design"], .text("klar"))
        XCTAssertEqual(try tu(gesperrt, "aussehen_setzen", #"{"modus":"hell"}"#).last?["antwort.grund"], .text("speichern"))
        gesperrt.platte.gesperrt = []
        XCTAssertEqual(try tu(gesperrt, "stand_holen", #"{"warum":"alt"}"#).last?["eigenes.aussehen.design"], .text("zitrone"))
    }

    // MARK: Senden

    private func daten(_ post: Post?) -> [JSONWert?] {
        ["alles", "eintraege", "notizen", "sonst"].map { post?["daten.neu_seitdem.\($0)"] } + [post?["daten.test_ende"]]
    }

    func testSendenUndNeuSeitdem() throws {
        let welt = try Spielwelt(lage: "normal")
        func stand() throws -> Post? {
            try tu(welt, "stand_holen", #"{"warum":"alt"}"#).last
        }
        var post = try stand()
        XCTAssertEqual(post?["daten.zuletzt_gesendet"], .null)
        XCTAssertEqual(daten(post), [.wahrheit(true), .zahl(9), .zahl(2), .wahrheit(false), .zahl(0)])
        post = try tu(welt, "teilen", #"{"was":"daten","aus_ende":true}"#).last
        XCTAssertEqual(post?["antwort.ok"], .wahrheit(true))
        XCTAssertEqual(welt.huelle.wuensche, [.datenTeilen(ausEnde: true)])
        XCTAssertEqual(try tu(welt, "teilen", #"{"was":"daten","aus_ende":true}"#).last?["antwort.grund"], .text("beschaeftigt"))
        // Was dazukommt, waehrend das Menue offen ist, steht nicht in der Datei.
        XCTAssertEqual(try welt.tu { $0.melde(.teilen(.menueOffen)) }.last?["ereignis.ergebnis"], .text("menue_offen"))
        try tu(welt, "besonderer_tag", #"{"datum":"2027-02-02","besonders":true}"#)
        post = try welt.tu { $0.melde(.teilen(.gesendet(mit: .airDrop, ausEnde: true))) }.last
        XCTAssertEqual(post?["ereignis"], .felder(["art": .text("teilen"), "ergebnis": .text("gesendet"), "mit": .text("AirDrop")]))
        XCTAssertEqual(post?["daten.zuletzt_gesendet"], .text(welt.uhr.text))
        XCTAssertEqual(daten(post), [.wahrheit(false), .zahl(0), .zahl(0), .wahrheit(true), .zahl(0)], "der besondere Tag fehlt Kevin noch")
        XCTAssertEqual(post?["protokoll.notizen.0.gesendet"], .text("ja"))
        // Noch einmal, jetzt mit allem.
        try tu(welt, "teilen", #"{"was":"daten","aus_ende":true}"#)
        XCTAssertEqual(welt.huelle.wuensche.last, .datenTeilen(ausEnde: true), "kommt aus „Test beenden“")
        post = try welt.tu { $0.melde(.teilen(.gesendet(mit: .nachrichten, ausEnde: true))) }.last
        XCTAssertEqual(daten(post), [.wahrheit(false), .zahl(0), .zahl(0), .wahrheit(false), .zahl(1)])
        XCTAssertEqual(try tu(welt, "kevin_bestaetigt").last?["daten.test_ende"], .zahl(2))
        welt.neuerKern()
        XCTAssertEqual(daten(try stand()).last, .zahl(2), "das uebersteht einen Neustart")
        // Danach etwas Neues, und nur ueber „Daten“ gesendet: „Test beenden“ steht wieder bei Schritt 1.
        try tu(welt, "notiz_anlegen", #"{"id":"\#(neueKennung().uuidString)","zeit":"\#(welt.uhr.text)","seite":"Heute","text":"neu","umstand":null}"#)
        XCTAssertEqual(daten(try stand()), [.wahrheit(false), .zahl(0), .zahl(1), .wahrheit(false), .zahl(0)])
        post = try welt.tu { $0.melde(.teilen(.gesendet(mit: .airDrop, ausEnde: false))) }.last
        XCTAssertEqual(daten(post), [.wahrheit(false), .zahl(0), .zahl(0), .wahrheit(false), .zahl(0)])
        XCTAssertEqual(try tu(welt, "kevin_bestaetigt").last?["antwort.was"], .text("test_ende"))
    }

    func testNachDemSendenZaehltWiederDerStandVonJetzt() throws {
        let welt = try Spielwelt(lage: "normal")
        try tu(welt, "teilen", #"{"was":"daten","aus_ende":false}"#)
        try welt.tu { $0.melde(.teilen(.gesendet(mit: .airDrop, ausEnde: false))) }
        try tu(welt, "besonderer_tag", #"{"datum":"2027-02-02","besonders":true}"#)
        let post = try welt.tu { $0.melde(.teilen(.gesendet(mit: .airDrop, ausEnde: false))) }.last
        XCTAssertEqual(daten(post), [.wahrheit(false), .zahl(0), .zahl(0), .wahrheit(false), .zahl(0)])
    }

    func testWasNichtAlsGesendetZaehlt() throws {
        for ergebnis in [Ereignis.Teilen.nurGesichert, .anderesZiel, .abgebrochen, .kaputt] {
            let welt = try Spielwelt(lage: "normal")
            try tu(welt, "teilen", #"{"was":"daten","aus_ende":false}"#)
            let post = try welt.tu { $0.melde(.teilen(ergebnis)) }.last
            XCTAssertEqual(post?["daten.zuletzt_gesendet"], .null)
            XCTAssertEqual(post?["ereignis.mit"], .null)
            XCTAssertNil(welt.platte.dateien["gesendet.json"])
            XCTAssertEqual(try tu(welt, "teilen", #"{"was":"daten","aus_ende":false}"#).last?["antwort.ok"], .wahrheit(true), "es geht gleich noch einmal")
        }
        let welt = try Spielwelt(lage: "normal")
        try tu(welt, "teilen", #"{"was":"daten","aus_ende":false}"#)
        XCTAssertEqual(try tu(welt, "teilen_abbrechen").last?["antwort.ok"], .wahrheit(true))
        XCTAssertEqual(welt.huelle.wuensche, [.datenTeilen(ausEnde: false), .teilenAbbrechen])
        XCTAssertEqual(try tu(welt, "teilen", #"{"was":"daten","aus_ende":false}"#).last?["antwort.ok"], .wahrheit(true))
        XCTAssertEqual(try tu(welt, "teilen", #"{"was":"rohdateien","aus_ende":false}"#).last?["antwort.was"], .text("was"))
    }

    func testGesendetNichtGespeichertGiltAlsNichtGesendet() throws {
        let welt = try Spielwelt(lage: "normal")
        welt.platte.beiSchritt = { [weak welt] _ in welt?.platte.stoere(bei: 0, mit: .scheitertVorher) }
        try welt.tu { $0.melde(.teilen(.gesendet(mit: .airDrop, ausEnde: true))) }
        welt.platte.beiSchritt = nil
        welt.platte.ohneStoerung()
        XCTAssertEqual(try tu(welt, "stand_holen", #"{"warum":"alt"}"#).last?["daten.zuletzt_gesendet"], .null)
        try welt.tu { $0.melde(.teilen(.gesendet(mit: .airDrop, ausEnde: true))) }
        // Kevins Ja laesst sich nicht merken.
        let ja = try auftrag(welt, "kevin_bestaetigt", "{}")
        welt.platte.beiSchritt = { [weak welt] _ in welt?.platte.stoere(bei: 0, mit: .scheitertVorher) }
        let nein = try welt.schicke(ja).last
        XCTAssertEqual(nein?["antwort.grund"], .text("speichern"))
        XCTAssertEqual(nein?["antwort.geschrieben"], .wahrheit(false))
        welt.platte.beiSchritt = nil
        welt.platte.ohneStoerung()
        XCTAssertEqual(try tu(welt, "kevin_bestaetigt").last?["antwort.geschrieben"], .wahrheit(true))
        XCTAssertEqual(try tu(welt, "kevin_bestaetigt").last?["antwort.geschrieben"], .wahrheit(false), "zweimal schadet nicht")
        // Unlesbar gilt als nie gesendet.
        welt.platte.lege("gesendet.json", Data("{}".utf8))
        welt.neuerKern()
        XCTAssertEqual(try tu(welt, "stand_holen", #"{"warum":"alt"}"#).last?["daten.neu_seitdem.alles"], .wahrheit(true))
        XCTAssertTrue(welt.huelle.zeilen.contains("gesendet.json nicht lesbar"))
    }

    func testGeaenderteNotizIstEineFruehereFassung() throws {
        let welt = try Spielwelt(lage: "normal")
        try welt.tu { $0.melde(.teilen(.gesendet(mit: .airDrop, ausEnde: false))) }
        let post = try tu(welt, "notiz_aendern", """
            {"id":"00000402-7A52-4C0B-9A57-0D1E5B7C2A11","beim_oeffnen":{"text":"Die Kurve war kurz weg.","art":null,
             "beginn":"2027-02-03T07:25:02.100+01:00","ende":null},"neu":{"text":"Sie ist wieder da."}}
            """)
        XCTAssertEqual(post.first?["protokoll.notizen"]?.alsListe.map { $0.stelle("gesendet") }, [.text("ja"), .text("fruehere_fassung")])
    }

    func testZuckerHinweisWegSagtEsDerHuelle() throws {
        let welt = try Spielwelt(lage: "normal")
        try tu(welt, "hinweis_weg", #"{"hinweis":"aenderung_fehlt"}"#)
        XCTAssertEqual(welt.huelle.wuensche, [])
        try tu(welt, "hinweis_weg", #"{"hinweis":"zucker_steigt"}"#)
        XCTAssertEqual(welt.huelle.wuensche, [.zuckerHinweisWeg])
    }
}
