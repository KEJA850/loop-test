import Foundation
@testable import Kern
@testable import Loop
import LoopKit
import XCTest

/// Zufaellige Lagen, gerechnet mit Loop, und jede als Datendatei nach DATENFORMAT.md abgelegt. `vergleiche.py` rechnet sie
/// danach mit dem PC-Programm nach (Bauplan T18). Mehr als 0,05 IE Unterschied ist rot, eine ausgelassene Lage auch.
///
/// Laeuft nur, wenn `LOOP_VERGLEICH` einen Dateinamen nennt. Startzahl und Anzahl kommen aus `LOOP_SAAT` und `LOOP_ANZAHL`.
final class VergleichTests: XCTestCase {
    func testSchreibeLagen() async throws {
        let umgebung = ProcessInfo.processInfo.environment
        guard let ziel = umgebung["LOOP_VERGLEICH"] else {
            throw XCTSkip("LOOP_VERGLEICH ist nicht gesetzt")
        }
        let saat = umgebung["LOOP_SAAT"].flatMap(UInt64.init) ?? 1
        let anzahl = umgebung["LOOP_ANZAHL"].flatMap(Int.init) ?? 100
        var zeilen: [String] = []
        for nummer in 0..<anzahl {
            var zufall = Lagenwuerfel(saat &* 100_000 &+ UInt64(nummer))
            zeilen.append(try await Self.spiele(&zufall, name: "\(saat)-\(nummer)"))
        }
        try Data((zeilen.joined(separator: "\n") + "\n").utf8).write(to: URL(fileURLWithPath: ziel))
    }

