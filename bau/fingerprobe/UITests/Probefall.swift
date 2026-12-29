import XCTest

/// Ein Finger, wie ihn der Test vorhat. Was davon ankam, sagt die App.
struct Finger {
    var x: Double
    var y: Double
    var auf: Double
    var los: Double

    init(_ ort: CGPoint, _ auf: Double, _ los: Double) {
        x = Double(ort.x)
        y = Double(ort.y)
        self.auf = auf
        self.los = los
    }
}

/// Starten, den Stand lesen, warten, tippen, alles ausdrucken.
@MainActor
class Probefall: XCTestCase {
    enum Fehler: Error {
        case kamNie(String, String)
        case werkzeug(String)
    }

    lazy var app = XCUIApplication()
    private var datei = ""
    private var gestartet = Date()
    private var gedruckt = Set<String>()

    /// - arten: je Runde eine
    func starte(_ lage: Lage, _ arten: [Strenge] = [.nachsichtig]) {
        // App und Test laufen im Simulator auf demselben Mac, darum geht das ohne Umweg.
        try? FileManager.default.createDirectory(atPath: "/tmp/fingerprobe", withIntermediateDirectories: true)
        datei = "/tmp/fingerprobe/\(lage.rawValue)-\(UUID().uuidString.prefix(8)).json"
        app.launchEnvironment = ["FP_LAGE": lage.rawValue, "FP_ARTEN": arten.map(\.rawValue).joined(separator: ","), "FP_DATEI": datei]
        app.launch()
        gestartet = Date()
    }

    override func tearDown() async throws {
        app.terminate()
    }

    // MARK: Lesen

    /// Zuerst die Datei. Gibt es sie auch nach einer Weile nicht, das Schild im Fenster.
    func stand() -> Stand? {
        if let daten = FileManager.default.contents(atPath: datei), let stand = try? JSONDecoder().decode(Stand.self, from: daten) {
            return stand
        }
        guard Date().timeIntervalSince(gestartet) > 8 else { return nil }
        let schild = app.descendants(matching: .any).matching(identifier: "stand").firstMatch
        guard schild.exists, let stand = try? JSONDecoder().decode(Stand.self, from: Data(schild.label.utf8)) else { return nil }
        drucke("FP-WEG Der Stand kommt vom Schild, nicht aus der Datei")
        return stand
    }

    @discardableResult
    func bis(_ was: String, _ sekunden: Double = 30, _ stimmt: (Stand) -> Bool) throws -> Stand {
        let ende = Date().addingTimeInterval(sekunden)
        var letzter: Stand?
        repeat {
            if let jetzt = stand() {
                letzter = jetzt
                if stimmt(jetzt) { return jetzt }
            }
            Thread.sleep(forTimeInterval: 0.1)
        } while Date() < ende
        if let letzter { drucke(letzter.jetzt, letzter, "unfertig") }
        throw Fehler.kamNie(was, letzter == nil ? "die App sagt nichts" : "zuletzt Runde \(letzter?.runde ?? 0), bereit \(letzter?.bereit ?? false)")
    }

    /// Alles liegt an seinem Platz und rührt sich nicht mehr.
    func bereit(_ runde: Int = 0) throws -> Stand {
        var davor: [String: [Double]] = [:], gleich = 0
        return try bis("bereit, Runde \(runde)", 60) { stand in
            gleich = stand.orte == davor ? gleich + 1 : 0
            davor = stand.orte
            return stand.runde == runde && stand.bereit && gleich >= 4
        }
    }

    /// Kein Finger liegt mehr, und seit einer Weile kam keiner dazu.
    func ruhe(mehrAls davor: Int) throws -> Stand {
        var zuletzt = -1, gleich = 0
        return try bis("alle Finger oben", 30) { stand in
            let da = stand.jetzt.beruehrungen
            gleich = da.count == zuletzt ? gleich + 1 : 0
            zuletzt = da.count
            return da.count > davor && gleich >= 8 && !da.contains { $0.ende.isEmpty }
        }
    }

    // MARK: Tippen

    func mitte(_ flaeche: String, _ stand: Stand, rechts: Double = 0, unten: Double = 0) throws -> CGPoint {
        guard let ort = stand.orte[flaeche], ort.count == 4 else { throw Fehler.kamNie("Ort von \(flaeche)", "\(stand.orte)") }
        return CGPoint(x: ort[0] + ort[2] / 2 + rechts, y: ort[1] + ort[3] / 2 + unten)
    }

    /// Der Weg, den XCTest nach außen anbietet. Ein Finger.
    func punkt(_ ort: CGPoint) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: ort.x, dy: ort.y))
    }

    /// Der innere Weg, mehrere Finger. Kommt zurück, wenn XCTest fertig ist. Ob die App alles bekam, zeigt erst ihr Stand.
    func spiele(_ finger: [Finger], jederFuerSich: Bool) throws {
        let ende = expectation(description: "getippt")
        var grund: String?
        let fehlt = Handspiel.beginne(finger.map { [$0.x, $0.y, $0.auf, $0.los].map { NSNumber(value: $0) } }, jederFuerSich: jederFuerSich) {
            grund = $0
            ende.fulfill()
        }
        if let fehlt {
            ende.fulfill()
            wait(for: [ende], timeout: 1)
            throw Fehler.werkzeug(fehlt)
        }
        wait(for: [ende], timeout: (finger.map(\.los).max() ?? 0) + 30)
        if let grund { throw Fehler.werkzeug(grund) }
    }

    // MARK: Drucken

    func drucke(_ zeile: String) {
        if gedruckt.insert(zeile).inserted { print(zeile) }
    }

    /// Alles, was iOS meldete, Zeile für Zeile. Darunter eine Zusammenfassung für die Tabelle im Ablauf.
    func drucke(_ runde: Runde, _ stand: Stand, _ dazu: String = "") {
        let kopf = "\(stand.lage)/\(runde.art)\(dazu.isEmpty ? "" : "/" + dazu)"
        for zeile in runde.zeilen { print("FP-ZEILE \(kopf): \(zeile)") }
        let finger = runde.beruehrungen.map { b -> String in
            let dauer = b.bis.map { String(format: "%.2f s", $0 - b.auf) } ?? "ohne Ende"
            return "\(b.flaeche.isEmpty ? "leer" : b.flaeche) \(b.ende.isEmpty ? "?" : b.ende) \(dauer)" + (b.gewandert > 0 ? String(format: " %.0f Pt", b.gewandert) : "")
        }
        // Von „512 ms „Fläche A“: Finger 1, zählt: weggenommen“ bleibt, was nach der Nummer kommt.
        let urteile = runde.zeilen.compactMap { zeile in zeile.range(of: ", zählt").map { String(zeile[$0.lowerBound...].dropFirst(2)) } }
        let zahlen = runde.gezaehlt.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        print("FP-ERGEBNIS|\(stand.geraet)|\(kopf)|\(zahlen.isEmpty ? "nichts" : zahlen)|\(finger.joined(separator: "; "))|\(urteile.joined(separator: "; "))|\(runde.haengend.joined(separator: ", "))")
    }
}
