import UIKit

/// Schreibt jede Meldung auf, die iOS dem Fenster oder einer Fläche macht, und zählt, was zählte.
@MainActor
final class Meldebuch: Fingerempfaenger {
    private(set) var runde = Runde()
    private(set) var zahlen: [Zahl] = []
    /// Wird mit dem Namen der Fläche gerufen, sobald ein Finger auf ihr aufsetzt.
    var beimAufsetzen: (String) -> Void = { _ in }
    var beimZaehlen: (String) -> Void = { _ in }
    /// Gerade liegt etwas über allem.
    var bedeckt = false

    private let uhr: Fingeruhr
    private let start: Double
    private var nummern: [ObjectIdentifier: Int] = [:]
    private var letzteNummer = 0
    /// Je liegendem Finger seine Stelle in `runde.beruehrungen`, und wo die Fläche beim Aufsetzen lag
    private var offen: [Int: (stelle: Int, flaeche: CGRect, beginn: CGPoint)] = [:]
    private var folge = Zeichenfolge()
    private var zeichenAb = 0
    private(set) var zuletzt = 0.0

    init(_ uhr: Fingeruhr) {
        self.uhr = uhr
        start = uhr.wachzeit()
    }

    var liegt: Bool { !offen.isEmpty }
    /// Sekunden, seit der letzte Finger etwas tat
    var stille: Double { jetzt - zuletzt }
    private var jetzt: Double { uhr.wachzeit() - start }

    func beginne(_ art: String) {
        runde = Runde(art: art)
        offen = [:]
        nummern = [:]
        folge.leere()
        zeichenAb = 0
        zuletzt = jetzt
    }

    func schliesse(haengend: [String], gerollt: Double) -> Runde {
        runde.haengend = haengend
        runde.gerollt = gerollt
        return runde
    }

    func esGeschieht(_ was: String) {
        runde.lagDabei = liegt
        schreibe("jetzt: \(was), Finger liegt: \(liegt ? "ja" : "nein")")
    }

    func esSteht() {
        runde.steht = true
        schreibe("present fertig")
    }

    func schreibe(_ text: String) {
        // Eine Grenze, damit eine Schleife von Meldungen das Schild nicht sprengt.
        guard runde.zeilen.count < 400 else { return }
        runde.zeilen.append(String(Int((jetzt * 1000).rounded())) + " ms " + text)
    }

    // MARK: Vom Fenster

    /// Vor allen anderen: So kennt jeder Finger seine Nummer, bevor eine Fläche von ihm erfährt.
    func vomFenster(_ ereignis: UIEvent, _ fenster: UIWindow, _ fenstername: String) {
        for finger in (ereignis.allTouches ?? []).sorted(by: { $0.timestamp < $1.timestamp }) where finger.window === fenster || finger.window == nil {
            let nummer = nummer(finger)
            switch finger.phase {
            case .began: beginnt(finger, nummer, fenstername)
            case .moved: wandert(finger, nummer)
            case .ended: endet(finger, nummer, "los", fenstername)
            case .cancelled: endet(finger, nummer, "weg", fenstername)
            default: break
            }
        }
    }

    private func beginnt(_ finger: UITouch, _ nummer: Int, _ fenstername: String) {
        zuletzt = jetzt
        // Kommt ein zweiter Finger dazu, kann der erste noch einmal als neu in der Meldung stehen.
        guard offen[nummer] == nil else { return }
        let ort = finger.location(in: nil), knopf = finger.view as? Fingerknopf
        let spaet = uhr.wachzeit() - finger.timestamp
        offen[nummer] = (runde.beruehrungen.count, knopf.map { $0.convert($0.bounds, to: nil) } ?? .zero, ort)
        runde.beruehrungen.append(Beruehrung(
            finger: nummer, flaeche: knopf?.name ?? "", x: Double(ort.x), y: Double(ort.y), auf: finger.timestamp - start, spaet: spaet, bedeckt: bedeckt
        ))
        schreibe("Fenster „\(fenstername)“: Finger \(nummer) began auf \(knopf.map { "„" + $0.name + "“" } ?? "keiner Fläche") bei \(Int(ort.x)), \(Int(ort.y)), \(Int(spaet * 1000)) ms alt")
        if let knopf { beimAufsetzen(knopf.name) }
    }

