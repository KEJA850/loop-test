import Foundation

/// Die Uhr der Huelle. Im Test ist sie gespielt.
@MainActor
protocol Huellenuhr: AnyObject {
    /// Sekunden, die nie zurueckspringen, auch nicht, wenn jemand die Uhr am iPhone verstellt. Nur fuer Abstaende.
    var sekunden: Double { get }

    /// Wann die App gestartet wurde, auf derselben Uhr. `nil`: nicht bekannt.
    var prozessbeginn: Double? { get }

    /// Was die Uhr am iPhone zeigt. Nur fuer die volle Minute und fuer `jetzt` in eigenen Auftraegen.
    var wanduhr: Date { get }

    /// Meldet sich einmal, nie frueher. Abbestellen gibt es nicht, der Empfaenger prueft selbst, ob es noch gilt.
    func wecke(in sekunden: Double, _ tu: @escaping @MainActor () -> Void)
}

/// Eine Wartezeit, die nur zaehlt, solange die App ganz vorne ist (bruecke.md 7: „gezaehlt nur im Vordergrund“).
@MainActor
final class Vordergrundfrist {
    private let uhr: any Huellenuhr
    private let abgelaufen: @MainActor () -> Void
    /// Was noch bleibt. `nil`: Es laeuft keine.
    private var rest: Double?
    /// Seit wann sie gerade zaehlt. `nil`: angehalten.
    private var seit: Double?
    private var zaehlt = false
    private var wecker = 0

    /// Kommt der Wecker so viel zu spaet, stand die App selbst still. Dann liegt die Antwort der Seite vielleicht schon da
    /// und ist nur noch nicht gelesen.
    static let stillstand = 0.5
    static let nachsicht = 1.0

    init(_ uhr: any Huellenuhr, abgelaufen: @escaping @MainActor () -> Void) {
        self.uhr = uhr
        self.abgelaufen = abgelaufen
    }

    var laeuft: Bool {
        rest != nil
    }

    func setze(_ sekunden: Double) {
        rest = sekunden
        seit = zaehlt ? uhr.sekunden : nil
        stelle()
    }

    /// Laeuft sie, bleiben danach wenigstens so viele Sekunden.
    func lassWenigstens(_ sekunden: Double) {
        guard let rest = nochUebrig else {
            return
        }
        setze(max(rest, sekunden))
    }

    func loesche() {
        rest = nil
        seit = nil
        wecker += 1
    }

    /// Ist die App nicht vorne oder ist die Seite verdeckt, bleibt sie stehen.
    func zaehle(_ jetzt: Bool) {
        guard jetzt != zaehlt else {
            return
        }
        rest = nochUebrig
        zaehlt = jetzt
        seit = jetzt && rest != nil ? uhr.sekunden : nil
        stelle()
    }

    private var nochUebrig: Double? {
        guard let rest else {
            return nil
        }
        return seit.map { rest - (uhr.sekunden - $0) } ?? rest
    }

    private func stelle() {
        wecker += 1
        guard seit != nil, let rest = nochUebrig else {
            return
        }
        let nummer = wecker
        let faellig = uhr.sekunden + max(0, rest)
        uhr.wecke(in: max(0, rest)) { [weak self] in
            self?.klingle(nummer, faellig: faellig)
        }
    }

    private func klingle(_ nummer: Int, faellig: Double) {
        guard nummer == wecker else {
            return
        }
        if uhr.sekunden - faellig > Self.stillstand {
            setze(Self.nachsicht)
            return
        }
        loesche()
        abgelaufen()
    }
}

/// Jede volle Minute, solange die App zu sehen ist.
@MainActor
final class Minutentakt {
    private let uhr: any Huellenuhr
    private let tu: @MainActor () -> Void
    private var nummer = 0

    init(_ uhr: any Huellenuhr, _ tu: @escaping @MainActor () -> Void) {
        self.uhr = uhr
        self.tu = tu
    }

    func starte() {
        nummer += 1
        stelle(nummer)
    }

    func halte() {
        nummer += 1
    }

    private func stelle(_ gestellt: Int) {
        let sekunde = uhr.wanduhr.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
        // Ein wenig nach der vollen Minute, nie davor. Sonst staende noch die alte da, bis zur naechsten.
        uhr.wecke(in: 60 - sekunde + 0.02) { [weak self] in
            guard let self, gestellt == self.nummer else {
                return
            }
            self.stelle(gestellt)
            self.tu()
        }
    }
}
