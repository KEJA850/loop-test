import Foundation

extension Wertname {
    /// Alle sieben, in der Reihenfolge der Einrichtung.
    static let alle: [Wertname] = [
        .basalrate, .kohlenhydrate, .korrekturfaktor, .korrekturbereich, .sicherheitsgrenze, .maximalerBolus, .maximaleBasalrate,
    ]
}

extension Einrichtung {
    /// Das Erste, was noch fehlt. `nil`: alles beantwortet.
    var fehlt: String? {
        if insulin == nil {
            return "Insulin"
        }
        if let wert = Wertname.alle.first(where: { name in !werte.contains { $0.name == name } }) {
            return wert.rawValue
        }
        return pumpenuhr == nil ? "Uhr an der Pumpe" : nil
    }
}

/// Eine Antwort in der Einrichtung. Genau eines der Felder ist da.
struct EinrichtungSetzen: Handlung {
    static let name = "einrichtung_setzen"
    static let phase = Phase.einrichtung

    /// Hier verbindet sie den Sensor. Davor muss alles beantwortet sein.
    private static let letzterSchritt = 4

    let schritt: Int?
    /// `null`: Meins steht nicht dabei.
    @WennDa var insulin: Insulinname??
    let wert: Einrichtung.Wert?
    /// Uhr der Pumpe minus Weltzeit, in Minuten.
    let pumpenuhr: Int?

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        guard var einrichtung = p.einrichtung else {
            throw Ablehnung(.falschePhase, "fertig")
        }
        if let schritt {
            if schritt == Self.letzterSchritt, let fehlt = einrichtung.fehlt {
                throw Ablehnung(.unvollstaendig, fehlt)
            }
            einrichtung.schritt = schritt
        }
        if let insulin {
            einrichtung.insulin = insulin
        }
        if let wert {
            try wert.zeilen.pruefe(wert.name)
            einrichtung.werte = einrichtung.werte.filter { $0.name != wert.name } + [wert]
        }
        if let pumpenuhr {
            guard abs(pumpenuhr - lage.iphoneAbstand) <= PumpenuhrSetzen.weiteste else {
                throw Ablehnung(.grenze, "pumpenuhr")
            }
            einrichtung.pumpenuhr = Einrichtung.Uhr(abstand: pumpenuhr, um: lage.jetzt)
        }
        p.einrichtung = einrichtung
        return nil
    }
}

/// Jetzt beginnt der Test. Alles aus der Einrichtung wird der erste Stand.
struct EinrichtungFertig: Handlung {
    static let name = "einrichtung_fertig"
    static let phase = Phase.einrichtung
    static let nachher = Nachher.werte

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        guard let einrichtung = p.einrichtung else {
            throw Ablehnung(.falschePhase, "fertig")
        }
        guard einrichtung.fehlt == nil, let insulin = einrichtung.insulin, let uhr = einrichtung.pumpenuhr else {
            throw Ablehnung(.unvollstaendig, einrichtung.fehlt)
        }
        let jetzt = lage.jetzt
        p.testBeginn = jetzt
        p.werte = Wertname.alle.compactMap { name in
            einrichtung.werte.first { $0.name == name }.map {
                Wertstand(name: name, ab: jetzt, eingabe: jetzt, zeilen: $0.zeilen, nur: false)
            }
        }
        p.insulin = [Insulinstand(name: insulin, ab: jetzt, eingabe: jetzt, nur: false)]
        p.pumpenuhr = [Pumpenuhrstand(abstand: uhr.abstand, ab: jetzt, eingabe: jetzt, nur: false)]
        // Wann sie es gesagt hat, nicht wann sie fertig wurde. Sprang das iPhone dazwischen, steht der Hinweis gleich da.
        p.merker.uhrAntwort = Merker.UhrAntwort(
            um: uhr.um,
            iphoneAbstand: uhr.um.abstandInMinuten,
            vomHinweis: false,
            nachgefragt: false
        )
        p.einrichtung = nil
        return nil
    }
}
