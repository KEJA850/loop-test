/// Warum ein Auftrag nicht gebucht wurde. Dieselben Woerter wie in `bau/bruecke.md`.
public enum Ablehnungsgrund: String, Codable, Sendable {
    /// „Nicht gespeichert. Bitte nochmal speichern.“
    case speichern
    case veraltet
    case nummerVergeben = "nummer_vergeben"
    case gibtEsSchon = "gibt_es_schon"
    case gibtEsNicht = "gibt_es_nicht"
    case feld
    case grenze
    case zukunft
    case zuAlt = "zu_alt"
    case reihenfolge
    case ueberschneidet
    case passtNicht = "passt_nicht"
    case ankuendigung
    case unvollstaendig
    case nurKern = "nur_kern"
    case unbekannt
    case falschePhase = "falsche_phase"
    case beschaeftigt
}

public struct Ablehnung: Error, Equatable, Sendable {
    public let grund: Ablehnungsgrund
    /// Welches Feld oder was genau, zum Beispiel `inhalt.dosis`.
    public let was: String?

    public init(_ grund: Ablehnungsgrund, _ was: String? = nil) {
        self.grund = grund
        self.was = was
    }
}
