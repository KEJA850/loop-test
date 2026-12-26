import Foundation
import XCTest
@testable import Kern

/// Der Waechter vergleicht den alten mit dem neuen Stand. Egal welcher Auftrag einen Fehler hat:
/// Ein verlorener, doppelter oder falsch datierter Eintrag kommt nicht an ihm vorbei.
final class WaechterTests: XCTestCase {

    private func lage() throws -> Lage {
        Lage(jetzt: try zeit("2027-02-03T12:00:00.000+01:00"), zone: try testzone("Europe/Zurich"))
    }

    private func alt() throws -> Protokoll {
        let vorher = try zeit("2027-02-03T11:00:00.000+01:00")
        var p = try Beispiel.protokoll(jetzt: vorher)
        p.eintraege[1].jetzt.vergleich = .rechnet
        p.eintraege[1].jetzt.bewertungen = [Bewertung(zeit: vorher, note: .passend)]
        p.eintraege[1].frueher = [FruehererStand(bis: vorher, stand: p.eintraege[0].jetzt)]
        return p
    }

    private func pruefe(
        _ name: String, erlaubt: Bool, file: StaticString = #filePath, line: UInt = #line,
        vorher vorbereiten: (inout Protokoll) throws -> Void = { _ in }, _ aendere: (inout Protokoll) throws -> Void
    ) throws {
        var alt = try alt()
        try vorbereiten(&alt)
        var neu = alt
        try aendere(&neu)
        let verstoss = Waechter.verstoss(alt: alt, neu: neu, lage: try lage())
        XCTAssertEqual(verstoss == nil, erlaubt, "\(name): \(verstoss ?? "kein Verstoss")", file: file, line: line)
    }

    func testNichtsGeaendertIstErlaubt() throws {
        try pruefe("nichts", erlaubt: true) { _ in }
    }

    func testAnlegen() throws {
        let jetzt = try lage().jetzt
        let vorher = try zeit("2027-02-03T11:00:00.000+01:00")
        let spaeter = try zeit("2027-02-03T12:00:00.001+01:00")
        let andererAbstand = try zeit("2027-02-03T11:00:00.000+02:00")
        try pruefe("Eintrag", erlaubt: true) { $0.eintraege.append(Beispiel.eintrag(11, zeit: vorher, eingabe: jetzt)) }
        try pruefe("Eintrag von genau jetzt", erlaubt: true) { $0.eintraege.append(Beispiel.eintrag(11, zeit: jetzt, eingabe: jetzt)) }
        try pruefe("zwei Eintraege", erlaubt: false) {
            $0.eintraege.append(Beispiel.eintrag(11, zeit: jetzt, eingabe: jetzt))
            $0.eintraege.append(Beispiel.eintrag(12, zeit: jetzt, eingabe: jetzt))
        }
        try pruefe("vorne statt hinten", erlaubt: false) { $0.eintraege.insert(Beispiel.eintrag(11, zeit: jetzt, eingabe: jetzt), at: 0) }
        try pruefe("Eintrag in der Zukunft", erlaubt: false) { $0.eintraege.append(Beispiel.eintrag(11, zeit: spaeter, eingabe: jetzt)) }
        try pruefe("Eintrag mit falschem Abstand", erlaubt: false) { $0.eintraege.append(Beispiel.eintrag(11, zeit: andererAbstand, eingabe: jetzt)) }
        try pruefe("Eintrag mit alter Eingabe", erlaubt: false) { $0.eintraege.append(Beispiel.eintrag(11, zeit: vorher, eingabe: vorher)) }
        try pruefe("neuer Eintrag mit frueheren Staenden", erlaubt: false) {
            var neu = Beispiel.eintrag(11, zeit: jetzt, eingabe: jetzt)
            neu.frueher = [FruehererStand(bis: jetzt, stand: neu.jetzt)]
            $0.eintraege.append(neu)
        }
        for (falscheZeit, falscheEingabe) in [(spaeter, jetzt), (andererAbstand, jetzt), (vorher, vorher)] {
            try pruefe("Pause", erlaubt: false) { $0.pumpe.append(Beispiel.pause(11, beginn: falscheZeit, eingabe: falscheEingabe)) }
            try pruefe("Fingertest", erlaubt: false) { $0.fingertests.append(Beispiel.fingertest(11, zeit: falscheZeit, eingabe: falscheEingabe)) }
            try pruefe("Umstand", erlaubt: false) { $0.umstaende.append(Beispiel.umstand(11, beginn: falscheZeit, eingabe: falscheEingabe)) }
            try pruefe("Notiz", erlaubt: false) { $0.notizen.append(Beispiel.notiz(11, zeit: falscheZeit, eingabe: falscheEingabe)) }
        }
        try pruefe("Pause", erlaubt: true) { $0.pumpe.append(Beispiel.pause(11, beginn: vorher, eingabe: jetzt)) }
        try pruefe("Fingertest", erlaubt: true) { $0.fingertests.append(Beispiel.fingertest(11, zeit: vorher, eingabe: jetzt)) }
        try pruefe("Notiz mit Umstand", erlaubt: true) {
            $0.umstaende.append(Beispiel.umstand(11, beginn: vorher, eingabe: jetzt))
            $0.notizen.append(Beispiel.notiz(12, zeit: vorher, eingabe: jetzt))
        }
    }

