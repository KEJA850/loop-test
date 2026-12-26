import Foundation
@testable import Gespielt
@testable import Marke
import Testing
@testable import Huelle

/// Das Werkzeug fuer die Simulator-Tests selbst. Im ersten Lauf auf dem Mac waren drei Tests rot, weil es zu frueh aufgab.
@MainActor
struct DrehbuchTests {
    /// Eine Seite, die so viele Sekunden braucht, bis sie steht, und danach kurz taub ist.
    @MainActor private final class Spielbuehne: Drehbuchbuehne {
        let uhr = SpielUhr()
        var stehtAb: Double
        var taubBis: Double
        var hatFrage: Bool
        var gebauteSeiten = 1
        var notseite = false
        var getan: [String] = []

        init(stehtNach: Double, taub: Double = 0.4, frage: Bool = true) {
            stehtAb = 1000 + stehtNach
            taubBis = 1000 + stehtNach + taub
            hatFrage = frage
        }

        var zustand: Seitenlauf.Zustand {
            notseite ? .notseite : uhr.sekunden >= stehtAb ? .steht : .laedt
        }

        /// Wie Drehbuch.js.
        func frage(_ angaben: String, _ fertig: @escaping @MainActor (String?) -> Void) {
            guard uhr.sekunden >= taubBis else {
                fertig("noch nicht")
                return
            }
            if angaben.contains("messen") {
                fertig(#"{"name":"Heute"}"#)
                return
            }
            if angaben == #"{"art":"ja?"}"#, hatFrage {
                hatFrage = false
                getan.append("Ja")
            } else if angaben.contains("Gespeichert"), hatFrage {
                fertig("noch nicht")
                return
            }
            fertig("")
        }

        func tue(_ befehl: String) {
            getan.append(befehl)
        }
    }

    private func spiele(_ text: String, _ buehne: Spielbuehne, _ sekunden: Double = 200) -> Drehbuch {
        let drehbuch = Drehbuch(text, buehne, buehne.uhr)
        drehbuch.beginne()
        buehne.uhr.vor(sekunden)
        return drehbuch
    }

    /// Lauf 51901696997, test03: 17,8 Sekunden bis zum ersten Bild, die Frage stand da, „Ja“ wurde nie getippt.
    @Test(arguments: [0.5, 8.2, 17.8, 60])
    func fragtAuchNachLangemLadenObEineFrageDasteht(_ stehtNach: Double) {
        let buehne = Spielbuehne(stehtNach: stehtNach)
        let drehbuch = spiele("ja?;text:Gespeichert", buehne)
        #expect(drehbuch.stand == "fertig")
        #expect(buehne.getan == ["Ja"])
    }

    @Test func ohneFrageTipptEsNichts() {
        let buehne = Spielbuehne(stehtNach: 17.8, frage: false)
        #expect(spiele("ja?;text:Gespeichert", buehne).stand == "fertig")
        #expect(buehne.getan.isEmpty)
    }

    /// Lauf 51901696997, test10: „fertig“, waehrend die neue Seite noch lud.
    @Test func wartetAufDieZweiteSeite() {
        let buehne = Spielbuehne(stehtNach: 1)
        let drehbuch = spiele("stumm;seite:2;text:45 g", buehne, 10)
        #expect(drehbuch.stand.contains("seite:2"))
        buehne.gebauteSeiten = 2
        buehne.stehtAb = buehne.uhr.sekunden + 17
        buehne.taubBis = buehne.stehtAb + 0.4
        buehne.uhr.vor(16)
        #expect(drehbuch.stand.contains("seite:2"))
        buehne.uhr.vor(3)
        #expect(drehbuch.stand == "fertig")
    }

    /// Ein Ergebnis ist kein „noch nicht“: Es wird aufgehoben, und es geht weiter.
    @Test func hebtJedeMessungAuf() {
        let drehbuch = spiele("messen:Heute;ja?;messen:Heute", Spielbuehne(stehtNach: 1))
        #expect(drehbuch.stand == "fertig")
        #expect(drehbuch.messungen == [#"{"name":"Heute"}"#, #"{"name":"Heute"}"#])
    }

    /// Die Stoerung beginnt erst, wenn die Seite steht, und genau einmal.
    @Test func stoertErstWennDieSeiteSteht() {
        let buehne = Spielbuehne(stehtNach: 5, frage: false)
        let drehbuch = spiele("stoere:250;text:x", buehne, 4)
        #expect(buehne.getan.isEmpty)
        buehne.uhr.vor(3)
        #expect(buehne.getan == ["stoere"])
        #expect(drehbuch.stand == "fertig")
        #expect(Drehbuch.angaben("stoere:250") == #"{"art":"stoere","w":"250"}"#)
    }

    @Test func gibtAufUndSagtWoran() {
        #expect(spiele("text:Gespeichert", Spielbuehne(stehtNach: 0)).stand == "gescheitert: text:Gespeichert (noch nicht)")
        #expect(spiele("text:x", Spielbuehne(stehtNach: 9999)).stand == "gescheitert: text:x (keine Seite)")
        let notseite = Spielbuehne(stehtNach: 0)
        notseite.notseite = true
        #expect(spiele("text:x", notseite).stand == "gescheitert: text:x (Notseite)")
    }

