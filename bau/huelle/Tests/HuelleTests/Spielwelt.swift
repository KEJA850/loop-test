import Foundation
import Kern
@testable import Huelle

/// Steht, bis der Test sie weiterstellt. Dann klingeln alle Wecker der Reihe nach.
@MainActor
final class SpielUhr: Huellenuhr {
    var sekunden = 1000.0
    var prozessbeginn: Double? = 999.5
    var wanduhr: Date { Date(timeIntervalSince1970: 1_801_654_893 + sekunden + verstellt) }
    /// Jemand stellt die Uhr am iPhone um. `sekunden` merkt davon nichts.
    var verstellt = 0.0
    private var wecker: [(um: Double, nummer: Int, tu: @MainActor () -> Void)] = []
    private var naechste = 0

    func wecke(in dauer: Double, _ tu: @escaping @MainActor () -> Void) {
        naechste += 1
        wecker.append((sekunden + max(0, dauer), naechste, tu))
    }

    func vor(_ dauer: Double) {
        let ziel = sekunden + dauer
        while let erster = wecker.filter({ $0.um <= ziel }).min(by: { ($0.um, $0.nummer) < ($1.um, $1.nummer) }) {
            wecker.removeAll { $0.nummer == erster.nummer }
            sekunden = max(sekunden, erster.um)
            erster.tu()
        }
        sekunden = ziel
    }

    /// Der Hauptthread stand so lange still. Alles klingelt danach zu spaet, aber in der alten Reihenfolge.
    func steheStill(_ dauer: Double, davor: @MainActor () -> Void = {}) {
        sekunden += dauer
        davor()
        vor(0)
    }
}

@MainActor
final class SpielZeitbitte: Zeitbitte {
    var offene: [Int: @MainActor () -> Void] = [:]
    var gebeten = 0
    var beendet: [Int] = []
    var gibtKeine = false
    var laeuftSofortAb = false

    func bitte(ablauf: @escaping @MainActor () -> Void) -> Int? {
        guard !gibtKeine else {
            return nil
        }
        gebeten += 1
        offene[gebeten] = ablauf
        if laeuftSofortAb {
            ablauf()
        }
        return gebeten
    }

    func beende(_ kennung: Int) {
        beendet.append(kennung)
        offene[kennung] = nil
    }

    func laufeAb() {
        for ablauf in offene.values {
            ablauf()
        }
    }
}

/// Ein Kern, der nur Staende schickt. Antwortet, sobald der Test es sagt oder gleich.
@MainActor
final class SpielKern: Kernweg {
    weak var lauf: Seitenlauf?
    var laufend = 0
    var antwortetGleich = true
    var modus = "auto"
    var zustand = "bereit"
    var lehntLadenAb = false
    private(set) var bekommen: [String] = []
    private(set) var ereignisse: [Ereignis] = []
    private(set) var anlaesse: [Umweltanlass] = []
    private(set) var rueckkehren = 0
    private(set) var hintergruende = 0
    private(set) var minuten = 0
    private var schlange: [@MainActor () -> Void] = []
    private var fertig: [@MainActor () -> Void] = []
    /// Solange wahr, rechnet Loop noch.
    var beschaeftigt = false {
        didSet {
            meldeFertig()
        }
    }

    private func reihe(_ tu: @escaping @MainActor () -> Void) {
        schlange.append(tu)
        if antwortetGleich {
            arbeite()
        }
    }

    func arbeite() {
        while !schlange.isEmpty {
            schlange.removeFirst()()
        }
        meldeFertig()
    }

    private func meldeFertig() {
        guard schlange.isEmpty, !beschaeftigt else {
            return
        }
        let alle = fertig
        fertig = []
        alle.forEach { $0() }
    }

    static func stand(
        _ laufend: Int, _ anlass: String, nummer: UUID? = nil, auftrag: String = "laden", ok: Bool = true, grund: String? = nil,
        zustand: String = "bereit", modus: String = "auto"
    ) -> String {
        let antwort = nummer.map {
            #"{"nummer":"\#($0.uuidString)","auftrag":"\#(auftrag)","ok":\#(ok),"grund":\#(grund.map { "\"\($0)\"" } ?? "null")}"#
        }
        return #"{"laufend":\#(laufend),"anlass":"\#(anlass)","antwort":\#(antwort ?? "null"),"zustand":"\#(zustand)","#
            + #""eigenes":{"aussehen":{"modus":"\#(modus)"}}}"#
    }

    func schicke(_ anlass: String, nummer: UUID? = nil, auftrag: String = "laden", ok: Bool = true, grund: String? = nil) {
        laufend += 1
        let text = Self.stand(laufend, anlass, nummer: nummer, auftrag: auftrag, ok: ok, grund: grund, zustand: zustand, modus: modus)
        lauf?.nimmStand(text, Standkopf(text))
    }

