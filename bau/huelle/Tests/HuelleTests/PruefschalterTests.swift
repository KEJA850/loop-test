#if PRUEFBAU
import Foundation
import Kern
import Testing
@testable import Huelle

private final class SpielZettel: Merkzettel, @unchecked Sendable {
    var werte: [String: Int] = [:]
    func zahl(_ name: String) -> Int { werte[name] ?? 0 }
    func setze(_ zahl: Int, _ name: String) { werte[name] = zahl }
}

private final class Merkplatte: Platte, @unchecked Sendable {
    var dateien: [String: Data] = [:]
    func lies(_ name: String) -> Lesung { dateien[name].map(Lesung.inhalt) ?? .fehlt }
    func schreibe(_ inhalt: Data, in name: String) throws(Plattenfehler) { dateien[name] = inhalt }
    func ersetze(_ ziel: String, durch quelle: String) throws(Plattenfehler) { dateien[ziel] = dateien.removeValue(forKey: quelle) }
    func benenneUm(_ alt: String, in neu: String) throws(Plattenfehler) { dateien[neu] = dateien.removeValue(forKey: alt) }
    func entferne(_ name: String) throws(Plattenfehler) { dateien[name] = nil }
    func sichereOrdner() throws(Plattenfehler) {}
    func haengeAn(_ inhalt: Data, an name: String) throws(Plattenfehler) {}
}

@MainActor
struct PruefschalterTests {
    private let uhr = SpielUhr()
    private let zettel = SpielZettel()
    private var schalter: Pruefschalter { Pruefschalter(uhr: uhr, zettel: zettel, beende: {}) }

    private func kopf(_ anlass: String) -> Standkopf {
        Standkopf(SpielKern.stand(7, anlass))!
    }

    @Test func verzoegertNurAntwortenUndHaeltDieReihenfolge() {
        let schalter = schalter
        var da: [String] = []
        schalter.verzoegerung = 3
        schalter.zurSeite(kopf("minute")) { da.append("minute") }
        schalter.zurSeite(kopf("antwort")) { da.append("antwort") }
        schalter.zurSeite(nil) { da.append("wunsch") }
        schalter.zurSeite(kopf("zahl")) { da.append("zahl") }
        #expect(da == ["minute"])
        uhr.vor(2.9)
        #expect(da == ["minute"])
        uhr.vor(0.2)
        #expect(da == ["minute", "antwort", "wunsch", "zahl"])
        schalter.zurSeite(kopf("laden")) { da.append("laden") }
        #expect(da.last == "laden")
    }

    @Test func speichernScheitertUeberDenNeustartHinweg() throws {
        let platte = Merkplatte()
        Plattenschalter(zettel, beende: {}).scheitertNoch = 2
        let nachher = Stoerplatte(platte, Plattenschalter(zettel, beende: {}))
        try nachher.schreibe(Data([1]), in: "sicherung.neu")
        #expect(throws: Plattenfehler.self) { try nachher.schreibe(Data([1]), in: "protokoll.neu") }
        #expect(throws: Plattenfehler.self) { try nachher.schreibe(Data([1]), in: "protokoll.neu") }
        try nachher.schreibe(Data([1]), in: "protokoll.neu")
        #expect(platte.dateien.keys.sorted() == ["protokoll.neu", "sicherung.neu"])
    }

    @Test(arguments: [
        (Plattenschalter.Ende.vorDemSchreiben, 0, []), (.nachDemEntwurf, 0, ["protokoll.neu"]), (.nachDemErsetzen, 0, ["protokoll.json"]),
        (.nachDemErsetzen, 1, ["protokoll.json"]),
    ])
    func endetGenauDort(_ ende: Plattenschalter.Ende, _ davor: Int, _ da: [String]) throws {
        let platte = Merkplatte()
        nonisolated(unsafe) var bild: [[String]] = []
        let schalter = Plattenschalter(zettel) { bild.append(platte.dateien.keys.sorted()) }
        schalter.beendeBei(ende, nach: davor)
        let gestoert = Stoerplatte(platte, schalter)
        for _ in 0...davor {
            #expect(bild.isEmpty)
            try gestoert.schreibe(Data([1]), in: "protokoll.neu")
            try gestoert.ersetze("protokoll.json", durch: "protokoll.neu")
        }
        #expect(bild.first == da)
    }

