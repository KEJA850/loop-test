import Foundation

// Was der Kern von aussen braucht. Am iPhone fuellt es die Huelle aus, im Test ist alles gespielt.

/// Lagen, die nur die Huelle kennt. Die uebrigen rechnet der Kern selbst.
public enum Huellenlage: String, Sendable, CaseIterable {
    case bluetoothAus = "bluetooth_aus"
    case bluetoothVerboten = "bluetooth_verboten"
    case laeuftBaldAb = "laeuft_bald_ab"
    case zuckerSteigt = "zucker_steigt"
    case senden
    case update
    case mitteilungenAus = "mitteilungen_aus"
}

/// Worum der Kern die Huelle bittet, immer erst nach der Antwort an die Seite.
/// Sonst faellt die Antwort in den Hintergrund, weil iOS schon etwas anderes zeigt.
public enum Wunsch: Equatable, Sendable {
    /// Die Einrichtung ist fertig: Fragen von iOS (T20), dann den Sensor suchen (T21).
    case einrichtungFertig
    case sensorSuchen
    /// Beide Dateien mit `Kern.teildateien` bauen und das Menue oeffnen (T26). `ausEnde`: Es kommt aus „Test beenden“
    /// und gehoert so auch in `Ereignis.Teilen.gesendet`.
    case datenTeilen(ausEnde: Bool)
    /// Nichts ist lesbar: die Protokolldateien so teilen, wie sie sind.
    case rohdateienTeilen(dateien: [String])
    case teilenAbbrechen
    case einstellungenOeffnen
    case fotoWaehlen
    /// Beim App-Start: Alle Bilddateien ausser dieser sind uebrig geblieben und koennen weg.
    case bilderAufraeumen(behalte: UUID?)
    /// Dieses Bild braucht niemand mehr. Es steht schon nicht mehr in `eigenes.json`.
    case bildLoeschen(UUID)
    /// Die Live-Anzeige soll nachsehen, was jetzt gilt (T24).
    case aussehenGeaendert
    /// „Verstanden“ unter „Zucker steigt“. Das merkt sich die Huelle (T23).
    case zuckerHinweisWeg
    /// Die Seite hat gezeichnet, oder sie konnte es nicht (bruecke.md 7).
    case gezeichnet(laufend: Int, ok: Bool, zeichen: Int)
}

public protocol Huelle: AnyObject, Sendable {
    /// Alles, was gerade von Sensor und iOS bekannt ist. Wird fuer jeden Stand neu gefragt.
    var umwelt: Umwelt { get }

    /// Der ganze Stand als JSON, fuer die eine Funktion der Seite. Ist die App im Hintergrund, wirft sie ihn weg.
    func anSeite(_ text: String)

    /// Eine Zeile fuers Startprotokoll, ohne Werte darin.
    func melde(_ zeile: String)

    func erfuelle(_ wunsch: Wunsch)
}

/// Was „Wirkt noch“ zeigt, frisch bei Loop gelesen.
public struct Wirkung: Equatable, Sendable {
    /// Wann die Huelle gelesen hat.
    public var um: Date
    public var insulin: Double
    public var essen: Double
    /// Je 25 Werte im Abstand von 15 Minuten.
    public var insulinKurve: [Double]
    public var essenKurve: [Double]

    public init(um: Date, insulin: Double, essen: Double, insulinKurve: [Double], essenKurve: [Double]) {
        self.um = um
        self.insulin = insulin
        self.essen = essen
        self.insulinKurve = insulinKurve
        self.essenKurve = essenKurve
    }

    /// Hoechstens 2 Minuten alt. Mehr als eine Minute in der Zukunft hat jemand die Uhr verstellt.
    func istFrisch(_ jetzt: Date) -> Bool {
        let alter = Int((jetzt.timeIntervalSince(um) * 1000).rounded())
        return (-60_000...120_000).contains(alter)
    }

    /// Eine kaputte Zahl machte den ganzen Stand unbrauchbar. Dann lieber „–“.
    var istBrauchbar: Bool {
        let alle = [insulin, essen] + insulinKurve + essenKurve
        return alle.allSatisfy(\.isFinite) && insulinKurve.count == 25 && essenKurve.count == 25 && (0...2000).contains(essen)
    }
}

/// Was Loop fuer einen Vorschlag braucht (T16).
public struct Rechenauftrag: Equatable, Sendable {
    public let id: UUID
    /// Kommt mit dem Ergebnis zurueck. Eine alte Nummer verwirft der Kern.
    public let nummer: Int
    /// Zuerst abgleichen. Die eigene Dosis und ihr Essen fehlen darin noch.
    public let soll: Loopsoll
    /// Das Essen zu dieser Dosis, `nil` bei einer Korrektur.
    public let essen: Loopessen?
    /// Zaehlt nur, wenn der Sensorwert aelter als 15 Minuten ist.
    public let fingertest: Fingertest?
}

/// Loops Antwort. Dieselben Felder wie `intern.zahl_eintragen` im Schema.
public enum Rechenergebnis: Equatable, Sendable {
    public struct Zahl: Codable, Equatable, Sendable {
        /// Ungerundet, mit allen Stellen.
        public var ieGenau: Double
        public var begrenzt: Bool
        @OderNull public var nullGrund: NullGrund?
        /// Genau die Zeit, mit der Loop gerechnet hat.
        public var berechnet: Zeitpunkt
        public var zucker: Int
        @OderNull public var zuckerZeit: Zeitpunkt?
        public var insulinAktiv: Double
        public var essenAktiv: Double
        @OderNull public var fingertestId: UUID?

        public init(
            ieGenau: Double, begrenzt: Bool, nullGrund: NullGrund?, berechnet: Zeitpunkt, zucker: Int, zuckerZeit: Zeitpunkt?,
            insulinAktiv: Double, essenAktiv: Double, fingertestId: UUID?
        ) {
            self.ieGenau = ieGenau
            self.begrenzt = begrenzt
            self.nullGrund = nullGrund
            self.berechnet = berechnet
            self.zucker = zucker
            self.zuckerZeit = zuckerZeit
            self.insulinAktiv = insulinAktiv
            self.essenAktiv = essenAktiv
            self.fingertestId = fingertestId
        }
    }

    case zahl(Zahl)
    /// `fehler`: Loops Fehlerart, fuer den Abschnitt „Technik“.
    case keine(grund: OhneVergleich, fehler: String?)
}

/// Loop selbst. Der Kern verlangt immer nur eines zugleich und wartet nie laenger als die Fristen aus bruecke.md 5.
///
/// `fertig` darf von ueberall kommen, auch sofort. Kommt es zu spaet oder zweimal, schadet es nicht.
public protocol Loopanschluss: AnyObject, Sendable {
    /// Alle Werte, die Insulinsorte und die Uhr der Pumpe in einem Zug (T12).
    func setze(_ werte: Loopwerte)

    /// Loops Speicher angleichen, Loop neu rechnen lassen (T15), dann „Wirkt noch“ lesen. `nil`: ging nicht.
    func gleicheAb(_ soll: Loopsoll, fertig: @escaping @Sendable (Wirkung?) -> Void)

    func rechne(_ auftrag: Rechenauftrag, fertig: @escaping @Sendable (Rechenergebnis) -> Void)
}
