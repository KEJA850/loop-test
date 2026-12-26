import Foundation

/// Mengen in IE sind Vielfache von 0,05. Kleinere Unterschiede kommen nur vom Rechnen mit Kommazahlen.
enum Menge {
    private static let genau = 1e-9

    static func istMehr(_ links: Double, als rechts: Double) -> Bool {
        links > rechts + genau
    }

    static func istGleich(_ links: Double, _ rechts: Double) -> Bool {
        abs(links - rechts) < genau
    }

    /// Auf zwei Stellen, wie es in der Datei steht.
    static func gerundet(_ zahl: Double) -> Double {
        ((zahl + genau) * 100).rounded() / 100
    }
}

/// Was die Seite zu einem verzoegerten Bolus schickt.
struct NeuVerzoegert: Codable, Equatable, Sendable {
    let spaeter: Double
    let dauerH: Double

    var eingetragen: Verzoegert {
        Verzoegert(spaeter: spaeter, dauerH: dauerH, abgebrochen: nil, geplant: nil)
    }
}

/// Wie viele alte Staende der Eintrag hatte, als sie das Blatt oeffnete.
struct BeimOeffnen: Codable, Equatable, Sendable {
    let alteStaende: Int
}

extension Lage {
    /// Wie `abgeleitet`, nur mit Ablehnung statt `nil`. Das kommt erst nach dem Jahr 2099 vor.
    func zeit(_ zeit: Zeitpunkt, plus dauer: Dauer, feld: String) throws(Ablehnung) -> Zeitpunkt {
        guard let neu = abgeleitet(von: zeit, plus: dauer) else {
            throw Ablehnung(.grenze, feld)
        }
        return neu
    }
}

extension Protokoll {
    /// Sucht einen Eintrag, der noch gilt.
    func eintrag(_ id: UUID) throws(Ablehnung) -> Eintrag {
        guard let eintrag = eintraege.first(where: { $0.jetzt.id == id && $0.jetzt.geloescht == nil }) else {
            throw Ablehnung(.gibtEsNicht, "id")
        }
        return eintrag
    }

    mutating func ersetze(_ eintrag: Eintrag) {
        eintraege = eintraege.map { $0.jetzt.id == eintrag.jetzt.id ? eintrag : $0 }
    }
}

struct EintragAnlegen: Handlung {
    static let name = "eintrag_anlegen"
    static let phase = Phase.bereit
    static let nachher = Nachher.abgleich

    let id: UUID
    let art: Eintragsart
    let zeit: Zeitpunkt
    @OderNull var gramm: Int?
    @OderNull var tempo: Tempo?
    @OderNull var essenAbstand: Int?
    let gegenUnterzucker: Bool
    @OderNull var dosis: Double?
    @OderNull var womit: Womit?
    @OderNull var verzoegert: NeuVerzoegert?

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        try p.pruefeNeueKennung(id)
        let zeit = try lage.geprueft(zeit, feld: "zeit", nichtVor: lage.aeltesterEintrag)
        if let verzoegert {
            guard womit != .pen else {
                throw Ablehnung(.passtNicht, "womit")
            }
            guard !Menge.istMehr(verzoegert.spaeter, als: dosis ?? 0) else {
                throw Ablehnung(.grenze, "verzoegert.spaeter")
            }
        }
        let essen = gramm == nil ? nil : try lage.zeit(zeit, plus: .minuten(essenAbstand ?? 0), feld: "essen_abstand")
        var neu = Eintragsstand(
            id: id,
            art: art,
            zeit: zeit,
            eingabe: lage.jetzt,
            gramm: gramm,
            essenZeit: essen,
            tempo: tempo,
            gegenUnterzucker: gegenUnterzucker,
            dosis: dosis,
            womit: womit,
            verzoegert: verzoegert?.eingetragen,
            vergleich: nil,
            loop: nil,
            ohneVergleich: nil,
            loopFehler: nil,
            bewertungen: [],
            geloescht: nil
        )
        if dosis != nil {
            let grund = Vergleichsregeln.grundOhne(neu, in: p, lage: lage)
            neu.vergleich = grund == nil ? .rechnet : .keiner
            // Solange Loop rechnet, steht `unklar` da. Endet die App jetzt, stimmt es also trotzdem.
            neu.ohneVergleich = grund ?? .unklar
        }
        p.eintraege.append(Eintrag(jetzt: neu, frueher: []))
        return id
    }
}

