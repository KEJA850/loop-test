import Foundation

/// Der Umstand zu einer Notiz, so wie die Seite ihn schickt.
struct NeuerUmstand: Codable, Equatable, Sendable {
    /// Kuerzer ist kein Zeitraum, in ganzen Minuten.
    private static let kuerzester = 5

    let id: UUID
    let art: Umstandsart
    @OderNull var ende: Zeitpunkt?

    func pruefeEnde(beginn: Zeitpunkt, _ lage: Lage) throws(Ablehnung) {
        guard let ende else {
            return
        }
        let feld = "umstand.ende"
        // Schwer verdaulich und Podwechsel sind Zeitpunkte, keine Zeitraeume.
        guard art != .schwer, art != .pod else {
            throw Ablehnung(.passtNicht, feld)
        }
        _ = try lage.geprueft(ende, feld: feld, nichtVor: nil)
        guard beginn.ganzeMinuten(bis: ende) >= Self.kuerzester else {
            throw Ablehnung(.reihenfolge, feld)
        }
    }
}

extension Protokoll {
    mutating func lege(_ umstand: NeuerUmstand, beginn: Zeitpunkt, _ lage: Lage) throws(Ablehnung) {
        try pruefeNeueKennung(umstand.id)
        try umstand.pruefeEnde(beginn: beginn, lage)
        umstaende.append(Umstand(
            id: umstand.id,
            art: umstand.art,
            beginn: beginn,
            ende: umstand.ende,
            eingabe: lage.jetzt,
            geloescht: nil
        ))
    }
}

/// Ohne Art und bei „Eigene“ sagt nur der Text, worum es geht.
private func pruefeText(_ text: String, art: Umstandsart?) throws(Ablehnung) -> String {
    let ohneRand = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !ohneRand.isEmpty || (art != nil && art != .eigene) else {
        throw Ablehnung(.feld, "text")
    }
    return ohneRand
}

struct NotizAnlegen: Handlung {
    static let name = "notiz_anlegen"
    static let phase = Phase.bereit

    let id: UUID
    let zeit: Zeitpunkt
    let seite: String
    let text: String
    @OderNull var umstand: NeuerUmstand?

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        try p.pruefeNeueKennung(id)
        let text = try pruefeText(text, art: umstand?.art)
        // Nach hinten gibt es keine Grenze, Loop braucht Notizen nicht.
        let zeit = try lage.geprueft(zeit, feld: "zeit", nichtVor: nil)
        if let umstand {
            guard umstand.id != id else {
                throw Ablehnung(.gibtEsSchon, "id")
            }
            try p.lege(umstand, beginn: zeit, lage)
        }
        p.notizen.append(Notiz(
            id: id,
            zeit: zeit,
            seite: seite,
            text: text,
            zucker: lage.umwelt.zuckertext(um: zeit, jetzt: lage.jetzt),
            umstand: umstand?.id,
            eingabe: lage.jetzt,
            geaendert: nil,
            geloescht: nil
        ))
        return id
    }
}

struct NotizAendern: Handlung {
    static let name = "notiz_aendern"
    static let phase = Phase.bereit

    /// Was dastand, als sie das Blatt oeffnete.
    struct Damals: Codable, Equatable, Sendable {
        let text: String
        @OderNull var art: Umstandsart?
        let beginn: Zeitpunkt
        @OderNull var ende: Zeitpunkt?
    }

    /// Nur die geaenderten Felder.
    struct Neu: Codable, Equatable, Sendable {
        let text: String?
        let zeit: Zeitpunkt?
        /// `null`: keine Art mehr.
        @WennDa var umstand: NeuerUmstand??
    }

    let id: UUID
    let beimOeffnen: Damals
    let neu: Neu

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        guard let alt = p.notizen.first(where: { $0.id == id && $0.geloescht == nil }) else {
            throw Ablehnung(.gibtEsNicht, "id")
        }
        guard beimOeffnen == p.damals(alt) else {
            throw Ablehnung(.passtNicht, "beim_oeffnen")
        }
        let umstand = p.umstaende.first { $0.id == alt.umstand }
        // Ohne Art gibt es keine Uhrzeit zu aendern, und mit Art gehoert der Umstand dazu.
        guard neu.zeit == nil || (neu.umstand ?? nil) != nil else {
            throw Ablehnung(.feld, "neu.umstand")
        }
        let davor = p
        var notiz = alt
        let art = neu.umstand.map { $0?.art } ?? umstand?.art
        notiz.text = try pruefeText(neu.text ?? alt.text, art: art)
        if let zeit = neu.zeit {
            notiz.zeit = try lage.geprueft(zeit, feld: "neu.zeit", nichtVor: nil)
        }
        if let gewaehlt = neu.umstand {
            notiz.umstand = try setze(gewaehlt, statt: umstand, beginn: notiz.zeit, in: &p, lage)
        }
        if notiz.zeit != alt.zeit {
            notiz.zucker = lage.umwelt.zuckertext(um: notiz.zeit, jetzt: lage.jetzt)
        }
        guard notiz != alt || p != davor else {
            return id
        }
        notiz.geaendert = lage.jetzt
        p.notizen = p.notizen.map { $0.id == id ? notiz : $0 }
        return id
    }

    /// Nur ein erstes Ende ergaenzt die Zeile. Alles andere loescht sie und legt eine neue an (T10).
    private func setze(
        _ gewaehlt: NeuerUmstand?, statt alt: Umstand?, beginn: Zeitpunkt, in p: inout Protokoll, _ lage: Lage
    ) throws(Ablehnung) -> UUID? {
        if let alt, let gewaehlt, alt.art == gewaehlt.art, alt.beginn == beginn, alt.ende == nil || alt.ende == gewaehlt.ende {
            try gewaehlt.pruefeEnde(beginn: beginn, lage)
            p.umstaende = p.umstaende.map { zeile in
                var zeile = zeile
                if zeile.id == alt.id {
                    zeile.ende = gewaehlt.ende
                }
                return zeile
            }
            return alt.id
        }
        if let alt {
            try p.umstaende.loesche(alt.id, um: lage.jetzt)
        }
        if let gewaehlt {
            try p.lege(gewaehlt, beginn: beginn, lage)
        }
        return gewaehlt?.id
    }
}

struct NotizLoeschen: Handlung {
    static let name = "notiz_loeschen"
    static let phase = Phase.bereit

    let id: UUID

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        try p.notizen.loesche(id, um: lage.jetzt)
        // Der Text ist wirklich weg, nur die leere Huelle bleibt.
        p.notizen = p.notizen.map { notiz in
            var notiz = notiz
            if notiz.id == id {
                notiz.text = ""
            }
            return notiz
        }
        let umstand = p.notizen.first { $0.id == id }?.umstand
        p.umstaende = p.umstaende.map { zeile in
            var zeile = zeile
            if zeile.id == umstand, zeile.geloescht == nil {
                zeile.geloescht = lage.jetzt
            }
            return zeile
        }
        return id
    }
}
