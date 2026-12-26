/// Abstand der Ortszeit zur Weltzeit. Nur ganze Minuten, hoechstens 18 Stunden.
///
/// Ein eigener Typ, damit er sich nicht mit einer Dauer oder einer Pumpenuhr verwechseln laesst.
public struct Abstand: Hashable, Sendable {
    public let sekunden: Int

    private static let grenze = 18 * 3600

    /// Weltzeit selbst, geschrieben als `+00:00`, nie als `Z`.
    public static let weltzeit = Abstand(gepruefteSekunden: 0)

    private init(gepruefteSekunden: Int) {
        sekunden = gepruefteSekunden
    }

    public init?(sekunden: Int) {
        guard (-Self.grenze...Self.grenze).contains(sekunden) else {
            return nil
        }
        guard sekunden.isMultiple(of: 60) else {
            return nil
        }
        self.sekunden = sekunden
    }

    /// Zum Beispiel `+02:00` oder `-03:30`.
    public var text: String {
        let vorzeichen = sekunden < 0 ? "-" : "+"
        let minuten = Int(sekunden.magnitude) / 60
        return vorzeichen + mitNullen(minuten / 60, stellen: 2) + ":" + mitNullen(minuten % 60, stellen: 2)
    }
}
