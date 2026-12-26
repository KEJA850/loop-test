import Foundation
import XCTest
@testable import Kern

/// Was in Loops Speicher stehen soll (T13, T14). Die Beispiele kommen aus „Klappt, wenn“ im Bauplan.
final class LoopsollTests: XCTestCase {
    private let tag = "2027-02-03T"

    private func um(_ uhr: String) throws -> Zeitpunkt {
        try zeit(tag + uhr + ":00.000+01:00")
    }

    /// Testbeginn vor fuenf Tagen, Pumpe und iPhone zeigen dieselbe Zeit.
    private func protokoll(_ plan: [(String, Double)], grenze: Double = 5) throws -> Protokoll {
        let beginn = try zeit("2027-01-29T09:00:00.000+01:00")
        var p = Protokoll.leer(jetzt: beginn, zeitzonen: Zeitzonenliste())
        p.einrichtung = nil
        p.testBeginn = beginn
        p.werte = [stand(.basalrate, plan, beginn), stand(.maximaleBasalrate, [("00:00", grenze)], beginn)]
        p.insulin = [Insulinstand(name: .lyumjev, ab: beginn, eingabe: beginn, nur: false)]
        p.pumpenuhr = [Pumpenuhrstand(abstand: 60, ab: beginn, eingabe: beginn, nur: false)]
        return p
    }

    private func stand(_ name: Wertname, _ zeilen: [(String, Double)], _ ab: Zeitpunkt) -> Wertstand {
        Wertstand(name: name, ab: ab, eingabe: ab, zeilen: zeilen.map { Wertzeile(ab: $0.0, zahlen: [$0.1]) }, nur: false)
    }

    private func umstellung(
        _ nummer: Int, _ art: Pumpenart, _ von: Zeitpunkt, _ bis: Zeitpunkt?, rate: Double? = nil, prozent: Int? = nil, echt: Zeitpunkt? = nil
    ) -> Pumpenaenderung {
        Pumpenaenderung(
            id: Beispiel.kennung(nummer), art: art, beginn: von, ende: echt ?? bis, endeEingabe: echt, geplant: bis, rate: rate,
            prozent: prozent, eingabe: von, geloescht: nil)
    }

    private struct Stueck: Equatable, CustomStringConvertible {
        let von: String
        let bis: String
        let rate: Double
        let plan: Double
        let menge: Double

        var description: String {
            "\(von)-\(bis) \(rate)/\(plan) \(menge)"
        }
    }

    private func stuecke(_ p: Protokoll, _ jetzt: Zeitpunkt) throws -> [Stueck] {
        try p.loopsoll(jetzt: jetzt).dosen.filter { $0.art != .bolus }.map {
            Stueck(
                von: $0.beginn.uhrzeit.text, bis: try XCTUnwrap($0.ende).uhrzeit.text, rate: Menge.gerundet($0.rate * 10) / 10,
                plan: $0.planrate, menge: Menge.gerundet($0.menge * 10) / 10)
        }
    }

    // MARK: Pause, Weniger, Mehr

    func testProzentFolgtDemTagesprofil() throws {
        var p = try protokoll([("00:00", 0.80), ("06:00", 0.95)])
        p.pumpe = [umstellung(1, .weniger, try um("05:00"), try um("07:00"), prozent: 50)]
        XCTAssertEqual(try stuecke(p, try um("12:00")), [
            Stueck(von: "05:00", bis: "06:00", rate: 0.40, plan: 0.80, menge: 0.40),
            Stueck(von: "06:00", bis: "07:00", rate: 0.475, plan: 0.95, menge: 0.475),
        ])
        let dosen = p.loopsoll(jetzt: try um("12:00")).dosen
        XCTAssertEqual(dosen.map(\.kennung), ["test-\(Beispiel.kennung(1).uuidString)-1", "test-\(Beispiel.kennung(1).uuidString)-2"])
        XCTAssertEqual(dosen.map(\.art), [.rate, .rate])
        XCTAssertEqual(dosen.map(\.insulin), [.lyumjev, .lyumjev])
    }

