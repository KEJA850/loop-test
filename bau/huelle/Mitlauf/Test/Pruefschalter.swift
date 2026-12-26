#if PRUEFBAU
import Foundation
import Kern

// Absichtliche Fehler fuer den Pruefbau (T21a). In der Fassung `test` gibt es diese Datei nicht.
// Welche es braucht, steht in bau/am-iphone-pruefen.md, ganz unten.

/// Merkt sich etwas ueber einen App-Start hinweg. In der App sind es die UserDefaults.
protocol Merkzettel: AnyObject, Sendable {
    func zahl(_ name: String) -> Int
    func setze(_ zahl: Int, _ name: String)
}

final class Merkzettelblock: Merkzettel, @unchecked Sendable {
    private let ablage: UserDefaults

    init(_ ablage: UserDefaults = .standard) {
        self.ablage = ablage
    }

    func zahl(_ name: String) -> Int {
        ablage.integer(forKey: "pruefbau." + name)
    }

    func setze(_ zahl: Int, _ name: String) {
        ablage.set(zahl, forKey: "pruefbau." + name)
        // Gleich danach wird die App vielleicht weggewischt oder beendet sich selbst.
        ablage.synchronize()
    }
}

/// Fehler auf der Platte. Der Kern fragt aus seiner eigenen Warteschlange.
final class Plattenschalter: @unchecked Sendable {
    /// Wo die App mitten in einer Buchung endet.
    enum Ende: Int, CaseIterable, Sendable {
        case nie
        /// Noch nichts ist geschrieben.
        case vorDemSchreiben
        /// Der neue Stand liegt unter anderem Namen da und zaehlt noch nicht.
        case nachDemEntwurf
        /// Gebucht. Die Seite weiss noch nichts davon.
        case nachDemErsetzen

        var name: String {
            switch self {
            case .nie: return "nie"
            case .vorDemSchreiben: return "vor dem Schreiben"
            case .nachDemEntwurf: return "mitten im Schreiben"
            case .nachDemErsetzen: return "gleich nach dem Speichern"
            }
        }
    }

    private let schloss = NSLock()
    private let zettel: any Merkzettel
    private let beende: @Sendable () -> Void
    private var ende = Ende.nie
    /// So viele Buchungen laesst er davor noch durch. Loops Zahl ist die zweite nach der Dosis.
    private var davor = 0

    /// - Parameter beende: beendet die App sofort, ohne etwas aufzuraeumen, wie iOS es auch taete.
    init(_ zettel: any Merkzettel, beende: @escaping @Sendable () -> Void) {
        self.zettel = zettel
        self.beende = beende
    }

    /// So oft scheitert das Speichern noch. Gilt auch nach einem Neustart weiter.
    var scheitertNoch: Int {
        get {
            schloss.lock()
            defer { schloss.unlock() }
            return zettel.zahl("speichern_scheitert")
        }
        set {
            schloss.lock()
            defer { schloss.unlock() }
            zettel.setze(max(0, newValue), "speichern_scheitert")
        }
    }

    var naechstesEnde: Ende {
        schloss.lock()
        defer { schloss.unlock() }
        return ende
    }

    func beendeBei(_ ende: Ende, nach davor: Int = 0) {
        schloss.lock()
        defer { schloss.unlock() }
        self.ende = ende
        self.davor = davor
    }

    fileprivate func mussScheitern() -> Bool {
        schloss.lock()
        defer { schloss.unlock() }
        let noch = zettel.zahl("speichern_scheitert")
        guard noch > 0 else {
            return false
        }
        zettel.setze(noch - 1, "speichern_scheitert")
        return true
    }

    fileprivate func kommtVorbei(_ stelle: Ende) {
        schloss.lock()
        let trifft = ende == stelle && davor == 0
        if ende == stelle, davor > 0 {
            davor -= 1
        }
        schloss.unlock()
        if trifft {
            beende()
        }
    }
}

/// Laesst eine Suche nach dem Sensor als abgelaufen gelten. Der Kern fragt aus seiner eigenen Warteschlange.
final class Suchschalter: @unchecked Sendable {
    /// Etwas laenger als die 15 Minuten, nach denen „Kein Sensor gefunden“ dasteht (bruecke.md 4.1).
    private static let vorbei: TimeInterval = 16 * 60

