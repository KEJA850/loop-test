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
        XCTAssertEqual(platte.lies("a"), .fehler(Plattenfehler(art: .anderer, nummer: EISDIR)))
        XCTAssertThrowsError(try platte.schreibe(Data("x".utf8), in: "a"))
        XCTAssertThrowsError(try platte.haengeAn(Data("x".utf8), an: "a"))
        let ohneOrdner = EchtePlatte(ordner: ordner.appendingPathComponent("nirgends"))
        for schritt in [{ try ohneOrdner.schreibe(Data("x".utf8), in: "a") }, { try ohneOrdner.sichereOrdner() }] {
            XCTAssertThrowsError(try schritt()) { fehler in
                XCTAssertEqual(fehler as? Plattenfehler, Plattenfehler(art: .anderer, nummer: ENOENT))
            }
        }
        // Unter einer Datei laesst sich kein Ordner anlegen, und an ihrer Stelle auch nicht. Dabei kommt eine Nummer mit.
        try platte.schreibe(Data("x".utf8), in: "datei")
        for wo in ["datei/darunter", "datei"] {
            XCTAssertThrowsError(try EchtePlatte(ordner: ordner.appendingPathComponent(wo)).legeOrdnerAn(), wo) { fehler in
                XCTAssertNotEqual((fehler as? Plattenfehler)?.nummer ?? 0, 0, wo)
            }
        }
        XCTAssertEqual(platte.lies("datei"), .inhalt(Data("x".utf8)))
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

    // MARK: Lesen, das nicht ganz klappt

    /// Liest der Reihe nach, was in `schritte` steht. Danach ist die Datei zu Ende.
    private func liesAlles(_ schritte: [(String?, Int32)], groesse: Int?) -> Lesung {
        var rest = schritte[...]
        return EchtePlatte.liesAlles(
            {
                guard let (text, fehler) = rest.popFirst() else {
                    return (Data(), 0)
                }
                return (text.map { Data($0.utf8) }, fehler)
            }, groesse: { groesse })
    }

    func testEinLesefehlerIstKeineLeereDatei() {
        let ganz = Lesung.inhalt(Data("einszwei".utf8))
        XCTAssertEqual(liesAlles([("eins", 0), ("zwei", 0)], groesse: 8), ganz)
        XCTAssertEqual(liesAlles([], groesse: 0), .inhalt(Data()))
        XCTAssertEqual(liesAlles([(nil, EINTR), ("eins", 0), (nil, EINTR), (nil, EINTR), ("zwei", 0), (nil, EINTR)], groesse: 8), ganz, "unterbrochen heisst: noch einmal")
        let kaputt = Lesung.fehler(Plattenfehler(art: .anderer, nummer: EIO))
        XCTAssertEqual(liesAlles([(nil, EIO)], groesse: 8), kaputt, "gleich am Anfang")
        XCTAssertEqual(liesAlles([("eins", 0), (nil, EIO)], groesse: 8), kaputt, "mitten in der Datei")
        XCTAssertEqual(liesAlles([("eins", 0), (nil, EPERM)], groesse: 8), .fehler(Plattenfehler(art: .gesperrt, nummer: EPERM)), "gesperrt, waehrend er las")
        // Ohne Fehler, aber zu kurz: So saehe es aus, wenn das System ihn verschweigt.
        XCTAssertEqual(liesAlles([], groesse: 8), kaputt)
        XCTAssertEqual(liesAlles([("eins", 0)], groesse: 8), kaputt)
        // Waechst die Datei, waehrend er liest, gehoert das Neue dazu. Waechst sie danach, versucht er es ein andermal.
        XCTAssertEqual(liesAlles([("eins", 0), ("zwei", 0)], groesse: 9), kaputt)
        XCTAssertEqual(liesAlles([("eins", 0)], groesse: nil), kaputt, "nicht einmal die Groesse ist bekannt")
    }

    func testNummerAusEinemFehlerVonFoundation() {
        let innen = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))
        XCTAssertEqual(Plattenfehler(aus: innen), Plattenfehler(art: .voll, nummer: ENOSPC))
        XCTAssertEqual(Plattenfehler(aus: NSError(domain: "x", code: 1, userInfo: [NSUnderlyingErrorKey: innen])), Plattenfehler(art: .voll, nummer: ENOSPC))
        XCTAssertEqual(Plattenfehler(aus: NSError(domain: "x", code: Int(ENOSPC))), Plattenfehler(art: .anderer, nummer: EIO), "eine fremde Nummer zaehlt nicht")
        // So kommt es vom iPhone: ein Fehler, darunter die Nummer 0. Im Startprotokoll stuende dann „0“, als waere nichts gewesen.
        let ohneNummer = NSError(domain: NSCocoaErrorDomain, code: 256, userInfo: [NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: 0)])
        XCTAssertEqual(Plattenfehler(aus: ohneNummer), Plattenfehler(art: .anderer, nummer: EIO))
    }

    /// Wirkliche Lesefehler, die es nur unter Linux gibt. Am Mac prueft das der Ordner unter dem Namen einer Datei.
    func testLesefehlerVomSystem() throws {
        #if os(Linux)
        let system = EchtePlatte(ordner: URL(fileURLWithPath: "/proc/self"))
        XCTAssertEqual(system.lies("mem"), .fehler(Plattenfehler(art: .anderer, nummer: EIO)))
        // Diese Datei nennt 0 als Groesse und hat trotzdem Inhalt, wie eine, die gerade waechst.
        XCTAssertEqual(system.lies("status"), .fehler(Plattenfehler(art: .anderer, nummer: EIO)))
        #else
        throw XCTSkip("nur unter Linux")
        #endif
    }

    /// Faellt nie durch. Schreibt in den Bericht, was Foundation hier bei einem Lesefehler wirklich tut.
    func testWasFoundationBeiEinemLesefehlerSagt() throws {
        let platte = try platte()
        try FileManager.default.createDirectory(at: ordner.appendingPathComponent("a"), withIntermediateDirectories: false)
        let ort = ordner.appendingPathComponent("a")
        func ergebnis(_ tu: () throws -> Data?) -> String {
            do {
                return try tu().map { "kein Fehler, \($0.count) Byte" } ?? "kein Fehler, nil"
            } catch {
                return "Fehler: \(error)"
            }
        }
        let datei = open(ort.path, O_RDONLY)
        print("WAHRHEIT FileHandle.readToEnd:", ergebnis { try FileHandle(fileDescriptor: datei, closeOnDealloc: true).readToEnd() })
        print("WAHRHEIT Data(contentsOf:):", ergebnis { try Data(contentsOf: ort) })
        print("WAHRHEIT EchtePlatte.lies:", platte.lies("a"))
    }

    /// Eine echte Platte, auf der sich eine Datei nicht mehr ganz lesen laesst.
    private final class StockendePlatte: Platte, @unchecked Sendable {
        let echte: EchtePlatte
        /// Wie viel davon noch ankommt, je Datei. Danach kommt der Fehler, oder es bricht wortlos ab.
        var stockt: [String: (nach: Int, fehler: Int32?)] = [:]

        init(_ echte: EchtePlatte) {
            self.echte = echte
        }

        func lies(_ name: String) -> Lesung {
            guard let (nach, fehler) = stockt[name], case .inhalt(let daten) = echte.lies(name) else {
                return echte.lies(name)
            }
            var rest = [Data(daten.prefix(nach))][...]
            return EchtePlatte.liesAlles(
                {
                    if let stueck = rest.popFirst(), !stueck.isEmpty {
                        return (stueck, 0)
                    }
                    return fehler.map { (nil, $0) } ?? (Data(), 0)
                }, groesse: { daten.count })
        }

        func schreibe(_ inhalt: Data, in name: String) throws(Plattenfehler) { try echte.schreibe(inhalt, in: name) }
        func ersetze(_ ziel: String, durch quelle: String) throws(Plattenfehler) { try echte.ersetze(ziel, durch: quelle) }
        func benenneUm(_ alt: String, in neu: String) throws(Plattenfehler) { try echte.benenneUm(alt, in: neu) }
        func entferne(_ name: String) throws(Plattenfehler) { try echte.entferne(name) }
        func sichereOrdner() throws(Plattenfehler) { try echte.sichereOrdner() }
        func haengeAn(_ inhalt: Data, an name: String) throws(Plattenfehler) { try echte.haengeAn(inhalt, an: name) }
    }

    /// Hielte er so eine Datei fuer leer, naehme er den Stand davor, legte den neuesten beiseite, und die letzte Dosis fehlte.
    func testNichtGanzLesbarKostetKeinenEintrag() throws {
        for (nach, fehler) in [(0, EIO), (0, nil), (100, EIO), (100, nil)] as [(Int, Int32?)] {
            try? FileManager.default.removeItem(at: ordner)
            let platte = StockendePlatte(try platte())
            var jetzt = try zeit("2027-02-03T12:00:00.000+01:00")
            func neueAblage() -> Ablage<Protokoll> {
                Ablage(platte: platte, name: "protokoll", fruehereStaende: 3, ohneLesbarenStand: .nichtsAnfassen)
            }
            var ablage = neueAblage()
            _ = ablage.lies(jetzt: jetzt)
            var p = try Beispiel.protokoll(jetzt: jetzt)
            for nummer in 1...3 {
                p.stand = nummer
                p.eintraege = (1...nummer).map { Beispiel.eintrag(100 + $0, zeit: jetzt, eingabe: jetzt) }
                XCTAssertEqual(ablage.schreibe(p, jetzt: jetzt), .gespeichert)
            }
            func dateien() throws -> [String: Data] {
                let namen = try FileManager.default.contentsOfDirectory(atPath: ordner.path)
                return Dictionary(uniqueKeysWithValues: try namen.map { ($0, try Data(contentsOf: ordner.appendingPathComponent($0))) })
            }
            let davor = try dateien()
            platte.stockt = ["protokoll.json": (nach, fehler)]
            jetzt = try zeit("2027-02-03T12:05:00.000+01:00")
            let wo = "nach \(nach), Fehler \(fehler.map(String.init) ?? "verschwiegen")"
            // Beim App-Start: kein aelterer Stand, und nichts wird umbenannt.
            var danach = neueAblage()
            XCTAssertEqual(danach.lies(jetzt: jetzt).ergebnis, .nichtLesbar(vorlaeufig: true), wo)
            // Beim Schreiben: Der Stand davor bleibt, wo er ist.
            p.stand = 4
            guard case .nichtGespeichert = ablage.schreibe(p, jetzt: jetzt) else {
                return XCTFail("geschrieben, \(wo)")
            }
            XCTAssertEqual(try dateien().filter { !$0.key.hasSuffix(".neu") }, davor.filter { !$0.key.hasSuffix(".neu") }, wo)
            // Geht es wieder, ist alles da.
            platte.stockt = [:]
            guard case .da(let wieder, false) = danach.lies(jetzt: jetzt).ergebnis else {
                return XCTFail("nicht wieder da, \(wo)")
            }
            XCTAssertEqual(wieder.eintraege.count, 3, wo)
        }
    }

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