    private static func spiele(_ z: inout Lagenwuerfel, name: String) async throws -> String {
        let jetzt = Date()
        var werte = Probewerte()
        werte.basalrate = z.plan(jetzt, 1...4) { [Double($0.zahl(8...30)) / 20] }
        werte.kohlenhydrate = z.plan(jetzt, 1...3) { [Double($0.zahl(5...18))] }
        werte.korrekturfaktor = z.plan(jetzt, 1...3) { [Double($0.zahl(25...90))] }
        werte.korrekturbereich = z.plan(jetzt, 1...3) { let von = Double($0.zahl(90...115)); return [von, von + Double($0.zahl(0...15))] }
        werte.sicherheitsgrenze = Double(z.zahl(67...85))
        werte.maximalerBolus = Double(z.zahl(8...20))
        werte.maximaleBasalrate = Double(z.zahl(2...4))
        werte.insulin = z.trifft(einsVon: 4) ? .novoRapid : .lyumjev
        werte.pumpenuhr = [60, 60, 65, 0, 125, -300, 420][z.zahl(0...6)]
        var p = Protokoll.probe(werte, jetzt: jetzt)

        for _ in 0..<z.zahl(0...6) {
            let minuten = Double(z.zahl(6...1300)) + z.anteil()
            let dosis = Double(z.zahl(2...14)) / 2
            switch z.zahl(0...4) {
            case 0:
                let spaeter = Double(z.zahl(1...Int(dosis * 2))) / 2, dauer = Double(z.zahl(1...8)) / 2
                p.trageEin(vor(minuten, jetzt), dosis: dosis, verzoegert: Verzoegert(spaeter: spaeter, dauerH: dauer, abgebrochen: nil, geplant: nil))
            case 1:
                p.trageEin(vor(minuten, jetzt), gramm: z.zahl(5...60), tempo: z.tempo())
            case 2:
                p.trageEin(vor(minuten, jetzt), dosis: dosis)
            default:
                p.trageEin(vor(minuten, jetzt), dosis: dosis, gramm: z.zahl(10...90), essenZeit: vor(minuten - Double(z.zahl(-20...30)), jetzt), tempo: z.tempo())
            }
        }
        // Umstellungen ohne Ueberschneiden, die aelteste zuerst. Nur die letzte darf noch laufen.
        var ab = Double(z.zahl(200...1200))
        for _ in 0..<z.zahl(0...3) where ab > 30 {
            let dauer = Double(z.zahl(1...8)) * 30, rest = ab - dauer
            let beginn = vor(ab + z.anteil(), jetzt)
            switch z.zahl(0...3) {
            case 0 where rest < 0: p.stelleUm(.pausiert, beginn)
            case 0: p.stelleUm(.pausiert, beginn, ende: vor(rest, jetzt))
            case 1: p.stelleUm(.weniger, beginn, geplant: beginn.spaeter(um: .minuten(Int(dauer))), prozent: z.zahl(1...10) * 10)
            case 2: p.stelleUm(.mehr, beginn, geplant: beginn.spaeter(um: .minuten(Int(dauer))), prozent: z.zahl(1...19) * 5)
            default: p.stelleUm(z.trifft(einsVon: 2) ? .weniger : .mehr, beginn, geplant: beginn.spaeter(um: .minuten(Int(dauer))), rate: Double(z.zahl(0...40)) / 20)
            }
            ab = rest - Double(z.zahl(10...300))
        }
        // Ein neuer Basalplan oder Faktor, waehrend vielleicht noch etwas laeuft (T14: abgegeben ist nach dem alten Plan).
        if z.trifft(einsVon: 3) {
            let ab = vor(Double(z.zahl(30...900)), jetzt)
            p.werte.append(Wertstand(name: .basalrate, ab: ab, eingabe: ab, zeilen: z.plan(jetzt, 1...4) { [Double($0.zahl(8...30)) / 20] }, nur: false))
        }
        if z.trifft(einsVon: 5) {
            let ab = vor(Double(z.zahl(30...900)), jetzt)
            p.werte.append(Wertstand(name: .korrekturfaktor, ab: ab, eingabe: ab, zeilen: z.plan(jetzt, 1...3) { [Double($0.zahl(25...90))] }, nur: false))
        }
        var welt = Probewelt(p)

        // Zucker der letzten 26 Stunden, mit Bruchteilen von Sekunden, manchmal mit einer Luecke.
        var zucker: [(zeit: Date, wert: Double)] = []
        var wert = Double(z.zahl(90...220)), trend = 0.0
        let alter = Double(z.zahl(10...800))
        let luecke = z.trifft(einsVon: 4) ? Double(z.zahl(80...1200)) : -1
        for n in (0..<312).reversed() {
            trend = 0.8 * trend + Double(z.zahl(-30...30)) / 10
            wert = min(390, max(45, wert + trend + (130 - wert) * 0.02))
            let zeit = jetzt.addingTimeInterval(-alter - Double(n) * 300 + Double(z.zahl(-3000...3000)) / 1000)
            if luecke < 0 || abs(Double(n) * 5 - luecke) > 60 {
                zucker.append((zeitpunkt(zeit).datum, wert.rounded()))
            }
        }
        let kalibriert: Set<Int> = z.trifft(einsVon: 5) ? [zucker.count - z.zahl(1...20)] : []
        try await welt.gib(zucker, kalibriert: kalibriert)
        try welt.setzeWerte()
        // Hier rechnet Loop den Trend. In der App ist das der Durchgang gleich nach dem Wert.
        welt.speicher.bereiteDurchgangVor()
        var durchgang = Date()
        var wirkung = try await welt.wirkung()
        // Neustart der App: Loop vergisst alles im Arbeitsspeicher, auch den Trend, und rechnet ihn neu.
        if z.trifft(einsVon: 3) {
            welt = welt.neuGestartet()
            try welt.setzeWerte()
            welt.speicher.bereiteDurchgangVor()
            durchgang = Date()
            wirkung = try await welt.wirkung()
        }

        // Manchmal aendert sich noch etwas, bevor sie die neue Dosis eintraegt.
        if z.trifft(einsVon: 3) {
            welt.protokoll.trageEin(vor(Double(z.zahl(20...400)), jetzt), dosis: Double(z.zahl(1...8)) / 2)
            await welt.gleicheAb()
        }
        let zeit = welt.jetzt
        let mahlzeit = !z.trifft(einsVon: 3)
        let id = welt.protokoll.trageEin(
            zeit, dosis: 1, gramm: mahlzeit ? z.zahl(5...120) : nil, essenZeit: mahlzeit ? zeitpunkt(zeit.datum.addingTimeInterval(Double(z.zahl(-2...4)) * 900)) : nil, tempo: z.tempo()
        )
        let zahl = try await welt.zahl(id)
        let eintrag = welt.protokoll.eintraege.count - 1
        welt.protokoll.eintraege[eintrag].jetzt.vergleich = .da
        welt.protokoll.eintraege[eintrag].jetzt.ohneVergleich = nil
        welt.protokoll.eintraege[eintrag].jetzt.loop = Loopzahl(
            ie: (zahl.ieGenau * 20 + 1e-6).rounded(.down) / 20, ieGenau: zahl.ieGenau, begrenzt: zahl.begrenzt, nullGrund: zahl.ieGenau < 0.05 ? zahl.nullGrund : nil,
            berechnet: zahl.berechnet, zucker: zahl.zucker, zuckerZeit: zahl.zuckerZeit, insulinAktiv: zahl.insulinAktiv, essenAktiv: zahl.essenAktiv, fingertest: nil, fingertestId: nil
        )
        let letzter = try XCTUnwrap(zahl.zuckerZeit)
        return try datei(welt.protokoll, zucker, kalibriert, durchgang: zeitpunkt(durchgang), letzter, wirkung, name)
    }

