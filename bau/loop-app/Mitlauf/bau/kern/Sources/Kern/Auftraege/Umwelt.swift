import Foundation

/// Ein Messwert vom Sensor. Ausserhalb des Messbereichs gibt es keine Zahl.
public struct Messwert: Equatable, Sendable {
    public enum Art: Equatable, Sendable {
        /// mg/dL
        case zahl(Int)
        case tief
        case hoch
    }

    public var zeit: Zeitpunkt
    public var art: Art

    public init(zeit: Zeitpunkt, art: Art) {
        self.zeit = zeit
        self.art = art
    }
}

/// Der Zucker, so wie ihn die Huelle gerade kennt.
public enum Zucker: Equatable, Sendable {
    /// Hoechstens 15 Minuten alt. Pfeil und Wort sind nur die Richtung, zum Beispiel „→“ und „stabil“.
    case frisch(Messwert, pfeil: String?, wort: String?)
    /// Der neue Sensor liefert noch nichts.
    case waermt(letzter: Messwert?)
    /// Kein frischer Wert. `nil`: Loop kennt keinen einzigen.
    case alt(letzter: Messwert?)

    var istFrisch: Bool {
        guard case .frisch = self else {
            return false
        }
        return true
    }

    var letzter: Messwert? {
        switch self {
        case .frisch(let wert, _, _):
            return wert
        case .waermt(let letzter), .alt(let letzter):
            return letzter
        }
    }
}

/// Was der Kern von Sensor, Loop und iOS erfaehrt. Die Huelle fuellt es, der Kern fragt nie selbst.
public struct Umwelt: Sendable {
    public var zucker = Zucker.alt(letzter: nil)
    /// Wurde in diesem Test je ein Sensor gefunden? Bleibt wahr, auch wenn gerade keine Werte kommen.
    public var sensorVerbunden = false
    /// Beginn der letzten Suche nach einem Sensor. Ueberlebt den App-Start.
    public var sucheSeit: Date?
    /// Wann ein Sensor, der noch aufwaermt, seinen ersten Wert liefert.
    public var ersterWertGegen: Date?
    /// Die letzten 6 Stunden, der aelteste zuerst.
    public var kurve: [Messwert] = []
    /// Die Uhr des iPhones steht falsch (T23).
    public var uhrFalsch = false
    public var lagen: Set<Huellenlage> = []
    /// Wie viele Sensorwerte Loop aus dem Test hat.
    public var zuckerwerte = 0
    public var fassung = "Testfassung"
    /// Bis wann die App von TestFlight laeuft.
    public var laeuftAb: Tag?
    /// Gibt es zu dieser Kennung eine Bilddatei? Fehlt sie, zeigt die Seite kein Foto.
    public var bildDa: @Sendable (UUID) -> Bool = { _ in true }
    /// Wie Loops Schalter fuer die Live-Anzeige steht. Zaehlt nur, wenn `eigenes.json` nicht lesbar ist (T13).
    public var liveAnzeige = true
    /// Der letzte Messwert hoechstens 15 Minuten vor dieser Zeit. Fuer Notizen, die zurueckdatiert sind.
    public var zuckerUm: @Sendable (Zeitpunkt) -> Messwert? = { _ in nil }
    /// Eintraege, fuer die gerade eine Rechnung laeuft oder wartet. Setzt nur der Kern.
    var rechnungen: Set<UUID> = []

    public init() {}

    /// Was an einer Notiz als Zucker steht (T26), zum Beispiel „62, tief, sinkt“.
    func zuckertext(um zeit: Zeitpunkt, jetzt: Zeitpunkt) -> String {
        let keiner = "kein Wert"
        guard zeit.istInDerselbenMinute(wie: jetzt) else {
            return zuckerUm(zeit).map { Self.text($0.art) + " um diese Zeit" } ?? keiner
        }
        guard case .frisch(let wert, _, let wort) = zucker else {
            return keiner
        }
        guard case .zahl(let zahl) = wert.art else {
            return Self.text(wert.art)
        }
        // Dieselben Grenzen wie die grosse Zahl auf „Heute“.
        let lage = zahl < 70 ? "tief" : zahl > 180 ? "hoch" : ""
        return [String(zahl), lage, wort ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private static func text(_ art: Messwert.Art) -> String {
        switch art {
        case .zahl(let zahl): return String(zahl)
        case .tief: return "TIEF"
        case .hoch: return "HOCH"
        }
    }
}
