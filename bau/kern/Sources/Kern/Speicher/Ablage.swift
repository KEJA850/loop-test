import Foundation

/// Was beim Lesen herauskam, dazu alles, was ins Startprotokoll gehoert.
public struct Gelesen<Inhalt: Speicherbar>: Equatable, Sendable {
    public enum Ergebnis: Equatable, Sendable {
        /// Es gibt noch nichts, oder eine kleine Datei beginnt nach einem Schaden neu.
        case neu
        /// `letzteAenderungFehlt`: Die Hauptdatei galt nicht, das hier ist ein frueherer Stand.
        case da(Inhalt, letzteAenderungFehlt: Bool)
        /// Nichts schreiben, nichts umbenennen. `vorlaeufig`: Beim naechsten Versuch kann es klappen.
        case nichtLesbar(vorlaeufig: Bool)
    }

    public let ergebnis: Ergebnis
    public let meldungen: [Dateimeldung]
}

/// Eine Datei, die sich nicht lesen liess. Je Meldung kommt eine Zeile ins Startprotokoll.
public struct Dateimeldung: Equatable, Sendable {
    public let datei: String
    public let grund: Lesegrund
    /// Der neue Name, wenn sie umbenannt wurde.
    public let liegtJetztUnter: String?
}

public enum Schreibgrund: Error, Equatable, Sendable {
    /// Vor dem Schreiben muss gelesen sein, und zwar mit Erfolg.
    case nichtGelesen
    /// Der Inhalt liesse sich danach nicht genau so wieder lesen.
    case nichtDarstellbar
    /// Auf der Platte steht ein lesbarer Stand, den diese Ablage nicht kennt.
    case fremderStand
    case platte(Plattenfehler)
    /// Ob der neue Stand auf der Platte steht, liess sich nicht nachsehen. Neu lesen sagt es.
    case ungewiss
}

public enum Schreibergebnis: Equatable, Sendable {
    case gespeichert
    case nichtGespeichert(Schreibgrund)
}

/// Eine Datei, die in einem Zug geschrieben wird, mit ihren frueheren Staenden (Bauplan T10 und T13).
///
/// Es gilt immer: Der alte oder der neue Stand ist ganz da, egal wann die App endet.
/// Geloescht wird nie. Was sich nicht lesen laesst, bekommt einen neuen Namen.
/// Was sich nicht oeffnen laesst, wird gar nicht angefasst.
public struct Ablage<Inhalt: Speicherbar>: Sendable {

    public enum OhneLesbarenStand: Sendable {
        /// Fuers Protokoll: alles liegen lassen, nichts schreiben. Es koennten Dosen darin stehen.
        case nichtsAnfassen
        /// Fuer kleine Dateien: umbenennen und neu beginnen.
        case neuBeginnen
    }

    private enum Zustand {
        case nichtGelesen
        /// Der Inhalt der Hauptdatei, wie ihn diese Ablage kennt. `nil`: Es gibt keine.
        case bereit(Data?)
    }

    private struct Fund {
        let platz: Int
        let lesung: Lesung

        var istGesperrt: Bool {
            guard case .fehler = lesung else {
                return false
            }
            return true
        }
    }

    private struct AltesFormat {
        let nummer: Int
        let daten: Data
    }

    /// So viele Namen werden durchprobiert, bevor es ein Fehler ist.
    private static var hoechstensNamen: Int { 100 }

    private let platte: any Platte
    private let name: String
    private let fruehereStaende: Int
    private let ohneLesbarenStand: OhneLesbarenStand
    private var zustand = Zustand.nichtGelesen
    /// Was diese Ablage schon einmal als lesbar gesehen hat. Beim Weiterruecken muss sie es nicht noch einmal ganz lesen.
    private var gelesene: [Data] = []
    /// Der gelesene Stand, wenn er noch in einem alten Format war. Vor dem ersten Schreiben kommt er in eine Kopie.
    private var altesFormat: AltesFormat?

    public init(platte: any Platte, name: String, fruehereStaende: Int, ohneLesbarenStand: OhneLesbarenStand) {
        self.platte = platte
        self.name = name
        self.fruehereStaende = max(0, fruehereStaende)
        self.ohneLesbarenStand = ohneLesbarenStand
    }

    /// Hauptdatei und fruehere Staende, der juengste zuerst. Diese teilt „Dateien an Kevin senden“.
    public var dateinamen: [String] {
        (0...fruehereStaende).map(datei)
    }