    @Test func angabenFuerDieSeite() {
        #expect(Drehbuch.angaben("feld=dosis") == #"{"art":"tippe","tu":"feld","w":"dosis"}"#)
        #expect(Drehbuch.angaben("fragen") == #"{"art":"tippe","tu":"fragen"}"#)
        #expect(Drehbuch.angaben("schreibe:notiztext=a=b") == #"{"art":"schreibe","tu":"notiztext","w":"a=b"}"#)
        #expect(Drehbuch.angaben("ohne:schon da?") == #"{"art":"ohne","w":"schon da?"}"#)
        #expect(Drehbuch.angaben("messen:Leer|Eintragen") == #"{"art":"messen","titel":"Eintragen","w":"Leer"}"#)
        #expect(Drehbuch.angaben("messen:A|Vergleich|Loops Vorschlag") == #"{"art":"messen","inhalt":"Loops Vorschlag","titel":"Vergleich","w":"A"}"#)
        #expect(Drehbuch.angaben("steht:Heute") == #"{"art":"steht","titel":"Heute","w":""}"#)
        #expect(Drehbuch.angaben("steht:Vergleich|4,0 IE") == #"{"art":"steht","inhalt":"4,0 IE","titel":"Vergleich","w":""}"#)
        #expect(Drehbuch.angaben("marke:3") == #"{"art":"marke","w":"3"}"#)
    }
}

struct MarkeTests {
    private static let grau: Marke.Farbe = (237, 241, 244)
    private static let blau: Marke.Farbe = (0, 0, 255), eins: Marke.Farbe = (255, 0, 255), null: Marke.Farbe = (0, 255, 0)

    private func rand(_ felder: [Marke.Farbe], davor: Int = 200) -> [Marke.Farbe] {
        Array(repeating: Self.grau, count: davor) + felder.flatMap { Array(repeating: $0, count: 4) } + Array(repeating: Self.grau, count: 300)
    }

    @Test func liestJedeZahl() {
        for zahl in 0..<16 {
            let felder = [Self.blau] + [8, 4, 2, 1].map { zahl & $0 == 0 ? Self.null : Self.eins } + [Self.blau]
            #expect(Marke.lies(rand(felder)) == zahl)
            #expect(Marke.lies(rand(felder, davor: 0)) == zahl)
        }
    }

    /// So kommen die Farben an, wenn das Foto den groesseren Farbraum des iPhones hat.
    @Test func liestAuchDieFarbenDesIphones() {
        let blau: Marke.Farbe = (0, 0, 245), eins: Marke.Farbe = (234, 51, 247), null: Marke.Farbe = (117, 251, 76)
        #expect(Marke.lies(rand([blau, null, eins, null, eins, blau])) == 5)
    }

    @Test func ohneGanzeMarkeKeineZahl() {
        #expect(Marke.lies([]) == nil)
        #expect(Marke.lies(rand([])) == nil)
        #expect(Marke.lies(rand([Self.blau, Self.eins, Self.eins])) == nil)
        #expect(Marke.lies(rand([Self.blau, Self.eins, Self.grau, Self.null, Self.eins, Self.blau])) == nil)
        #expect(Marke.lies(rand([Self.blau, Self.eins, Self.null, Self.eins, Self.null])) == nil, "das Ende fehlt")
        // Ein blauer Knopf bis an den Rand
        #expect(Marke.lies(rand(Array(repeating: (28, 93, 192), count: 14))) == nil)
    }
}

@MainActor
struct StartzeitenTests {
    @Test func jederSchrittMitSeinerEigenenDauer() {
        var zeiten = Startzeiten()
        zeiten.merke(.fenster, 10.4)
        zeiten.merke(.bauen, 10.5)
        zeiten.merke(.gefragt, 18)
        zeiten.merke(.gefragt, 99)      // Nur das erste Mal zaehlt
        zeiten.merke(.laden, 18.75)
        zeiten.merke(.bild, 19)
        #expect(zeiten.dauern(beginn: 10).map(\.sekunden).map { ($0 * 100).rounded() / 100 } == [0.4, 0.1, 7.5, 0.75, 0.25])
        #expect(zeiten.zeile(beginn: 10) == "Seite steht nach 9,00 s: App-Start 0,40, ganz vorne 0,10, WebKit gestartet 7,50, Seite gelesen 0,75, gezeichnet 0,25")
        // Ohne Prozessbeginn faengt es beim ersten bekannten Schritt an
        #expect(zeiten.zeile(beginn: nil).hasPrefix("Seite steht nach 8,60 s: ganz vorne 0,10,"))
    }

    @Test func stehtImStartprotokollBeimErstenBildJederSeite() {
        let w = Spielwelt()
        w.uhr.prozessbeginn = 999
        w.oeffne()
        let zeilen = { w.zeilen.filter { $0.hasPrefix("Seite steht nach") } }
        #expect(zeilen().count == 1)
        #expect(zeilen().first == "Seite steht nach 1,30 s: App-Start 1,00, ganz vorne 0,00, Seite gelesen 0,30, Kern 0,00, gezeichnet 0,00")
        w.kern.schicke("minute")
        w.uhr.vor(5)
        #expect(zeilen().count == 1)
        w.lauf.wirfSeiteWeg()
        w.uhr.vor(1)
        // Die zweite Seite hat keinen App-Start
        #expect(zeilen().last == "Seite steht nach 0,30 s: Seite gelesen 0,30, Kern 0,00, gezeichnet 0,00")
        w.lauf.merke(.gefragt, von: 1)      // von der weggeworfenen
        #expect(w.lauf.messung.start.um[.gefragt] == nil)
    }

    @Test func dieLaufzeitLaeuft() {
        let eins = Laufzeit.jetzt()
        #expect(eins > 0)
        #expect(Laufzeit.jetzt() >= eins)
    }
}
