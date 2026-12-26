import Foundation

/// Pause, „Weniger“ und „Mehr“ an der Pumpe (Bauplan T14). Wann eine wirklich endete, steht nie im Protokoll:
/// Eine neue loest die alte ab, und wird die neue geloescht, gilt fuer die alte wieder ihr eigenes Ende.
extension Protokoll {
    /// Die neueste zuerst. Bei gleichem Beginn die spaeter eingetragene.
    var umstellungen: [Pumpenaenderung] {
        pumpe.enumerated()
            .filter { $0.element.geloescht == nil }
            .sorted { links, rechts in
                guard links.element.beginn.istGleichzeitig(rechts.element.beginn) else {
                    return links.element.beginn.istNach(rechts.element.beginn)
                }
                return links.offset > rechts.offset
            }
            .map(\.element)
    }

    /// Wann sie wirklich zu Ende war oder sein wird. `nil`: Sie ist offen, also eine Pause ohne Ende.
    func ende(von umstellung: Pumpenaenderung) -> Zeitpunkt? {
        abgeloest(umstellung)?.beginn ?? umstellung.ende
    }

    /// Welche neuere sie vor ihrem eigenen Ende abgeloest hat. Geloeschte loesen nichts ab und werden nicht abgeloest.
    func abgeloest(_ umstellung: Pumpenaenderung) -> Pumpenaenderung? {
        guard umstellung.geloescht == nil, let neue = umstellungen.prefix(while: { $0.id != umstellung.id }).last else {
            return nil
        }
        return umstellung.ende.map { neue.beginn.istVor($0) } ?? true ? neue : nil
    }

    /// Welche zu dieser Zeit galt. Mit Sekunden gerechnet (bruecke.md 2.1).
    func umstellung(um zeit: Zeitpunkt) -> Pumpenaenderung? {
        umstellungen.first { !$0.beginn.istNach(zeit) && laeuft($0, nach: zeit) }
    }

    /// Welche eine neue Umstellung mit diesem Beginn abloest. Hat sie ihr Ende selbst eingetragen, keine mehr,
    /// ausser es ist die, die jetzt noch laeuft. Mit Sekunden gerechnet (bruecke.md 2.1).
    func loestAb(um beginn: Zeitpunkt, jetzt: Zeitpunkt) -> Pumpenaenderung? {
        let laufende = umstellungen.first { laeuft($0, nach: jetzt) }
        return umstellungen.first { umstellung in
            !umstellung.beginn.istNach(beginn)
                && laeuft(umstellung, nach: beginn)
                && (umstellung.endeEingabe == nil || umstellung.id == laufende?.id)
        }
    }

    /// Geht sie ueber diesen Zeitpunkt hinaus?
    func laeuft(_ umstellung: Pumpenaenderung, nach zeit: Zeitpunkt) -> Bool {
        ende(von: umstellung)?.istNach(zeit) ?? true
    }
}