    /// Platz 0 ist die Hauptdatei, Platz 1 der juengste fruehere Stand.
    private func stamm(_ platz: Int) -> String {
        platz == 0 ? name : "\(name)-\(platz)"
    }

    private func datei(_ platz: Int) -> String {
        stamm(platz) + ".json"
    }

    /// Unter diesem Namen entsteht ein neuer Stand. Er zaehlt nie, auch nicht nach einem Absturz.
    private func entwurf(_ platz: Int) -> String {
        stamm(platz) + ".neu"
    }

    // MARK: Lesen

    /// Nimmt den juengsten lesbaren Stand. Geschrieben wird dabei nichts, hoechstens umbenannt.
    public mutating func lies(jetzt: Zeitpunkt) -> Gelesen<Inhalt> {
        zustand = .nichtGelesen
        altesFormat = nil
        let funde = (0...fruehereStaende).map { Fund(platz: $0, lesung: platte.lies(datei($0))) }
        gelesene = funde.compactMap { fund in
            guard case .inhalt(let daten) = fund.lesung, Befund<Inhalt>(daten).istLesbar else {
                return nil
            }
            return daten
        }
        for fund in funde {
            switch fund.lesung {
            case .fehlt:
                continue
            case .fehler:
                // Vielleicht ist genau das der juengste Stand. Darum keinen aelteren nehmen.
                return Gelesen(ergebnis: .nichtLesbar(vorlaeufig: true), meldungen: meldungen(funde, umbenannt: [:]))
            case .inhalt(let daten):
                guard case .lesbar(let inhalt, let format) = Befund<Inhalt>(daten) else {
                    continue
                }
                return nimm(inhalt, format: format, daten: daten, aus: fund.platz, funde: funde, jetzt: jetzt)
            }
        }
        let allesFehlt = funde.allSatisfy { $0.lesung == .fehlt }
        if allesFehlt {
            zustand = .bereit(nil)
            return Gelesen(ergebnis: .neu, meldungen: [])
        }
        switch ohneLesbarenStand {
        case .nichtsAnfassen:
            return Gelesen(ergebnis: .nichtLesbar(vorlaeufig: false), meldungen: meldungen(funde, umbenannt: [:]))
        case .neuBeginnen:
            zustand = .bereit(nil)
            let umbenannt = legeUnlesbareBeiseite(funde, jetzt: jetzt)
            return Gelesen(ergebnis: .neu, meldungen: meldungen(funde, umbenannt: umbenannt))
        }
    }

    private mutating func nimm(
        _ inhalt: Inhalt, format: Int, daten: Data, aus platz: Int, funde: [Fund], jetzt: Zeitpunkt
    ) -> Gelesen<Inhalt> {
        let istHauptdatei = platz == 0
        zustand = .bereit(istHauptdatei ? daten : nil)
        if format < Inhalt.format {
            altesFormat = AltesFormat(nummer: format, daten: daten)
        }
        let umbenannt = legeUnlesbareBeiseite(funde, jetzt: jetzt)
        return Gelesen(
            ergebnis: .da(inhalt, letzteAenderungFehlt: !istHauptdatei),
            meldungen: meldungen(funde, umbenannt: umbenannt)
        )
    }

    private func meldungen(_ funde: [Fund], umbenannt: [Int: String]) -> [Dateimeldung] {
        funde.compactMap { fund in
            guard let grund = grund(fund) else {
                return nil
            }
            return Dateimeldung(datei: datei(fund.platz), grund: grund, liegtJetztUnter: umbenannt[fund.platz])
        }
    }

    private func grund(_ fund: Fund) -> Lesegrund? {
        switch fund.lesung {
        case .fehlt:
            // Fehlende fruehere Staende sind normal, eine fehlende Hauptdatei nicht.
            return fund.platz == 0 ? .fehlt : nil
        case .fehler(let fehler):
            return .nichtZuOeffnen(fehler)
        case .inhalt(let daten):
            guard case .unlesbar(let grund) = Befund<Inhalt>(daten) else {
                return nil
            }
            return grund
        }
    }

    // MARK: Umbenennen

    /// Was nicht umzubenennen geht, bleibt liegen. Vor dem Ueberschreiben wird es noch einmal versucht.
    private func legeUnlesbareBeiseite(_ funde: [Fund], jetzt: Zeitpunkt) -> [Int: String] {
        var umbenannt: [Int: String] = [:]
        for fund in funde {
            guard case .inhalt(let daten) = fund.lesung, !Befund<Inhalt>(daten).istLesbar else {
                continue
            }
            umbenannt[fund.platz] = try? legeBeiseite(fund.platz, jetzt: jetzt)
        }
        return umbenannt
    }