    private let schloss = NSLock()
    private var abgelaufen: Date?

    func lassAblaufen(_ beginn: Date) {
        schloss.lock()
        defer { schloss.unlock() }
        abgelaufen = beginn
    }

    /// Nur genau diese Suche. „Nochmal suchen“ hat einen neuen Beginn.
    func beginn(_ seit: Date?) -> Date? {
        schloss.lock()
        defer { schloss.unlock() }
        guard let seit, seit == abgelaufen else {
            return seit
        }
        return seit.addingTimeInterval(-Self.vorbei)
    }
}

/// Die Platte des Kerns, mit Fehlern nur beim Protokoll. Die angefangene Eingabe wird weiter gesichert.
final class Stoerplatte: Platte {
    static let entwurf = "protokoll.neu"
    static let hauptdatei = "protokoll.json"

    private let platte: any Platte
    private let schalter: Plattenschalter

    init(_ platte: any Platte, _ schalter: Plattenschalter) {
        self.platte = platte
        self.schalter = schalter
    }

    func lies(_ name: String) -> Lesung {
        platte.lies(name)
    }

    func schreibe(_ inhalt: Data, in name: String) throws(Plattenfehler) {
        guard name == Self.entwurf else {
            try platte.schreibe(inhalt, in: name)
            return
        }
        schalter.kommtVorbei(.vorDemSchreiben)
        if schalter.mussScheitern() {
            throw Plattenfehler(art: .voll, nummer: 28)
        }
        try platte.schreibe(inhalt, in: name)
        schalter.kommtVorbei(.nachDemEntwurf)
    }

    func ersetze(_ ziel: String, durch quelle: String) throws(Plattenfehler) {
        try platte.ersetze(ziel, durch: quelle)
        if ziel == Self.hauptdatei {
            schalter.kommtVorbei(.nachDemErsetzen)
        }
    }

    func benenneUm(_ alt: String, in neu: String) throws(Plattenfehler) {
        try platte.benenneUm(alt, in: neu)
    }

    func entferne(_ name: String) throws(Plattenfehler) {
        try platte.entferne(name)
    }

    func sichereOrdner() throws(Plattenfehler) {
        try platte.sichereOrdner()
    }

    func haengeAn(_ inhalt: Data, an name: String) throws(Plattenfehler) {
        try platte.haengeAn(inhalt, an: name)
    }
}

/// Baut die Dateien, ausser sie sollen scheitern.
@MainActor
final class Stoerbau: Dateibau {
    private let bau: any Dateibau
    private let schalter: Pruefschalter

    init(_ bau: any Dateibau, _ schalter: Pruefschalter) {
        self.bau = bau
        self.schalter = schalter
    }

    func baue(_ fertig: @escaping @MainActor ([URL]?) -> Void) {
        if schalter.dateiScheitert > 0 {
            schalter.dateiScheitert -= 1
            fertig(nil)
        } else {
            bau.baue(fertig)
        }
    }

    func brichAb() {
        bau.brichAb()
    }

    func verbinde(_ kern: Kern) {
        bau.verbinde(kern)
    }
}

/// Fehler auf dem Weg zwischen Seite und Kern.
@MainActor
final class Pruefschalter {
    let platte: Plattenschalter
    let suche = Suchschalter()
    /// So viele Sekunden kommt jede Antwort zu spaet.
    var verzoegerung = 0.0
    var verschluckeAntworten = 0
    /// So oft sagt die Seite, dass sie nicht zeichnen kann.
    var zeichnenScheitert = 0
    /// Nach der naechsten Rueckkehr kommt von der Seite nichts mehr an.
    var stummNachRueckkehr = false
    /// So oft sagt der Kern angeblich, dass sein Waechter gegriffen hat. Gebucht wird dabei nichts.
    var waechterGreift = 0
    /// So oft laesst sich die Datendatei nicht bauen.
    var dateiScheitert = 0
    /// Eine laufende Suche endet, sobald die App im Hintergrund ist.
    var sucheEndetHinten = false
    /// Bekommt jeden Stand, bevor er zur Seite geht. Nur Lauf D2 liest mit.
    var mitleser: ((String) -> Void)?
    /// So oft kennt die Seite angeblich nur einen alten Stand.
    var veraltet = 0
    private let uhr: any Huellenuhr
    private var stumm = false
    /// Auftraege, auf die der Waechter angeblich anspringt, mit ihrem Namen.
    private var abgefangen: [UUID: String] = [:]
    private var wartende: [(faellig: Double, tu: @MainActor () -> Void)] = []

