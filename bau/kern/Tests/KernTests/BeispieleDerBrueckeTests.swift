import Foundation
import XCTest
@testable import Kern

/// Die Beispiele aus `bau/beispiele`. Dort steht der Vertrag zwischen Seite und Kern.
/// Liegt der Ordner nicht daneben, zum Beispiel am iPhone, fallen diese Tests aus.
final class BeispieleDerBrueckeTests: XCTestCase {

    struct Beispiel: Decodable {
        struct Erwartet: Decodable {
            let ok: Bool
            let grund: String?
            let was: String?
            let schon_gebucht: Bool?
            let geschrieben: Bool?
        }

        let datei: String
        let art: String
        let lage: String?
        let erwartet: Erwartet
        let vorher: String?
        let schritte: [Schritt]?

        let ueberholt: Bool?

        struct Schritt: Decodable {
            struct Gesendet: Decodable {
                let mit: String
                let aus_ende: Bool
            }

            let auftrag: String?
            let gesendet: Gesendet?
        }
    }

    static func ordner() throws -> URL {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("beispiele")
        guard FileManager.default.fileExists(atPath: url.appendingPathComponent("liste.json").path) else {
            throw XCTSkip("bau/beispiele liegt nicht daneben")
        }
        return url
    }

    static func beispiele() throws -> [Beispiel] {
        try JSONDecoder().decode([Beispiel].self, from: Data(contentsOf: Self.ordner().appendingPathComponent("liste.json")))
    }

