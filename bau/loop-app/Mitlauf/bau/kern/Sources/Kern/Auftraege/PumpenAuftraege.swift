import Foundation

/// Setzt `geloescht`, falls es noch nicht steht. Schon geloescht ist kein Fehler, nur unbekannt.
protocol Loeschbar {
    var kennung: UUID { get }
    var geloescht: Zeitpunkt? { get set }
}

extension Pumpenaenderung: Loeschbar {
    var kennung: UUID {
        id
    }
}

extension Fingertest: Loeschbar {
    var kennung: UUID {
        id
    }
}

extension Notiz: Loeschbar {
    var kennung: UUID {
        id
    }
}

extension Umstand: Loeschbar {
    var kennung: UUID {
        id
    }
}

extension Array where Element: Loeschbar {
    mutating func loesche(_ id: UUID, um jetzt: Zeitpunkt) throws(Ablehnung) {
        guard contains(where: { $0.kennung == id }) else {
            throw Ablehnung(.gibtEsNicht, "id")
        }
        self = map { zeile in
            var zeile = zeile
            if zeile.kennung == id, zeile.geloescht == nil {
                zeile.geloescht = jetzt
            }
            return zeile
        }
    }
}

struct PumpeAnlegen: Handlung {
    static let name = "pumpe_anlegen"
    static let phase = Phase.bereit
    static let nachher = Nachher.abgleich

    /// Bis 4 Minuten ist es dasselbe Ereignis (`FAST`). Der Kern lehnt erst ab 5 ab, die Seite schon davor:
    /// Sonst sagt bei Sekunden die eine ja und der andere nein.
    private static let ueberschneidung = Dauer.minuten(5)

    let id: UUID
    let art: Pumpenart
    let beginn: Zeitpunkt
    @OderNull var dauerH: Double?
    @OderNull var rate: Double?
    @OderNull var prozent: Int?

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        try p.pruefeNeueKennung(id)
        guard art == .pausiert || (rate == nil) != (prozent == nil) else {
            throw Ablehnung(.feld, "rate")
        }
        let gewaehlt = try lage.geprueft(beginn, feld: "beginn", nichtVor: lage.aeltesterEintrag)
        // Zuerst angleichen: In derselben Minute wie eine andere nimmt er deren Sekunden, dann loest sie die sofort ab.
        let beginn = p.umstellungen.map(\.beginn).first { gewaehlt.nichtVorInDerselbenMinute($0) != gewaehlt } ?? gewaehlt
        var geplant: Zeitpunkt?
        if let dauerH {
            geplant = try lage.zeit(beginn, plus: .minuten(Int((dauerH * 60).rounded())), feld: "dauer_h")
        }
        try pruefeUeberschneiden(p, von: beginn, bis: geplant, lage)
        p.pumpe.append(Pumpenaenderung(
            id: id,
            art: art,
            beginn: beginn,
            ende: geplant,
            endeEingabe: nil,
            geplant: geplant,
            rate: rate,
            prozent: prozent,
            eingabe: lage.jetzt,
            geloescht: nil
        ))
        return id
    }

    private func pruefeUeberschneiden(_ p: Protokoll, von: Zeitpunkt, bis: Zeitpunkt?, _ lage: Lage) throws(Ablehnung) {
        let abgeloest = p.loestAb(um: von, jetzt: lage.jetzt)
        for andere in p.umstellungen where andere.id != abgeloest?.id {
            let zusammen: Dauer?
            if andere.beginn.istNach(von) {
                zusammen = bis.map { andere.beginn.dauer(bis: $0) }
            } else {
                zusammen = p.ende(von: andere).map { von.dauer(bis: $0) }
            }
            // Ohne Ende auf einer Seite ueberschneidet es sich beliebig lang.
            if zusammen.map({ $0 > Self.ueberschneidung }) ?? true {
                throw Ablehnung(.ueberschneidet, andere.id.uuidString)
            }
        }
    }
}

/// „Läuft wieder“ und „Vorzeitig beendet“.
struct PumpeBeenden: Handlung {
    static let name = "pumpe_beenden"
    static let phase = Phase.bereit
    static let nachher = Nachher.abgleich

    /// So viele ganze Minuten darf eine andere sie gekuerzt haben, dann gibt es den Knopf noch.
    private static let fast = 4

    let id: UUID
    let ende: Zeitpunkt

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        guard let umstellung = p.pumpe.first(where: { $0.id == id && $0.geloescht == nil }) else {
            throw Ablehnung(.gibtEsNicht, "id")
        }
        let bisher = p.ende(von: umstellung)
        guard Self.istBeendbar(umstellung, bisher) else {
            throw Ablehnung(.passtNicht, "id")
        }
        let gewaehlt = try lage.geprueft(ende, feld: "ende", nichtVor: nil)
        let ende = gewaehlt.nichtVorInDerselbenMinute(umstellung.beginn)
        let istFrueher = bisher.map { ende.ganzeMinuten(bis: $0) > 0 } ?? true
        guard !ende.istVor(umstellung.beginn), istFrueher else {
            throw Ablehnung(.reihenfolge, "ende")
        }
        p.pumpe = p.pumpe.map { zeile in
            var zeile = zeile
            if zeile.id == id {
                zeile.ende = ende
                zeile.endeEingabe = lage.jetzt
            }
            return zeile
        }
        return id
    }

    private static func istBeendbar(_ umstellung: Pumpenaenderung, _ bisher: Zeitpunkt?) -> Bool {
        guard umstellung.art != .pausiert else {
            return bisher == nil
        }
        guard umstellung.endeEingabe == nil, let geplant = umstellung.ende, let bisher else {
            return false
        }
        return bisher.ganzeMinuten(bis: geplant) <= fast
    }
}

/// Danach gilt fuer die Umstellung davor wieder ihr eigenes Ende. Das rechnet `ende(von:)` jedes Mal neu aus.
struct PumpeLoeschen: Handlung {
    static let name = "pumpe_loeschen"
    static let phase = Phase.bereit
    static let nachher = Nachher.abgleich

    let id: UUID

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        try p.pumpe.loesche(id, um: lage.jetzt)
        return id
    }
}

struct FingertestLoeschen: Handlung {
    static let name = "fingertest_loeschen"
    static let phase = Phase.bereit

    struct Angekuendigt: Codable, Equatable, Sendable {
        /// Diese Eintraege verlieren ihren Vergleich, so stand es in der Rueckfrage.
        let vergleichWeg: [UUID]
    }

    let id: UUID
    let angekuendigt: Angekuendigt

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        try p.fingertests.loesche(id, um: lage.jetzt)
        let betroffen = p.eintraege.filter { eintrag in
            eintrag.jetzt.geloescht == nil && eintrag.jetzt.vergleich == .da && eintrag.jetzt.loop?.fingertestId == id
        }
        guard betroffen.map(\.jetzt.id.uuidString).sorted() == angekuendigt.vergleichWeg.map(\.uuidString).sorted() else {
            throw Ablehnung(.ankuendigung, "vergleich_weg")
        }
        for var eintrag in betroffen {
            var stand = eintrag.jetzt
            stand.verliereVergleich(.finger, um: lage.jetzt)
            eintrag.ersetze(durch: stand, um: lage.jetzt)
            p.ersetze(eintrag)
        }
        return id
    }
}