    private func legeBeiseite(_ platz: Int, jetzt: Zeitpunkt) throws(Plattenfehler) -> String {
        let uhr = jetzt.uhrzeit.text.replacingOccurrences(of: ":", with: "-")
        let sekunde = mitNullen(jetzt.uhrzeit.sekunde, stellen: 2)
        let neuerStamm = "\(stamm(platz))-kaputt-\(jetzt.tag.text)T\(uhr)-\(sekunde)"
        for versuch in 1...Self.hoechstensNamen {
            let neuerName = nummeriert(neuerStamm, versuch)
            do throws(Plattenfehler) {
                try platte.benenneUm(datei(platz), in: neuerName)
                return neuerName
            } catch {
                guard error.art == .gibtEsSchon else {
                    throw error
                }
            }
        }
        throw Plattenfehler(art: .gibtEsSchon, nummer: 0)
    }

    private func nummeriert(_ stamm: String, _ versuch: Int) -> String {
        versuch == 1 ? stamm + ".json" : "\(stamm)-\(versuch).json"
    }

    // MARK: Schreiben

    /// Gibt der Hauptdatei einen neuen Namen, auch wenn sie lesbar ist. Danach gibt es keine. `false`: ging nicht.
    public mutating func legeBeiseite(jetzt: Zeitpunkt) -> Bool {
        guard case .bereit(let bekannt) = zustand else {
            return false
        }
        guard bekannt != nil else {
            return true
        }
        do throws(Plattenfehler) {
            _ = try legeBeiseite(0, jetzt: jetzt)
        } catch {
            return false
        }
        zustand = .bereit(nil)
        return true
    }

    /// Schreibt den neuen Stand in einem Zug. Nur bei `gespeichert` darf „Notiert“ dastehen.
    public mutating func schreibe(_ inhalt: Inhalt, jetzt: Zeitpunkt) -> Schreibergebnis {
        guard case .bereit(let bekannt) = zustand else {
            return .nichtGespeichert(.nichtGelesen)
        }
        guard let daten = geprueft(inhalt) else {
            return .nichtGespeichert(.nichtDarstellbar)
        }
        let vorher: Data?
        do throws(Schreibgrund) {
            vorher = try pruefeHauptdatei(bekannt: bekannt, jetzt: jetzt)
            // Zuerst alles, was Platz braucht. Bei vollem Speicher hat sich dann noch nichts geaendert.
            try schreibeGeprueft(daten, in: entwurf(0))
            try sichereAltesFormat()
            try rueckeWeiter(vorher, jetzt: jetzt)
        } catch {
            if error == .fremderStand {
                zustand = .nichtGelesen
            }
            return .nichtGespeichert(error)
        }
        do throws(Plattenfehler) {
            try platte.ersetze(datei(0), durch: entwurf(0))
            try platte.sichereOrdner()
        } catch {
            return sieheNach(daten, vorher: vorher, fehler: error)
        }
        zustand = .bereit(daten)
        gelesene = Array((gelesene + [daten]).suffix(fruehereStaende + 1))
        return .gespeichert
    }

    /// Nur was sich genau so wieder lesen laesst, darf auf die Platte.
    private func geprueft(_ inhalt: Inhalt) -> Data? {
        guard let daten = try? inhalt.daten() else {
            return nil
        }
        guard case .lesbar(inhalt, Inhalt.format) = Befund<Inhalt>(daten) else {
            return nil
        }
        return daten
    }

    private func istLesbar(_ daten: Data) -> Bool {
        gelesene.contains(daten) || Befund<Inhalt>(daten).istLesbar
    }

    /// Gibt zurueck, was jetzt in der Hauptdatei steht und zum frueheren Stand wird.
    private func pruefeHauptdatei(bekannt: Data?, jetzt: Zeitpunkt) throws(Schreibgrund) -> Data? {
        switch platte.lies(datei(0)) {
        case .fehlt:
            return nil
        case .fehler(let fehler):
            throw .platte(fehler)
        case .inhalt(let daten) where daten == bekannt:
            return daten
        case .inhalt(let daten):
            guard !Befund<Inhalt>(daten).istLesbar else {
                throw .fremderStand
            }
            try anDerPlatte { () throws(Plattenfehler) in
                _ = try legeBeiseite(0, jetzt: jetzt)
            }
            return nil
        }
    }

