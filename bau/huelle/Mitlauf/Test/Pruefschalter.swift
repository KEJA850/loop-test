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

/// Fehler auf dem Weg zwischen Seite und Kern.
@MainActor
final class Pruefschalter {
    let platte: Plattenschalter
    /// So viele Sekunden kommt jede Antwort zu spaet.
    var verzoegerung = 0.0
    var verschluckeAntworten = 0
    /// So oft sagt die Seite, dass sie nicht zeichnen kann.
    var zeichnenScheitert = 0
    /// Nach der naechsten Rueckkehr kommt von der Seite nichts mehr an.
    var stummNachRueckkehr = false
    /// Bekommt jeden Stand, bevor er zur Seite geht. Nur Lauf D2 liest mit.
    var mitleser: ((String) -> Void)?
    /// So oft kennt die Seite angeblich nur einen alten Stand.
    var veraltet = 0
    private let uhr: any Huellenuhr
    private var stumm = false
    private var wartende: [(faellig: Double, tu: @MainActor () -> Void)] = []

    init(uhr: any Huellenuhr, zettel: any Merkzettel = Merkzettelblock(), beende: (@Sendable () -> Void)? = nil) {
        self.uhr = uhr
        platte = Plattenschalter(zettel, beende: beende ?? { raise(SIGKILL) })
    }

    // MARK: Vom Kern zur Seite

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
