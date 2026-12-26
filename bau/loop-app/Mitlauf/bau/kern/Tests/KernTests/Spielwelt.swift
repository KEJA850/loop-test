import Foundation
import XCTest
@testable import Kern

/// Merkt sich alles, was der Kern der Huelle sagt.
final class Spielhuelle: Huelle, @unchecked Sendable {
    private let schloss = NSLock()
    private var _umwelt: Umwelt
    private var _post: [String] = []
    private var _zeilen: [String] = []
    private var _wuensche: [Wunsch] = []
    /// Was schon hinaus war, als der Wunsch kam.
    private var _postBeimWunsch: [Int] = []
    private var _beiWunsch: (@Sendable (Wunsch) -> Void)?

    init(_ umwelt: Umwelt) {
        _umwelt = umwelt
    }

    private func sicher<Ergebnis>(_ tu: () -> Ergebnis) -> Ergebnis {
        schloss.lock()
        defer { schloss.unlock() }
        return tu()
    }

    var umwelt: Umwelt {
        get { sicher { _umwelt } }
        set { sicher { _umwelt = newValue } }
    }

    func anSeite(_ text: String) {
        sicher { _post.append(text) }
    }

    func melde(_ zeile: String) {
        sicher { _zeilen.append(zeile) }
    }

    func erfuelle(_ wunsch: Wunsch) {
        let tu = sicher {
            _wuensche.append(wunsch)
            _postBeimWunsch.append(_post.count)
            return _beiWunsch
        }
        tu?(wunsch)
    }

    /// Was die Huelle gleich mitten im Wunsch tut, noch in der Warteschlange des Kerns.
    var beiWunsch: (@Sendable (Wunsch) -> Void)? {
        get { sicher { _beiWunsch } }
        set { sicher { _beiWunsch = newValue } }
    }

    var zeilen: [String] {
        sicher { _zeilen }
    }

    var wuensche: [Wunsch] {
        sicher { _wuensche }
    }

    /// Was der App-Start wollte, stoert in den meisten Tests nur.
    func vergissWuensche() {
        sicher {
            _wuensche = []
            _postBeimWunsch = []
        }
    }

    var postBeimWunsch: [Int] {
        sicher { _postBeimWunsch }
    }

    /// Alles, was seit dem letzten Mal kam.
    func hole() throws -> [Post] {
        let texte = sicher {
            defer { _post = [] }
            return _post
        }
        return try texte.map(Post.init)
    }
}

/// Ein Stand, wie ihn die Seite bekommt. Jeder wird gleich ganz geprueft.
struct Post {
    let json: JSONWert

    init(_ text: String) throws {
        json = try XCTUnwrap(JSONLeser.lies(Data(text.utf8)), "kein JSON: \(text.prefix(200))")
        if let fehler = try Standpruefer.fehler(json) {
            XCTFail("Der Stand passt nicht: \(fehler)")
        }
    }

    subscript(_ pfad: String) -> JSONWert? {
        json.stelle(pfad)
    }

    var anlass: String? {
        self["anlass"]?.alsText
    }

    var laufend: Int? {
        self["laufend"]?.alsZahl.flatMap { Int(exactly: $0) }
    }
}

extension JSONWert {
    /// `protokoll.eintraege.0.dosis`
    func stelle(_ pfad: String) -> JSONWert? {
        pfad.split(separator: ".").reduce(JSONWert?.some(self)) { wert, teil in
            switch wert {
            case .felder(let felder)?:
                return felder[String(teil)]
            case .liste(let liste)?:
                return Int(teil).flatMap { liste.indices.contains($0) ? liste[$0] : nil }
            default:
                return nil
            }
        }
    }

    var alsText: String? {
        guard case .text(let text) = self else {
            return nil
        }
        return text
    }

    var alsZahl: Double? {
        guard case .zahl(let zahl) = self else {
            return nil
        }
        return zahl
    }

    var alsListe: [JSONWert] {
        guard case .liste(let liste) = self else {
            return []
        }
        return liste
    }
}