    @Test func zeichnenScheitertUndVeraltetAendernNurIhreNachrichten() throws {
        let schalter = schalter
        let bild = #"{"bruecke":1,"auftrag":"gezeichnet","nummer":"5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11","jetzt":"x","inhalt":{"laufend":9,"ok":true,"zeichen":5}}"#
        let buchung = #"{"bruecke":1,"auftrag":"hinweis_weg","nummer":"5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11","jetzt":"x","basis":12,"inhalt":{}}"#
        schalter.zeichnenScheitert = 1
        #expect(schalter.vonDerSeite(buchung) == buchung)
        let kopf = try #require(Auftragskopf(schalter.vonDerSeite(bild)!))
        #expect(kopf.inhalt == .init(laufend: 1, ok: false, zeichen: 0))
        #expect(schalter.vonDerSeite(bild) == bild)
        schalter.veraltet = 1
        #expect(schalter.vonDerSeite(bild)!.contains("gezeichnet"))
        #expect(schalter.veraltet == 1)
        #expect(schalter.vonDerSeite(buchung)!.contains("\"basis\":11"))
        #expect(schalter.vonDerSeite(buchung) == buchung)
    }

    @Test func waechterFaengtDieBuchungAbUndAntwortetWieDerKern() throws {
        let schalter = schalter
        let nummer = "5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11"
        let buchung = #"{"bruecke":1,"auftrag":"eintrag_anlegen","nummer":"\#(nummer)","jetzt":"x","basis":12,"danach":{"folge":1,"inhalt":null},"inhalt":{"id":"y"}}"#
        let sichern = #"{"bruecke":1,"auftrag":"sichern","nummer":"\#(nummer)","jetzt":"x","inhalt":{"folge":1,"inhalt":null}}"#
        schalter.waechterGreift = 1
        #expect(schalter.vonDerSeite(sichern) == sichern)
        let hinein = try #require(try JSONSerialization.jsonObject(with: Data(schalter.vonDerSeite(buchung)!.utf8)) as? [String: Any])
        #expect(hinein["auftrag"] as? String == "stand_holen")
        #expect(Set(hinein.keys) == ["bruecke", "auftrag", "nummer", "jetzt", "inhalt"])
        #expect(schalter.vonDerSeite(buchung) == buchung)
        let antwort = SpielKern.stand(9, "antwort", nummer: UUID(uuidString: nummer), auftrag: "stand_holen")
        let (text, kopf) = schalter.umgeschrieben(antwort, Standkopf(antwort))
        #expect(kopf?.antwort == .init(nummer: UUID(uuidString: nummer)!, auftrag: "eintrag_anlegen", ok: false, grund: "speichern"))
        #expect(text.contains("waechter: "))
        #expect(kopf?.laufend == 9)
        #expect(schalter.umgeschrieben(antwort, Standkopf(antwort)).0 == antwort)
    }

    @Test func sucheLaeuftNurFuerIhrenBeginnAb() {
        let suche = Suchschalter()
        let beginn = Date(timeIntervalSince1970: 1_801_654_893)
        #expect(suche.beginn(beginn) == beginn)
        suche.lassAblaufen(beginn)
        #expect(suche.beginn(beginn) == beginn - 960)
        #expect(suche.beginn(beginn + 1) == beginn + 1)
        #expect(suche.beginn(nil) == nil)
    }

    @Test func stummErstNachDerRueckkehrUndNurFuerDieseSeite() {
        let w = Spielwelt()
        let schalter = Pruefschalter(uhr: w.uhr, zettel: zettel, beende: {})
        w.lauf.pruefschalter = schalter
        w.oeffne()
        schalter.stummNachRueckkehr = true
        w.uhr.vor(60)
        #expect(w.gebaut.count == 1)
        w.sperre(60)
        w.entsperre()
        w.uhr.vor(5.1)
        #expect(w.gebaut.count == 2)
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .steht)
        w.sperre(60)
        w.entsperre()
        w.uhr.vor(10)
        #expect(w.gebaut.count == 2)
    }

    @Test func dreimalNichtGezeichnetIstDieNotseite() {
        let w = Spielwelt()
        let schalter = Pruefschalter(uhr: w.uhr, zettel: zettel, beende: {})
        w.lauf.pruefschalter = schalter
        w.oeffne()
        schalter.zeichnenScheitert = 3
        w.kern.schicke("minute")
        w.uhr.vor(5)
        #expect(w.lauf.zustand == .notseite)
        w.lauf.versucheNochmal()
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .steht)
    }
}
#endif
