import Foundation
import Kern
#if canImport(Huelle)
@testable import Huelle
#endif

/// Statt Sensor, Bluetooth und iOS, nur fuer Lauf D2. Die Werte sind erfunden.
final class GespielteWelt: Testwelt, @unchecked Sendable {
    private let schloss = NSLock()
    private var kurve: [Messwert] = []
    private var pfeil: String?
    private var wort: String?
    private var verbunden: Bool
    private var sucheSeit: Date?
    private var gemeldet: [String] = []
    private let fassung: String
    private let jetzt: @Sendable () -> Date
    /// Sagt der Huelle Bescheid. Setzt, wer beide anlegt.
    @MainActor var beiZucker: (() -> Void)?
    @MainActor var beiEreignis: ((Ereignis) -> Void)?
    /// So lange dauert die gespielte Suche.
    private let sucht: Double

    init(verbunden: Bool = true, fassung: String = "Lauf D2", sucht: Double = 3, jetzt: @escaping @Sendable () -> Date = { Date() }) {
        self.verbunden = verbunden
        self.fassung = fassung
        self.sucht = sucht
        self.jetzt = jetzt
        if verbunden {
            fuelle()
        }
    }

    /// Sechs Stunden, alle 5 Minuten ein Wert, der letzte vor 2 Minuten.
    private func fuelle() {
        let ende = jetzt() - 120
        kurve = (0..<72).compactMap { stelle in
            let hoehe = 122 + Int(30 * sin(Double(71 - stelle) / 9))
            return Zeitpunkt(datum: ende - Double(71 - stelle) * 300, zone: .current).map { Messwert(zeit: $0, art: .zahl(hoehe)) }
        }
        (pfeil, wort) = ("→", "stabil")
    }

    // MARK: Testwelt

    var umwelt: Umwelt {
        schloss.lock()
        defer { schloss.unlock() }
        let jetzt = jetzt()
        var umwelt = Umwelt()
        umwelt.fassung = fassung
        umwelt.laeuftAb = Zeitpunkt(datum: jetzt, zone: .current)?.tag.verschoben(umTage: 80)
        umwelt.sensorVerbunden = verbunden
        umwelt.sucheSeit = sucheSeit
        umwelt.kurve = kurve.filter { $0.zeit.datum > jetzt - 6 * 3600 }
        umwelt.zuckerwerte = kurve.count
        if let letzter = kurve.last {
            let alter = jetzt.timeIntervalSince(letzter.zeit.datum)
            umwelt.zucker = alter < 900 && alter > -60 ? .frisch(letzter, pfeil: pfeil, wort: wort) : .alt(letzter: letzter)
        }
        return umwelt
    }

    func melde(_ zeile: String) {
        schloss.lock()
        gemeldet.append(zeile)
        schloss.unlock()
        #if canImport(Darwin)
        NSLog("Startprotokoll: %@", zeile)
        #endif
    }

    private var alleWerte: [Messwert] {
        schloss.lock()
        defer { schloss.unlock() }
        return kurve
    }

    var zeilen: [String] {
        schloss.lock()
        defer { schloss.unlock() }
        return gemeldet
    }

    @MainActor
    func erfuelle(_ wunsch: Wunsch) {
        guard wunsch == .einrichtungFertig || wunsch == .sensorSuchen else {
            return
        }
        schloss.lock()
        sucheSeit = jetzt()
        let erst = !verbunden
        schloss.unlock()
        beiZucker?()
        DispatchQueue.main.asyncAfter(deadline: .now() + sucht) { [weak self] in
            MainActor.assumeIsolated {
                self?.gib(.zahl(122), pfeil: "→")
                self?.beiEreignis?(.sensorVerbunden(erst: erst))
            }
        }
    }

    @MainActor
    func wennZuckerBereit(_ tu: @escaping @MainActor () -> Void) {
        tu()
    }

    // MARK: Gespielter Zucker

    private static let woerter = [
        "⇈": "steigt sehr schnell", "↑": "steigt schnell", "↗": "steigt", "→": "stabil", "↘": "sinkt", "↓": "sinkt schnell",
        "⇊": "sinkt sehr schnell",
    ]

    /// Ein neuer Wert, gemessen vor `alt` Sekunden.
    @MainActor
    func gib(_ art: Messwert.Art, pfeil: String?, alt: Double = 0) {
        schloss.lock()
        if let zeit = Zeitpunkt(datum: jetzt() - alt, zone: .current) {
            if kurve.isEmpty {
                fuelle()
            }
            kurve.append(Messwert(zeit: zeit, art: art))
            self.pfeil = pfeil
            wort = pfeil.flatMap { Self.woerter[$0] }
            verbunden = true
        }
        schloss.unlock()
        beiZucker?()
    }

    /// Als waere seit so vielen Sekunden nichts mehr gekommen.
    @MainActor
    func altere(um sekunden: Double) {
        schloss.lock()
        kurve = kurve.compactMap { wert in
            Zeitpunkt(datum: wert.zeit.datum - sekunden, zone: .current).map { Messwert(zeit: $0, art: wert.art) }
        }
        schloss.unlock()
        beiZucker?()
    }
}

// MARK: Fuer die Datendatei (T26)

extension GespielteWelt: Dateiquelle {
    func sensorwerte(ab beginn: Date, _ fertig: @escaping @Sendable ([Sensorwert]?) -> Void) {
        let werte = alleWerte.filter { $0.zeit.datum >= beginn }.map { wert -> Sensorwert in
            switch wert.art {
            case .zahl(let zahl): return Sensorwert(zeit: wert.zeit.datum, art: .zahl(zahl))
            case .tief: return Sensorwert(zeit: wert.zeit.datum, art: .tief)
            case .hoch: return Sensorwert(zeit: wert.zeit.datum, art: .hoch)
            }
        }
        // Loops Speicher antwortet auch nie sofort und nie auf dem Hauptthread.
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) {
            fertig(werte)
        }
    }

    func startzeilen() -> [String] {
        zeilen
    }
}
