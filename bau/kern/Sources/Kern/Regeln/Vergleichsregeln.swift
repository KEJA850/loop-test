import Foundation

/// Der Vergleich mit Loop: wann es keinen gibt und wann einer nicht mehr traegt (T16, T17).
enum Vergleichsregeln {
    /// So viele ganze Minuten nach der Dosis rechnet Loop noch, und so alt darf ein Fingertest sein.
    static let frist = 15

    private static let lernzeit = Dauer.stunden(24)

    /// Warum es zu dieser neuen Dosis keinen Vergleich gibt, in fester Reihenfolge. `nil`: Loop soll rechnen.
    static func grundOhne(_ eintrag: Eintragsstand, in p: Protokoll, lage: Lage) -> OhneVergleich? {
        if eintrag.verzoegert != nil {
            return .verz
        }
        if eintrag.zeit.ganzeMinuten(bis: lage.jetzt) > frist {
            return .nachtrag
        }
        if !lage.umwelt.zucker.istFrisch, p.frischerFingertest(lage.jetzt) == nil {
            // Auch waehrend der allerersten Suche war noch keiner da.
            return lage.umwelt.sensorVerbunden ? .alt : .keinsensor
        }
        if let beginn = p.testBeginn, beginn.dauer(bis: lage.jetzt) < lernzeit {
            return .lernt
        }
        return lage.umwelt.uhrFalsch ? .unklar : nil
    }

    /// Traegt der Vergleich nach dieser Aenderung nicht mehr? Die Seite rechnet dasselbe fuer ihre Rueckfrage.
    static func passtNichtMehr(_ alt: Eintrag, _ neu: Eintragsstand) -> Bool {
        let bisher = alt.jetzt
        guard bisher.vergleich == .da || bisher.vergleich == .rechnet else {
            return false
        }
        guard neu.dosis != nil, neu.verzoegert == nil, (neu.gramm == nil) == (bisher.gramm == nil) else {
            return true
        }
        if neu.gramm != nil {
            guard neu.gramm == bisher.gramm, neu.tempo == bisher.tempo, neu.bisZumEssen == bisher.bisZumEssen else {
                return true
            }
        }
        // Loops Zahl gilt fuer die Uhrzeit von damals, auch wenn sie seither schon einmal verschoben ist.
        return abs(alt.vergleichZeit.ganzeMinuten(bis: neu.zeit)) > frist
    }
}

extension Protokoll {
    /// Der juengste Fingertest, der fuer Loops Rechnung noch zaehlt.
    func frischerFingertest(_ jetzt: Zeitpunkt) -> Fingertest? {
        fingertests
            .filter { $0.geloescht == nil && (0...Vergleichsregeln.frist).contains($0.zeit.ganzeMinuten(bis: jetzt)) }
            .max { $0.zeit.istVor($1.zeit) }
    }
}

extension Eintrag {
    /// Die Uhrzeit, fuer die Loops Zahl galt: die allererste.
    var vergleichZeit: Zeitpunkt {
        frueher.first?.stand.zeit ?? jetzt.zeit
    }

    /// Alter Stand nach `frueher`, danach gilt der neue. Aendert sich nichts, bleibt alles, wie es ist.
    mutating func ersetze(durch neu: Eintragsstand, um: Zeitpunkt) {
        guard neu != jetzt else {
            return
        }
        frueher.append(FruehererStand(bis: um, stand: jetzt))
        jetzt = neu
    }
}

extension Eintragsstand {
    /// Vom Zeitpunkt der Dosis bis zum Essen.
    var bisZumEssen: Dauer? {
        essenZeit.map { zeit.dauer(bis: $0) }
    }

    /// Dasselbe in Minuten, so wie die Seite es waehlt. Nur eine Mahlzeit hat beides.
    var essenAbstand: Int? {
        guard art == .mahlzeit, let bisZumEssen else {
            return nil
        }
        return Int((bisZumEssen.inMinuten).rounded(.down))
    }

    /// Vergleich und Bewertung entfallen. Loops Zahl steht danach nur noch im alten Stand.
    mutating func verliereVergleich(_ grund: OhneVergleich?, um jetzt: Zeitpunkt) {
        if bewertungen.last?.note != nil {
            bewertungen.append(Bewertung(zeit: jetzt, note: nil))
        }
        vergleich = .keiner
        loop = nil
        ohneVergleich = grund
    }
}