    private func wandert(_ finger: UITouch, _ nummer: Int) {
        zuletzt = jetzt
        guard let (stelle, _, beginn) = offen[nummer] else { return }
        let ort = finger.location(in: nil), x = Double(ort.x - beginn.x), y = Double(ort.y - beginn.y)
        if runde.beruehrungen[stelle].gewandert == 0 { schreibe("Fenster: Finger \(nummer) moved, zum ersten Mal") }
        runde.beruehrungen[stelle].gewandert = max(runde.beruehrungen[stelle].gewandert, 0.001, (x * x + y * y).squareRoot())
    }

    private func endet(_ finger: UITouch, _ nummer: Int, _ ende: String, _ fenstername: String) {
        zuletzt = jetzt
        nummern[ObjectIdentifier(finger)] = nil
        schreibe("Fenster „\(fenstername)“: Finger \(nummer) \(ende == "los" ? "ended" : "cancelled")\(finger.view == nil ? ", ohne Ansicht" : "")\(finger.window == nil ? ", ohne Fenster" : "")")
        guard let (stelle, flaeche, _) = offen.removeValue(forKey: nummer) else { return }
        runde.beruehrungen[stelle].ende = ende
        runde.beruehrungen[stelle].bis = finger.timestamp - start
        runde.beruehrungen[stelle].dort = flaeche.contains(finger.location(in: nil))
    }

    /// Meldet iOS zu einem Finger nichts mehr, liegt er hier noch.
    func vergissLiegende() {
        for nummer in offen.keys.sorted() { schreibe("Finger \(nummer): iOS meldete kein Ende") }
        offen = [:]
    }

    // MARK: Von den Flächen

    func nummer(_ finger: UITouch) -> Int {
        if finger.phase != .began, let da = nummern[ObjectIdentifier(finger)] { return da }
        if finger.phase == .began, let da = nummern[ObjectIdentifier(finger)], offen[da] != nil { return da }
        letzteNummer += 1
        nummern[ObjectIdentifier(finger)] = letzteNummer
        return letzteNummer
    }

    func aufgesetzt(_ knopf: Fingerknopf, _ finger: Int, um: Double?) {
        if um == nil { schreibe("„\(knopf.name)“: Finger \(finger) ohne brauchbare Zeit") }
        if knopf.name.count == 1 { folge.auf(finger, knopf.name) }
    }

    func weggezogen(_ knopf: Fingerknopf, _ finger: Int) {
        schreibe("„\(knopf.name)“: Finger \(finger) weggezogen")
    }

    func geendet(_ knopf: Fingerknopf, _ finger: Int?, _ urteil: Urteil) {
        schreibe("„\(knopf.name)“: Finger \(finger.map(String.init) ?? "keiner"), \(urteil.text)")
        if let finger, knopf.name.count == 1 { folge.los(finger, zaehlt: urteil.ja) }
    }

    func notiere(_ knopf: Fingerknopf, _ text: String) {
        schreibe("„\(knopf.name)“: \(text)")
    }

    func zaehle(_ name: String) {
        runde.gezaehlt[name, default: 0] += 1
        beimZaehlen(name)
    }

    // MARK: Zahlen

    /// Nach einer Pause ist die Zahl zu Ende. `soll` kommt nur aus den Meldungen ans Fenster, die Flächen haben damit nichts zu tun:
    /// Es zählt, wer auf seiner Taste losließ, und wer noch lag, als der nächste aufsetzte.
    func schliesseZahl() {
        guard !liegt, stille > 0.4, runde.beruehrungen.count > zeichenAb else { return }
        let alle = runde.beruehrungen[zeichenAb...].filter { $0.flaeche.count == 1 }
        let finger = alle.filter { einer in
            einer.ende == "los" && einer.dort || alle.contains { $0.auf > einer.auf && $0.auf < einer.bis ?? .infinity }
        }
        zahlen.append(Zahl(text: folge.text, soll: finger.sorted { ($0.auf, $0.finger) < ($1.auf, $1.finger) }.map(\.flaeche).joined()))
        zeichenAb = runde.beruehrungen.count
        folge.leere()
    }
}

/// Sieht jeden Finger, bevor iOS ihn verteilt.
final class Meldefenster: UIWindow {
    private let name: String
    private let buch: Meldebuch

    init(_ szene: UIWindowScene, _ name: String, _ buch: Meldebuch) {
        self.name = name
        self.buch = buch
        super.init(windowScene: szene)
    }

    required init?(coder: NSCoder) { return nil }

    override func sendEvent(_ event: UIEvent) {
        if event.type == .touches { buch.vomFenster(event, self, name) }
        super.sendEvent(event)
    }
}
