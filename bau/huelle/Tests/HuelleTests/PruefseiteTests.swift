#if PRUEFBAU
import Foundation
@testable import Gespielt
import Kern
import Testing
@testable import Huelle

@MainActor
private final class Zaehlsensor: Pruefsensor {
    var werte: [(Messwert.Art, String?)] = []
    var laeuftVonSelbst = false
    func gib(_ art: Messwert.Art, pfeil: String?) { werte.append((art, pfeil)) }
}

private final class Zettel: Merkzettel, @unchecked Sendable {
    var werte: [String: Int] = [:]
    func zahl(_ name: String) -> Int { werte[name] ?? 0 }
    func setze(_ zahl: Int, _ name: String) { werte[name] = zahl }
}

@MainActor
struct PruefseiteTests {
    private final class Leeres: Iphone {
        func bitte(ablauf: @escaping @MainActor () -> Void) -> Int? { nil }
        func beende(_ kennung: Int) {}
        func zeige(_ dateien: [URL], offen: @escaping @MainActor (Bool) -> Void, rueckmeldung: @escaping @MainActor (Teilablauf.Rueckmeldung) -> Void) {}
        func schliesse() {}
        func oeffneEinstellungen() {}
        func waehleFoto(_ fertig: @escaping @MainActor (Fotowahl) -> Void) {}
    }

    private let sensor = Zaehlsensor()
    private let zettel = Zettel()
    private let huelle: Apphuelle
    private let seite: Pruefseite

    init() throws {
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("huelle-\(UUID().uuidString)")
        let platte = EchtePlatte(ordner: ordner)
        try platte.legeOrdnerAn()
        huelle = Apphuelle(
            ordner: ordner, teilordner: ordner, platte: platte, uhr: .iPhone, loop: GespielterLoop(platte: platte) { _ in },
            welt: GespielteWelt(), dateibau: GespielterDateibau(ordner: ordner), iphone: Leeres(), huellenuhr: SpielUhr(), seite: { _ in nil })
        seite = Pruefseite(huelle, sensor: sensor, zeilen: [Pruefzeile(titel: "Loops Datenbank löschen", tu: {})], zettel: zettel)
    }

    private func zeile(_ titel: String) throws -> Pruefzeile {
        try #require(seite.abschnitte.flatMap(\.zeilen).first { $0.titel == titel })
    }

    /// Jeder Schalter aus der Tabelle ganz unten in bau/am-iphone-pruefen.md.
    @Test func jederVerlangteSchalterIstDa() throws {
        for titel in [
            "Antwort verzögern", "Speichern scheitert", "Seite jetzt wegwerfen", "Seite antwortet nach der Rückkehr nicht", "Zeichnen scheitert",
            "TIEF", "HOCH", "Zucker 122", "Loops Datenbank löschen", "Erfundene Einträge", "Start bis zum ersten Bild", "Ein Bild", "Eine Nachricht",
        ] {
            _ = try zeile(titel)
        }
    }

    @Test func tippenStelltWeiterUndZeigtEs() throws {
        let verzoegern = try zeile("Antwort verzögern")
        #expect(verzoegern.stand() == "aus")
        verzoegern.tu()
        #expect(verzoegern.stand() == "3 Sekunden")
        #expect(huelle.pruefschalter.verzoegerung == 3)
        verzoegern.tu()
        #expect(huelle.pruefschalter.verzoegerung == 20)
        verzoegern.tu()
        #expect(verzoegern.stand() == "aus")
        let zeichnen = try zeile("Zeichnen scheitert")
        zeichnen.tu()
        #expect(zeichnen.stand() == "noch 1-mal")
        zeichnen.tu()
        #expect(huelle.pruefschalter.zeichnenScheitert == 3)
        let ende = try zeile("App beim nächsten Speichern beenden")
        ende.tu()
        #expect(ende.stand() == "vor dem Schreiben")
        #expect(huelle.pruefschalter.platte.naechstesEnde == .vorDemSchreiben)
    }

    @Test func zuckerMitGewaehltemPfeil() throws {
        try zeile("Zucker 122").tu()
        #expect(sensor.werte.last?.1 == "→")
        try zeile("Pfeil").tu()
        try zeile("Zucker 69").tu()
        #expect(sensor.werte.last?.0 == .zahl(69))
        #expect(sensor.werte.last?.1 == "↘")
        try zeile("TIEF").tu()
        #expect(sensor.werte.last?.0 == .tief)
        #expect(sensor.werte.last?.1 == nil)
    }

    @Test func erfundeneTageWirkenEinmalBeimStart() throws {
        let erfunden = try zeile("Erfundene Einträge")
        erfunden.tu()
        erfunden.tu()
        #expect(erfunden.stand() == "90 Tage")
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("huelle-\(UUID().uuidString)")
        let platte = EchtePlatte(ordner: ordner)
        try platte.legeOrdnerAn()
        try platte.schreibe(Data("vorher".utf8), in: "protokoll.json")
        Pruefseite.bereiteVor(platte, zettel: zettel)
        #expect(zettel.zahl(Pruefseite.tageBeimStart) == 0)
        guard case .inhalt(let daten) = platte.lies("protokoll.json") else {
            Issue.record("kein Protokoll")
            return
        }
        #expect(daten.count > 100_000)
        // Was da war, liegt umbenannt daneben
        let namen = try FileManager.default.contentsOfDirectory(atPath: ordner.path)
        #expect(namen.contains { $0.hasPrefix("protokoll-vor-dem-pruefen-") })
        Pruefseite.bereiteVor(platte, zettel: zettel)
        #expect(platte.lies("protokoll.json") == .inhalt(daten))
    }
}
#endif