/// Dieselben Pruefungen wie `pruefe_stand` in `modell_kern.py`: die Form nach dem Schema, dann was darueber hinaus gilt.
enum Standpruefer {
    private static let vertrag = Result { () throws -> Vertrag in
        let datei = try BeispieleDerBrueckeTests.ordner().appendingPathComponent("bruecke.schema.json")
        let schema = try XCTUnwrap(JSONLeser.lies(try Data(contentsOf: datei)))
        return try XCTUnwrap(Vertrag(regeln: XCTUnwrap(schema.stelle("$defs")).festerText))
    }

    private static let rang = [
        "bluetooth_aus", "bluetooth_verboten", "uhr_falsch", "aenderung_fehlt", "uhr_neu", "laeuft_bald_ab", "zucker_steigt", "senden",
        "update", "mitteilungen_aus",
    ]

    static func fehler(_ n: JSONWert) throws -> String? {
        if let verstoss = try vertrag.get().verstoss(gegen: "stand", n) {
            return "\(verstoss.grund.rawValue) \(verstoss.stelle)"
        }
        let jetzt = try zeit(n, "uhr.jetzt")
        guard n.stelle("uhr.heute")?.alsText == jetzt.tag.text else {
            return "uhr.heute"
        }
        let zonen = n.stelle("uhr.zonen")?.alsListe ?? []
        guard Set(zonen.map { $0.stelle("zone")?.alsText }).count == zonen.count else {
            return "uhr.zonen doppelt"
        }
        for zone in zonen {
            let zeiten = try (zone.stelle("abstaende")?.alsListe ?? []).map { try zeit($0, "ab") }
            guard zip(zeiten, zeiten.dropFirst()).allSatisfy({ $0.istVor($1) }) else {
                return "uhr.zonen Reihenfolge"
            }
        }
        let geltend = try zonen.first?.stelle("abstaende")?.alsListe.last { !(try zeit($0, "ab")).istNach(jetzt) }
        guard geltend?.stelle("abstand")?.alsZahl == Double(jetzt.abstandInMinuten) else {
            return "uhr.zonen Abstand"
        }
        let zustand = n.stelle("zucker.zustand")?.alsText
        if let gemessen = n.stelle("zucker.zeit")?.alsText, jetzt.dauer(bis: try KernTests.zeit(gemessen)) > .minuten(1) {
            return "zucker.zeit"
        }
        if n.stelle("sensor.nicht_gefunden") == .wahrheit(true), ["wert", "tief", "hoch", "waermt"].contains(zustand) {
            return "sensor.nicht_gefunden"
        }
        if let suche = n.stelle("sensor.suche"), suche != .wahrheit(zustand == "suche") {
            return "sensor.suche"
        }
        if let um = n.stelle("wirkt.um")?.alsText {
            let alter = try KernTests.zeit(um).dauer(bis: jetzt)
            guard alter <= .minuten(2), alter >= .minuten(-1) else {
                return "wirkt.um"
            }
        }
        let anlass = n.stelle("anlass")?.alsText ?? ""
        guard (n.stelle("antwort") != .null) == ["laden", "antwort"].contains(anlass) else {
            return "antwort"
        }
        guard (n.stelle("ereignis") != .null) == (anlass == "ereignis") else {
            return "ereignis"
        }
        let lagen = (n.stelle("lagen")?.alsListe ?? []).compactMap(\.alsText)
        guard n.stelle("zustand") != .text("bereit") || n.stelle("hinweis")?.alsText == rang.first(where: lagen.contains) else {
            return "hinweis"
        }
        return protokollfehler(n)
    }

    private static func zeit(_ n: JSONWert, _ pfad: String) throws -> Zeitpunkt {
        try KernTests.zeit(try XCTUnwrap(n.stelle(pfad)?.alsText, pfad))
    }