    func empfange(_ text: String) {
        bekommen.append(text)
        reihe { [self] in
            guard let kopf = Auftragskopf(text), !["sichern", "gezeichnet", "fehler_melden"].contains(kopf.auftrag) else {
                return
            }
            if kopf.auftrag == "laden", lehntLadenAb {
                schicke("antwort", nummer: kopf.nummer, ok: false, grund: "feld")
                return
            }
            schicke(kopf.auftrag == "laden" ? "laden" : "antwort", nummer: kopf.nummer, auftrag: kopf.auftrag)
            switch kopf.auftrag {
            case "einstellungen_oeffnen": lauf?.nimmWunsch(.einstellungenOeffnen)
            case "foto_waehlen": lauf?.nimmWunsch(.fotoWaehlen)
            case "teilen": lauf?.nimmWunsch(.datenTeilen(ausEnde: false))
            case "teilen_abbrechen": lauf?.nimmWunsch(.teilenAbbrechen)
            default: break
            }
        }
    }

    func kehreZurueck() {
        rueckkehren += 1
        reihe { [self] in schicke("rueckkehr") }
    }

    func geheInDenHintergrund() {
        hintergruende += 1
        reihe {}
    }

    func neueMinute() {
        minuten += 1
        reihe { [self] in schicke("minute") }
    }

    func melde(_ ereignis: Ereignis) {
        ereignisse.append(ereignis)
        reihe { [self] in schicke("ereignis") }
    }

    func melde(_ anlass: Umweltanlass) {
        anlaesse.append(anlass)
        reihe { [self] in schicke("zeitzone") }
    }

    func wennFertig(_ tu: @escaping @MainActor () -> Void) {
        fertig.append(tu)
        if antwortetGleich {
            arbeite()
        }
    }

    var auftraege: [String] {
        bekommen.compactMap { Auftragskopf($0)?.auftrag }
    }
}

/// Die Seite, so weit die Huelle sie kennt: schickt `laden`, nimmt nur hoehere Staende und meldet jedes Bild (bau/seite/nach.js).
@MainActor
final class Spielseite {
    enum Fehler: Equatable {
        case keiner
        /// Laedt nie zu Ende.
        case schicktKeinLaden
        /// Weiss, ohne es zu merken.
        case zeichnetNichts
        /// Faengt den eigenen Fehler, bevor sie den Stand nehmen konnte.
        case kannDenStandNichtNehmen
        /// Nimmt ihn, scheitert beim Zeichnen, legt die Eingabe weg und scheitert noch einmal.
        case kannNichtZeichnen
        /// WebKit beendet sie, sobald der Stand kommt.
        case stuerztAmStandAb
        /// Nimmt nichts mehr an und antwortet nie.
        case haengt
    }

    let nummer: Int
    var fehler: Fehler
    unowned let welt: Spielwelt
    private(set) var bereit = false
    private(set) var laufend = 0
    var ladenummer = UUID()
    private(set) var staende: [Standkopf] = []

    init(_ nummer: Int, _ fehler: Fehler, _ welt: Spielwelt) {
        self.nummer = nummer
        self.fehler = fehler
        self.welt = welt
    }

