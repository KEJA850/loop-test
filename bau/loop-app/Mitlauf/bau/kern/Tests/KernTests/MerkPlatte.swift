import Foundation
import XCTest
@testable import Kern

/// Eine Platte im Kopf, die an jeder Stelle scheitern oder die App beenden kann.
///
/// Jeder Zugriff zaehlt als ein Schritt. `stoere(bei:mit:)` legt fest, was bei welchem Schritt passiert.
final class MerkPlatte: Platte, @unchecked Sendable {

    enum Stoerung: CaseIterable {
        /// Der Schritt meldet einen Fehler und hat nichts getan.
        case scheitertVorher
        /// Er meldet einen Fehler, hat aber die halbe Datei geschrieben (voller Speicher).
        case scheitertHalb
        /// Er meldet einen Fehler, hat aber alles getan.
        case scheitertNachher
        /// Beim Schreiben landet nur die halbe Datei, und niemand meldet es. Sonst geschieht nichts Besonderes.
        case halbOhneMeldung
        /// Die App endet vor, mitten in oder gleich nach dem Schritt.
        case endetVorher
        case endetHalb
        case endetNachher

        var beendet: Bool {
            switch self {
            case .endetVorher, .endetHalb, .endetNachher: return true
            case .scheitertVorher, .scheitertHalb, .scheitertNachher, .halbOhneMeldung: return false
            }
        }
    }

    private(set) var dateien: [String: Data] = [:]
    /// Diese Dateien gibt es, sie lassen sich aber gerade nicht oeffnen.
    var gesperrt: Set<String> = []
    private(set) var schritte = 0
    private(set) var schreibende = 0
    private(set) var aus = false
    private var plan: [Int: Stoerung] = [:]
    /// Wird vor jedem Schritt gerufen. Damit kann ein Test mittendrin etwas veraendern.
    var beiSchritt: ((Int) -> Void)?

    init(_ dateien: [String: Data] = [:]) {
        self.dateien = dateien
    }

    func stoere(bei schritt: Int, mit stoerung: Stoerung) {
        plan[schritte + schritt] = stoerung
    }

    func ohneStoerung() {
        plan = [:]
    }

    /// Die App startet neu. Was auf der Platte liegt, bleibt.
    func neustart() {
        aus = false
        plan = [:]
    }

    func lege(_ name: String, _ inhalt: Data?) {
        dateien[name] = inhalt
    }

    func enthaelt(_ inhalt: Data) -> Bool {
        dateien.values.contains(inhalt)
    }

    private static let fehler = Plattenfehler(art: .anderer, nummer: 5)
    private static let weg = Plattenfehler(art: .anderer, nummer: 0)

    private func schritt(
        still: (() -> Void)? = nil, halb: () -> Void, ganz: () throws(Plattenfehler) -> Void
    ) throws(Plattenfehler) {
        guard !aus else {
            throw Self.weg
        }
        schritte += 1
        beiSchritt?(schritte)
        guard let stoerung = plan[schritte] else {
            try ganz()
            return
        }
        switch stoerung {
        case .scheitertVorher, .endetVorher:
            break
        case .scheitertHalb, .endetHalb:
            halb()
        case .scheitertNachher, .endetNachher:
            try ganz()
        case .halbOhneMeldung:
            if let still {
                still()
            } else {
                try ganz()
            }
            return
        }
        aus = stoerung.beendet
        throw stoerung.beendet ? Self.weg : Self.fehler
    }

    func lies(_ name: String) -> Lesung {
        do throws(Plattenfehler) {
            try schritt(halb: {}, ganz: { () throws(Plattenfehler) in })
        } catch {
            return .fehler(error)
        }
        guard let inhalt = dateien[name] else {
            return .fehlt
        }
        return gesperrt.contains(name) ? .fehler(Plattenfehler(art: .gesperrt, nummer: 1)) : .inhalt(inhalt)
    }

    func schreibe(_ inhalt: Data, in name: String) throws(Plattenfehler) {
        schreibende += 1
        let halb = { self.dateien[name] = inhalt.prefix(inhalt.count / 2) }
        try schritt(
            still: halb,
            halb: halb,
            ganz: { () throws(Plattenfehler) in dateien[name] = inhalt }
        )
    }

    func ersetze(_ ziel: String, durch quelle: String) throws(Plattenfehler) {
        schreibende += 1
        try schritt(halb: {}, ganz: { () throws(Plattenfehler) in
            guard let inhalt = dateien[quelle] else {
                throw Plattenfehler(art: .anderer, nummer: 2)
            }
            if gesperrt.contains(ziel) || gesperrt.contains(quelle) {
                XCTFail("gesperrte Datei angefasst: \(quelle) nach \(ziel)")
            }
            dateien[quelle] = nil
            dateien[ziel] = inhalt
        })
    }

    func benenneUm(_ alt: String, in neu: String) throws(Plattenfehler) {
        schreibende += 1
        try schritt(halb: {}, ganz: { () throws(Plattenfehler) in
            guard let inhalt = dateien[alt] else {
                throw Plattenfehler(art: .anderer, nummer: 2)
            }
            guard dateien[neu] == nil else {
                throw Plattenfehler(art: .gibtEsSchon, nummer: 17)
            }
            if gesperrt.contains(alt) {
                XCTFail("gesperrte Datei umbenannt: \(alt)")
            }
            dateien[alt] = nil
            dateien[neu] = inhalt
        })
    }

    func entferne(_ name: String) throws(Plattenfehler) {
        schreibende += 1
        XCTAssertEqual(name, "start.json", "geloescht wird sonst nichts")
        try schritt(halb: {}, ganz: { () throws(Plattenfehler) in dateien[name] = nil })
    }

    func sichereOrdner() throws(Plattenfehler) {
        try schritt(halb: {}, ganz: { () throws(Plattenfehler) in })
    }

    func haengeAn(_ inhalt: Data, an name: String) throws(Plattenfehler) {
        schreibende += 1
        try schritt(
            halb: { dateien[name] = (dateien[name] ?? Data()) + inhalt.prefix(inhalt.count / 2) },
            ganz: { () throws(Plattenfehler) in dateien[name] = (dateien[name] ?? Data()) + inhalt }
        )
    }
}

/// Ein kleiner Inhalt fuer die Tests: Format 2, liest auch Format 1.
struct Zettel: Speicherbar {
    static let format = 2
    var zeilen: [String]
    /// Neu in Format 2. In einer alten Datei fehlt sie und bekommt den festen Anfangswert.
    var farbe = "weiss"

    private struct Form: Codable {
        let format: Int
        let zeilen: [String]
        let farbe: String?
    }

    init(_ zeilen: [String]) {
        self.zeilen = zeilen
    }

    init(daten: Data, felder: [String: JSONWert], format: Int) throws {
        let form = try JSONDecoder().decode(Form.self, from: daten)
        zeilen = form.zeilen
        guard format >= 2 else {
            return
        }
        guard let farbe = form.farbe else {
            throw CocoaError(.coderValueNotFound)
        }
        self.farbe = farbe
    }

    func daten() throws -> Data {
        let schreiber = JSONEncoder()
        schreiber.outputFormatting = [.sortedKeys]
        return try schreiber.encode(Form(format: Self.format, zeilen: zeilen, farbe: farbe))
    }

    static func altesFormat(_ zeilen: [String]) -> Data {
        Data(#"{"format":1,"zeilen":["\#(zeilen.joined(separator: "\",\""))"]}"#.utf8)
    }
}
