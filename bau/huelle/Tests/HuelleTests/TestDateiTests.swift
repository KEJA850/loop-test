import Foundation
@testable import Gespielt
import Kern
import Testing
@testable import Huelle

/// Antwortet erst, wenn der Test es sagt.
private final class SpielQuelle: Dateiquelle, @unchecked Sendable {
    var gefragtAb: Date?
    var antworte: (([Sensorwert]?) -> Void)?
    func sensorwerte(ab beginn: Date, _ fertig: @escaping @Sendable ([Sensorwert]?) -> Void) {
        gefragtAb = beginn
        antworte = { fertig($0) }
    }
    func startzeilen() -> [String] {
        ["03.02.2027, 14:05:12 Uhr: App gestartet, vorne."]
    }
}

struct TagesdateienTests {
    private let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("huelle-\(UUID().uuidString)")

    @Test func jederTagEineDateiUndEineHalbeZeileVerdirbtNichts() throws {
        let tage = Tagesdateien(ordner: ordner)
        #expect(tage.alle().zeilen.isEmpty)
        let heute = try #require(Tag(text: "2027-02-03"))
        let gestern = try #require(Tag(text: "2027-02-02"))
        #expect(tage.haengeAn(["c"], am: heute) == nil)
        #expect(tage.haengeAn(["a", "b"], am: gestern) == nil)
        let datei = ordner.appendingPathComponent("durchgaenge/2027-02-03.txt")
        // Die App endet mitten im Anhaengen
        let halb = try #require(FileHandle(forWritingAtPath: datei.path))
        _ = try halb.seekToEnd()
        try halb.write(contentsOf: Data("hal".utf8))
        try halb.close()
        #expect(tage.haengeAn(["d"], am: heute) == nil)
        try Data("fremd".utf8).write(to: ordner.appendingPathComponent("durchgaenge/notiz.txt"))
        #expect(tage.alle().zeilen == ["a", "b", "c", "hal", "d"])
        #expect(tage.alle().unlesbar.isEmpty)
    }

    @Test func eineUnlesbareDateiWirdGenannt() throws {
        let tage = Tagesdateien(ordner: ordner)
        #expect(tage.haengeAn(["a"], am: try #require(Tag(text: "2027-02-02"))) == nil)
        // Ein Ordner statt einer Datei laesst sich oeffnen, aber nicht lesen
        try FileManager.default.createDirectory(at: ordner.appendingPathComponent("durchgaenge/2027-02-03.txt"), withIntermediateDirectories: true)
        #expect(tage.alle().zeilen == ["a"])
        #expect(tage.alle().unlesbar == ["2027-02-03.txt"])
    }
}

struct AppangabenTests {
    @Test func nurWasDasDatenformatVerlangt() {
        #expect(Appangaben.ios(.init(majorVersion: 27, minorVersion: 3, patchVersion: 0)) == "27.3")
        #expect(Appangaben.ios(.init(majorVersion: 17, minorVersion: 6, patchVersion: 1)) == "17.6.1")
        #expect(Appangaben.iphone(["SIMULATOR_MODEL_IDENTIFIER": "iPhone18,3"]) == "iPhone18,3")
        let hier = Appangaben.iphone([:])
        #expect(!hier.isEmpty && !hier.contains("\0"))
        #if PRUEFBAU
        #expect(Appangaben.fassung == "Prüfbau")
        #else
        #expect(Appangaben.fassung == "Testfassung")
        #endif
    }
}

@MainActor
@Suite(.serialized)
struct TestDateiTests {
    private let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("huelle-\(UUID().uuidString)")
    private let quelle = SpielQuelle()
    private let uhr = SpielUhr()
    private let post = Post()

    private final class Post: @unchecked Sendable {
        var zeilen: [String] = []
        var ergebnisse: [[URL]?] = []
    }

