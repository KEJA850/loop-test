import Foundation

/// Ab wann am iPhone welche Zeitzone galt.
///
/// Loops Zuckerwerte kennen nur den Moment. Mit dieser Liste bekommt jeder den Abstand, der beim Messen galt.
public struct Zeitzonenliste: Equatable, Sendable {

    public struct Stand: Equatable, Sendable, Codable {
        public let ab: Zeitpunkt
        /// Zum Beispiel `Europe/Zurich`.
        public let zone: String

        /// Kennt dieses iPhone den Namen nicht mehr, bleibt der gespeicherte Abstand.
        var zeitzone: TimeZone? {
            TimeZone(identifier: zone) ?? TimeZone(secondsFromGMT: ab.abstand.sekunden)
        }
    }

    public private(set) var staende: [Stand] = []

    public init() {}

    /// Beim App-Start und bei jeder Aenderung aufrufen. `nil` heisst: nichts Neues, nichts schreiben.
    public func ergaenzt(zone: TimeZone, jetzt: Date) -> Zeitzonenliste? {
        guard zone.identifier != staende.last?.zone else {
            return nil
        }
        guard let ab = Zeitpunkt(datum: jetzt, zone: zone) else {
            return nil
        }
        var neu = self
        neu.staende.append(Stand(ab: ab, zone: zone.identifier))
        return neu
    }

    /// Es zaehlt der zuletzt eingetragene, der da schon galt. Vor dem ersten gilt der erste.
    public func stand(zu datum: Date) -> Stand? {
        staende.last { $0.ab.datum <= datum } ?? staende.first
    }

    /// Die Zeitzone, die das iPhone damals hatte. Ohne Liste kommt `nil`, geraten wird nichts.
    public func zone(zu datum: Date) -> TimeZone? {
        stand(zu: datum)?.zeitzone
    }

    /// Alle, die es je hatte, die juengste zuerst.
    public var alleZonen: [TimeZone] {
        staende.reversed().compactMap(\.zeitzone)
    }

    /// Der Moment mit dem Abstand, der damals am iPhone galt.
    public func zeitpunkt(fuer datum: Date) -> Zeitpunkt? {
        zone(zu: datum).flatMap { Zeitpunkt(datum: datum, zone: $0) }
    }
}

extension Zeitzonenliste: Codable {
    public init(from decoder: Decoder) throws {
        staende = try decoder.singleValueContainer().decode([Stand].self)
    }

    public func encode(to encoder: Encoder) throws {
        var behaelter = encoder.singleValueContainer()
        try behaelter.encode(staende)
    }
}