    init(uhr: any Huellenuhr, zettel: any Merkzettel = Merkzettelblock(), beende: (@Sendable () -> Void)? = nil) {
        self.uhr = uhr
        platte = Plattenschalter(zettel, beende: beende ?? { raise(SIGKILL) })
    }

    // MARK: Vom Kern zur Seite

    /// Macht aus der Antwort auf `stand_holen` die, die der Kern gaebe, wenn sein Waechter greift (bruecke.md 3.3).
    func umgeschrieben(_ text: String, _ kopf: Standkopf?) -> (String, Standkopf?) {
        guard let nummer = kopf?.antwort?.nummer, let auftrag = abgefangen.removeValue(forKey: nummer) else {
            return (text, kopf)
        }
        let neu = geaendert(text) { felder in
            var antwort = felder["antwort"] as? [String: Any] ?? [:]
            antwort["auftrag"] = auftrag
            antwort["ok"] = false
            antwort["grund"] = "speichern"
            antwort["was"] = "waechter: nur im Prüfbau"
            felder["antwort"] = antwort
        }
        return (neu, Standkopf(neu))
    }

    /// Auch Wuensche gehen hier durch, damit sie nie vor der Antwort ankommen.
    func zurSeite(_ kopf: Standkopf?, _ tu: @escaping @MainActor () -> Void) {
        let istAntwort = kopf?.anlass == "antwort"
        if istAntwort, verschluckeAntworten > 0 {
            verschluckeAntworten -= 1
            return
        }
        let jetzt = uhr.sekunden
        let faellig = max(wartende.last?.faellig ?? jetzt, jetzt + (istAntwort ? verzoegerung : 0))
        guard faellig > jetzt || !wartende.isEmpty else {
            tu()
            return
        }
        wartende.append((faellig, tu))
        uhr.wecke(in: faellig - jetzt) { [weak self] in
            self?.lassDurch()
        }
    }

    private func lassDurch() {
        while let erste = wartende.first, erste.faellig <= uhr.sekunden + 0.001 {
            wartende.removeFirst()
            erste.tu()
        }
    }

    // MARK: Von der Seite zum Kern

    func istZurueck() {
        if stummNachRueckkehr {
            stummNachRueckkehr = false
            stumm = true
        }
    }

    func neueSeite() {
        stumm = false
    }

    /// `nil`: kommt nie an.
    func vonDerSeite(_ text: String) -> String? {
        guard !stumm else {
            return nil
        }
        if zeichnenScheitert > 0, Auftragskopf(text)?.auftrag == "gezeichnet" {
            zeichnenScheitert -= 1
            // Kleiner als jede Antwort auf `laden`: So sieht es aus, wenn sie den Stand nie nehmen konnte.
            return geaendert(text) { $0["inhalt"] = ["laufend": 1, "ok": false, "zeichen": 0] as [String: Any] }
        }
        if waechterGreift > 0, let kopf = Auftragskopf(text), text.contains("\"basis\"") {
            // Der Kern bekommt ihn nie, sonst waere er gebucht. Er schickt nur den Stand, mit derselben Nummer.
            waechterGreift -= 1
            abgefangen[kopf.nummer] = kopf.auftrag
            return geaendert(text) { felder in
                felder["auftrag"] = "stand_holen"
                felder["inhalt"] = ["warum": "alt"]
                felder["basis"] = nil
                felder["danach"] = nil
            }
        }
        if veraltet > 0 {
            return geaendert(text) { felder in
                if let basis = felder["basis"] as? Int {
                    self.veraltet -= 1
                    felder["basis"] = basis - 1
                }
            }
        }
        return text
    }

    private func geaendert(_ text: String, _ aendere: (inout [String: Any]) -> Void) -> String {
        guard var felder = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] else {
            return text
        }
        aendere(&felder)
        guard let neu = try? JSONSerialization.data(withJSONObject: felder) else {
            return text
        }
        return String(decoding: neu, as: UTF8.self)
    }
}
#endif
