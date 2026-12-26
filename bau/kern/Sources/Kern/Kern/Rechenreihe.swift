import Foundation

/// Wer gerade bei Loop dran ist (bruecke.md 5).
///
/// Abgleiche und Rechnungen laufen in einer eigenen Reihe, immer nur einer zugleich, neben der Warteschlange der
/// Auftraege. Hier steht nur, was als Naechstes kommt und wann Schluss ist. Gerechnet und gelesen wird woanders.
struct Rechenreihe {
    enum Arbeit: Equatable {
        case abgleich
        case rechnung(UUID)
    }

    /// Laenger rechnet Loop nie. Gezaehlt ab dem Beginn, nicht ab dem Speichern.
    static let rechenfrist = Dauer.sekunden(10)
    /// Kommt eine Rechnung so lange nicht dran, gibt es keine Zahl.
    static let wartefrist = Dauer.sekunden(30)
    /// So lange wartet Loops Zahl hoechstens auf den Abgleich danach.
    static let abgleichfrist = Dauer.sekunden(5)

    private struct Rechnung {
        let nummer: Int
        /// Ab wann sie wartet.
        let seit: Dauer
    }

    private struct Laufende {
        let arbeit: Arbeit
        let beginn: Dauer
        /// Diesen Stand hat der Abgleich gelesen.
        let gelesenBei: Int
        /// Damit eine Antwort, die viel zu spaet kommt, nicht als die von jetzt gilt.
        let lauf: Int
    }

    private var rechnungen: [UUID: Rechnung] = [:]
    private var letzteNummer = 0
    private var reihe: ArraySlice<Arbeit> = []
    private var laufende: Laufende?
    private var letzterLauf = 0
    /// Wie oft ein Abgleich verlangt wurde. Die Standnummer reicht dafuer nicht: Scheitert das Schreiben von
    /// Loops Zahl, bleibt sie gleich, und trotzdem gehoert die Dosis ab jetzt in Loops Speicher.
    private var verlangt = 0
    private var abgeglichenBis = -1
    /// Eine Zahl steht schon auf der Platte und wartet nur noch auf den Abgleich.
    private var zahlSeit: Dauer?

    // MARK: Was gerade ist

    /// Eintraege, fuer die eine Rechnung laeuft oder wartet.
    var rechnende: Set<UUID> {
        Set(rechnungen.keys)
    }

    /// Welche Rechnung zu welchem Eintrag gehoert, die aelteste zuerst.
    var nummern: [(id: UUID, nummer: Int)] {
        rechnungen.map { ($0.key, $0.value.nummer) }.sorted { $0.nummer < $1.nummer }
    }

    /// Die Rechnung, die gerade bei Loop laeuft.
    var rechnetGerade: UUID? {
        guard case .rechnung(let id)? = laufende?.arbeit else {
            return nil
        }
        return id
    }

    /// Enthaelt der letzte gelungene Abgleich jede Aenderung, und ist nichts zu rechnen?
    var istAbgeglichen: Bool {
        rechnungen.isEmpty && abgeglichenBis >= verlangt
    }

    func istGefragt(_ id: UUID, nummer: Int) -> Bool {
        rechnungen[id]?.nummer == nummer
    }

    /// Nichts laeuft, und nichts wartet.
    var istLeer: Bool {
        laufende == nil && reihe.isEmpty
    }

    // MARK: Anstellen

    /// Etwas ist gebucht, das Loop noch nicht kennt.
    mutating func verlangeAbgleich() {
        verlangt += 1
    }

    /// Wartet schon ein Abgleich, kommt kein zweiter dazu.
    mutating func stelleAn(_ arbeit: Arbeit) {
        if !reihe.contains(arbeit) {
            reihe.append(arbeit)
        }
    }