    func testAbgegebenZaehltNachDemPlanVomBeginn() throws {
        // Um 11:00 gilt eine neue Basalrate. Geflossen sind trotzdem 3,00 IE und nicht 3,90.
        var p = try protokoll([("00:00", 1.00)])
        p.pumpe = [umstellung(1, .weniger, try um("05:00"), try um("11:00"), prozent: 50)]
        p.werte.append(stand(.basalrate, [("00:00", 1.30)], try um("11:00")))
        XCTAssertEqual(try stuecke(p, try um("12:00")), [Stueck(von: "05:00", bis: "11:00", rate: 0.50, plan: 1.30, menge: 3.00)])
    }

    func testProzentTeiltAnDenGrenzenBeiderPlaene() throws {
        var p = try protokoll([("00:00", 1.00), ("06:00", 2.00)])
        p.pumpe = [
            umstellung(1, .weniger, try um("05:00"), try um("08:00"), prozent: 50),
            umstellung(2, .weniger, try um("08:30"), try um("10:00"), rate: 0.1),
        ]
        p.werte.append(stand(.basalrate, [("00:00", 0.80), ("07:00", 0.90), ("09:00", 0.70)], try um("11:00")))
        XCTAssertEqual(try stuecke(p, try um("12:00")), [
            Stueck(von: "05:00", bis: "06:00", rate: 0.50, plan: 0.80, menge: 0.50),
            Stueck(von: "06:00", bis: "07:00", rate: 1.00, plan: 0.80, menge: 1.00),
            Stueck(von: "07:00", bis: "08:00", rate: 1.00, plan: 0.90, menge: 1.00),
            // Eine feste Rate haengt nicht am alten Plan.
            Stueck(von: "08:30", bis: "09:00", rate: 0.10, plan: 0.90, menge: 0.05),
            Stueck(von: "09:00", bis: "10:00", rate: 0.10, plan: 0.70, menge: 0.10),
        ])
    }

    func testMehrGehtNurBisZurMaximalenBasalrate() throws {
        var p = try protokoll([("00:00", 0.95)], grenze: 1.50)
        p.pumpe = [umstellung(1, .mehr, try um("10:00"), try um("14:00"), prozent: 95)]
        XCTAssertEqual(try stuecke(p, try um("12:00")).map(\.rate), [1.50])
        XCTAssertEqual(p.loopsoll(jetzt: try um("12:00")).laufendeRate?.rate, 1.50, "auch solange es laeuft")
        // Es zaehlt die Grenze vom Beginn. Eine neue aendert nichts mehr an dem, was geflossen ist.
        p = try protokoll([("00:00", 0.95)], grenze: 1.00)
        p.pumpe = [umstellung(1, .mehr, try um("09:00"), try um("12:00"), prozent: 95)]
        p.werte.append(stand(.maximaleBasalrate, [("00:00", 3)], try um("12:12")))
        XCTAssertEqual(try stuecke(p, try um("13:00")).map(\.rate), [1.00])
        // Liegt schon der Plan ueber der Grenze, wird nichts gekuerzt. Der PC rechnet genauso.
        p = try protokoll([("00:00", 2.00)], grenze: 1.00)
        p.pumpe = [umstellung(1, .mehr, try um("09:00"), try um("12:00"), prozent: 50)]
        XCTAssertEqual(try stuecke(p, try um("13:00")).map(\.rate), [], "2,00 ist genau der Plan")
    }