    private static func protokollfehler(_ n: JSONWert) -> String? {
        guard let p = n.stelle("protokoll"), p != .null else {
            return nil
        }
        func ids(_ liste: String) -> [String] {
            (p.stelle(liste)?.alsListe ?? []).compactMap { $0.stelle("id")?.alsText }
        }
        let alle = ["eintraege", "pumpe", "fingertests", "notizen", "umstaende"].flatMap(ids)
        guard Set(alle).count == alle.count else {
            return "Kennung doppelt"
        }
        let umstaende = ids("umstaende")
        for notiz in p.stelle("notizen")?.alsListe ?? [] {
            if let umstand = notiz.stelle("umstand")?.alsText, !umstaende.contains(umstand) {
                return "notizen.umstand"
            }
        }
        let namen = Set((p.stelle("werte")?.alsListe ?? []).compactMap { $0.stelle("name")?.alsText })
        guard namen == Set(Wertname.alle.map(\.rawValue)) else {
            return "werte"
        }
        guard p.stelle("insulin.0") != nil, p.stelle("pumpenuhr.0") != nil else {
            return "insulin"
        }
        let rechnet = p.stelle("eintraege")?.alsListe.contains { $0.stelle("vergleich") == .text("rechnet") } ?? false
        return rechnet && n.stelle("wirkt") != .null ? "wirkt" : nil
    }
}

/// Ein Loop, der sich alles merkt und erst antwortet, wenn der Test es will.
final class Spielloop: Loopanschluss, @unchecked Sendable {
    private let schloss = NSLock()
    private var _werte: [Loopwerte] = []
    private var _abgleiche: [Loopsoll] = []
    private var _rechnungen: [Rechenauftrag] = []
    private var offeneAbgleiche: [@Sendable (Wirkung?) -> Void] = []
    private var offeneRechnungen: [@Sendable (Rechenergebnis) -> Void] = []
    private var _verlauf: [String] = []
    private let uhr: Spieluhr
    /// Antwortet auf jeden Abgleich sofort.
    private var _sofort = true

    init(_ uhr: Spieluhr) {
        self.uhr = uhr
    }

    private func sicher<Ergebnis>(_ tu: () -> Ergebnis) -> Ergebnis {
        schloss.lock()
        defer { schloss.unlock() }
        return tu()
    }

    var sofort: Bool {
        get { sicher { _sofort } }
        set { sicher { _sofort = newValue } }
    }

    var werte: [Loopwerte] {
        sicher { _werte }
    }

    var abgleiche: [Loopsoll] {
        sicher { _abgleiche }
    }

    var rechnungen: [Rechenauftrag] {
        sicher { _rechnungen }
    }

    /// In welcher Reihenfolge etwas verlangt wurde.
    var verlauf: [String] {
        sicher { _verlauf }
    }

    var wartendeAbgleiche: Int {
        sicher { offeneAbgleiche.count }
    }

    var wartendeRechnungen: Int {
        sicher { offeneRechnungen.count }
    }

    static func wirkung(um: Date, insulin: Double = 2.1) -> Wirkung {
        Wirkung(
            um: um, insulin: insulin, essen: 18, insulinKurve: Array(repeating: insulin, count: 25),
            essenKurve: Array(repeating: 18, count: 25))
    }

    func setze(_ werte: Loopwerte) {
        sicher {
            _werte.append(werte)
            _verlauf.append("werte")
        }
    }

    func gleicheAb(_ soll: Loopsoll, fertig: @escaping @Sendable (Wirkung?) -> Void) {
        let gleich = sicher { () -> Bool in
            _abgleiche.append(soll)
            _verlauf.append("abgleich")
            if !_sofort {
                offeneAbgleiche.append(fertig)
            }
            return _sofort
        }
        if gleich {
            fertig(Self.wirkung(um: uhr.jetzt))
        }
    }

    func rechne(_ auftrag: Rechenauftrag, fertig: @escaping @Sendable (Rechenergebnis) -> Void) {
        sicher {
            _rechnungen.append(auftrag)
            _verlauf.append("rechnung \(auftrag.nummer)")
            offeneRechnungen.append(fertig)
        }
    }