    /// Gleich beim Buchen, noch vor der Antwort: Ab jetzt zaehlt `rechnet`.
    mutating func merke(_ id: UUID, jetzt: Dauer) {
        letzteNummer += 1
        rechnungen.updateValue(Rechnung(nummer: letzteNummer, seit: jetzt), forKey: id)
    }

    // MARK: Drankommen

    enum Beginn: Equatable {
        case abgleich(lauf: Int)
        case rechnung(UUID, nummer: Int)
    }

    /// Nimmt das Naechste, falls gerade nichts laeuft.
    mutating func beginne(jetzt: Dauer) -> Beginn? {
        guard laufende == nil else {
            return nil
        }
        while let arbeit = reihe.popFirst() {
            letzterLauf += 1
            let neue = Laufende(arbeit: arbeit, beginn: jetzt, gelesenBei: verlangt, lauf: letzterLauf)
            switch arbeit {
            case .abgleich:
                laufende = neue
                return .abgleich(lauf: letzterLauf)
            case .rechnung(let id):
                // Ist ihre Zeit in der Reihe schon um, gibt es nichts mehr zu rechnen.
                if let rechnung = rechnungen[id] {
                    laufende = neue
                    return .rechnung(id, nummer: rechnung.nummer)
                }
            }
        }
        return nil
    }

    enum NachAbgleich: Equatable {
        /// Eine Zahl hat auf ihn gewartet und muss jetzt hinaus.
        case zahl
        case nichts
        /// Dieser Lauf ist laengst nicht mehr dran. Nichts daraus gilt.
        case veraltet
    }

    /// Der Abgleich ist zurueck.
    mutating func abgleichFertig(lauf: Int, gelungen: Bool) -> NachAbgleich {
        guard let laufende, laufende.lauf == lauf, laufende.arbeit == .abgleich else {
            return .veraltet
        }
        self.laufende = nil
        if gelungen {
            abgeglichenBis = laufende.gelesenBei
        }
        let wartete = zahlSeit != nil
        zahlSeit = nil
        return wartete ? .zahl : .nichts
    }

    /// Die Rechnung ist vorbei, mit oder ohne Zahl. Der Abgleich danach kommt vor der naechsten Rechnung.
    mutating func rechnungVorbei(_ id: UUID, jetzt: Dauer) {
        rechnungen.removeValue(forKey: id)
        if laufende?.arbeit == .rechnung(id) {
            laufende = nil
        }
        // Auch wenn sich die Zahl nicht schreiben liess: Ab jetzt gehoert die Dosis in Loops Speicher.
        verlangt += 1
        zahlSeit = jetzt
        reihe = [.abgleich] + reihe.filter { $0 != .abgleich }
    }

    // MARK: Fristen

    /// Rechnungen, deren Zeit um ist.
    func abgelaufene(jetzt: Dauer) -> [(id: UUID, nummer: Int)] {
        rechnungen
            .filter { id, rechnung in ende(id, rechnung) < jetzt }
            .sorted { $0.value.nummer < $1.value.nummer }
            .map { ($0.key, $0.value.nummer) }
    }

    private func ende(_ id: UUID, _ rechnung: Rechnung) -> Dauer {
        guard let laufende, laufende.arbeit == .rechnung(id) else {
            return rechnung.seit.plus(Self.wartefrist)
        }
        return laufende.beginn.plus(Self.rechenfrist)
    }

    /// Dauert der Abgleich zu lange, geht die Zahl ohne ihn hinaus.
    mutating func zahlMussHinaus(jetzt: Dauer) -> Bool {
        guard let zahlSeit, zahlSeit.plus(Self.abgleichfrist) < jetzt else {
            return false
        }
        self.zahlSeit = nil
        return true
    }

    /// Wann das naechste Mal nachzusehen ist. `nil`: Es laeuft keine Frist.
    var naechsteFrist: Dauer? {
        let alle = rechnungen.map { ende($0.key, $0.value) } + [zahlSeit?.plus(Self.abgleichfrist)].compactMap { $0 }
        return alle.min()
    }
}