    func testEinStueckDasNichtsAendertKommtNichtHinein() throws {
        var p = try protokoll([("00:00", 1.20), ("06:00", 0.80)])
        p.pumpe = [umstellung(1, .weniger, try um("05:30"), try um("11:30"), rate: 0.80)]
        let soll = p.loopsoll(jetzt: try um("08:00"))
        XCTAssertEqual(try stuecke(p, try um("08:00")), [Stueck(von: "05:30", bis: "06:00", rate: 0.80, plan: 1.20, menge: 0.40)])
        XCTAssertEqual(soll.laufendeRate, LaufendeRate(rate: 0.80, beginn: try um("05:30"), ende: try um("11:30")), "die laufende Rate bleibt gesetzt")
        // Die Kennung haengt am Platz des Stuecks, auch wenn eines davor fehlt.
        p = try protokoll([("00:00", 0.80), ("06:00", 1.20)])
        p.pumpe = [umstellung(1, .weniger, try um("05:30"), try um("11:30"), rate: 0.80)]
        XCTAssertEqual(p.loopsoll(jetzt: try um("08:00")).dosen.map(\.kennung), ["test-\(Beispiel.kennung(1).uuidString)-2"])
    }

    func testLaufendePauseGehtBisJetzt() throws {
        var p = try protokoll([("00:00", 0.90)])
        p.pumpe = [umstellung(1, .pausiert, try um("11:41"), nil)]
        XCTAssertEqual(try stuecke(p, try um("12:11")), [Stueck(von: "11:41", bis: "12:11", rate: 0, plan: 0.90, menge: 0)])
        let soll = p.loopsoll(jetzt: try um("12:11"))
        XCTAssertEqual(soll.dosen.map(\.art), [.pause])
        XCTAssertEqual(soll.dosen.map(\.rate), [0])
        XCTAssertNil(soll.laufendeRate, "bei einer Pause wird sie geleert")
        // Ein Stueck ohne Dauer haelt Loop fuer eine laufende Pause. Es kommt nie hinein.
        XCTAssertEqual(try stuecke(p, try um("11:41")), [])
        p.pumpe = [umstellung(1, .pausiert, try um("11:41"), nil, echt: try um("11:41"))]
        XCTAssertEqual(try stuecke(p, try um("12:11")), [])
    }

    func testPauseBleibtAuchBeiPlanNull() throws {
        var p = try protokoll([("00:00", 0)])
        p.pumpe = [umstellung(1, .pausiert, try um("11:00"), nil), umstellung(2, .weniger, try um("09:00"), try um("10:00"), rate: 0)]
        XCTAssertEqual(p.loopsoll(jetzt: try um("12:00")).dosen.map(\.art), [.pause], "nur eine Rate gleich dem Plan faellt weg")
    }

    func testAbgeloestEndetBeimBeginnDerNeuen() throws {
        var p = try protokoll([("00:00", 1.00)])
        p.pumpe = [
            umstellung(1, .weniger, try um("11:00"), try um("13:00"), rate: 0.50),
            umstellung(2, .pausiert, try um("12:00"), nil),
        ]
        XCTAssertEqual(try stuecke(p, try um("12:30")).map(\.description), ["12:00-12:30 0.0/1.0 0.0", "11:00-12:00 0.5/1.0 0.5"].reversed())
        p.pumpe[1].geloescht = try um("12:20")
        XCTAssertEqual(try stuecke(p, try um("12:30")).map(\.description), ["11:00-13:00 0.5/1.0 1.0"], "danach gilt wieder ihr eigenes Ende")
        XCTAssertNotNil(p.loopsoll(jetzt: try um("12:30")).laufendeRate)
        XCTAssertNil(p.loopsoll(jetzt: try um("13:00")).laufendeRate, "genau am Ende laeuft nichts mehr")
    }

    func testDieUhrDerPumpeZaehlt() throws {
        // Die Pumpe zeigt 7 Stunden weniger: 12:41 am iPhone ist 05:41 an der Pumpe.
        var p = try protokoll([("00:00", 0.50), ("06:00", 1.00)])
        p.pumpenuhr = [Pumpenuhrstand(abstand: 60 - 7 * 60, ab: try um("00:00"), eingabe: try um("00:00"), nur: false)]
        p.pumpe = [umstellung(1, .weniger, try um("12:00"), try um("14:00"), prozent: 50)]
        XCTAssertEqual(try stuecke(p, try um("15:00")), [
            Stueck(von: "12:00", bis: "13:00", rate: 0.25, plan: 0.50, menge: 0.25),
            Stueck(von: "13:00", bis: "14:00", rate: 0.50, plan: 1.00, menge: 0.50),
        ])
    }