struct EintragAendern: Handlung {
    static let name = "eintrag_aendern"
    static let phase = Phase.bereit
    static let nachher = Nachher.abgleich

    /// Nur die geaenderten Felder.
    struct Neu: Codable, Equatable, Sendable {
        let art: Eintragsart?
        let zeit: Zeitpunkt?
        let gramm: Int?
        let tempo: Tempo?
        let essenAbstand: Int?
        let gegenUnterzucker: Bool?
        let dosis: Double?
        /// `null`: nicht mehr verzoegert.
        @WennDa var verzoegert: NeuVerzoegert??
    }

    struct Angekuendigt: Codable, Equatable, Sendable {
        let vergleichWeg: Bool
    }

    /// Eine Uhrzeit laesst sich hoechstens so viele Minuten vor die alte stellen, auch wenn das laenger als 36 Stunden her ist.
    private static let zurueck = 360

    let id: UUID
    let beimOeffnen: BeimOeffnen
    let neu: Neu
    let angekuendigt: Angekuendigt

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        var eintrag = try p.eintrag(id)
        guard eintrag.frueher.count == beimOeffnen.alteStaende else {
            throw Ablehnung(.passtNicht, "beim_oeffnen")
        }
        let alt = eintrag.jetzt
        var stand = alt
        try pruefeFelder(alt)
        stand.art = neu.art ?? alt.art
        stand.zeit = try neueZeit(alt, lage)
        stand.gramm = neu.gramm ?? alt.gramm
        stand.tempo = neu.tempo ?? alt.tempo
        stand.gegenUnterzucker = neu.gegenUnterzucker ?? alt.gegenUnterzucker
        stand.dosis = neu.dosis ?? alt.dosis
        try setzeEssenUndDosis(&stand, alt, lage)
        try pruefeAbbruch(&stand)
        guard stand != alt else {
            return id
        }
        let weg = Vergleichsregeln.passtNichtMehr(eintrag, stand)
        guard weg == angekuendigt.vergleichWeg else {
            throw Ablehnung(.ankuendigung, "vergleich_weg")
        }
        setzeVergleich(&stand, weg: weg, lage)
        eintrag.ersetze(durch: stand, um: lage.jetzt)
        p.ersetze(eintrag)
        return id
    }

    /// Welche Felder es bei dieser Art gibt. Nach einem Abbruch stehen Menge und Dauer fest.
    private func pruefeFelder(_ alt: Eintragsstand) throws(Ablehnung) {
        if neu.art != nil, alt.art != .mahlzeit {
            throw Ablehnung(.passtNicht, "neu.art")
        }
        let art = neu.art ?? alt.art
        let abgebrochen = alt.verzoegert?.abgebrochen != nil
        let dosisFest = art == .nurEssen || abgebrochen
        let felder: [(String, da: Bool, geht: Bool)] = [
            ("gramm", neu.gramm != nil, art != .korrektur),
            ("tempo", neu.tempo != nil, art != .korrektur),
            ("essen_abstand", neu.essenAbstand != nil, art == .mahlzeit),
            ("gegen_unterzucker", neu.gegenUnterzucker != nil, art == .nurEssen),
            ("dosis", neu.dosis != nil, !dosisFest),
            ("verzoegert", neu.verzoegert != nil, !dosisFest),
        ]
        if let falsch = felder.first(where: { $0.da && !$0.geht }) {
            throw Ablehnung(.passtNicht, "neu." + falsch.0)
        }
        // Auf dem Bildschirm steht dann die Uhrzeit des Essens und nicht mehr die der Dosis.
        if art == .nurEssen, alt.art == .mahlzeit, alt.essenAbstand != 0, neu.zeit == nil {
            throw Ablehnung(.feld, "neu.zeit")
        }
    }

    private func neueZeit(_ alt: Eintragsstand, _ lage: Lage) throws(Ablehnung) -> Zeitpunkt {
        guard let gewaehlt = neu.zeit else {
            return alt.zeit
        }
        let feld = "neu.zeit"
        let zeit = try lage.geprueft(gewaehlt, feld: feld, nichtVor: nil)
        // Es reicht eine der zwei Grenzen: 36 Stunden zurueck oder 6 Stunden vor der alten Uhrzeit.
        let zuAlt = lage.aeltesterEintrag.map { zeit.istVor($0) } ?? false
        guard !zuAlt || zeit.ganzeMinuten(bis: alt.zeit) <= Self.zurueck else {
            throw Ablehnung(.zuAlt, feld)
        }
        return zeit
    }

    /// Was es bei der neuen Art nicht gibt, faellt weg. Alles Uebrige haengt an der Uhrzeit.
    private func setzeEssenUndDosis(_ stand: inout Eintragsstand, _ alt: Eintragsstand, _ lage: Lage) throws(Ablehnung) {
        switch stand.art {
        case .nurEssen:
            stand.dosis = nil
            stand.womit = nil
            stand.verzoegert = nil
            stand.essenZeit = stand.zeit
            return
        case .korrektur:
            stand.gramm = nil
            stand.tempo = nil
            stand.essenZeit = nil
        case .mahlzeit:
            // Sonst bleibt die Zeit des Essens, wie sie war, auch auf Reisen.
            if neu.zeit != nil || neu.essenAbstand != nil {
                let abstand = neu.essenAbstand ?? alt.essenAbstand ?? 0
                stand.essenZeit = try lage.zeit(stand.zeit, plus: .minuten(abstand), feld: "neu.essen_abstand")
            }
        }
        if let gewaehlt = neu.verzoegert {
            guard gewaehlt == nil || alt.womit != .pen else {
                throw Ablehnung(.passtNicht, "neu.verzoegert")
            }
            stand.verzoegert = gewaehlt?.eingetragen
        }
        if let verzoegert = stand.verzoegert, Menge.istMehr(verzoegert.spaeter, als: stand.dosis ?? 0) {
            throw Ablehnung(.grenze, "neu.verzoegert.spaeter")
        }
    }

    /// Verschiebt sie den Beginn eines abgebrochenen Bolus, bleibt der Abbruch stehen, und die Dauer ist eine andere.
    private func pruefeAbbruch(_ stand: inout Eintragsstand) throws(Ablehnung) {
        guard var verzoegert = stand.verzoegert, let abgebrochen = verzoegert.abgebrochen else {
            return
        }
        guard !abgebrochen.istVor(stand.zeit), stand.zeit.ganzeMinuten(bis: abgebrochen) <= EintragAbbrechen.laengste else {
            throw Ablehnung(.reihenfolge, "neu.zeit")
        }
        // Immer aus den gespeicherten Zeitpunkten, nie aus der gerundeten Dauer.
        verzoegert.dauerH = Menge.gerundet(stand.zeit.dauer(bis: abgebrochen).inStunden)
        stand.verzoegert = verzoegert
    }

    private func setzeVergleich(_ stand: inout Eintragsstand, weg: Bool, _ lage: Lage) {
        if weg {
            stand.verliereVergleich(stand.verzoegert == nil ? .geaendert : .verz, um: lage.jetzt)
        } else if stand.ohneVergleich == .verz, stand.verzoegert == nil {
            stand.ohneVergleich = .geaendert
        }
        if stand.art == .nurEssen {
            stand.vergleich = nil
            stand.loop = nil
            stand.ohneVergleich = nil
        }
    }
}