    /// Eine Zeile JSON: die Datendatei, dazu `probe` fuer das Vergleichsprogramm.
    private static func datei(
        _ p: Protokoll, _ zucker: [(zeit: Date, wert: Double)], _ kalibriert: Set<Int>, durchgang: Zeitpunkt, _ letzter: Zeitpunkt, _ wirkung: Wirkung, _ name: String
    ) throws -> String {
        var alles = try XCTUnwrap(JSONSerialization.jsonObject(with: try JSONEncoder().encode(Umbenannt(p))) as? [String: Any])
        alles["zucker"] = zucker.enumerated().map { [zeitpunkt($0.element.zeit).text, Int($0.element.wert), kalibriert.contains($0.offset) ? "k" : "s"] as [Any] }
        let bekannt = zucker.filter { $0.zeit > durchgang.datum.addingTimeInterval(-7200) }.count
        let leer = NSNull()
        alles["durchgaenge"] = [[durchgang.text, letzter.text, leer, leer, leer, 100, 100, 0, 0, bekannt] as [Any]]
        alles["probe"] = ["name": name, "um": zeitpunkt(wirkung.um).text, "insulin": wirkung.insulin, "essen": wirkung.essen, "insulin_kurve": wirkung.insulinKurve, "essen_kurve": wirkung.essenKurve]
        return String(decoding: try JSONSerialization.data(withJSONObject: alles), as: UTF8.self)
    }
}

/// Die Felder des Protokolls, die auch in der Datendatei stehen, mit deren Namen. Eine spaetere Umstellung loest die fruehere ab.
private struct Umbenannt: Encodable {
    let p: Protokoll

    init(_ p: Protokoll) {
        self.p = p
    }

    private struct Name: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(_ s: String) { stringValue = s }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    func encode(to encoder: Encoder) throws {
        var k = encoder.container(keyedBy: Name.self)
        try k.encode(1, forKey: Name("format"))
        try k.encode(["fassung": "Testfassung", "loop_version": "3.14.15", "bau": "1", "iphone": "Probe", "ios": "26.2"], forKey: Name("app"))
        try k.encode("mg/dL", forKey: Name("einheit"))
        try k.encode(zeitpunkt(Date().addingTimeInterval(1)), forKey: Name("erstellt"))
        try k.encode(p.testBeginn, forKey: Name("test_beginn"))
        try k.encode(p.eintraege, forKey: Name("eintraege"))
        try k.encode(p.pumpe, forKey: Name("pumpe"))
        try k.encode(p.werte, forKey: Name("werte"))
        try k.encode(p.insulin, forKey: Name("insulin"))
        try k.encode(p.pumpenuhr, forKey: Name("pumpenuhr"))
        try k.encode([String](), forKey: Name("umstaende"))
        try k.encode([String](), forKey: Name("tage"))
    }
}

/// Fester Zufall: Dieselbe Startzahl gibt immer dieselbe Lage, bis auf die Uhrzeit.
struct Lagenwuerfel {
    private var zustand: UInt64

    init(_ startzahl: UInt64) {
        zustand = startzahl
    }

    private mutating func naechste() -> UInt64 {
        zustand &+= 0x9E37_79B9_7F4A_7C15
        var wert = zustand
        wert = (wert ^ (wert >> 30)) &* 0xBF58_476D_1CE4_E5B9
        wert = (wert ^ (wert >> 27)) &* 0x94D0_49BB_1331_11EB
        return wert ^ (wert >> 31)
    }

    mutating func zahl(_ bereich: ClosedRange<Int>) -> Int {
        bereich.lowerBound + Int(naechste() % UInt64(bereich.count))
    }

    mutating func trifft(einsVon anzahl: Int) -> Bool {
        zahl(1...anzahl) == 1
    }

    mutating func anteil() -> Double {
        Double(zahl(0...999)) / 1000
    }

    mutating func tempo() -> Tempo {
        [.schnell, .normal, .normal, .langsam][zahl(0...3)]
    }

    /// Ein Tagesplan ab Mitternacht mit Wechseln zur halben Stunde.
    mutating func plan(_ jetzt: Date, _ anzahl: ClosedRange<Int>, _ zahlen: (inout Lagenwuerfel) -> [Double]) -> [Wertzeile] {
        var halbe: Set<Int> = [0]
        for _ in 1..<max(2, zahl(anzahl)) {
            halbe.insert(zahl(1...47))
        }
        return halbe.sorted().map { h in
            Wertzeile(ab: String(format: "%02d:%02d", h / 2, h % 2 * 30), zahlen: zahlen(&self))
        }
    }
}