    func testUeberMitternachtUndLangePause() throws {
        var p = try protokoll([("00:00", 0.50), ("12:00", 1.00)])
        p.pumpe = [umstellung(1, .pausiert, try zeit("2027-01-31T11:00:00.000+01:00"), nil)]
        // Begonnen vor dem Fenster, offen bis jetzt: Alle Stuecke, die hineinreichen, mit fester Kennung.
        let soll = p.loopsoll(jetzt: try um("10:00"))
        XCTAssertEqual(soll.ab, try zeit("2027-02-01T22:00:00.000+01:00"))
        XCTAssertEqual(try stuecke(p, try um("10:00")).map(\.description), [
            "12:00-00:00 0.0/1.0 0.0", "00:00-12:00 0.0/0.5 0.0", "12:00-00:00 0.0/1.0 0.0", "00:00-10:00 0.0/0.5 0.0",
        ])
        XCTAssertEqual(soll.dosen.first?.kennung, "test-\(Beispiel.kennung(1).uuidString)-4")
    }

    func testZeitumstellungVerschiebtDiePumpeNicht() throws {
        // Der DASH stellt sich nie selbst um. 02:00 an der Pumpe ist nach der Umstellung 03:00 am iPhone.
        var p = try protokoll([("00:00", 0.50), ("04:00", 1.00)])
        let von = try zeit("2027-03-28T01:00:00.000+01:00")
        p.pumpe = [umstellung(1, .weniger, von, try zeit("2027-03-28T06:00:00.000+02:00"), prozent: 50)]
        let stuecke = p.loopsoll(jetzt: try zeit("2027-03-28T08:00:00.000+02:00")).dosen
        XCTAssertEqual(stuecke.map(\.menge), [0.75, 0.50])
        XCTAssertEqual(stuecke.last?.beginn.datum, try zeit("2027-03-28T05:00:00.000+02:00").datum)
    }

