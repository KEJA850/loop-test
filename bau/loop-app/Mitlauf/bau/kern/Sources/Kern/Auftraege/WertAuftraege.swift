import Foundation

extension Protokoll {
    /// Ab wann ein Wert gelten soll: zwischen Testbeginn und jetzt. Dieselbe Minute wie der Testbeginn ist der Testbeginn.
    func geprueftAb(_ gewaehlt: Zeitpunkt, _ lage: Lage) throws(Ablehnung) -> Zeitpunkt {
        let zeit = try lage.geprueft(gewaehlt, feld: "ab", nichtVor: nil)
        guard let testBeginn else {
            return zeit
        }
        guard testBeginn.ganzeMinuten(bis: zeit) >= 0 else {
            throw Ablehnung(.zuAlt, "ab")
        }
        return zeit.nichtVorInDerselbenMinute(testBeginn)
    }

    /// Ob der Hinweis „Neue Uhrzeit am iPhone“ dasteht (bruecke.md 2.3).
    func uhrNeu(_ lage: Lage) -> Bool {
        let iphone = lage.iphoneAbstand
        guard let antwort = merker.uhrAntwort, antwort.iphoneAbstand == iphone else {
            return true
        }
        guard antwort.vomHinweis, !antwort.nachgefragt, antwort.um.dauer(bis: lage.jetzt) >= .stunden(24) else {
            return false
        }
        // Ab hier ist es eine Zeitumstellung oder eine Reise und keine ungenaue Uhr.
        return pumpenuhr.last.map { abs($0.abstand - iphone) >= 15 } ?? false
    }
}

extension Lage {
    /// Abstand des iPhones zur Weltzeit, in Minuten.
    var iphoneAbstand: Int {
        jetzt.abstand.sekunden / 60
    }
}

extension Zeitpunkt {
    /// Abstand zur Weltzeit, in Minuten.
    var abstandInMinuten: Int {
        abstand.sekunden / 60
    }
}

extension Array where Element == Wertzeile {
    /// Die erste Zeile gilt ab Mitternacht, danach aufsteigend und keine Uhrzeit doppelt.
    func pruefe(_ name: Wertname) throws(Ablehnung) {
        let steigt = zip(self, dropFirst()).allSatisfy { $0.ab < $1.ab }
        guard first?.ab == "00:00", steigt else {
            throw Ablehnung(.reihenfolge, "zeilen")
        }
        let passt = allSatisfy { zeile in
            switch name {
            case .korrekturbereich:
                return zeile.zahlen.first ?? 0 <= zeile.zahlen.last ?? 0
            case .maximalerBolus:
                return zeile.zahlen.first ?? 0 > 0
            default:
                return true
            }
        }
        guard passt else {
            throw Ablehnung(.grenze, "zeilen")
        }
    }
}

struct WertSetzen: Handlung {
    static let name = "wert_setzen"
    static let phase = Phase.bereit
    static let nachher = Nachher.werte

    struct Angekuendigt: Codable, Equatable, Sendable {
        /// Was davor wieder gilt, so stand es in der Rueckfrage.
        let giltWieder: [GiltWieder]
    }

    struct GiltWieder: Codable, Equatable, Sendable {
        let ab: Zeitpunkt
        let zeilen: [Wertzeile]
    }

    let name: Wertname
    let ab: Zeitpunkt
    let zeilen: [Wertzeile]
    let angekuendigt: Angekuendigt

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        try zeilen.pruefe(name)
        let alte = p.werte.filter { $0.name == name }
        let neue = Staende.neu(alte, wert: zeilen, ab: try p.geprueftAb(ab, lage), eingabe: lage.jetzt)
        let dazu = neue.dropFirst(alte.count)
        let davor = dazu.dropLast().map { GiltWieder(ab: $0.ab, zeilen: $0.zeilen) }
        guard davor == angekuendigt.giltWieder else {
            throw Ablehnung(.ankuendigung, "gilt_wieder")
        }
        // An den alten Staenden aendert sich hoechstens der Merker. Jeder bleibt an seinem Platz.
        var uebrige = neue.prefix(alte.count)
        p.werte = p.werte.map { $0.name == name ? uebrige.popFirst() ?? $0 : $0 } + dazu
        return nil
    }
}

struct InsulinSetzen: Handlung {
    static let name = "insulin_setzen"
    static let phase = Phase.bereit
    static let nachher = Nachher.werte

    let name: Insulinname
    let ab: Zeitpunkt

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        p.insulin = Staende.neu(p.insulin, wert: name, ab: try p.geprueftAb(ab, lage), eingabe: lage.jetzt)
        return nil
    }
}

struct PumpenuhrSetzen: Handlung {
    static let name = "pumpenuhr_setzen"
    static let phase = Phase.bereit
    static let nachher = Nachher.werte

    enum Weg: String, Codable, Sendable {
        case einstellungen
        /// Die Antwort auf „Neue Uhrzeit am iPhone“.
        case hinweis
    }

    /// Weiter kann eine Uhr mit 24 Stunden nicht danebenliegen, in Minuten.
    static let weiteste = 720

    let abstand: Int
    /// `nil`: ab `beantwortet`, nicht ab dem Speichern.
    @OderNull var ab: Zeitpunkt?
    let beantwortet: Zeitpunkt
    let weg: Weg

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        guard abs(abstand - lage.iphoneAbstand) <= Self.weiteste else {
            throw Ablehnung(.grenze, "abstand")
        }
        _ = try lage.geprueft(beantwortet, feld: "beantwortet", nichtVor: nil)
        let bisher = p.pumpenuhr.last?.abstand
        let ab = try p.geprueftAb(ab ?? beantwortet, lage)
        let merker = neuerMerker(p, bisher: bisher, lage)
        if weg == .einstellungen {
            p.pumpenuhr = Staende.neu(p.pumpenuhr, wert: abstand, ab: ab, eingabe: lage.jetzt)
        } else if abstand != bisher {
            // Eine Antwort auf den Hinweis ist nie eine Berichtigung: Die Zeit davor bleibt, wie sie war (T12).
            p.pumpenuhr.append(Pumpenuhrstand(abstand: abstand, ab: ab, eingabe: lage.jetzt, nur: false))
        }
        p.merker.uhrAntwort = merker
        return nil
    }

    /// Hat sie in den Einstellungen nur nachgesehen, bleibt der alte Merker. Sonst ist es eine neue Antwort.
    private func neuerMerker(_ p: Protokoll, bisher: Int?, _ lage: Lage) -> Merker.UhrAntwort {
        // Nicht der Abstand beim Speichern: Sprang das iPhone dazwischen, muss der Hinweis wiederkommen.
        let damals = beantwortet.abstandInMinuten
        let alt = p.merker.uhrAntwort
        if weg == .einstellungen, let alt, alt.iphoneAbstand == damals, abstand == bisher, !p.uhrNeu(lage) {
            return alt
        }
        let schonGefragt = alt.map { $0.vomHinweis && $0.iphoneAbstand == damals } ?? false
        return Merker.UhrAntwort(
            um: lage.jetzt,
            iphoneAbstand: damals,
            vomHinweis: weg == .hinweis,
            nachgefragt: weg == .hinweis && schonGefragt
        )
    }
}
