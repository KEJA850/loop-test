import Foundation
@testable import Gespielt
import Kern
import Testing
@testable import Huelle

/// Dieselbe Huelle wie in der App, mit dem echten Kern und einer echten Platte. Nur Seite, Loop und Sensor sind gespielt.
/// Die echte Seite kommt in probe/*.mjs dazu.
@MainActor
private final class Aufbau: Seitenflaeche, Iphone {
    let ordner: URL
    let welt: GespielteWelt
    let loop: GespielterLoop
    let uhr = Echtuhr()
    private(set) var huelle: Apphuelle!
    var nummer = 0
    var laufend = 0
    var ladenummer = UUID()
    var staende: [String] = []
    var gebeten = 0
    var beendet = 0
    var gezeigt: [[URL]] = []
    var rueckmeldung: (@MainActor (Teilablauf.Rueckmeldung) -> Void)?
    var foto: (@MainActor (Fotowahl) -> Void)?
    var einstellungen = 0
    var notseiten = 0
    var reihenfolge: [String] = []
    let istVerdeckt = false
    /// So lange braucht jede Uebergabe an die Seite.
    var uebergabeDauer = 0.0

    init(_ ordner: URL? = nil, tage: Int? = 3) throws {
        self.ordner = ordner ?? FileManager.default.temporaryDirectory.appendingPathComponent("huelle-\(UUID().uuidString)")
        let platte = EchtePlatte(ordner: self.ordner)
        try platte.legeOrdnerAn()
        #if PRUEFBAU
        if let tage {
            #expect(Erfundenes.lege(try #require(Erfundenes.protokoll(tage: tage, jetzt: Date(), zone: .current)), in: platte))
        }
        #endif
        let welt = GespielteWelt()
        self.welt = welt
        loop = GespielterLoop(platte: platte, rechnet: 0.05, gleicht: 0.02) { welt.melde($0) }
        let teilordner = self.ordner.appendingPathComponent("teilen")
        let dateien = TestDatei(quelle: welt, ordner: teilordner, durchgaenge: Tagesdateien(ordner: self.ordner), uhr: uhr) { welt.melde($0) }
        huelle = Apphuelle(
            ordner: self.ordner, teilordner: teilordner, platte: platte, uhr: .iPhone, loop: loop,
            welt: welt, dateibau: dateien, iphone: self,
            huellenuhr: uhr, seite: { _ in nil })
        huelle.lauf.flaeche = self
        welt.beiZucker = { [weak huelle] in huelle?.meldeZucker() }
    }

