import Foundation
import XCTest
@testable import Kern

extension Speicherbar {
    /// Wie die Ablage es tut, nur ohne Grund, wenn es nicht geht.
    init(daten: Data, format: Int) throws {
        guard case .felder(let felder)? = JSONLeser.lies(daten) else {
            throw CocoaError(.coderReadCorrupt)
        }
        try self.init(daten: daten, felder: felder, format: format)
    }
}

/// Erfundene Eintraege fuer die Tests. Keine echten Werte.
enum Beispiel {
    static func kennung(_ nummer: Int) -> UUID {
        // Immer dieselben, damit sich ein roter Lauf wiederholen laesst.
        let hinten = String(format: "%012X", nummer)
        return UUID(uuidString: "00000000-0000-4000-8000-\(hinten)") ?? UUID()
    }

    static func eintrag(_ nummer: Int, zeit: Zeitpunkt, eingabe: Zeitpunkt, dosis: Double = 4.05) -> Eintrag {
        Eintrag(
            jetzt: Eintragsstand(
                id: kennung(nummer), art: .korrektur, zeit: zeit, eingabe: eingabe, gramm: nil, essenZeit: nil, tempo: nil,
                gegenUnterzucker: false, dosis: dosis, womit: .pumpe, verzoegert: nil, vergleich: .keiner, loop: nil,
                ohneVergleich: .nachtrag, loopFehler: nil, bewertungen: [], geloescht: nil),
            frueher: [])
    }

    static func pause(_ nummer: Int, beginn: Zeitpunkt, eingabe: Zeitpunkt) -> Pumpenaenderung {
        Pumpenaenderung(
            id: kennung(nummer), art: .pausiert, beginn: beginn, ende: nil, endeEingabe: nil, geplant: nil, rate: nil,
            prozent: nil, eingabe: eingabe, geloescht: nil)
    }

    static func fingertest(_ nummer: Int, zeit: Zeitpunkt, eingabe: Zeitpunkt) -> Fingertest {
        Fingertest(id: kennung(nummer), zeit: zeit, wert: 122, eingabe: eingabe, geloescht: nil)
    }

    static func umstand(_ nummer: Int, beginn: Zeitpunkt, eingabe: Zeitpunkt) -> Umstand {
        Umstand(id: kennung(nummer), art: .sport, beginn: beginn, ende: nil, eingabe: eingabe, geloescht: nil)
    }

    static func notiz(_ nummer: Int, zeit: Zeitpunkt, eingabe: Zeitpunkt) -> Notiz {
        Notiz(
            id: kennung(nummer), zeit: zeit, seite: "Heute", text: "Text", zucker: "kein Wert", umstand: nil,
            eingabe: eingabe, geaendert: nil, geloescht: nil)
    }

    /// Ein offenes Blatt, so wie die Seite es sichert.
    static func eingabe(gramm: String = "45", version: Double = 1, haupt: Int = 9_000, pumpe: Int? = nil) -> [String: JSONWert] {
        func teil(_ name: String, _ nummer: Int) -> JSONWert {
            .felder(["teil": .text(name), "nummer": .text(kennung(nummer).uuidString), "id": .text(kennung(nummer + 1).uuidString)])
        }
        return [
            "version": .zahl(version), "um": .text("2027-02-03T11:59:00.000+01:00"), "ansicht": .text("heute"), "blatt": .text("eintragen"),
            "teile": .liste([teil("haupt", haupt)] + (pumpe.map { [teil("pumpe", $0)] } ?? [])), "bezug": .null, "frage": .null,
            "zeiten": .felder(["zeit": .null]), "felder": .felder(["art": .text("Mahlzeit"), "kh": .text(gramm)]),
        ]
    }

    /// Ein Protokoll nach der Einrichtung, in jeder Liste steht etwas.
    static func protokoll(jetzt: Zeitpunkt) throws -> Protokoll {
        let zeitzonen = try XCTUnwrap(Zeitzonenliste().ergaenzt(zone: testzone("Europe/Zurich"), jetzt: jetzt.datum))
        var p = Protokoll.leer(jetzt: jetzt, zeitzonen: zeitzonen)
        p.stand = 7
        p.testBeginn = jetzt
        p.einrichtung = nil
        p.eintraege = [eintrag(1, zeit: jetzt, eingabe: jetzt), eintrag(2, zeit: jetzt, eingabe: jetzt)]
        p.pumpe = [pause(3, beginn: jetzt, eingabe: jetzt)]
        p.fingertests = [fingertest(4, zeit: jetzt, eingabe: jetzt)]
        p.umstaende = [umstand(5, beginn: jetzt, eingabe: jetzt)]
        p.notizen = [notiz(6, zeit: jetzt, eingabe: jetzt)]
        p.werte = [
            Wertstand(name: .basalrate, ab: jetzt, eingabe: jetzt, zeilen: [Wertzeile(ab: "00:00", zahlen: [0.95])], nur: false),
        ]
        p.insulin = [Insulinstand(name: .fiasp, ab: jetzt, eingabe: jetzt, nur: false)]
        p.pumpenuhr = [Pumpenuhrstand(abstand: 60, ab: jetzt, eingabe: jetzt, nur: false)]
        p.tage = [BesondererTag(datum: jetzt.tag, besonders: true)]
        return p
    }
}