    /// Zufaellige Umstellungen, Plaene und Uhren. Nachgerechnet wird anders als im Kern: Minute fuer Minute.
    func testZufaelligeUmstellungenMinuteFuerMinute() throws {
        var wuerfel = Wuerfel(14)
        for lauf in 0..<Laenge.anzahl(400, kurz: 60) {
            var p = try protokoll([("00:00", 1)], grenze: 1)
            let anfang = try um("00:00")
            func spaeter(_ minuten: Int) throws -> Zeitpunkt {
                try XCTUnwrap(anfang.spaeter(um: .minuten(minuten)))
            }
            func plan() -> [Wertzeile] {
                let stunden = Set((0..<wuerfel.zahl(0...4)).map { _ in wuerfel.zahl(1...47) }).sorted()
                return ([0] + stunden).map { halbe in
                    Wertzeile(ab: String(format: "%02d:%02d", halbe / 2, halbe % 2 * 30), zahlen: [Double(wuerfel.zahl(0...40)) / 20])
                }
            }
            p.werte = []
            for ab in [-5000, 0, wuerfel.zahl(0...1440)] {
                p.werte.append(Wertstand(name: .basalrate, ab: try spaeter(ab), eingabe: anfang, zeilen: plan(), nur: false))
                p.werte.append(Wertstand(name: .maximaleBasalrate, ab: try spaeter(ab), eingabe: anfang, zeilen: [Wertzeile(ab: "00:00", zahlen: [Double(wuerfel.zahl(1...50)) / 20])], nur: false))
                p.pumpenuhr.append(Pumpenuhrstand(abstand: 60 + 5 * wuerfel.zahl(-150...150), ab: try spaeter(ab), eingabe: anfang, nur: false))
            }
            for nummer in 1...wuerfel.zahl(1...4) {
                let art: Pumpenart = [.pausiert, .weniger, .mehr][wuerfel.zahl(0...2)]
                let beginn = wuerfel.zahl(0...1300)
                let ende = art == .pausiert ? nil : beginn + 30 * wuerfel.zahl(1...20)
                let inProzent = art != .pausiert && wuerfel.trifft(einsVon: 2)
                p.pumpe.append(umstellung(
                    nummer, art, try spaeter(beginn), try ende.map(spaeter), rate: art == .pausiert || inProzent ? nil : Double(wuerfel.zahl(0...40)) / 20,
                    prozent: inProzent ? 5 * wuerfel.zahl(1...19) : nil))
            }
            let jetzt = 1440
            let soll = p.loopsoll(jetzt: try spaeter(jetzt))

            // Wert eines Plans zu einer Minute, mit der Uhr der Pumpe von `stand`.
            func wert(_ name: Wertname, _ minute: Int, stand: Int) throws -> Double {
                let wann = try spaeter(stand)
                let zeilen = try XCTUnwrap(p.werte.last { $0.name == name && !$0.ab.istNach(wann) }).zeilen
                let uhr = try XCTUnwrap(p.pumpenuhr.last { !$0.ab.istNach(wann) }).abstand
                let anDerPumpe = ((minute - 60 + uhr) % 1440 + 1440) % 1440
                let text = String(format: "%02d:%02d", anDerPumpe / 60, anDerPumpe % 60)
                return try XCTUnwrap(zeilen.last { $0.ab <= text }?.zahlen.first)
            }
            for (nummer, zeile) in p.pumpe.enumerated() {
                let beginn = Int(anfang.dauer(bis: zeile.beginn).inMinuten)
                // Abgeloest von jeder, die spaeter beginnt, bei gleichem Beginn von der spaeter eingetragenen.
                let andere = p.pumpe.enumerated().compactMap { stelle, andere -> Int? in
                    let ab = Int(anfang.dauer(bis: andere.beginn).inMinuten)
                    return ab > beginn || (ab == beginn && stelle > nummer) ? ab : nil
                }
                let eigenes = zeile.ende.map { Int(anfang.dauer(bis: $0).inMinuten) } ?? jetzt
                let ende = ([eigenes] + andere).min() ?? eigenes
                let stuecke = soll.dosen.filter { $0.kennung.hasPrefix("test-\(zeile.id.uuidString)-") }
                for minute in stride(from: beginn - 5, to: max(ende, eigenes) + 5, by: 1) {
                    let wann = try spaeter(minute)
                    let hier = stuecke.filter { !$0.beginn.istNach(wann) && ($0.ende?.istNach(wann) ?? false) }
                    guard minute >= beginn, minute < ende else {
                        XCTAssertEqual(hier.count, 0, "Lauf \(lauf), Minute \(minute)")
                        continue
                    }
                    let normal = try wert(.basalrate, minute, stand: jetzt)
                    var rate = zeile.rate ?? 0
                    if let prozent = zeile.prozent {
                        let damals = try wert(.basalrate, minute, stand: beginn)
                        let grenze = try wert(.maximaleBasalrate, minute, stand: beginn)
                        rate = damals * (100 + Double(zeile.art == .mehr ? prozent : -prozent)) / 100
                        rate = rate > damals ? min(rate, max(damals, grenze)) : rate
                    }
                    if zeile.art != .pausiert, abs(rate - normal) < 1e-9 {
                        XCTAssertEqual(hier.count, 0, "Lauf \(lauf), Minute \(minute): aendert nichts")
                        continue
                    }
                    let stueck = try XCTUnwrap(hier.first, "Lauf \(lauf), Minute \(minute): fehlt")
                    XCTAssertEqual(hier.count, 1)
                    XCTAssertEqual(stueck.rate, rate, accuracy: 1e-9, "Lauf \(lauf), Minute \(minute)")
                    XCTAssertEqual(stueck.planrate, normal, accuracy: 1e-9, "Lauf \(lauf), Minute \(minute)")
                    let dauer = stueck.beginn.dauer(bis: try XCTUnwrap(stueck.ende)).inStunden
                    XCTAssertEqual(stueck.menge, rate * dauer, accuracy: 1e-9)
                    XCTAssertEqual(stueck.art, zeile.art == .pausiert ? .pause : .rate)
                }
            }
        }
    }