    func schicke(_ auftrag: String, _ inhalt: String = "{}", nummer eigene: UUID = UUID()) {
        welt.lauf.nimm(
            #"{"bruecke":1,"auftrag":"\#(auftrag)","nummer":"\#(eigene.uuidString)","jetzt":"","basis":7,"inhalt":\#(inhalt)}"#, von: nummer)
    }

    func lade(neu: Bool = false) {
        guard fehler != .schicktKeinLaden, fehler != .haengt else {
            return
        }
        if neu {
            bereit = false
            ladenummer = UUID()
        }
        schicke("laden", nummer: ladenummer)
        warteAufAntwort(ladenummer, 0)
    }

    /// Bleibt die Antwort aus, geht alle 15 Sekunden dieselbe Nachricht noch einmal hinueber, im Hintergrund zaehlt die Zeit
    /// nicht (Entscheidung 27, `wartetAufLaden` in der Seite).
    private func warteAufAntwort(_ diese: UUID, _ sekunden: Int) {
        welt.uhr.wecke(in: 1) { [weak self] in
            guard let self, self.welt.seite === self, !self.bereit, self.ladenummer == diese, self.fehler != .haengt else {
                return
            }
            let sichtbar = sekunden + (self.welt.lauf.lage == .hinten ? 0 : 1)
            if sichtbar >= 15 {
                self.schicke("laden", nummer: diese)
            }
            self.warteAufAntwort(diese, sichtbar % 15)
        }
    }

    func meldeBild(ok: Bool = true, zeichen: Int = 500) {
        schicke("gezeichnet", #"{"laufend":\#(max(1, laufend)),"ok":\#(ok),"zeichen":\#(zeichen)}"#)
    }

    func vomKern(_ kopf: Standkopf) {
        staende.append(kopf)
        guard kopf.laufend > laufend else {
            return
        }
        if !bereit, !(kopf.anlass == "laden" && kopf.antwort?.nummer == ladenummer) {
            if kopf.anlass == "rueckkehr" {
                schicke("laden", nummer: ladenummer)
            }
            return
        }
        switch fehler {
        case .keiner:
            bereit = true
            laufend = kopf.laufend
            meldeBild()
        case .zeichnetNichts:
            bereit = true
            laufend = kopf.laufend
            meldeBild(zeichen: 0)
        case .kannDenStandNichtNehmen:
            meldeBild(ok: false, zeichen: 0)
        case .kannNichtZeichnen:
            bereit = true
            laufend = kopf.laufend
            meldeBild(ok: false, zeichen: 0)
        case .stuerztAmStandAb:
            welt.lauf.istAbgestuerzt(nummer)
        case .schicktKeinLaden, .haengt:
            break
        }
    }
}

@MainActor
final class Spielwelt: Seitenflaeche {
    let uhr = SpielUhr()
    let kern = SpielKern()
    let zeitbitte = SpielZeitbitte()
    private(set) var lauf: Seitenlauf!
    private(set) var zeit: Hintergrundzeit!
    var seite: Spielseite?
    /// Was mit den naechsten Seiten nicht stimmt. Danach sind sie in Ordnung.
    var fehler: [Spielseite.Fehler] = []
    var immer: Spielseite.Fehler?
    /// So lange braucht eine Uebergabe. `nil`: Der Test bestaetigt selbst.
    var uebergabeDauer: Double? = 0
    var uebergabeErgebnis = Uebergabe.angekommen
    var istVerdeckt = false
    private(set) var gebaut: [(nummer: Int, lage: Seitenlauf.Lage)] = []
    private(set) var notseiten = 0
    private(set) var uebergeben: [(text: String, laufend: Int, seite: Int, lage: Seitenlauf.Lage)] = []
    private(set) var offeneUebergaben: [@MainActor (Uebergabe) -> Void] = []
    private(set) var erfuellt: [Wunsch] = []
    private(set) var zeilen: [String] = []
    private(set) var modi: [Standkopf.Modus] = []
    /// Alles der Reihe nach, zum Vergleichen von Reihenfolgen.
    private(set) var ablauf: [String] = []

    init(fristen: Seitenlauf.Fristen = .init(), zuckerBereit: Bool = true) {
        zeit = Hintergrundzeit(zeitbitte) { [weak self] in self?.zeilen.append($0) }
        lauf = Seitenlauf(
            kern: kern, uhr: uhr, zeit: zeit, fristen: fristen,
            erfuelle: { [weak self] in
                self?.erfuellt.append($0)
                self?.ablauf.append("wunsch")
            },
            melde: { [weak self] in self?.zeilen.append($0) }
        )
        lauf.flaeche = self
        kern.lauf = lauf
        if zuckerBereit {
            lauf.zuckerIstBereit()
        }
    }

    func baueSeite(_ nummer: Int) {
        gebaut.append((nummer, lauf.lage))
        let wie = fehler.isEmpty ? immer ?? .keiner : fehler.removeFirst()
        let neue = Spielseite(nummer, wie, self)
        seite = neue
        uhr.wecke(in: 0.3) { [weak neue, weak self] in
            if let neue, self?.seite === neue {
                neue.lade()
            }
        }
    }

    func uebergib(_ text: String, _ nummer: Int, fertig: @escaping @MainActor (Uebergabe) -> Void) {
        let kopf = Standkopf(text)!
        uebergeben.append((text, kopf.laufend, nummer, lauf.lage))
        ablauf.append("stand \(kopf.laufend)")
        guard let uebergabeDauer, seite?.fehler != .haengt else {
            offeneUebergaben.append(fertig)
            return
        }
        uhr.wecke(in: uebergabeDauer) { [weak self] in
            guard let self, let seite = self.seite, seite.nummer == nummer else {
                return
            }
            if self.uebergabeErgebnis == .angekommen {
                seite.vomKern(kopf)
            }
            self.ablauf.append("angekommen \(kopf.laufend)")
            fertig(self.uebergabeErgebnis)
        }
    }

    func zeigeNotseite() {
        notseiten += 1
        seite = nil
    }

    func setze(_ modus: Standkopf.Modus) {
        modi.append(modus)
        ablauf.append("modus \(modus.rawValue)")
    }

    /// App offen, Seite steht.
    @discardableResult
    func oeffne() -> Self {
        lauf.starte(.vorne)
        uhr.vor(1)
        return self
    }

    func sperre(_ dauer: Double) {
        lauf.wirdInaktiv()
        lauf.gehtNachHinten()
        uhr.vor(dauer)
    }

    func entsperre() {
        lauf.kommtNachVorne()
        lauf.wirdAktiv(lebt: true)
    }
}

/// Fester Zufall: Dieselbe Startzahl gibt immer dieselbe Folge.
struct Wuerfel: RandomNumberGenerator {
    private var zustand: UInt64

    init(_ startzahl: UInt64) {
        zustand = startzahl
    }

    mutating func next() -> UInt64 {
        zustand &+= 0x9E37_79B9_7F4A_7C15
        var wert = zustand
        wert = (wert ^ (wert >> 30)) &* 0xBF58_476D_1CE4_E5B9
        wert = (wert ^ (wert >> 27)) &* 0x94D0_49BB_1331_11EB
        return wert ^ (wert >> 31)
    }

    mutating func zahl(_ bereich: ClosedRange<Int>) -> Int {
        Int.random(in: bereich, using: &self)
    }
}
