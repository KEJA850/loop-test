import Foundation

extension Protokoll {
    /// Eine Kennung gibt es im ganzen Protokoll nur einmal, auch wenn der Eintrag geloescht ist.
    func pruefeNeueKennung(_ id: UUID) throws(Ablehnung) {
        guard !kennungen.contains(id) else {
            throw Ablehnung(.gibtEsSchon, "id")
        }
    }
}

/// „Verstanden“ unter „Deine letzte Aenderung fehlt vielleicht“.
struct HinweisWeg: Handlung {
    static let name = "hinweis_weg"
    static let phase = Phase.bereit

    enum Hinweis: String, Codable {
        case aenderungFehlt = "aenderung_fehlt"
        /// Steht nicht im Protokoll. Das merkt sich die App (T23).
        case zuckerSteigt = "zucker_steigt"
    }

    let hinweis: Hinweis

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        if hinweis == .aenderungFehlt {
            p.merker.aenderungFehlt = nil
        }
        return nil
    }
}

/// Einen Tag als besonders markieren oder die Markierung wegnehmen. Immer nur diesen einen.
struct BesondererTagSetzen: Handlung {
    static let name = "besonderer_tag"
    static let phase = Phase.bereit

    let datum: Tag
    let besonders: Bool

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        // Waehlbar ist jeder Tag, unter dem der Verlauf etwas zeigt.
        let imVerlauf = p.eintraege.map(\.jetzt.zeit.tag) + p.pumpe.map(\.beginn.tag) + [lage.jetzt.tag]
        let vonTestBeginn = imVerlauf + [p.testBeginn].compactMap { $0?.tag }
        guard let erster = vonTestBeginn.min(), let letzter = imVerlauf.max(), erster <= datum, datum <= letzter else {
            throw Ablehnung(.grenze, "datum")
        }
        var tage = p.tage.filter { $0.datum != datum }
        if besonders {
            tage.append(BesondererTag(datum: datum, besonders: true))
        }
        p.tage = tage.sorted { $0.datum < $1.datum }
        return nil
    }
}

/// Geloescht heisst markiert. Der Eintrag bleibt in der Datei.
struct EintragLoeschen: Handlung {
    static let name = "eintrag_loeschen"
    static let phase = Phase.bereit
    static let nachher = Nachher.abgleich

    let id: UUID

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        guard p.eintraege.contains(where: { $0.jetzt.id == id }) else {
            throw Ablehnung(.gibtEsNicht, "id")
        }
        p.eintraege = p.eintraege.map { eintrag in
            var eintrag = eintrag
            if eintrag.jetzt.id == id, eintrag.jetzt.geloescht == nil {
                eintrag.jetzt.geloescht = lage.jetzt
            }
            return eintrag
        }
        return id
    }
}

struct FingertestAnlegen: Handlung {
    static let name = "fingertest_anlegen"
    static let phase = Phase.bereit

    let id: UUID
    let zeit: Zeitpunkt
    let wert: Int

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        try p.pruefeNeueKennung(id)
        let zeit = try lage.geprueft(zeit, feld: "zeit", nichtVor: lage.aeltesterEintrag)
        p.fingertests.append(Fingertest(id: id, zeit: zeit, wert: wert, eingabe: lage.jetzt, geloescht: nil))
        return id
    }
}