    func baueSeite(_ nummer: Int) {
        self.nummer = nummer
        laufend = 0
        ladenummer = UUID()
        DispatchQueue.main.async { MainActor.assumeIsolated { self.schicke("laden", #"{"seite":"0123456789ab"}"#, self.ladenummer) } }
    }

    func schicke(_ auftrag: String, _ inhalt: String, _ kennung: UUID = UUID()) {
        let jetzt = Zeitpunkt(datum: Date(), zone: .current)!.text
        huelle.lauf.nimm(
            #"{"bruecke":1,"auftrag":"\#(auftrag)","nummer":"\#(kennung.uuidString)","jetzt":"\#(jetzt)","inhalt":\#(inhalt)}"#, von: nummer)
    }

    func uebergib(_ text: String, _ nummer: Int, fertig: @escaping @MainActor (Uebergabe) -> Void) {
        staende.append(text)
        let kopf = Standkopf(text)!
        reihenfolge.append("stand \(kopf.antwort?.auftrag ?? kopf.anlass)")
        laufend = kopf.laufend
        DispatchQueue.main.asyncAfter(deadline: .now() + uebergabeDauer) {
            MainActor.assumeIsolated {
                self.schicke("gezeichnet", #"{"laufend":\#(kopf.laufend),"ok":true,"zeichen":100}"#)
                fertig(.angekommen)
            }
        }
    }

    func zeigeNotseite() { notseiten += 1 }
    func setze(_ modus: Standkopf.Modus) {}
    func bitte(ablauf: @escaping @MainActor () -> Void) -> Int? {
        gebeten += 1
        return gebeten
    }
    func beende(_ kennung: Int) { beendet += 1 }
    func zeige(
        _ dateien: [URL], offen: @escaping @MainActor (Bool) -> Void,
        rueckmeldung: @escaping @MainActor (Teilablauf.Rueckmeldung) -> Void
    ) {
        gezeigt.append(dateien)
        self.rueckmeldung = rueckmeldung
        offen(true)
    }
    func schliesse() {}
    func oeffneEinstellungen() {
        einstellungen += 1
        reihenfolge.append("einstellungen")
    }
    func waehleFoto(_ fertig: @escaping @MainActor (Fotowahl) -> Void) { foto = fertig }

    /// Wartet, bis es stimmt, hoechstens 10 Sekunden.
    func bis(_ was: String, _ stimmt: @MainActor () -> Bool) async throws {
        for _ in 0..<1000 {
            if stimmt() {
                return
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        Issue.record("Kam nie: \(was). Startprotokoll: \(welt.zeilen)")
    }

    func felder(_ text: String?) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: Data((text ?? "").utf8))) as? [String: Any] ?? [:]
    }
}

@MainActor
@Suite(.serialized)
struct EchterKernTests {
    #if PRUEFBAU
    @Test func derEchteKernFuelltDieSeiteUndAlleBittenEnden() async throws {
        let a = try Aufbau()
        a.huelle.starte(.vorne)
        try await a.bis("Seite steht") { a.huelle.lauf.zustand == .steht }
        // Davor kann noch der Stand von der Rueckkehr kommen, den uebergeht die Seite.
        let geladen = try #require(a.staende.map(a.felder).first { $0["anlass"] as? String == "laden" })
        #expect(geladen["zustand"] as? String == "bereit")
        #expect((geladen["antwort"] as? [String: Any])?["nummer"] as? String == a.ladenummer.uuidString)
        try await a.bis("Bitten beendet") { a.gebeten > 0 && a.gebeten == a.beendet }
        #expect(!a.welt.zeilen.contains { $0.contains("abgelehnt") })
    }

    @Test func aussehenOhneFotoUndEinstellungenErstNachDerAntwort() async throws {
        let a = try Aufbau()
        a.huelle.starte(.vorne)
        try await a.bis("Seite steht") { a.huelle.lauf.zustand == .steht }
        a.schicke("einstellungen_oeffnen", "{}")
        try await a.bis("Einstellungen") { a.einstellungen == 1 }
        let antwort = try #require(a.reihenfolge.firstIndex(of: "stand einstellungen_oeffnen"))
        #expect(try #require(a.reihenfolge.firstIndex(of: "einstellungen")) > antwort)
    }

    @Test func fotoLiegtDaBevorEsGiltUndDasAlteVerschwindet() async throws {
        let a = try Aufbau()
        a.huelle.starte(.vorne)
        try await a.bis("Seite steht") { a.huelle.lauf.zustand == .steht }
        func bild() -> String? {
            ((a.felder(a.staende.last)["eigenes"] as? [String: Any])?["aussehen"] as? [String: Any])?["bild"] as? String
        }
        a.schicke("foto_waehlen", "{}")
        try await a.bis("Fotowahl") { a.foto != nil }
        a.foto!(.bild(Data([1])))
        try await a.bis("erstes Foto") { bild() != nil }
        let erstes = try #require(bild())
        #expect(a.huelle.quelle.datei(URL(string: erstes))?.inhalt == Data([1]))
        a.foto!(.bild(Data([2])))
        try await a.bis("zweites Foto") { bild() != nil && bild() != erstes }
        #expect(a.huelle.quelle.datei(URL(string: bild()!))?.inhalt == Data([2]))
        try await a.bis("altes weg") { a.huelle.quelle.datei(URL(string: erstes)) == nil }
        a.foto!(.gehtNicht)
        try await a.bis("Ereignis") { (a.felder(a.staende.last)["ereignis"] as? [String: Any])?["ergebnis"] as? String == "geht_nicht" }
    }

    @Test func teilenMitAusEndeErreichtDenKern() async throws {
        let a = try Aufbau()
        a.huelle.starte(.vorne)
        try await a.bis("Seite steht") { a.huelle.lauf.zustand == .steht }
        func ende() -> Int? { (a.felder(a.staende.last)["daten"] as? [String: Any])?["test_ende"] as? Int }
        // Ein zweiter Auftrag wird abgelehnt, waehrend der erste noch auf seine Antwort wartet. Er darf `aus_ende` nicht aendern
        a.uebergabeDauer = 0.3
        a.schicke("teilen", #"{"was":"daten","aus_ende":true}"#)
        a.schicke("teilen", #"{"was":"daten","aus_ende":false}"#)
        try await a.bis("Menue") { a.gezeigt.count == 1 }
        #expect(a.reihenfolge.contains("stand teilen"))
        #expect(a.gezeigt[0].count == 2)
        a.uebergabeDauer = 0
        a.rueckmeldung!(.init(ziel: Teilablauf.airDrop, fertig: true, fehler: false, menueNochDa: false))
        try await a.bis("test_ende 1") { ende() == 1 }
        a.schicke("teilen", #"{"was":"daten","aus_ende":false}"#)
        try await a.bis("Menue") { a.gezeigt.count == 2 }
    }

    @Test func vonDerNotseiteGehenDieselbenDateienHinaus() async throws {
        let a = try Aufbau()
        a.huelle.pruefschalter.zeichnenScheitert = 3
        a.huelle.starte(.vorne)
        try await a.bis("Notseite") { a.notseiten == 1 }
        a.huelle.sendeDateien()
        try await a.bis("Menue") { a.gezeigt.count == 1 }
        a.rueckmeldung!(.init(ziel: Teilablauf.nachrichten, fertig: true, fehler: false, menueNochDa: false))
        try await a.bis("Meldung") { a.huelle.notseite.meldung == .uebergeben("Nachrichten") }
        a.huelle.versucheNochmal()
        try await a.bis("Seite steht") { a.huelle.lauf.zustand == .steht }
        #expect((a.felder(a.staende.last)["daten"] as? [String: Any])?["zuletzt_gesendet"] is String)
    }

    @Test func unlesbarSchicktDieNotseiteDieVierDateien() async throws {
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("huelle-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        try Data("kaputt".utf8).write(to: ordner.appendingPathComponent("protokoll.json"))
        let a = try Aufbau(ordner, tage: nil)
        a.huelle.pruefschalter.zeichnenScheitert = 3
        a.huelle.starte(.vorne)
        try await a.bis("Notseite") { a.notseiten == 1 }
        a.huelle.sendeDateien()
        try await a.bis("Menue") { a.gezeigt.count == 1 }
        #expect(a.gezeigt[0].map(\.lastPathComponent) == ["protokoll.json"])
        #expect(try Data(contentsOf: ordner.appendingPathComponent("protokoll.json")) == Data("kaputt".utf8))
    }

    /// Groesse und Dauer des Stands bei 90 Tagen (bruecke.md 10.1 Nr. 9). Am PC, das iPhone misst Lauf D2.
    @Test func neunzigTageSindLesbarUndSchnellGenug() async throws {
        let a = try Aufbau(tage: 90)
        let beginn = Date()
        a.huelle.starte(.vorne)
        try await a.bis("Seite steht") { a.huelle.lauf.zustand == .steht }
        let protokoll = try #require(a.felder(a.staende.first)["protokoll"] as? [String: Any])
        #expect((protokoll["eintraege"] as? [Any])?.count == 540)
        #expect((protokoll["pumpe"] as? [Any])?.count == 90)
        print("90 Tage: Start \(Date().timeIntervalSince(beginn)) s, Stand \(a.staende[0].utf8.count) Byte")
        let text = a.staende[0]
        let kopf = Date()
        for _ in 0..<20 {
            #expect(Standkopf(text) != nil)
        }
        print("90 Tage: Kopf lesen \(Date().timeIntervalSince(kopf) / 20) s")
    }

    @Test func speichernScheitertNurSoOftWieEingestellt() async throws {
        let a = try Aufbau()
        let schalter = a.huelle.pruefschalter.platte
        schalter.scheitertNoch = 2
        a.huelle.starte(.vorne)
        try await a.bis("Seite steht") { a.huelle.lauf.zustand == .steht }
        #expect(schalter.scheitertNoch == 2)      // Laden und Anzeigen bucht nichts
        schalter.scheitertNoch = 0
    }
    #endif
}
