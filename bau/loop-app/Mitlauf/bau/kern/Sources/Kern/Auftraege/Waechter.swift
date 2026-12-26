import Foundation

/// Vergleicht den alten mit dem neuen Stand, bevor er geschrieben wird.
///
/// Er kennt keinen Auftrag, nur die Regeln, die fuer jeden gelten: Nichts verschwindet, nichts kommt an der falschen
/// Stelle oder mit der falschen Zeit dazu, und was geaendert wird, steht vorher unter `frueher`.
/// Hat ein Auftrag einen Fehler, wird nichts geschrieben, statt dass ein Eintrag still verloren geht.
enum Waechter {

    /// `nil` heisst in Ordnung, sonst steht da, was nicht stimmt.
    static func verstoss(alt: Protokoll, neu: Protokoll, lage: Lage) -> String? {
        eintraege(alt.eintraege, neu.eintraege, lage)
            ?? pumpe(alt.pumpe, neu.pumpe, lage)
            ?? fingertests(alt.fingertests, neu.fingertests, lage)
            ?? umstaende(alt.umstaende, neu.umstaende, lage)
            ?? notizen(alt.notizen, neu.notizen, lage)
            ?? staende(alt, neu, lage)
            ?? uebriges(alt, neu)
    }

    // MARK: Listen mit Kennung

    /// Alte Zeilen bleiben, wo sie sind. Neue kommen hinten dazu, je Auftrag hoechstens eine.
    private static func liste<Zeile: Equatable>(
        _ name: String, _ alt: [Zeile], _ neu: [Zeile], dazu: (Zeile) -> Bool, geaendert: (Zeile, Zeile) -> Bool
    ) -> String? {
        guard neu.count >= alt.count else {
            return "\(name): etwas fehlt"
        }
        guard neu.count <= alt.count + 1 else {
            return "\(name): mehr als eine neue Zeile"
        }
        for (vorher, nachher) in zip(alt, neu) where vorher != nachher {
            guard geaendert(vorher, nachher) else {
                return "\(name): unerlaubt geaendert"
            }
        }
        guard neu.dropFirst(alt.count).allSatisfy(dazu) else {
            return "\(name): neue Zeile mit falscher Zeit"
        }
        return nil
    }

    private static func eintraege(_ alt: [Eintrag], _ neu: [Eintrag], _ lage: Lage) -> String? {
        liste("eintraege", alt, neu, dazu: { zeile in
            zeile.frueher.isEmpty && richtig(zeile.jetzt.zeit, eingabe: zeile.jetzt.eingabe, lage)
        }, geaendert: { vorher, nachher in
            eintrag(vorher, nachher, lage)
        })
    }

    private static func eintrag(_ alt: Eintrag, _ neu: Eintrag, _ lage: Lage) -> Bool {
        let vorher = alt.jetzt
        let nachher = neu.jetzt
        guard vorher.geloescht == nil,
              vorher.id == nachher.id,
              vorher.eingabe == nachher.eingabe,
              geloescht(vorher.geloescht, nachher.geloescht, lage),
              bewertungen(vorher.bewertungen, nachher.bewertungen, lage) else {
            return false
        }
        if neu.frueher == alt.frueher {
            // Ohne alten Stand darf nur dazukommen, was nichts ueberschreibt.
            var erlaubt = vorher
            erlaubt.bewertungen = nachher.bewertungen
            erlaubt.geloescht = nachher.geloescht
            if vorher.vergleich == .rechnet {
                erlaubt.vergleich = nachher.vergleich
                erlaubt.loop = nachher.loop
                erlaubt.ohneVergleich = nachher.ohneVergleich
                erlaubt.loopFehler = nachher.loopFehler
            }
            return erlaubt == nachher
        }
        return neu.frueher == alt.frueher + [FruehererStand(bis: lage.jetzt, stand: vorher)]
            && vorher != nachher
            && (vorher.zeit == nachher.zeit || zeitStimmt(nachher.zeit, lage))
    }

    /// Bewertungen kommen nur dazu.
    private static func bewertungen(_ alt: [Bewertung], _ neu: [Bewertung], _ lage: Lage) -> Bool {
        neu.starts(with: alt) && neu.dropFirst(alt.count).allSatisfy { $0.zeit == lage.jetzt }
    }

    private static func pumpe(_ alt: [Pumpenaenderung], _ neu: [Pumpenaenderung], _ lage: Lage) -> String? {
        liste("pumpe", alt, neu, dazu: { zeile in
            richtig(zeile.beginn, eingabe: zeile.eingabe, lage)
        }, geaendert: { vorher, nachher in
            var erlaubt = vorher
            erlaubt.geloescht = nachher.geloescht
            if vorher.endeEingabe == nil, nachher.endeEingabe == lage.jetzt {
                erlaubt.ende = nachher.ende
                erlaubt.endeEingabe = nachher.endeEingabe
            }
            return vorher.geloescht == nil && geloescht(nil, nachher.geloescht, lage) && erlaubt == nachher
        })
    }

