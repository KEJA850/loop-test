import Foundation

/// Was ein Auftrag aus einem Stand macht. Reines Rechnen: Hier wird nichts gespeichert.
public enum Buchung: Equatable, Sendable {
    /// Gilt erst, wenn dieser Stand auf der Platte ist.
    case neu(Protokoll, id: UUID?)
    /// Dieselbe Nummer mit demselben Inhalt war schon da.
    case schonGebucht(id: UUID?)
    /// Alles in Ordnung, aber es gibt nichts zu schreiben.
    case nichtsGeaendert(id: UUID?)
    case abgelehnt(Ablehnung)

    /// So viele Auftragsnummern merkt sich das Protokoll.
    static let gemerkteNummern = 50

    /// So weit duerfen die Uhr der Seite und die des Kerns auseinanderliegen.
    private static let uhrGenau = Dauer.minuten(3)

    /// Alter Stand und Auftrag ergeben den neuen Stand oder eine Ablehnung mit Grund.
    static func buche(_ auftrag: Auftrag, in alt: Protokoll, lage: Lage) -> Buchung {
        // Zuerst die Nummer: Ein Auftrag, der schon zaehlt, ist nie veraltet.
        if let schon = alt.gebucht.first(where: { $0.nummer == auftrag.nummer }) {
            guard schon.abdruck == auftrag.abdruck else {
                return .abgelehnt(Ablehnung(.nummerVergeben, schon.id?.uuidString))
            }
            return .schonGebucht(id: schon.id)
        }
        if let grund = veraltet(auftrag, alt, lage) {
            return .abgelehnt(Ablehnung(.veraltet, grund))
        }
        return wende(auftrag.handlung, auf: alt, lage: lage) { neu, id in
            neu.gebucht.append(GebuchterAuftrag(
                nummer: auftrag.nummer,
                abdruck: auftrag.abdruck,
                auftrag: auftrag.name,
                id: id,
                um: lage.jetzt
            ))
            neu.gebucht = neu.gebucht.suffix(gemerkteNummern)
            // Nie aelter als die bisherige Eingabe, sonst kaeme die alte Rueckfrage wieder.
            let folge = max(auftrag.danach.folge, alt.rest.folge, lage.gesicherteFolge)
            neu.rest = Rest(folge: folge, inhalt: auftrag.danach.inhalt)
        }
    }

    /// Aus der App selbst, zum Beispiel Loops Zahl. Ohne Nummer, und die angefangene Eingabe bleibt stehen.
    static func buche(_ handlung: any Handlung, in alt: Protokoll, lage: Lage) -> Buchung {
        wende(handlung, auf: alt, lage: lage) { _, _ in }
    }

    /// Hat die Seite noch das Richtige vor sich? Sonst waere „heute“ vielleicht gestern.
    private static func veraltet(_ auftrag: Auftrag, _ alt: Protokoll, _ lage: Lage) -> String? {
        guard auftrag.basis == alt.stand else {
            return "stand"
        }
        guard auftrag.jetzt.tag == lage.jetzt.tag else {
            return "tag"
        }
        guard auftrag.jetzt.abstand == lage.jetzt.abstand else {
            return "zeitzone"
        }
        let unterschied = auftrag.jetzt.dauer(bis: lage.jetzt)
        guard unterschied <= uhrGenau, uhrGenau.umgekehrt <= unterschied else {
            return "uhr"
        }
        return nil
    }

    private static func wende(
        _ handlung: any Handlung, auf alt: Protokoll, lage: Lage, danach: (inout Protokoll, UUID?) -> Void
    ) -> Buchung {
        let phase: Phase = alt.einrichtung == nil ? .bereit : .einrichtung
        guard type(of: handlung).phase == phase else {
            return .abgelehnt(Ablehnung(.falschePhase, phase == .bereit ? "fertig" : "einrichtung"))
        }
        var lage = lage
        lage.zeitzonen = alt.zeitzonen
        // Allein wegen einer haengenden Rechnung schreibt er nicht. Bucht er etwas, kommt sie im selben Zug mit.
        let alt = alt.ohneHaengende(lage.umwelt.rechnungen)
        var neu = alt
        let id: UUID?
        do throws(Ablehnung) {
            id = try handlung.wende(auf: &neu, lage: lage)
        } catch {
            return .abgelehnt(error)
        }
        guard neu != alt else {
            return .nichtsGeaendert(id: id)
        }
        if let verstoss = Waechter.verstoss(alt: alt, neu: neu, lage: lage) {
            return .abgelehnt(Ablehnung(.speichern, "waechter: " + verstoss))
        }
        danach(&neu, id)
        neu.stand = alt.stand + 1
        neu.geschrieben = lage.jetzt
        return .neu(neu, id: id)
    }
}