    // MARK: Dosen und Essen

    private func dosis(_ nummer: Int, _ um: Zeitpunkt, _ menge: Double, verzoegert: Verzoegert? = nil, gramm: Int? = nil) -> Eintrag {
        var eintrag = Beispiel.eintrag(nummer, zeit: um, eingabe: um, dosis: menge)
        eintrag.jetzt.verzoegert = verzoegert
        eintrag.jetzt.gramm = gramm
        eintrag.jetzt.essenZeit = gramm == nil ? nil : um.verschoben(um: .minuten(15), zone: .gmt)
        eintrag.jetzt.tempo = gramm == nil ? nil : .langsam
        return eintrag
    }

    func testVerzoegerterBolusSindZweiDosen() throws {
        var p = try protokoll([("00:00", 1.00)])
        p.eintraege = [dosis(1, try um("10:00"), 6, verzoegert: Verzoegert(spaeter: 3, dauerH: 2, abgebrochen: nil, geplant: nil), gramm: 45)]
        let id = Beispiel.kennung(1).uuidString
        let soll = p.loopsoll(jetzt: try um("12:00"))
        XCTAssertEqual(soll.dosen.map(\.kennung), ["test-\(id)-sofort", "test-\(id)-spaeter"])
        XCTAssertEqual(soll.dosen.map(\.menge), [3, 3])
        XCTAssertEqual(soll.dosen.map { $0.ende?.uhrzeit.text }, [nil, "12:00"])
        XCTAssertEqual(soll.dosen.map(\.art), [.bolus, .bolus])
        XCTAssertEqual(soll.dosen.map(\.rate), [0, 0])
        XCTAssertEqual(soll.dosen.map(\.planrate), [0, 0])
        XCTAssertEqual(soll.essen, [Loopessen(kennung: "test-\(id)-essen", zeit: try XCTUnwrap(p.eintraege.first?.jetzt.essenZeit), gramm: 45, tempo: .langsam)])
        // Alles spaeter: Der Sofortteil mit 0 IE entfaellt.
        p.eintraege = [dosis(1, try um("10:00"), 3, verzoegert: Verzoegert(spaeter: 3, dauerH: 2, abgebrochen: nil, geplant: nil))]
        XCTAssertEqual(p.loopsoll(jetzt: try um("12:00")).dosen.map(\.kennung), ["test-\(id)-spaeter"])
    }

    func testAbbruchZaehltMitEchtemEnde() throws {
        var p = try protokoll([("00:00", 1.00)])
        let geplant = Verzoegert.Geplant(dosis: 6, spaeter: 3, dauerH: 2)
        // Die Dauer ist auf zwei Stellen gerundet. Es zaehlt der Zeitpunkt.
        let ende = try zeit(tag + "10:40:20.000+01:00")
        p.eintraege = [dosis(1, try um("10:00"), 4, verzoegert: Verzoegert(spaeter: 1, dauerH: 0.67, abgebrochen: ende, geplant: geplant))]
        var soll = p.loopsoll(jetzt: try um("12:00"))
        XCTAssertEqual(soll.dosen.map(\.menge), [3, 1])
        XCTAssertEqual(soll.dosen.last?.ende, ende)
        // Abgebrochen, bevor der Rest begann: Er entfaellt.
        p.eintraege = [dosis(1, try um("10:00"), 3, verzoegert: Verzoegert(spaeter: 0, dauerH: 0, abgebrochen: try um("10:00"), geplant: geplant))]
        soll = p.loopsoll(jetzt: try um("12:00"))
        XCTAssertEqual(soll.dosen.map(\.menge), [3])
        // Ein Rest ohne Dauer ist trotzdem Insulin. Er zaehlt sofort und geht nie verloren.
        p.eintraege = [dosis(1, try um("10:00"), 4, verzoegert: Verzoegert(spaeter: 1, dauerH: 0, abgebrochen: try um("10:00"), geplant: geplant))]
        soll = p.loopsoll(jetzt: try um("12:00"))
        XCTAssertEqual(soll.dosen.map(\.menge), [3, 1])
        XCTAssertEqual(soll.dosen.map(\.ende), [nil, nil])
        // Der Abbruch hat eine andere Zeitzone, der Moment zaehlt.
        XCTAssertNil(p.loopsoll(jetzt: try um("12:00")).dosen.first { $0.menge <= 0 })
    }