    private static func fingertests(_ alt: [Fingertest], _ neu: [Fingertest], _ lage: Lage) -> String? {
        liste("fingertests", alt, neu, dazu: { zeile in
            richtig(zeile.zeit, eingabe: zeile.eingabe, lage)
        }, geaendert: { vorher, nachher in
            var erlaubt = vorher
            erlaubt.geloescht = nachher.geloescht
            return geloescht(vorher.geloescht, nachher.geloescht, lage) && erlaubt == nachher
        })
    }

    private static func umstaende(_ alt: [Umstand], _ neu: [Umstand], _ lage: Lage) -> String? {
        liste("umstaende", alt, neu, dazu: { zeile in
            richtig(zeile.beginn, eingabe: zeile.eingabe, lage)
        }, geaendert: { vorher, nachher in
            var erlaubt = vorher
            erlaubt.geloescht = nachher.geloescht
            if vorher.ende == nil {
                // Nur das erste Ende ergaenzt die Zeile (T10).
                erlaubt.ende = nachher.ende
            }
            return vorher.geloescht == nil && geloescht(nil, nachher.geloescht, lage) && erlaubt == nachher
        })
    }

    private static func notizen(_ alt: [Notiz], _ neu: [Notiz], _ lage: Lage) -> String? {
        liste("notizen", alt, neu, dazu: { zeile in
            richtig(zeile.zeit, eingabe: zeile.eingabe, lage)
        }, geaendert: { vorher, nachher in
            vorher.geloescht == nil
                && vorher.id == nachher.id
                && vorher.eingabe == nachher.eingabe
                && geloescht(nil, nachher.geloescht, lage)
                && (vorher.zeit == nachher.zeit || zeitStimmt(nachher.zeit, lage))
        })
    }

    // MARK: Zeiten

    /// Eine neue Zeile: jetzt eingetragen, nicht in der Zukunft, mit dem Abstand, der dort galt.
    private static func richtig(_ zeit: Zeitpunkt, eingabe: Zeitpunkt, _ lage: Lage) -> Bool {
        eingabe == lage.jetzt && zeitStimmt(zeit, lage)
    }

    private static func zeitStimmt(_ zeit: Zeitpunkt, _ lage: Lage) -> Bool {
        !zeit.istNach(lage.jetzt) && lage.passtDerAbstand(zeit)
    }

    /// Geloescht wird jetzt und nur einmal.
    private static func geloescht(_ alt: Zeitpunkt?, _ neu: Zeitpunkt?, _ lage: Lage) -> Bool {
        neu == alt || (alt == nil && neu == lage.jetzt)
    }

    // MARK: Werte, Insulin, Pumpenuhr

    private static func staende(_ alt: Protokoll, _ neu: Protokoll, _ lage: Lage) -> String? {
        guard nurDazu(alt.werte, neu.werte, \.nur, { $0.ab }, { $0.eingabe }, lage) else {
            return "werte"
        }
        guard nurDazu(alt.insulin, neu.insulin, \.nur, { $0.ab }, { $0.eingabe }, lage) else {
            return "insulin"
        }
        guard nurDazu(alt.pumpenuhr, neu.pumpenuhr, \.nur, { $0.ab }, { $0.eingabe }, lage) else {
            return "pumpenuhr"
        }
        return nil
    }

    /// Alte Staende bleiben, nur ihr Merker darf angehen. Neue gelten nicht erst in der Zukunft.
    private static func nurDazu<Stand: Equatable>(
        _ alt: [Stand], _ neu: [Stand], _ nur: WritableKeyPath<Stand, Bool>, _ ab: (Stand) -> Zeitpunkt,
        _ eingabe: (Stand) -> Zeitpunkt, _ lage: Lage
    ) -> Bool {
        guard neu.count >= alt.count else {
            return false
        }
        let alteStimmen = zip(alt, neu).allSatisfy { vorher, nachher in
            var erlaubt = vorher
            erlaubt[keyPath: nur] = true
            return nachher == vorher || nachher == erlaubt
        }
        let neueStimmen = neu.dropFirst(alt.count).allSatisfy { stand in
            eingabe(stand) == lage.jetzt && !ab(stand).istNach(lage.jetzt)
        }
        return alteStimmen && neueStimmen
    }

    // MARK: Der Rest

    private static func uebriges(_ alt: Protokoll, _ neu: Protokoll) -> String? {
        guard Set(alt.tage.map(\.datum)).symmetricDifference(neu.tage.map(\.datum)).count <= 1 else {
            return "tage: mehr als einer anders"
        }
        guard neu.zeitzonen.staende.starts(with: alt.zeitzonen.staende) else {
            return "zeitzonen"
        }
        guard alt.testBeginn == nil || alt.testBeginn == neu.testBeginn else {
            return "test_beginn"
        }
        guard alt.einrichtung != nil || neu.einrichtung == nil else {
            return "einrichtung"
        }
        return nil
    }
}
