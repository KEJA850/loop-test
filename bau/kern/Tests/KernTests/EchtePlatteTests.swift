import Foundation
import XCTest
@testable import Grundlage
@testable import Kern

/// Dieselben Regeln auf einer wirklichen Platte.
final class EchtePlatteTests: XCTestCase {

    private var ordner = URL(fileURLWithPath: "/")

    override func setUpWithError() throws {
        ordner = FileManager.default.temporaryDirectory.appendingPathComponent("kern-\(UUID().uuidString)")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: ordner)
    }

    private func platte() throws -> EchtePlatte {
        let platte = EchtePlatte(ordner: ordner)
        try platte.legeOrdnerAn()
        return platte
    }

    func testLesenSchreibenErsetzenUmbenennen() throws {
        let platte = try platte()
        XCTAssertEqual(platte.lies("a"), .fehlt)
        try platte.schreibe(Data("eins".utf8), in: "a")
        XCTAssertEqual(platte.lies("a"), .inhalt(Data("eins".utf8)))
        try platte.schreibe(Data("zw".utf8), in: "a")
        XCTAssertEqual(platte.lies("a"), .inhalt(Data("zw".utf8)), "der alte Rest muss weg sein")
        try platte.schreibe(Data(), in: "leer")
        XCTAssertEqual(platte.lies("leer"), .inhalt(Data()))
        try platte.schreibe(Data("neu".utf8), in: "b")
        try platte.ersetze("a", durch: "b")
        XCTAssertEqual(platte.lies("a"), .inhalt(Data("neu".utf8)))
        XCTAssertEqual(platte.lies("b"), .fehlt)
        XCTAssertThrowsError(try platte.benenneUm("a", in: "leer")) { fehler in
            XCTAssertEqual((fehler as? Plattenfehler)?.art, .gibtEsSchon)
        }
        XCTAssertEqual(platte.lies("leer"), .inhalt(Data()), "nie ueberschreiben")
        try platte.benenneUm("a", in: "c")
        XCTAssertEqual(platte.lies("c"), .inhalt(Data("neu".utf8)))
        XCTAssertEqual(platte.lies("a"), .fehlt)
        XCTAssertThrowsError(try platte.benenneUm("gibt-es-nicht", in: "d"))
        XCTAssertThrowsError(try platte.ersetze("d", durch: "gibt-es-nicht"))
        try platte.sichereOrdner()
        // Ein zweites Mal anlegen schadet nicht.
        try platte.legeOrdnerAn()
        XCTAssertEqual(platte.lies("c"), .inhalt(Data("neu".utf8)))
    }

    func testEntfernen() throws {
        let platte = EchtePlatte(ordner: ordner)
        try platte.legeOrdnerAn()
        try platte.schreibe(Data("x".utf8), in: "a.json")
        try platte.entferne("a.json")
        XCTAssertEqual(platte.lies("a.json"), .fehlt)
        XCTAssertNoThrow(try platte.entferne("a.json"), "schon weg ist auch weg")
        try FileManager.default.createDirectory(at: ordner.appendingPathComponent("unterordner"), withIntermediateDirectories: true)
        XCTAssertThrowsError(try platte.entferne("unterordner"))
    }

    func testGrosseDateiKommtGanzAn() throws {
        let platte = try platte()
        var wuerfel = Wuerfel(3)
        let gross = Data((0..<3_000_000).map { _ in UInt8(truncatingIfNeeded: wuerfel.next()) })
        try platte.schreibe(gross, in: "gross")
        XCTAssertEqual(platte.lies("gross"), .inhalt(gross))
    }

    func testAnhaengen() throws {
        let platte = try platte()
        try platte.haengeAn(Data("a".utf8), an: "liste")
        try platte.haengeAn(Data("b".utf8), an: "liste")
        XCTAssertEqual(platte.lies("liste"), .inhalt(Data("ab".utf8)))
    }

    func testFehlerSindKeinFehlt() throws {
        let platte = try platte()
        // Ein Ordner unter dem Namen der Datei: Es gibt sie, sie laesst sich aber nicht lesen.
        try FileManager.default.createDirectory(at: ordner.appendingPathComponent("a"), withIntermediateDirectories: false)
        guard case .fehler = platte.lies("a") else {
            return XCTFail("\(platte.lies("a"))")
        }
        XCTAssertThrowsError(try platte.schreibe(Data("x".utf8), in: "a"))
        XCTAssertThrowsError(try platte.haengeAn(Data("x".utf8), an: "a"))
        let ohneOrdner = EchtePlatte(ordner: ordner.appendingPathComponent("nirgends"))
        for schritt in [{ try ohneOrdner.schreibe(Data("x".utf8), in: "a") }, { try ohneOrdner.sichereOrdner() }] {
            XCTAssertThrowsError(try schritt()) { fehler in
                XCTAssertEqual(fehler as? Plattenfehler, Plattenfehler(art: .anderer, nummer: ENOENT))
            }
        }
        // Unter einer Datei laesst sich kein Ordner anlegen.
        try platte.schreibe(Data("x".utf8), in: "datei")
        XCTAssertThrowsError(try EchtePlatte(ordner: ordner.appendingPathComponent("datei/darunter")).legeOrdnerAn())
    }

    func testVollePlatteHeisstVoll() throws {
        // /dev/full gibt es nur auf Linux: Jedes Schreiben meldet "kein Platz mehr".
        guard FileManager.default.fileExists(atPath: "/dev/full") else {
            throw XCTSkip("kein /dev/full")
        }
        XCTAssertThrowsError(try EchtePlatte(ordner: URL(fileURLWithPath: "/dev")).haengeAn(Data("x".utf8), an: "full")) { fehler in
            XCTAssertEqual((fehler as? Plattenfehler)?.art, .voll)
        }
    }

    func testNichtBisAufDiePlatteIstEinFehler() throws {
        // Diese zwei nehmen alles an, lassen sich aber nicht festhalten. Gibt es so nur auf Linux.
        guard FileManager.default.fileExists(atPath: "/proc/self") else {
            throw XCTSkip("kein Linux")
        }
        XCTAssertThrowsError(try EchtePlatte(ordner: URL(fileURLWithPath: "/dev")).haengeAn(Data("x".utf8), an: "null"))
        XCTAssertThrowsError(try EchtePlatte(ordner: URL(fileURLWithPath: "/proc")).sichereOrdner())
    }

    func testTausendeZugriffeLassenNichtsOffen() throws {
        // Bliebe je Zugriff eine Datei offen, waere bald Schluss: Das System erlaubt nur wenige auf einmal.
        let platte = try platte()
        var grenze = rlimit()
        XCTAssertEqual(getrlimit(Self.offeneDateien, &grenze), 0)
        let vorher = grenze
        grenze.rlim_cur = min(grenze.rlim_cur, 64)
        XCTAssertEqual(setrlimit(Self.offeneDateien, &grenze), 0)
        defer {
            var zurueck = vorher
            setrlimit(Self.offeneDateien, &zurueck)
        }
        for _ in 0..<80 {
            try platte.schreibe(Data("x".utf8), in: "a")
            try platte.sichereOrdner()
            XCTAssertEqual(platte.lies("a"), .inhalt(Data("x".utf8)))
        }
    }

    #if canImport(Darwin)
    private static let offeneDateien = RLIMIT_NOFILE
    #else
    private static let offeneDateien = __rlimit_resource_t(RLIMIT_NOFILE.rawValue)
    #endif

    func testStueckweiseUndUnterbrochen() throws {
        let alles = Data((0..<100).map { UInt8($0) })
        var angekommen = Data()
        var antworten: [(Int, Int32)] = [(30, 0), (-1, EINTR), (1, 0), (-1, EINTR), (-1, EINTR), (60, 0), (100, 0)]
        try EchtePlatte.schreibeAlles(alles) { rest in
            let (anzahl, fehler) = antworten.removeFirst()
            let wirklich = min(anzahl, rest.count)
            angekommen += rest.prefix(max(0, wirklich))
            return (wirklich, fehler)
        }
        XCTAssertEqual(angekommen, alles)
        XCTAssertTrue(antworten.isEmpty)
        for (anzahl, fehler, erwartet) in [(-1, ENOSPC, Plattenfehler.Art.voll), (0, EINTR, .anderer), (-1, EIO, .anderer)] {
            XCTAssertThrowsError(try EchtePlatte.schreibeAlles(alles) { _ in (anzahl, fehler) }) {
                XCTAssertEqual(($0 as? Plattenfehler)?.art, erwartet)
            }
        }
        try EchtePlatte.schreibeAlles(Data()) { _ in
            XCTFail("nichts zu schreiben")
            return (0, 0)
        }
    }

    func testFehlernummern() {
        XCTAssertEqual(Plattenfehler(nummer: EACCES).art, .gesperrt)
        XCTAssertEqual(Plattenfehler(nummer: EPERM).art, .gesperrt)
        XCTAssertEqual(Plattenfehler(nummer: ENOSPC).art, .voll)
        XCTAssertEqual(Plattenfehler(nummer: EDQUOT).art, .voll)
        XCTAssertEqual(Plattenfehler(nummer: EEXIST).art, .gibtEsSchon)
        XCTAssertEqual(Plattenfehler(nummer: EIO).art, .anderer)
        XCTAssertEqual(Plattenfehler(nummer: EIO).nummer, EIO)
    }

    func testAblageAufEchterPlatte() throws {
        let zeit = try zeit("2027-03-28T14:05:37.412+02:00")
        let platte = try platte()
        var ablage = Ablage<Zettel>(platte: platte, name: "zettel", fruehereStaende: 3, ohneLesbarenStand: .nichtsAnfassen)
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .neu)
        for nummer in 1...6 {
            XCTAssertEqual(ablage.schreibe(Zettel(["s\(nummer)"]), jetzt: zeit), .gespeichert)
        }
        XCTAssertEqual(
            try FileManager.default.contentsOfDirectory(atPath: ordner.path).sorted(),
            ["zettel-1.json", "zettel-2.json", "zettel-3.json", "zettel.json"])
        try Data("kaputt".utf8).write(to: ordner.appendingPathComponent("zettel.json"))
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .da(Zettel(["s5"]), letzteAenderungFehlt: true))
        XCTAssertEqual(ablage.schreibe(Zettel(["s7"]), jetzt: zeit), .gespeichert)
        XCTAssertEqual(ablage.lies(jetzt: zeit).ergebnis, .da(Zettel(["s7"]), letzteAenderungFehlt: false))
        XCTAssertEqual(platte.lies("zettel-kaputt-2027-03-28T14-05-37.json"), .inhalt(Data("kaputt".utf8)))
    }
}