    func testWasFehltUndWasDazugehoert() throws {
        var p = try protokoll([("00:00", 1.00)])
        let jetzt = try um("12:00")
        var geloescht = dosis(3, try um("11:00"), 2)
        geloescht.jetzt.geloescht = jetzt
        p.eintraege = [
            dosis(1, try zeit("2027-02-01T23:59:59.999+01:00"), 1), dosis(2, try zeit("2027-02-02T00:00:00.000+01:00"), 1), geloescht,
            dosis(4, try um("11:30"), 4, gramm: 30), dosis(5, try um("11:40"), 5, gramm: 20),
        ]
        let soll = p.loopsoll(jetzt: jetzt, ohne: [Beispiel.kennung(5)])
        XCTAssertEqual(soll.dosen.map(\.kennung), [2, 4].map { "test-\(Beispiel.kennung($0).uuidString)-sofort" }, "36 Stunden, ohne die, fuer die Loop rechnet")
        XCTAssertEqual(soll.essen.map(\.gramm), [30])
    }

    func testInsulinVonDamals() throws {
        var p = try protokoll([("00:00", 1.00)])
        p.insulin.append(Insulinstand(name: .fiasp, ab: try um("11:00"), eingabe: try um("11:00"), nur: false))
        p.eintraege = [dosis(1, try um("10:59"), 1), dosis(2, try um("11:00"), 1)]
        p.pumpe = [umstellung(3, .pausiert, try um("10:00"), try um("10:30")), umstellung(4, .pausiert, try um("11:10"), nil)]
        XCTAssertEqual(p.loopsoll(jetzt: try um("12:00")).dosen.map(\.insulin), [.lyumjev, .fiasp, .lyumjev, .fiasp])
        // Vor dem Testbeginn gilt der erste Stand.
        p.testBeginn = try um("09:00")
        p.werte = p.werte.map { stand in
            var stand = stand
            stand.ab = (try? um("09:00")) ?? stand.ab
            return stand
        }
        p.insulin = [Insulinstand(name: .apidra, ab: try um("09:00"), eingabe: try um("09:00"), nur: false)]
        p.pumpenuhr = [Pumpenuhrstand(abstand: 60, ab: try um("09:00"), eingabe: try um("09:00"), nur: false)]
        p.eintraege = [dosis(1, try um("07:00"), 1)]
        p.pumpe = [umstellung(3, .weniger, try um("07:00"), try um("08:00"), prozent: 50)]
        let soll = p.loopsoll(jetzt: try um("12:00"))
        XCTAssertEqual(soll.dosen.map(\.insulin), [.apidra, .apidra])
        XCTAssertEqual(soll.dosen.last?.rate, 0.5)
    }

    func testVorDemErstenStandGiltDerErste() throws {
        // Am ersten Tag nachgetragen: Um 07:00 war der Test noch nicht losgegangen. Danach gab es schon anderes Insulin.
        var p = try protokoll([("00:00", 1.00)])
        p.insulin = [(Insulinname.apidra, "09:00"), (.fiasp, "10:00")].map { name, ab in
            Insulinstand(name: name, ab: (try? um(ab)) ?? p.geschrieben, eingabe: p.geschrieben, nur: false)
        }
        p.eintraege = [dosis(1, try um("07:00"), 1), dosis(2, try um("09:30"), 1), dosis(3, try um("10:30"), 1)]
        XCTAssertEqual(p.loopsoll(jetzt: try um("12:00")).dosen.map(\.insulin), [.apidra, .apidra, .fiasp])
    }