    func testVerlieren() throws {
        try pruefe("Eintrag weg", erlaubt: false) { $0.eintraege.removeLast() }
        try pruefe("erster Eintrag weg", erlaubt: false) { $0.eintraege.removeFirst() }
        try pruefe("Reihenfolge getauscht", erlaubt: false) { $0.eintraege.swapAt(0, 1) }
        try pruefe("Pause weg", erlaubt: false) { $0.pumpe = [] }
        try pruefe("Fingertest weg", erlaubt: false) { $0.fingertests = [] }
        try pruefe("Umstand weg", erlaubt: false) { $0.umstaende = [] }
        try pruefe("Notiz weg", erlaubt: false) { $0.notizen = [] }
        try pruefe("Wert weg", erlaubt: false) { $0.werte = [] }
        try pruefe("Insulin weg", erlaubt: false) { $0.insulin = [] }
        try pruefe("Pumpenuhr weg", erlaubt: false) { $0.pumpenuhr = [] }
        try pruefe("Zeitzone weg", erlaubt: false) { $0.zeitzonen = Zeitzonenliste() }
        try pruefe("Testbeginn weg", erlaubt: false) { $0.testBeginn = nil }
        try pruefe("Einrichtung wieder offen", erlaubt: false) {
            $0.einrichtung = Einrichtung(schritt: 1, insulin: nil, werte: [], pumpenuhr: nil)
        }
    }