/// Ein verzoegerter Bolus war frueher zu Ende als geplant.
struct EintragAbbrechen: Handlung {
    static let name = "eintrag_abbrechen"
    static let phase = Phase.bereit
    static let nachher = Nachher.abgleich

    /// Laenger laeuft kein verzoegerter Bolus, in Minuten.
    static let laengste = 480

    let id: UUID
    let beimOeffnen: BeimOeffnen
    let abgebrochen: Zeitpunkt
    /// Alles zusammen, sofort und verzoegert.
    let menge: Double

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        var eintrag = try p.eintrag(id)
        guard let bisher = eintrag.jetzt.verzoegert, let dosis = eintrag.jetzt.dosis else {
            throw Ablehnung(.passtNicht, "id")
        }
        guard eintrag.frueher.count == beimOeffnen.alteStaende else {
            throw Ablehnung(.passtNicht, "beim_oeffnen")
        }
        // Gerechnet wird immer aus dem, was geplant war, auch beim zweiten Berichtigen.
        let geplant = bisher.geplant ?? Verzoegert.Geplant(dosis: dosis, spaeter: bisher.spaeter, dauerH: bisher.dauerH)
        let beginn = eintrag.jetzt.zeit
        let ende = try zeitpunkt(beginn: beginn, geplant: geplant, lage)
        var stand = eintrag.jetzt
        stand.dosis = menge
        stand.verzoegert = Verzoegert(
            spaeter: max(0, Menge.gerundet(menge - (geplant.dosis - geplant.spaeter))),
            dauerH: Menge.gerundet(beginn.dauer(bis: ende).inStunden),
            abgebrochen: ende,
            geplant: geplant
        )
        eintrag.ersetze(durch: stand, um: lage.jetzt)
        p.ersetze(eintrag)
        return id
    }

    private func zeitpunkt(beginn: Zeitpunkt, geplant: Verzoegert.Geplant, _ lage: Lage) throws(Ablehnung) -> Zeitpunkt {
        let feld = "abgebrochen"
        let dauer = Dauer.minuten(Int((geplant.dauerH * 60).rounded()))
        let geplantesEnde = try lage.zeit(beginn, plus: dauer, feld: feld)
        let gewaehlt = try lage.geprueft(abgebrochen, feld: feld, nichtVor: nil)
        let nachPlan = geplantesEnde.ganzeMinuten(bis: gewaehlt)
        if Menge.istGleich(menge, geplant.dosis), nachPlan >= 0 {
            // Da war alles abgegeben, also zaehlt das geplante Ende. Es kann ein paar Sekunden in der Zukunft liegen.
            return geplantesEnde.istNach(lage.jetzt) ? lage.jetzt : geplantesEnde
        }
        let ende = gewaehlt.nichtVorInDerselbenMinute(beginn)
        guard !ende.istVor(beginn), nachPlan <= 0 else {
            throw Ablehnung(.reihenfolge, feld)
        }
        guard !Menge.istMehr(menge, als: geplant.dosis) else {
            throw Ablehnung(.grenze, "menge")
        }
        guard nachPlan < 0 else {
            throw Ablehnung(.reihenfolge, feld)
        }
        return ende
    }
}

struct Bewerten: Handlung {
    static let name = "bewerten"
    static let phase = Phase.bereit

    let id: UUID
    /// `nil`: zuruecknehmen.
    @OderNull var note: Note?

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        var eintrag = try p.eintrag(id)
        guard eintrag.jetzt.vergleich == .da, let loop = eintrag.jetzt.loop, !loop.begrenzt else {
            throw Ablehnung(.passtNicht, "note")
        }
        // Weniger als nichts kann Loop nicht vorschlagen.
        guard loop.ie > 0 || note != .zuViel else {
            throw Ablehnung(.passtNicht, "note")
        }
        if eintrag.jetzt.bewertungen.last?.note != note {
            eintrag.jetzt.bewertungen.append(Bewertung(zeit: lage.jetzt, note: note))
            p.ersetze(eintrag)
        }
        return id
    }
}