    static func objekt(_ datei: String) throws -> [String: Any] {
        let daten = try Data(contentsOf: Self.ordner().appendingPathComponent(datei))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: daten) as? [String: Any])
    }

    private func gleich(_ links: Any?, _ rechts: Any?) -> Bool {
        guard let links = links as? NSObject, let rechts = rechts as? NSObject else {
            return links == nil && rechts == nil
        }
        return links == rechts
    }

    func testJedesProtokollKommtGenauSoZurueck() throws {
        var geprueft = 0
        let lagen = try FileManager.default.contentsOfDirectory(atPath: Self.ordner().appendingPathComponent("lage").path)
        for name in lagen.sorted() where name.hasSuffix(".json") {
            let vorher = try XCTUnwrap(Self.objekt("lage/" + name)["protokoll"] as? [String: Any], name)
            let gelesen = try Protokoll(daten: JSONSerialization.data(withJSONObject: vorher), format: 1)
            let nachher = try JSONSerialization.jsonObject(with: gelesen.daten())
            XCTAssertTrue(gleich(vorher, nachher), name)
            geprueft += 1
        }
        for beispiel in try Self.beispiele() where beispiel.art == "protokoll" && beispiel.erwartet.ok {
            let daten = try Data(contentsOf: Self.ordner().appendingPathComponent(beispiel.datei))
            guard case .lesbar = Befund<Protokoll>(daten) else {
                XCTFail(beispiel.datei)
                continue
            }
            geprueft += 1
        }
        XCTAssertGreaterThan(geprueft, 5)
    }

    func testProtokollUndSicherungGutUndSchlecht() throws {
        var geprueft = 0
        for beispiel in try Self.beispiele() where ["protokoll", "sicherung"].contains(beispiel.art) {
            let daten = try Data(contentsOf: Self.ordner().appendingPathComponent(beispiel.datei))
            let lesbar = beispiel.art == "protokoll" ? Befund<Protokoll>(daten).istLesbar : Befund<Sicherung>(daten).istLesbar
            XCTAssertEqual(lesbar, beispiel.erwartet.ok, beispiel.datei)
            geprueft += 1
        }
        XCTAssertGreaterThan(geprueft, 3)
    }

    /// Jeder Auftrag der Seite wird im Umschlag verstanden. Unbekannt ist nur, was Teil 2 noch baut.
    func testJederUmschlagWirdVerstanden() throws {
        var unbekannt: Set<String> = []
        for beispiel in try Self.beispiele() where beispiel.art == "auftrag" && beispiel.erwartet.ok {
            let daten = try Data(contentsOf: Self.ordner().appendingPathComponent(beispiel.datei))
            XCTAssertNotNil(Auftrag.nummer(daten), beispiel.datei)
            do throws(Ablehnung) {
                _ = try Auftrag(daten: daten, handlungen: .alle)
            } catch {
                XCTAssertEqual(error, Ablehnung(.unbekannt, "auftrag"), beispiel.datei)
                unbekannt.insert(Auftrag.name(daten))
            }
        }
        print("Noch nicht gebaut: \(unbekannt.sorted())")
    }

    /// Jede Lage einmal starten: Zeitzonen, Umstellungen, gescheitertes Schreiben beim Start.
    func testJedeLageStartet() throws {
        let lagen = try FileManager.default.contentsOfDirectory(atPath: Self.ordner().appendingPathComponent("lage").path)
        for name in lagen.sorted() where name.hasSuffix(".json") {
            let alles = try Self.objekt("lage/" + name)
            let vorher = try Protokoll(daten: JSONSerialization.data(withJSONObject: XCTUnwrap(alles["protokoll"])), format: 1)
            let (platte, uhr) = try Self.aufbau(alles)
            // Die erfundenen Umstellungen muessen die wirklichen sein.
            let zonen = try XCTUnwrap((alles["umgebung"] as? [String: Any])?["zonen"] as? [String: [[Any]]])
            for (ort, umstellungen) in zonen {
                for umstellung in umstellungen {
                    let ab = try zeit(XCTUnwrap(umstellung.first as? String))
                    let minuten = try XCTUnwrap(umstellung.last as? Int)
                    XCTAssertEqual(try testzone(ort).secondsFromGMT(for: ab.datum), minuten * 60, "\(name) \(ort)")
                }
            }
            let buch = Buchhalter(platte: platte, uhr: uhr.uhr, melde: { _ in })
            platte.ohneStoerung()
            guard case .bereit(let p) = buch.zustand else {
                XCTFail(name)
                continue
            }
            XCTAssertEqual(p.kennungen, vorher.kennungen, name)
            XCTAssertFalse(p.ohneHaengende([]).eintraege.contains { $0.jetzt.vergleich == .rechnet }, "beim Start rechnet niemand: \(name)")
            // Der Kern nimmt immer an, was er selbst gespeichert hat.
            var lage = try XCTUnwrap(uhr.uhr.lage)
            lage.zeitzonen = p.zeitzonen
            let zeiten = p.eintraege.map(\.jetzt.zeit) + p.pumpe.map(\.beginn) + p.fingertests.map(\.zeit) + p.notizen.map(\.zeit)
            for zeit in zeiten {
                XCTAssertTrue(lage.passtDerAbstand(zeit), "\(name) \(zeit.text)")
            }
        }
    }

    static func aufbau(_ alles: [String: Any]) throws -> (MerkPlatte, Spieluhr) {
        let umgebung = try XCTUnwrap(alles["umgebung"] as? [String: Any])
        let jetzt = try zeit(XCTUnwrap(umgebung["jetzt"] as? String))
        let uhr = Spieluhr(jetzt.datum, try testzone(XCTUnwrap(umgebung["zone"] as? String)))
        let platte = MerkPlatte(["protokoll.json": try JSONSerialization.data(withJSONObject: XCTUnwrap(alles["protokoll"]))])
        if umgebung["start_scheitert"] as? Int ?? 0 > 0 {
            // Vier Staende lesen, die Hauptdatei ansehen, und beim Schreiben scheitert es.
            platte.stoere(bei: 6, mit: .scheitertVorher)
        }
        return (platte, uhr)
    }

    // MARK: Buchen

    /// Jeder Auftrag, der bucht, mit genau dem Ergebnis aus `ergebnis/` oder genau dem Grund.
    /// Was der Kern neben dem Protokoll tut, prueft `KernBeispieleTests`.
    func testAuftraegeDieBuchen() throws {
        let bucht = try XCTUnwrap(Vertrag.eingebaut).auftraege
        var geprueft: [String: Int] = [:]
        for beispiel in try Self.beispiele() where beispiel.art == "auftrag" && beispiel.schritte == nil {
            let name = try Self.objekt(beispiel.datei)["auftrag"] as? String ?? ""
            guard bucht[name] ?? false, name != "kevin_bestaetigt", let lage = beispiel.lage else {
                continue
            }
            try pruefe(beispiel, lage: lage)
            geprueft[name, default: 0] += 1
        }
        print("Beispiele der Bruecke gebucht: \(geprueft.values.reduce(0, +)) \(geprueft.sorted { $0.key < $1.key })")
        XCTAssertGreaterThan(geprueft.values.reduce(0, +), 100)
    }

    private func pruefe(_ beispiel: Beispiel, lage: String) throws {
        let alles = try Self.objekt("lage/\(lage).json")
        let (platte, uhr) = try Self.aufbau(alles)
        let umwelt = try Self.umwelt(XCTUnwrap(alles["umgebung"] as? [String: Any]))
        let buch = Buchhalter(platte: platte, uhr: uhr.uhr, melde: { _ in })
        platte.ohneStoerung()
        if let vorher = beispiel.vorher {
            _ = buch.nimm(try Data(contentsOf: Self.ordner().appendingPathComponent(vorher)), umwelt: umwelt)
        }
        let davor = try JSONSerialization.jsonObject(with: XCTUnwrap(platte.dateien["protokoll.json"]))
        let antwort = buch.nimm(try Data(contentsOf: Self.ordner().appendingPathComponent(beispiel.datei)), umwelt: umwelt).antwort
        XCTAssertEqual(antwort.ok, beispiel.erwartet.ok, "\(beispiel.datei): \(antwort)")
        XCTAssertEqual(antwort.grund?.rawValue, beispiel.erwartet.grund, beispiel.datei)
        if beispiel.erwartet.was != nil {
            XCTAssertEqual(antwort.was, beispiel.erwartet.was, beispiel.datei)
        }
        XCTAssertEqual(antwort.schonGebucht, beispiel.erwartet.schon_gebucht ?? false, beispiel.datei)

        // Was danach anders ist, liegt unter `ergebnis`: neue und geaenderte Zeilen, sonst nichts.
        let danach = try JSONSerialization.jsonObject(with: XCTUnwrap(platte.dateien["protokoll.json"]))
        let anders = Self.unterschied(try XCTUnwrap(davor as? [String: Any]), try XCTUnwrap(danach as? [String: Any]))
        guard antwort.ok else {
            XCTAssertTrue(anders.isEmpty, "\(beispiel.datei): abgelehnt, aber geaendert \(anders)")
            return
        }
        let erwartet = (try? Self.objekt("ergebnis/" + (beispiel.datei as NSString).lastPathComponent)) ?? [:]
        XCTAssertTrue(gleich(anders, erwartet), "\(beispiel.datei)\n ist: \(anders)\n soll: \(erwartet)")
    }

    private static let listen = ["eintraege", "pumpe", "fingertests", "werte", "insulin", "pumpenuhr", "umstaende", "notizen", "tage"]

    /// Wie `unterschied` in `pruefen.py`: ohne die Zeit des Schreibens, die Zeitzonen und die Liste der Nummern.
    static func unterschied(_ davor: [String: Any], _ danach: [String: Any]) -> [String: Any] {
        var anders: [String: Any] = [:]
        for name in listen {
            let alte = davor[name] as? [NSObject] ?? []
            let neue = danach[name] as? [NSObject] ?? []
            let zeilen = neue.enumerated().filter { $0.offset >= alte.count || alte[$0.offset] != $0.element }.map(\.element)
            if !zeilen.isEmpty {
                anders[name] = zeilen
            }
            let weg = alte.filter { !neue.contains($0) }
            if name == "tage", !weg.isEmpty {
                anders["tage_weg"] = weg
            }
        }
        for name in ["stand", "test_beginn", "einrichtung", "merker", "rest"] where davor[name] as? NSObject != danach[name] as? NSObject {
            anders[name] = danach[name]
        }
        return anders
    }

    /// Aus `umgebung` in einer Datei unter `lage/`.
    static func umwelt(_ umgebung: [String: Any]) throws -> Umwelt {
        var umwelt = Umwelt()
        let jetzt = try zeit(XCTUnwrap(umgebung["jetzt"] as? String))
        let zucker = try XCTUnwrap(umgebung["zucker"] as? [String: Any])
        let zustand = zucker["zustand"] as? String ?? ""
        let gemessen = Zeitpunkt(datum: jetzt.datum - 120, abstand: jetzt.abstand) ?? jetzt
        func messwert(_ felder: [String: Any]) throws -> Messwert {
            let art = felder["art"] as? String ?? ""
            let wert: Messwert.Art = art == "tief" ? .tief : art == "hoch" ? .hoch : .zahl(try XCTUnwrap(felder["wert"] as? Int))
            return Messwert(zeit: try zeit(XCTUnwrap(felder["zeit"] as? String)), art: wert)
        }
        let letzter = try (zucker["letzter"] as? [String: Any]).map(messwert)
        switch zustand {
        case "wert":
            let zahl = Messwert(zeit: gemessen, art: .zahl(try XCTUnwrap(zucker["wert"] as? Int)))
            umwelt.zucker = .frisch(zahl, pfeil: zucker["pfeil"] as? String, wort: zucker["wort"] as? String)
        case "tief", "hoch":
            umwelt.zucker = .frisch(Messwert(zeit: gemessen, art: zustand == "tief" ? .tief : .hoch), pfeil: nil, wort: nil)
        case "waermt":
            umwelt.zucker = .waermt(letzter: letzter)
        default:
            umwelt.zucker = .alt(letzter: letzter)
        }
        umwelt.sensorVerbunden = umgebung["sensor_da"] as? Bool ?? !["kein_sensor", "suche"].contains(zustand)
        umwelt.uhrFalsch = umgebung["uhr_falsch"] as? Bool ?? false
        umwelt.sucheSeit = try (umgebung["suche_seit"] as? String).map { try zeit($0).datum }
        umwelt.lagen = Set((umgebung["lagen"] as? [String] ?? []).compactMap { Huellenlage(rawValue: $0) })
        umwelt.fassung = "Testfassung 1"
        umwelt.laeuftAb = Tag(text: "2027-04-28")
        umwelt.zuckerwerte = 1390
        let ort = try testzone(XCTUnwrap(umgebung["zone"] as? String))
        umwelt.kurve = (0..<72).compactMap { stelle in
            Zeitpunkt(datum: jetzt.datum - Double(72 - stelle) * 300, zone: ort).map { Messwert(zeit: $0, art: .zahl(122)) }
        }
        return umwelt
    }
}