    func testEintragAendern() throws {
        let jetzt = try lage().jetzt
        let bis = jetzt
        /// Aendert richtig: Der alte Stand kommt nach `frueher`.
        func richtig(_ p: inout Protokoll, _ aendere: (inout Eintragsstand) throws -> Void) rethrows {
            p.eintraege[0].frueher.append(FruehererStand(bis: bis, stand: p.eintraege[0].jetzt))
            try aendere(&p.eintraege[0].jetzt)
        }
        let aenderungen: [(String, (inout Eintragsstand) throws -> Void)] = [
            ("art", { $0.art = .mahlzeit }),
            ("zeit", { $0.zeit = try zeit("2027-02-03T10:30:00.000+01:00") }),
            ("gramm", { $0.gramm = 10 }),
            ("essenZeit", { $0.essenZeit = jetzt }),
            ("tempo", { $0.tempo = .normal }),
            ("gegenUnterzucker", { $0.gegenUnterzucker = true }),
            ("dosis", { $0.dosis = 5 }),
            ("womit", { $0.womit = .pen }),
            ("verzoegert", { $0.verzoegert = Verzoegert(spaeter: 1, dauerH: 2, abgebrochen: nil, geplant: nil) }),
            ("vergleich", { $0.vergleich = .da }),
            ("ohneVergleich", { $0.ohneVergleich = .geaendert }),
            ("loopFehler", { $0.loopFehler = "x" }),
        ]
        for (name, aendere) in aenderungen {
            try pruefe("\(name) still", erlaubt: false) { try aendere(&$0.eintraege[0].jetzt) }
            try pruefe("\(name) mit altem Stand", erlaubt: true) { try richtig(&$0, aendere) }
        }
        try pruefe("andere Kennung", erlaubt: false) { richtig(&$0) { $0.id = Beispiel.kennung(77) } }
        try pruefe("andere Eingabezeit", erlaubt: false) { richtig(&$0) { $0.eingabe = jetzt } }
        try pruefe("neue Zeit in der Zukunft", erlaubt: false) {
            try richtig(&$0) { $0.zeit = try zeit("2027-02-03T12:00:01.000+01:00") }
        }
        try pruefe("neue Zeit mit falschem Abstand", erlaubt: false) {
            try richtig(&$0) { $0.zeit = try zeit("2027-02-03T10:30:00.000+00:00") }
        }
        try pruefe("falscher alter Stand", erlaubt: false) {
            $0.eintraege[0].frueher.append(FruehererStand(bis: bis, stand: $0.eintraege[1].jetzt))
            $0.eintraege[0].jetzt.dosis = 5
        }
        try pruefe("falsches bis", erlaubt: false) {
            $0.eintraege[0].frueher.append(FruehererStand(bis: $0.geschrieben, stand: $0.eintraege[0].jetzt))
            $0.eintraege[0].jetzt.dosis = 5
        }
        try pruefe("zwei alte Staende auf einmal", erlaubt: false) {
            richtig(&$0) { $0.dosis = 5 }
            richtig(&$0) { $0.dosis = 6 }
        }
        try pruefe("frueherer Stand weg", erlaubt: false) { $0.eintraege[1].frueher = [] }
        try pruefe("frueherer Stand veraendert", erlaubt: false) { $0.eintraege[1].frueher[0].stand.dosis = 1 }
        try pruefe("nur alter Stand dazu, nichts geaendert", erlaubt: false) { richtig(&$0) { _ in } }
    }

    func testVergleichUndBewertung() throws {
        let jetzt = try lage().jetzt
        try pruefe("Loops Zahl kommt an", erlaubt: true) {
            $0.eintraege[1].jetzt.vergleich = .da
            $0.eintraege[1].jetzt.ohneVergleich = nil
            $0.eintraege[1].jetzt.loop = Loopzahl(
                ie: 1, ieGenau: 1.01, begrenzt: false, nullGrund: nil, berechnet: jetzt, zucker: 122, zuckerZeit: nil, insulinAktiv: 0,
                essenAktiv: 0, fingertest: nil, fingertestId: nil)
        }
        try pruefe("Loop konnte nicht rechnen", erlaubt: true) {
            $0.eintraege[1].jetzt.vergleich = .keiner
            $0.eintraege[1].jetzt.loopFehler = "glucoseTooOld"
        }
        try pruefe("zweite Bewertung dazu", erlaubt: true) { $0.eintraege[1].jetzt.bewertungen.append(Bewertung(zeit: jetzt, note: nil)) }
        try pruefe("Bewertung dazu", erlaubt: true) { $0.eintraege[0].jetzt.bewertungen.append(Bewertung(zeit: jetzt, note: .zuViel)) }
        try pruefe("Bewertung weg", erlaubt: false) { $0.eintraege[1].jetzt.bewertungen = [] }
        try pruefe("Bewertung veraendert", erlaubt: false) { $0.eintraege[1].jetzt.bewertungen[0].note = nil }
        try pruefe("Bewertung mit falscher Zeit", erlaubt: false) {
            $0.eintraege[0].jetzt.bewertungen.append(Bewertung(zeit: $0.geschrieben, note: .zuViel))
        }
        try pruefe("geloescht", erlaubt: true) { $0.eintraege[0].jetzt.geloescht = jetzt }
        try pruefe("mit falscher Zeit geloescht", erlaubt: false) { $0.eintraege[0].jetzt.geloescht = $0.geschrieben }
        try pruefe("wieder da", erlaubt: false, vorher: { $0.eintraege[0].jetzt.geloescht = jetzt }) { $0.eintraege[0].jetzt.geloescht = nil }
        try pruefe("Geloeschtes bewertet", erlaubt: false, vorher: { $0.eintraege[0].jetzt.geloescht = jetzt }) {
            $0.eintraege[0].jetzt.bewertungen.append(Bewertung(zeit: jetzt, note: .zuViel))
        }
    }