    /// Eine Huelle mit echtem Kern, ein Protokoll aus den Beispielen des Vertrags und ein Auftrag `teilen`, der schon beim Kern ist.
    private final class Rest: Huelle, Loopanschluss, @unchecked Sendable {
        var wuensche: [Wunsch] = []
        var umwelt: Umwelt { Umwelt() }
        func anSeite(_ text: String) {}
        func melde(_ zeile: String) {}
        func erfuelle(_ wunsch: Wunsch) { wuensche.append(wunsch) }
        func setze(_ werte: Loopwerte) {}
        func gleicheAb(_ soll: Loopsoll, fertig: @escaping @Sendable (Wirkung?) -> Void) { fertig(nil) }
        func rechne(_ auftrag: Rechenauftrag, fertig: @escaping @Sendable (Rechenergebnis) -> Void) {}
    }

    private static func beispielprotokoll() throws -> Data {
        let ort = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../beispiele/lage/normal.json")
        let lage = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: ort)) as? [String: Any])
        return try JSONSerialization.data(withJSONObject: #require(lage["protokoll"]))
    }

    private func richte(teilt: Bool = true) throws -> (TestDatei, Kern, Rest) {
        let platte = EchtePlatte(ordner: ordner)
        try platte.legeOrdnerAn()
        try platte.schreibe(Self.beispielprotokoll(), in: "protokoll.json")
        let rest = Rest()
        let jetzt = try #require(Zeitpunkt(text: "2027-02-03T12:41:33.412+01:00")).datum
        let zone = try #require(TimeZone(identifier: "Europe/Zurich"))
        let kern = Kern(platte: platte, uhr: Uhr(jetzt: { jetzt }, zone: { zone }), loop: rest, huelle: rest)
        if teilt {
            kern.empfange(
                #"{"bruecke":1,"auftrag":"teilen","nummer":"\#(UUID().uuidString)","jetzt":"2027-02-03T12:41:33.412+01:00","inhalt":{"was":"daten","aus_ende":true}}"#)
            kern.warte()
            #expect(rest.wuensche.contains(.datenTeilen(ausEnde: true)))
        }
        let post = post
        let datei = TestDatei(quelle: quelle, ordner: ordner.appendingPathComponent("teilen"), durchgaenge: Tagesdateien(ordner: ordner), uhr: uhr) {
            post.zeilen.append($0)
        }
        datei.verbinde(kern)
        return (datei, kern, rest)
    }

    private func bisDa(_ anzahl: Int = 1) async throws {
        for _ in 0..<500 where post.ergebnisse.count < anzahl {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        #expect(post.ergebnisse.count == anzahl)
    }

    private func wert(_ uhrzeit: String, _ art: Sensorwert.Art) throws -> Sensorwert {
        Sensorwert(zeit: try #require(Zeitpunkt(text: "2027-02-03T\(uhrzeit):01.112+01:00")).datum, art: art)
    }

    @Test func beideDateienMitAllemWasEingesammeltIst() async throws {
        let (datei, kern, rest) = try richte()
        let durchgang = #"["2027-02-03T12:25:06.318+01:00","2027-02-03T12:25:01.112+01:00",null,0.4512,30,104.2,71.8,1.35,0,24]"#
        #expect(Tagesdateien(ordner: ordner).haengeAn([durchgang], am: try #require(Tag(text: "2027-02-03"))) == nil)
        datei.baue { [post] in post.ergebnisse.append($0) }
        // Gefragt wird ab Testbeginn, nicht ab irgendwann
        #expect(quelle.gefragtAb == Zeitpunkt(text: "2027-01-30T09:10:22.500+01:00")?.datum)
        quelle.antworte!([try wert("12:25", .zahl(122)), try wert("12:30", .tief), try wert("12:35", .kalibriert(130))])
        try await bisDa()
        let orte = try #require(post.ergebnisse.first ?? nil)
        #expect(orte.map(\.lastPathComponent) == ["loop-test-2027-02-03.json", "notizen-2027-02-03.txt"])
        let felder = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: orte[0])) as? [String: Any])
        #expect((felder["durchgaenge"] as? [Any])?.count == 1)
        let zucker = try #require(felder["zucker"] as? [[Any]])
        #expect(zucker.suffix(3).map { $0[2] as? String } == ["s", "tief", "k"])
        #expect((felder["app"] as? [String: Any])?["fassung"] as? String == Appangaben.fassung)
        let notizen = try String(contentsOf: orte[1], encoding: .utf8)
        #expect(notizen.contains("App gestartet, vorne."))
        #expect(post.zeilen.isEmpty)
        withExtendedLifetime((kern, rest)) {}
        // Damit laesst sich auch das PC-Programm pruefen (werkzeug/pc-datei.sh)
        if let ziel = ProcessInfo.processInfo.environment["PRUEFDATEI"] {
            try Data(contentsOf: orte[0]).write(to: URL(fileURLWithPath: ziel))
        }
    }

    @Test func ohneZuckerwerteGibtEsKeineDatei() async throws {
        let (datei, kern, rest) = try richte()
        datei.baue { [post] in post.ergebnisse.append($0) }
        quelle.antworte!(nil)
        try await bisDa()
        #expect(post.ergebnisse[0] == nil)
        #expect(post.zeilen == ["Datei: Zuckerspeicher nicht lesbar"])
        withExtendedLifetime((kern, rest)) {}
    }

    @Test func antwortetDerSpeicherNieIstNachEinerMinuteSchluss() async throws {
        let (datei, kern, rest) = try richte()
        datei.baue { [post] in post.ergebnisse.append($0) }
        uhr.vor(59)
        #expect(post.ergebnisse.isEmpty)
        // Die App war angehalten: Dann zaehlt die Minute noch einmal
        uhr.steheStill(600)
        #expect(post.ergebnisse.isEmpty)
        uhr.vor(61)
        #expect(post.ergebnisse.count == 1)
        #expect(post.ergebnisse[0] == nil)
        quelle.antworte!([])      // zu spaet
        try await Task.sleep(nanoseconds: 100_000_000)
        #expect(post.ergebnisse.count == 1)
        withExtendedLifetime((kern, rest)) {}
    }

    @Test func abgebrochenKommtNichtsUndDerNaechsteLaufNimmtNichtsVomAlten() async throws {
        let (datei, kern, rest) = try richte()
        datei.baue { [post] in post.ergebnisse.append($0) }
        let alte = quelle.antworte!
        datei.brichAb()
        alte([])
        datei.baue { [post] in post.ergebnisse.append($0) }
        // Der alte Lauf sagt zu spaet, dass es nicht ging. Den neuen darf das nicht beenden
        alte(nil)
        try await Task.sleep(nanoseconds: 200_000_000)
        #expect(post.ergebnisse.isEmpty)
        quelle.antworte!([])
        try await bisDa()
        #expect(post.ergebnisse[0]?.count == 2)
        withExtendedLifetime((kern, rest)) {}
    }

    @Test func teiltDerKernGarNichtsGibtEsKeineDatei() async throws {
        let (datei, kern, rest) = try richte(teilt: false)
        datei.baue { [post] in post.ergebnisse.append($0) }
        quelle.antworte!([])
        try await bisDa()
        #expect(post.ergebnisse[0] == nil)
        withExtendedLifetime((kern, rest)) {}
    }

    @Test func laesstSichEineNichtSchreibenGibtEsKeine() throws {
        let ziel = ordner.appendingPathComponent("teilen")
        let gut = (name: "a.json", inhalt: Data([1]))
        #expect(TestDatei.lege([gut], in: ziel)?.count == 1)
        #expect(TestDatei.lege([gut, (name: "fehlt/b.txt", inhalt: Data([1]))], in: ziel) == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: ziel.path).isEmpty)
        #expect(TestDatei.lege([], in: ziel) == nil)
    }
}