    func testTagesplan() throws {
        let plan = try XCTUnwrap(Tagesplan([Wertzeile(ab: "00:00", zahlen: [1]), Wertzeile(ab: "06:30", zahlen: [2])], abstand: 60))
        XCTAssertEqual(plan.wert(um: try um("06:29")), 1)
        XCTAssertEqual(plan.wert(um: try um("06:30")), 2)
        XCTAssertEqual(plan.grenzen(zwischen: try um("06:30"), und: try zeit("2027-02-04T06:30:00.000+01:00")).map(\.text), ["2027-02-04T00:00:00.000+01:00"], "ohne die zwei selbst")
        XCTAssertEqual(plan.grenzen(zwischen: try zeit("2027-02-04T06:30:00.000+01:00"), und: try um("06:30")), [], "verkehrt herum gibt es keine")
        // So etwas nimmt der Kern nie an. Kaeme es doch vor, rechnet er lieber gar nicht.
        XCTAssertNil(Tagesplan([Wertzeile(ab: "01:00", zahlen: [1])], abstand: 60))
        XCTAssertNil(Tagesplan([], abstand: 60))
        for kaputt in ["6:30", "06.30", "06:3", "06:300", "", "xx:yy"] {
            XCTAssertNil(Tagesplan([Wertzeile(ab: "00:00", zahlen: [1]), Wertzeile(ab: kaputt, zahlen: [2])], abstand: 60), kaputt)
        }
        XCTAssertNil(Tagesplan([Wertzeile(ab: "00:00", zahlen: [])], abstand: 60))
    }

    func testOhneEinrichtungGibtEsNichts() throws {
        let beginn = try um("09:00")
        let leer = Protokoll.leer(jetzt: beginn, zeitzonen: Zeitzonenliste())
        XCTAssertEqual(leer.loopsoll(jetzt: beginn).dosen, [])
        XCTAssertNil(leer.loopwerte(jetzt: beginn))
    }

    // MARK: Werte an Loop

    func testGeltendeWerte() throws {
        var p = try protokoll([("00:00", 1.00)])
        let jetzt = try um("12:00")
        XCTAssertNil(p.loopwerte(jetzt: jetzt), "halb gefuellte Werte lassen Loop abstuerzen")
        for name in Wertname.alle where name != .basalrate && name != .maximaleBasalrate {
            p.werte.append(stand(name, [("00:00", 100)], jetzt))
        }
        p.werte.append(stand(.basalrate, [("00:00", 2.00)], try um("12:30")))
        p.pumpenuhr.append(Pumpenuhrstand(abstand: 1495, ab: jetzt, eingabe: jetzt, nur: false))
        var werte = try XCTUnwrap(p.loopwerte(jetzt: jetzt))
        XCTAssertEqual(werte.werte.count, 7)
        XCTAssertEqual(werte.werte[.basalrate], [Wertzeile(ab: "00:00", zahlen: [1.00])])
        XCTAssertEqual(werte.insulin, .lyumjev)
        XCTAssertEqual(werte.pumpenuhr, 55)
        werte = try XCTUnwrap(p.loopwerte(jetzt: try um("12:30")))
        XCTAssertEqual(werte.werte[.basalrate], [Wertzeile(ab: "00:00", zahlen: [2.00])])
        for (abstand, erwartet) in [(1495, 55), (1500, 60), (841, -599), (840, 840), (60, 60), (0, 0), (-840, -840), (-841, 599), (-1440, 0)] {
            XCTAssertEqual(Loopwerte.pumpenuhr(abstand), erwartet)
        }
    }
}
