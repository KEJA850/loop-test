import Foundation

/// Was der Kern von aussen weiss, wenn er einen Auftrag prueft. Festgehalten, bevor er anfaengt zu rechnen.
public struct Lage: Sendable {
    public let jetzt: Zeitpunkt
    /// Die Zeitzone, die das iPhone jetzt hat.
    public let zone: TimeZone
    /// Welche es frueher hatte. Kommt aus dem Protokoll, sobald gebucht wird.
    var zeitzonen = Zeitzonenliste()
    /// Die Folge der angefangenen Eingabe in `sicherung.json`.
    var gesicherteFolge = 0
    /// Sensor, Loop und iOS.
    var umwelt = Umwelt()

    public init(jetzt: Zeitpunkt, zone: TimeZone) {
        self.jetzt = jetzt
        self.zone = zone
    }

    /// So weit reicht der Abgleich mit Loop zurueck (T13). Davor nimmt der Kern nichts Neues an.
    var aeltesterEintrag: Zeitpunkt? {
        jetzt.verschoben(um: .stunden(-36), zone: zone)
    }

    /// Richtig ist jeder Abstand, den die jetzige oder eine fruehere Zeitzone des iPhones zu dieser Zeit hatte.
    /// So laesst sich nach einer Landung speichern, was vorher getippt war, und der Kern nimmt immer an, was er
    /// selbst gespeichert hat (bruecke.md 2.1).
    func passtDerAbstand(_ zeit: Zeitpunkt) -> Bool {
        zone(zu: zeit) != nil
    }

    /// Aus welcher Zeitzone der Abstand stammt. Passen mehrere, zaehlt die Reihenfolge von `uhr.zonen`:
    /// zuerst die jetzige, dann die juengste. Die Seite nimmt dieselbe Liste.
    private func zone(zu zeit: Zeitpunkt) -> TimeZone? {
        ([zone] + zeitzonen.alleZonen).first {
            $0.secondsFromGMT(for: zeit.datum) == zeit.abstand.sekunden
        }
    }

    /// Eine Zeit, die aus einer anderen entsteht, zum Beispiel das Essen aus der Dosis. Sie bleibt in deren Zeitzone.
    func abgeleitet(von zeit: Zeitpunkt, plus dauer: Dauer) -> Zeitpunkt? {
        let zone = zone(zu: zeit) ?? TimeZone(secondsFromGMT: zeit.abstand.sekunden)
        return zone.flatMap { zeit.verschoben(um: dauer, zone: $0) }
    }

    /// Prueft eine eingetragene Zeit. Bis zu einer Minute voraus gilt als jetzt.
    func geprueft(_ zeit: Zeitpunkt, feld: String, nichtVor grenze: Zeitpunkt?) throws(Ablehnung) -> Zeitpunkt {
        guard passtDerAbstand(zeit) else {
            throw Ablehnung(.veraltet, "zeitzone")
        }
        if zeit.istNach(jetzt) {
            guard jetzt.dauer(bis: zeit) <= .minuten(1) else {
                throw Ablehnung(.zukunft, feld)
            }
            return jetzt
        }
        if let grenze, zeit.istVor(grenze) {
            throw Ablehnung(.zuAlt, feld)
        }
        return zeit
    }
}

/// Uhr und Zeitzone. Am iPhone die echten, im Test gespielte.
public struct Uhr: Sendable {
    let jetzt: @Sendable () -> Date
    let zone: @Sendable () -> TimeZone
    /// Laeuft gleichmaessig weiter, auch wenn jemand die Uhr verstellt. Nur fuer Fristen.
    let laufzeit: @Sendable () -> Dauer

    public init(
        jetzt: @escaping @Sendable () -> Date, zone: @escaping @Sendable () -> TimeZone,
        laufzeit: @escaping @Sendable () -> Dauer = Uhr.seitDemEinschalten
    ) {
        self.jetzt = jetzt
        self.zone = zone
        self.laufzeit = laufzeit
    }

    public static let iPhone = Uhr(jetzt: { Date() }, zone: { TimeZone.current })

    /// Bei Apple zaehlt diese Uhr auch weiter, waehrend das iPhone schlaeft.
    @Sendable public static func seitDemEinschalten() -> Dauer {
        var zeit = timespec()
        guard clock_gettime(CLOCK_MONOTONIC, &zeit) == 0 else {
            return .null
        }
        return .tausendstel(Int(zeit.tv_sec) * 1000 + Int(zeit.tv_nsec) / 1_000_000)
    }

    /// `nil`, wenn die Uhr ausserhalb von 1970 bis 2099 steht.
    var lage: Lage? {
        let zone = zone()
        return Zeitpunkt(datum: jetzt(), zone: zone).map { Lage(jetzt: $0, zone: zone) }
    }
}
