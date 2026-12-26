import Foundation

/// Kevin hat die letzte Datei. Prueft hier nur, was fuer jeden Auftrag gilt. Gemerkt wird es in `gesendet.json`,
/// darum aendert sich am Protokoll nichts, und die Nummer bleibt frei.
struct KevinBestaetigt: Handlung {
    static let name = "kevin_bestaetigt"
    static let phase = Phase.bereit

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        nil
    }
}
