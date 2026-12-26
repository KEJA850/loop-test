import Foundation

/// Gehoert der Auftrag in die Einrichtung oder danach?
public enum Phase: Sendable {
    case einrichtung
    case bereit
}

/// Was nach der Buchung zu tun ist, erst nach der Antwort (bruecke.md 3.2 Nr. 10).
public enum Nachher: Equatable, Sendable {
    case nichts
    /// Loops Speicher an das Protokoll angleichen (T13).
    case abgleich
    /// Hat sich wirklich ein Wert geaendert: zuerst alle geltenden an Loop, dann abgleichen.
    case werte
}

/// Was ein Auftrag tut. Fuer jeden Auftrag aus `bau/bruecke.md` gibt es einen Typ.
///
/// Neuen Auftrag dazugeben: einen Typ schreiben, dessen Felder dem `inhalt` entsprechen, und ihn in
/// `Handlungen.alle` eintragen. Ein Feld, das leer sein darf, bekommt `@OderNull`. Fremde Felder, Nummer,
/// veralteter Stand, Schreiben und Waechter sind dann schon geregelt.
public protocol Handlung: Codable, Sendable {
    /// Der Name in der Bruecke, zum Beispiel `eintrag_loeschen`.
    static var name: String { get }

    static var phase: Phase { get }

    static var nachher: Nachher { get }

    /// Rechnet den neuen Stand aus. Nur aus `p` und `lage`, ohne Uhr, Platte oder Zufall.
    /// Gibt die Kennung zurueck, um die es ging.
    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID?
}

extension Handlung {
    public static var nachher: Nachher {
        .nichts
    }
}

/// Welche Auftraege der Kern kennt.
public struct Handlungen: Sendable {
    private let arten: [String: any Handlung.Type]

    public init(_ arten: [any Handlung.Type]) {
        self.arten = Dictionary(arten.map { ($0.name, $0) }, uniquingKeysWith: { erste, _ in erste })
    }

    /// Alles, was ins Protokoll bucht (bruecke.md 3.4).
    public static let alle = Handlungen([
        BesondererTagSetzen.self,
        Bewerten.self,
        EinrichtungFertig.self,
        EinrichtungSetzen.self,
        EintragAbbrechen.self,
        EintragAendern.self,
        EintragAnlegen.self,
        EintragLoeschen.self,
        FingertestAnlegen.self,
        FingertestLoeschen.self,
        HinweisWeg.self,
        InsulinSetzen.self,
        KevinBestaetigt.self,
        NotizAendern.self,
        NotizAnlegen.self,
        NotizLoeschen.self,
        PumpeAnlegen.self,
        PumpeBeenden.self,
        PumpeLoeschen.self,
        PumpenuhrSetzen.self,
        WertSetzen.self,
    ])

    func art(_ name: String) -> (any Handlung.Type)? {
        arten[name]
    }
}