    /// Die aelteste offene Rechnung ist fertig. Sie bleibt liegen, damit ein Test dieselbe zweimal melden kann.
    func antworte(_ ergebnis: Rechenergebnis, behalte: Bool = false) {
        let fertig = sicher { behalte || offeneRechnungen.isEmpty ? offeneRechnungen.first : offeneRechnungen.removeFirst() }
        fertig?(ergebnis)
    }

    func gleicheFertigAb(_ wirkung: Wirkung?) {
        let fertig = sicher { offeneAbgleiche.isEmpty ? nil : offeneAbgleiche.removeFirst() }
        fertig?(wirkung)
    }

    static func zahl(_ ie: Double, um: Zeitpunkt, fingertest: UUID? = nil, nullGrund: NullGrund? = nil, begrenzt: Bool = false) -> Rechenergebnis {
        .zahl(Rechenergebnis.Zahl(
            ieGenau: ie, begrenzt: begrenzt, nullGrund: nullGrund, berechnet: um, zucker: 122, zuckerZeit: fingertest == nil ? um : nil,
            insulinAktiv: 1.3, essenAktiv: 18, fingertestId: fingertest))
    }
}

/// Ein ganzer Kern mit gespielter Platte, Uhr, Huelle und Loop. `neuerKern()` ist ein App-Start.
final class Spielwelt: @unchecked Sendable {
    let platte: MerkPlatte
    let uhr: Spieluhr
    let huelle: Spielhuelle
    private(set) var loop: Spielloop
    private(set) var kern: Kern
    private(set) var wuenscheBeimStart: [Wunsch] = []

    init(platte: MerkPlatte, uhr: Spieluhr, umwelt: Umwelt) {
        self.platte = platte
        self.uhr = uhr
        huelle = Spielhuelle(umwelt)
        loop = Spielloop(uhr)
        kern = Kern(platte: platte, uhr: uhr.uhr, loop: loop, huelle: huelle, eigenerWecker: false)
        ruhe()
        wuenscheBeimStart = huelle.wuensche
        huelle.vergissWuensche()
    }

    /// Aus einer Datei unter `bau/beispiele/lage`.
    /// - Parameter gestoert: ob das Schreiben beim Start scheitert, falls die Lage es so will.
    convenience init(lage: String, gestoert: Bool = true) throws {
        let alles = try BeispieleDerBrueckeTests.objekt("lage/\(lage).json")
        let (platte, uhr) = try BeispieleDerBrueckeTests.aufbau(alles)
        let umgebung = try XCTUnwrap(alles["umgebung"] as? [String: Any])
        if !gestoert {
            platte.ohneStoerung()
        }
        self.init(platte: platte, uhr: uhr, umwelt: try BeispieleDerBrueckeTests.umwelt(umgebung))
        platte.ohneStoerung()
    }

    func neuerKern() {
        huelle.vergissWuensche()
        loop = Spielloop(uhr)
        kern = Kern(platte: platte, uhr: uhr.uhr, loop: loop, huelle: huelle, eigenerWecker: false)
        ruhe()
        wuenscheBeimStart = huelle.wuensche
        huelle.vergissWuensche()
    }

    /// Wartet, bis auch das erledigt ist, was der Kern sich selbst noch schickt.
    func ruhe() {
        for _ in 0..<6 {
            kern.warte()
        }
    }

    @discardableResult
    func schicke(_ daten: Data) throws -> [Post] {
        kern.empfange(String(decoding: daten, as: UTF8.self))
        ruhe()
        return try huelle.hole()
    }

    @discardableResult
    func tu(_ was: (Kern) -> Void) throws -> [Post] {
        was(kern)
        ruhe()
        return try huelle.hole()
    }

    var protokoll: Protokoll {
        get throws {
            guard case .lesbar(let p, _) = Befund<Protokoll>(try XCTUnwrap(platte.dateien["protokoll.json"])) else {
                throw CocoaError(.coderReadCorrupt)
            }
            return p
        }
    }
}