    func testPumpe() throws {
        let jetzt = try lage().jetzt
        let vorher = try zeit("2027-02-03T11:00:00.000+01:00")
        try pruefe("laeuft wieder", erlaubt: true) {
            $0.pumpe[0].ende = jetzt
            $0.pumpe[0].endeEingabe = jetzt
        }
        try pruefe("Ende ohne Eingabezeit", erlaubt: false) { $0.pumpe[0].ende = jetzt }
        try pruefe("Ende mit falscher Eingabezeit", erlaubt: false) {
            $0.pumpe[0].ende = jetzt
            $0.pumpe[0].endeEingabe = vorher
        }
        try pruefe("zweites Ende", erlaubt: false, vorher: {
            $0.pumpe[0].ende = vorher
            $0.pumpe[0].endeEingabe = vorher
        }) {
            $0.pumpe[0].ende = jetzt
            $0.pumpe[0].endeEingabe = jetzt
        }
        let still: [(String, (inout Pumpenaenderung) -> Void)] = [
            ("id", { $0.id = Beispiel.kennung(78) }), ("art", { $0.art = .mehr }), ("beginn", { $0.beginn = jetzt }),
            ("geplant", { $0.geplant = jetzt }), ("rate", { $0.rate = 1 }), ("prozent", { $0.prozent = 10 }),
            ("eingabe", { $0.eingabe = jetzt }), ("geloescht", { $0.geloescht = vorher }),
        ]
        for (name, aendere) in still {
            try pruefe("Pumpe \(name)", erlaubt: false) { aendere(&$0.pumpe[0]) }
        }
        try pruefe("Pumpe geloescht", erlaubt: true) { $0.pumpe[0].geloescht = jetzt }
        try pruefe("Pumpe wieder da", erlaubt: false, vorher: { $0.pumpe[0].geloescht = vorher }) { $0.pumpe[0].geloescht = nil }
        try pruefe("Geloeschte Pause beendet", erlaubt: false, vorher: { $0.pumpe[0].geloescht = vorher }) {
            $0.pumpe[0].ende = jetzt
            $0.pumpe[0].endeEingabe = jetzt
        }
    }

    func testFingertestUmstandNotiz() throws {
        let jetzt = try lage().jetzt
        let vorher = try zeit("2027-02-03T11:00:00.000+01:00")
        try pruefe("Fingertest geloescht", erlaubt: true) { $0.fingertests[0].geloescht = jetzt }
        try pruefe("Fingertest falsch geloescht", erlaubt: false) { $0.fingertests[0].geloescht = vorher }
        try pruefe("Fingertest geaendert", erlaubt: false) { $0.fingertests[0].wert = 60 }
        try pruefe("Fingertest wieder da", erlaubt: false, vorher: { $0.fingertests[0].geloescht = vorher }) { $0.fingertests[0].geloescht = nil }

        try pruefe("Umstand endet", erlaubt: true) { $0.umstaende[0].ende = jetzt }
        try pruefe("Umstand geloescht", erlaubt: true) { $0.umstaende[0].geloescht = jetzt }
        try pruefe("Umstand falsch geloescht", erlaubt: false) { $0.umstaende[0].geloescht = vorher }
        try pruefe("Umstand mit neuem Ende", erlaubt: false, vorher: { $0.umstaende[0].ende = vorher }) { $0.umstaende[0].ende = jetzt }
        try pruefe("Umstand ohne altes Ende", erlaubt: false, vorher: { $0.umstaende[0].ende = vorher }) { $0.umstaende[0].ende = nil }
        try pruefe("Umstand andere Art", erlaubt: false) { $0.umstaende[0].art = .krank }
        try pruefe("Umstand wieder da", erlaubt: false, vorher: { $0.umstaende[0].geloescht = vorher }) { $0.umstaende[0].geloescht = nil }

        try pruefe("Notiz geaendert", erlaubt: true) {
            $0.notizen[0].text = "anders"
            $0.notizen[0].geaendert = jetzt
        }
        // Von vor einer Reise, mit einem Abstand, der jetzt nirgends mehr passt: Der Text laesst sich trotzdem aendern.
        let vonDamals = try zeit("2027-02-03T11:00:00.000+05:30")
        try pruefe("alte Notiz geaendert", erlaubt: true, vorher: { $0.notizen[0].zeit = vonDamals }) { $0.notizen[0].text = "anders" }
        try pruefe("alten Eintrag geaendert", erlaubt: true, vorher: { $0.eintraege[0].jetzt.zeit = vonDamals }) {
            $0.eintraege[0].frueher.append(FruehererStand(bis: jetzt, stand: $0.eintraege[0].jetzt))
            $0.eintraege[0].jetzt.dosis = 5
        }
        try pruefe("Notiz geloescht", erlaubt: true) {
            $0.notizen[0].text = ""
            $0.notizen[0].geloescht = jetzt
        }
        try pruefe("Notiz falsch geloescht", erlaubt: false) { $0.notizen[0].geloescht = vorher }
        try pruefe("Notiz andere Kennung", erlaubt: false) { $0.notizen[0].id = Beispiel.kennung(79) }
        try pruefe("Notiz andere Eingabe", erlaubt: false) { $0.notizen[0].eingabe = jetzt }
        try pruefe("Notiz wieder da", erlaubt: false, vorher: { $0.notizen[0].geloescht = vorher }) { $0.notizen[0].geloescht = nil }
        try pruefe("Notiz in die Zukunft", erlaubt: false) { $0.notizen[0].zeit = try zeit("2027-02-03T12:00:01.000+01:00") }
    }