    private func schreibeGeprueft(_ daten: Data, in name: String) throws(Schreibgrund) {
        try anDerPlatte { () throws(Plattenfehler) in
            try platte.schreibe(daten, in: name)
        }
        switch platte.lies(name) {
        case .inhalt(daten):
            return
        case .fehler(let fehler):
            throw .platte(fehler)
        case .inhalt, .fehlt:
            throw .platte(Plattenfehler(art: .anderer, nummer: 0))
        }
    }

    private func anDerPlatte(_ schritt: () throws(Plattenfehler) -> Void) throws(Schreibgrund) {
        do throws(Plattenfehler) {
            try schritt()
        } catch {
            throw .platte(error)
        }
    }

    /// Eine Kopie unter eigenem Namen, bevor zum ersten Mal im neuen Format geschrieben wird.
    private mutating func sichereAltesFormat() throws(Schreibgrund) {
        guard let alt = altesFormat else {
            return
        }
        let stammDerKopie = "\(name)-format-\(alt.nummer)"
        for versuch in 1...Self.hoechstensNamen {
            let kopie = nummeriert(stammDerKopie, versuch)
            switch platte.lies(kopie) {
            case .inhalt(alt.daten):
                altesFormat = nil
                return
            case .inhalt:
                continue
            case .fehler(let fehler):
                throw .platte(fehler)
            case .fehlt:
                let entwurfDerKopie = "\(name)-format.neu"
                try schreibeGeprueft(alt.daten, in: entwurfDerKopie)
                try anDerPlatte { () throws(Plattenfehler) in
                    try platte.benenneUm(entwurfDerKopie, in: kopie)
                }
                altesFormat = nil
                return
            }
        }
        throw .platte(Plattenfehler(art: .gibtEsSchon, nummer: 0))
    }

    /// Macht aus der Hauptdatei den juengsten frueheren Stand. Die Hauptdatei selbst bleibt dabei stehen.
    private func rueckeWeiter(_ vorher: Data?, jetzt: Zeitpunkt) throws(Schreibgrund) {
        guard let vorher else {
            return
        }
        // Gesperrte Plaetze bleiben, wie sie sind. Es geht mit den uebrigen weiter.
        let benutzbar = (0...fruehereStaende).dropFirst()
            .map { Fund(platz: $0, lesung: platte.lies(datei($0))) }
            .filter { !$0.istGesperrt }
        guard let erster = benutzbar.first else {
            return
        }
        // Ein frueherer Versuch ist nach diesem Schritt gescheitert. Nicht noch einmal weiterruecken.
        guard erster.lesung != .inhalt(vorher) else {
            return
        }
        // Nur bis zur ersten Luecke ruecken, sonst fiele hinten ein Stand grundlos hinaus.
        let luecke = benutzbar.firstIndex { $0.lesung == .fehlt }
        let betroffen = luecke.map { benutzbar.prefix(through: $0) } ?? benutzbar[...]
        if let letzter = betroffen.last, case .inhalt(let daten) = letzter.lesung, !istLesbar(daten) {
            try anDerPlatte { () throws(Plattenfehler) in
                _ = try legeBeiseite(letzter.platz, jetzt: jetzt)
            }
        }
        try schreibeGeprueft(vorher, in: entwurf(1))
        try anDerPlatte { () throws(Plattenfehler) in
            // Von hinten nach vorne, damit nie zwei Staende um einen Namen streiten.
            for (ziel, quelle) in zip(betroffen.dropFirst(), betroffen).reversed() {
                try platte.ersetze(datei(ziel.platz), durch: datei(quelle.platz))
            }
            try platte.ersetze(datei(erster.platz), durch: entwurf(1))
        }
    }

    /// Beim Tausch kam ein Fehler. Vielleicht hat er trotzdem geklappt, darum nachsehen.
    private mutating func sieheNach(_ daten: Data, vorher: Data?, fehler: Plattenfehler) -> Schreibergebnis {
        let lesung = platte.lies(datei(0))
        if lesung == .inhalt(daten) {
            zustand = .bereit(daten)
            return .gespeichert
        }
        let unveraendert = vorher.map { Lesung.inhalt($0) } ?? .fehlt
        if lesung == unveraendert {
            return .nichtGespeichert(.platte(fehler))
        }
        zustand = .nichtGelesen
        return .nichtGespeichert(.ungewiss)
    }
}