    func testUmstandZuEinerNotizVonVorDerReise() throws {
        // Notiz mit Sport in Zuerich, dann Flug nach Indien, dort die Art geaendert: Der neue Umstand behaelt
        // die Zeit der Notiz samt altem Abstand.
        let alt = try alt()
        let jetzt = try zeit("2027-02-03T16:30:00.000+05:30")
        var lage = Lage(jetzt: jetzt, zone: try testzone("Asia/Kolkata"))
        lage.zeitzonen = try XCTUnwrap(alt.zeitzonen.ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: moment(2027, 2, 3, 10, 30)))
        var neu = alt
        neu.umstaende.append(Beispiel.umstand(11, beginn: try XCTUnwrap(alt.notizen.first?.zeit), eingabe: jetzt))
        XCTAssertNil(Waechter.verstoss(alt: alt, neu: neu, lage: lage))
        neu.umstaende[1].beginn = try zeit("2027-02-03T10:59:00.000+00:00")
        XCTAssertNotNil(Waechter.verstoss(alt: alt, neu: neu, lage: lage), "ein Abstand von nirgends")
        neu.umstaende[1].beginn = try zeit("2027-02-03T15:29:00.000+05:30")
        XCTAssertNil(Waechter.verstoss(alt: alt, neu: neu, lage: lage))
        neu.umstaende[1].beginn = try XCTUnwrap(alt.notizen.first?.zeit)
        neu.umstaende[1].eingabe = try zeit("2027-02-03T16:29:00.000+05:30")
        XCTAssertNotNil(Waechter.verstoss(alt: alt, neu: neu, lage: lage), "falsche Eingabezeit")
    }

    func testStaendeWachsenNur() throws {
        let jetzt = try lage().jetzt
        let vorher = try zeit("2027-02-03T11:00:00.000+01:00")
        let spaeter = try zeit("2027-02-03T12:00:01.000+01:00")
        func wert(_ ab: Zeitpunkt, _ eingabe: Zeitpunkt) -> Wertstand {
            Wertstand(name: .basalrate, ab: ab, eingabe: eingabe, zeilen: [], nur: false)
        }
        try pruefe("neuer Wert", erlaubt: true) { $0.werte.append(wert(vorher, jetzt)) }
        try pruefe("neuer Wert ab morgen", erlaubt: false) { $0.werte.append(wert(spaeter, jetzt)) }
        try pruefe("neuer Wert mit alter Eingabe", erlaubt: false) { $0.werte.append(wert(vorher, vorher)) }
        try pruefe("Merker gesetzt", erlaubt: true) { $0.werte[0].nur = true }
        try pruefe("Merker geloescht", erlaubt: false, vorher: { $0.werte[0].nur = true }) { $0.werte[0].nur = false }
        try pruefe("alter Wert geaendert", erlaubt: false) { $0.werte[0].zeilen = [] }
        try pruefe("neues Insulin", erlaubt: true) { $0.insulin.append(Insulinstand(name: .apidra, ab: jetzt, eingabe: jetzt, nur: false)) }
        try pruefe("neues Insulin spaeter", erlaubt: false) { $0.insulin.append(Insulinstand(name: .apidra, ab: spaeter, eingabe: jetzt, nur: false)) }
        try pruefe("neues Insulin, alte Eingabe", erlaubt: false) { $0.insulin.append(Insulinstand(name: .apidra, ab: jetzt, eingabe: vorher, nur: false)) }
        try pruefe("altes Insulin geaendert", erlaubt: false) { $0.insulin[0].name = .apidra }
        try pruefe("Insulin Merker", erlaubt: true) { $0.insulin[0].nur = true }
        try pruefe("Insulin Merker weg", erlaubt: false, vorher: { $0.insulin[0].nur = true }) { $0.insulin[0].nur = false }
        try pruefe("neue Pumpenuhr", erlaubt: true) { $0.pumpenuhr.append(Pumpenuhrstand(abstand: 120, ab: jetzt, eingabe: jetzt, nur: false)) }
        try pruefe("neue Pumpenuhr spaeter", erlaubt: false) { $0.pumpenuhr.append(Pumpenuhrstand(abstand: 120, ab: spaeter, eingabe: jetzt, nur: false)) }
        try pruefe("neue Pumpenuhr, alte Eingabe", erlaubt: false) { $0.pumpenuhr.append(Pumpenuhrstand(abstand: 120, ab: jetzt, eingabe: vorher, nur: false)) }
        try pruefe("alte Pumpenuhr geaendert", erlaubt: false) { $0.pumpenuhr[0].abstand = 120 }
        try pruefe("Pumpenuhr Merker", erlaubt: true) { $0.pumpenuhr[0].nur = true }
        try pruefe("Pumpenuhr Merker weg", erlaubt: false, vorher: { $0.pumpenuhr[0].nur = true }) { $0.pumpenuhr[0].nur = false }
    }

    func testTageEinrichtungUndTestbeginn() throws {
        let jetzt = try lage().jetzt
        let tage = try (1...3).map { BesondererTag(datum: try XCTUnwrap(Tag(jahr: 2027, monat: 1, tag: $0)), besonders: true) }
        try pruefe("ein Tag dazu", erlaubt: true) { $0.tage.append(tage[0]) }
        try pruefe("ein Tag weg", erlaubt: true) { $0.tage = [] }
        try pruefe("ein Tag wird ein anderer", erlaubt: false) { $0.tage = [tage[0]] }
        try pruefe("zwei Tage dazu", erlaubt: false) { $0.tage += tage.prefix(2) }
        try pruefe("zwei Tage weg", erlaubt: false, vorher: { $0.tage = tage }) { $0.tage = [tage[0]] }

        let vorDemTest: (inout Protokoll) -> Void = { p in
            p = Protokoll.leer(jetzt: jetzt, zeitzonen: p.zeitzonen)
        }
        try pruefe("Einrichtung fertig", erlaubt: true, vorher: vorDemTest) {
            $0.einrichtung = nil
            $0.testBeginn = jetzt
        }
        try pruefe("Einrichtung geht weiter", erlaubt: true, vorher: vorDemTest) { $0.einrichtung?.schritt = 2 }
        try pruefe("anderer Testbeginn", erlaubt: false) { $0.testBeginn = jetzt }
        try pruefe("neue Zeitzone", erlaubt: true) {
            $0.zeitzonen = try XCTUnwrap($0.zeitzonen.ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: jetzt.datum))
        }
        try pruefe("alte Zeitzone ersetzt", erlaubt: false) {
            $0.zeitzonen = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Asia/Kolkata"), jetzt: jetzt.datum))
        }
        try pruefe("Merker und Rest sind frei", erlaubt: true) {
            $0.merker.aenderungFehlt = jetzt
            $0.rest = Rest(folge: 9, inhalt: ["x": .null])
        }
    }
}
