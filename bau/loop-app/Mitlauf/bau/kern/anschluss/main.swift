import Foundation

// Wird nur von anschluss.py gebaut. Gehoert nicht zum Kern.
//
// Damit laeuft der echte Kern hinter dem Modell der Seite aus bau/beispiele. Je Zeile ein JSON, hin und zurueck.
// Platte, Seite und Loop liegen auf der anderen Seite des Rohrs. Jeder Zugriff fragt dort nach, und dort kann die
// App an jeder Stelle enden.

typealias Felder = [String: JSONWert]

/// Zeilen lesen und schreiben. Solange ein Befehl laeuft, spricht nur die Warteschlange des Kerns.
final class Rohr: @unchecked Sendable {
    /// Die App ist weg: Nichts kommt mehr an, und nichts geht mehr hinaus.
    var ende = false

    func lies() -> Felder? {
        guard let zeile = readLine(strippingNewline: true), case .felder(let felder)? = JSONLeser.lies(Data(zeile.utf8)) else {
            return nil
        }
        return felder
    }

    func sage(_ felder: Felder) {
        FileHandle.standardOutput.write(Data((JSONWert.felder(felder).festerText + "\n").utf8))
    }

    /// Fragt nach und wartet auf die Antwort. `nil`: Die App ist weg.
    func frage(_ felder: Felder) -> Felder? {
        guard !ende else {
            return nil
        }
        sage(felder)
        guard let antwort = lies() else {
            exit(0)
        }
        if antwort["ende"] != nil {
            ende = true
            return nil
        }
        return antwort
    }
}

final class RohrPlatte: Platte, @unchecked Sendable {
    private let rohr: Rohr

    init(_ rohr: Rohr) {
        self.rohr = rohr
    }

    private func tu(_ was: String, _ felder: Felder) throws(Plattenfehler) -> Felder {
        var alles = felder
        alles["platte"] = .text(was)
        guard let antwort = rohr.frage(alles) else {
            throw Plattenfehler(art: .anderer, nummer: 0)
        }
        if case .zahl(let nummer)? = antwort["fehler"] {
            throw Plattenfehler(nummer: Int32(nummer))
        }
        return antwort
    }

    func lies(_ name: String) -> Lesung {
        do throws(Plattenfehler) {
            guard case .text(let inhalt)? = try tu("lies", ["name": .text(name)])["inhalt"] else {
                return .fehlt
            }
            return .inhalt(Data(inhalt.utf8))
        } catch {
            return .fehler(error)
        }
    }

    func schreibe(_ inhalt: Data, in name: String) throws(Plattenfehler) {
        _ = try tu("schreibe", ["name": .text(name), "inhalt": .text(String(decoding: inhalt, as: UTF8.self))])
    }

    func ersetze(_ ziel: String, durch quelle: String) throws(Plattenfehler) {
        _ = try tu("ersetze", ["name": .text(ziel), "quelle": .text(quelle)])
    }

    func benenneUm(_ alt: String, in neu: String) throws(Plattenfehler) {
        _ = try tu("benenne_um", ["name": .text(alt), "neu": .text(neu)])
    }

    func entferne(_ name: String) throws(Plattenfehler) {
        _ = try tu("entferne", ["name": .text(name)])
    }

    func sichereOrdner() throws(Plattenfehler) {
        _ = try tu("ordner", [:])
    }

    func haengeAn(_ inhalt: Data, an name: String) throws(Plattenfehler) {
        throw Plattenfehler(art: .anderer, nummer: 0)
    }
}

/// Uhr, Zeitzone und Sensor, so wie sie gerade gespielt sind.
final class Gespielt: @unchecked Sendable {
    var jetzt = Date()
    var zone = TimeZone(secondsFromGMT: 0) ?? .current
    var umwelt = Umwelt()

    func setze(_ u: Felder) {
        guard let jetzt = zeitpunkt(u["jetzt"]), case .text(let name)? = u["zone"], let zone = TimeZone(identifier: name) else {
            return
        }
        self.jetzt = jetzt.datum
        self.zone = zone
        umwelt = Umwelt()
        umwelt.fassung = "Testfassung 1"
        umwelt.laeuftAb = Tag(text: "2027-04-28")
        umwelt.zuckerwerte = 1390
        umwelt.uhrFalsch = u["uhr_falsch"] == .wahrheit(true)
        umwelt.sensorVerbunden = u["sensor_da"] == .wahrheit(true)
        umwelt.sucheSeit = zeitpunkt(u["suche_seit"])?.datum
        umwelt.lagen = Set(liste(u["lagen"]).compactMap { $0.wort }.compactMap(Huellenlage.init))
        umwelt.zucker = zucker(u["zucker"], jetzt)
        if u["zucker"]?.feld("zustand")?.wort != "kein_sensor" {
            umwelt.kurve = (0..<72).compactMap { stelle in
                Zeitpunkt(datum: self.jetzt - Double(72 - stelle) * 300, zone: zone).map { Messwert(zeit: $0, art: .zahl(122)) }
            }
        }
    }

    private func zucker(_ felder: JSONWert?, _ jetzt: Zeitpunkt) -> Zucker {
        let gemessen = Zeitpunkt(datum: jetzt.datum - 120, zone: zone) ?? jetzt
        let letzter = felder?.feld("letzter").flatMap(messwert)
        switch felder?.feld("zustand")?.wort {
        case "wert":
            let zahl = felder?.feld("wert")?.ganze ?? 0
            return .frisch(
                Messwert(zeit: gemessen, art: .zahl(zahl)), pfeil: felder?.feld("pfeil")?.wort, wort: felder?.feld("wort")?.wort)
        case "tief":
            return .frisch(Messwert(zeit: gemessen, art: .tief), pfeil: nil, wort: nil)
        case "hoch":
            return .frisch(Messwert(zeit: gemessen, art: .hoch), pfeil: nil, wort: nil)
        case "waermt":
            return .waermt(letzter: letzter)
        default:
            return .alt(letzter: letzter)
        }
    }

    private func messwert(_ wert: JSONWert) -> Messwert? {
        guard let zeit = zeitpunkt(wert.feld("zeit")) else {
            return nil
        }
        switch wert.feld("art")?.wort {
        case "tief": return Messwert(zeit: zeit, art: .tief)
        case "hoch": return Messwert(zeit: zeit, art: .hoch)
        default: return wert.feld("wert")?.ganze.map { Messwert(zeit: zeit, art: .zahl($0)) }
        }
    }
}

extension JSONWert {
    func feld(_ name: String) -> JSONWert? {
        guard case .felder(let felder) = self else {
            return nil
        }
        return felder[name]
    }

    var wort: String? {
        guard case .text(let text) = self else {
            return nil
        }
        return text
    }

    var ganze: Int? {
        guard case .zahl(let zahl) = self else {
            return nil
        }
        return Int(exactly: zahl)
    }
}

func zeitpunkt(_ wert: JSONWert?) -> Zeitpunkt? {
    wert?.wort.flatMap { Zeitpunkt(text: $0) }
}

func liste(_ wert: JSONWert?) -> [JSONWert] {
    guard case .liste(let liste)? = wert else {
        return []
    }
    return liste
}

final class RohrHuelle: Huelle, @unchecked Sendable {
    private let rohr: Rohr
    private let gespielt: Gespielt
    /// Was sonst noch mitgeht, sobald etwas an die Seite geht.
    var lage: () -> Felder = { [:] }

    init(_ rohr: Rohr, _ gespielt: Gespielt) {
        self.rohr = rohr
        self.gespielt = gespielt
    }

    var umwelt: Umwelt {
        gespielt.umwelt
    }

    func anSeite(_ text: String) {
        var alles = lage()
        alles["seite"] = .text(text)
        _ = rohr.frage(alles)
    }

    func melde(_ zeile: String) {
        _ = rohr.frage(["zeile": .text(zeile)])
    }

    func erfuelle(_ wunsch: Wunsch) {
        _ = rohr.frage(["wunsch": .text(String(String(describing: wunsch).prefix { $0 != "(" }))])
    }
}

final class RohrLoop: Loopanschluss, @unchecked Sendable {
    private let rohr: Rohr
    private let gespielt: Gespielt
    private var wartende: [@Sendable (Wirkung?) -> Void] = []

    init(_ rohr: Rohr, _ gespielt: Gespielt) {
        self.rohr = rohr
        self.gespielt = gespielt
    }

    func setze(_ werte: Loopwerte) {
        let felder = Dictionary(uniqueKeysWithValues: werte.werte.map { ($0.key.rawValue, JSONWert($0.value)) })
        _ = rohr.frage([
            "loop": .text("werte"), "werte": .felder(felder), "insulin": .text(werte.insulin.rawValue), "abstand": .zahl(Double(werte.pumpenuhr)),
        ])
    }

    static func felder(_ soll: Loopsoll) -> Felder {
        let dosen = soll.dosen.map { dosis -> JSONWert in
            .felder([
                "kennung": .text(dosis.kennung), "art": .text("\(dosis.art)"), "beginn": .text(dosis.beginn.text),
                "ende": dosis.ende.map { .text($0.text) } ?? .null, "menge": .zahl(dosis.menge), "rate": .zahl(dosis.rate),
                "planrate": .zahl(dosis.planrate), "insulin": .text(dosis.insulin.rawValue),
            ])
        }
        let essen = soll.essen.map { essen -> JSONWert in
            .felder([
                "kennung": .text(essen.kennung), "zeit": .text(essen.zeit.text), "gramm": .zahl(Double(essen.gramm)),
                "tempo": .text(essen.tempo.rawValue),
            ])
        }
        let laufend = soll.laufendeRate.map { rate -> JSONWert in
            .felder(["rate": .zahl(rate.rate), "beginn": .text(rate.beginn.text), "ende": .text(rate.ende.text)])
        }
        return ["ab": .text(soll.ab.text), "dosen": .liste(dosen), "essen": .liste(essen), "laufende_rate": laufend ?? .null]
    }

    func gleicheAb(_ soll: Loopsoll, fertig: @escaping @Sendable (Wirkung?) -> Void) {
        var frage = Self.felder(soll)
        frage["loop"] = .text("abgleich")
        guard let antwort = rohr.frage(frage) else {
            return
        }
        wartende.append(fertig)
        if antwort["sofort"] == .wahrheit(true) {
            gleicheFertigAb()
        }
    }

    func gleicheFertigAb() {
        guard !wartende.isEmpty else {
            return
        }
        let wirkung = Wirkung(
            um: gespielt.jetzt, insulin: 2.1, essen: 18, insulinKurve: Array(repeating: 2.1, count: 25), essenKurve: Array(repeating: 18, count: 25))
        wartende.removeFirst()(wirkung)
    }

    func rechne(_ auftrag: Rechenauftrag, fertig: @escaping @Sendable (Rechenergebnis) -> Void) {
        var frage = Self.felder(auftrag.soll)
        frage["loop"] = .text("rechne")
        frage["id"] = .text(auftrag.id.uuidString)
        frage["nummer"] = .zahl(Double(auftrag.nummer))
        frage["fingertest"] = auftrag.fingertest.map { .text($0.id.uuidString) } ?? .null
        _ = rohr.frage(frage)
        // Das Ergebnis kommt mit einem eigenen Befehl.
    }
}

/// Aendert von selbst etwas am Protokoll, wie es sonst nur der Kern kann.
struct Fremdes: Handlung {
    static let name = "fremdes"
    static let phase = Phase.bereit
    let neu: Protokoll

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        p = neu
        return nil
    }
}

let rohr = Rohr()
let gespielt = Gespielt()
var kern: Kern?
var huelle: RohrHuelle?
var loop: RohrLoop?
var letzterStand: (Int, JSONWert)?

func ergebnis(_ wert: JSONWert) -> Rechenergebnis? {
    guard wert.feld("art") == .text("zahl") else {
        return wert.feld("grund")?.wort.flatMap(OhneVergleich.init).map { .keine(grund: $0, fehler: wert.feld("fehler")?.wort) }
    }
    let zahl = Data(wert.ohne("art").festerText.utf8)
    return (try? Form.lies(Rechenergebnis.Zahl.self, aus: zahl)).map { .zahl($0) }
}

/// Was die andere Seite ueber den Kern wissen will. Nur aus seiner Warteschlange rufen.
func lage(_ kern: Kern) -> Felder {
    var alles: Felder = ["laufend": .zahl(Double(kern.laufend))]
    if case .bereit(let p) = kern.buch.zustand, let daten = try? p.daten(), let text = JSONLeser.lies(daten) {
        alles["p"] = text
    }
    alles["rechnungen"] = .liste(kern.reihe.nummern.map { .liste([.text($0.id.uuidString), .zahl(Double($0.nummer))]) })
    alles["rechnet"] = kern.reihe.rechnetGerade.map { .text($0.uuidString) } ?? .null
    if let eingabe = kern.buch.eingabe {
        alles["eingabe"] = .felder(["folge": .zahl(Double(eingabe.folge)), "inhalt": eingabe.inhalt.map { .felder($0) } ?? .null])
    }
    return alles
}

func ereignis(_ felder: JSONWert?) -> Ereignis? {
    let erst = felder?.feld("erst") == .wahrheit(true)
    switch (felder?.feld("art")?.wort, felder?.feld("ergebnis")?.wort) {
    case ("sensor", "verbunden"): return .sensorVerbunden(erst: erst)
    case ("sensor", "nicht_gefunden"): return .sensorNichtGefunden(erst: erst)
    case ("foto", "abgebrochen"): return .fotoAbgebrochen
    case ("foto", "geht_nicht"): return .fotoGehtNicht
    case ("teilen", "menue_offen"): return .teilen(.menueOffen)
    case ("teilen", "abgebrochen"): return .teilen(.abgebrochen)
    case ("teilen", "kaputt"): return .teilen(.kaputt)
    case ("teilen", "nur_gesichert"): return .teilen(.nurGesichert)
    case ("teilen", "anderes_ziel"): return .teilen(.anderesZiel)
    default: return nil
    }
}

/// Wartet, bis der Kern auch das erledigt hat, was er sich selbst noch in die Reihe stellt.
func ruhe(_ kern: Kern) {
    for _ in 0..<5 {
        kern.warte()
    }
}

/// Datendatei und Notizen aus einem Protokoll, ohne laufenden Kern. Fuer `datendatei.py`.
func dateien(_ befehl: Felder) -> JSONWert {
    guard case .felder(let felder)? = befehl["p"], let erstellt = zeitpunkt(befehl["erstellt"]),
          case .lesbar(let p, _) = Befund<Protokoll>(Data(JSONWert.felder(felder).festerText.utf8)) else {
        return .text("Protokoll nicht lesbar")
    }
    func texte(_ name: String) -> [String] {
        liste(befehl[name]).compactMap(\.wort)
    }
    let sensorwerte = liste(befehl["sensorwerte"]).compactMap { zeile -> Sensorwert? in
        guard case .liste(let teile) = zeile, teile.count == 3, case .zahl(let um) = teile[0], case .zahl(let wert) = teile[1] else {
            return nil
        }
        let art: Sensorwert.Art
        switch teile[2].wort {
        case "k": art = .kalibriert(Int(wert))
        case "tief": art = .tief
        case "hoch": art = .hoch
        default: art = .zahl(Int(wert))
        }
        return Sensorwert(zeit: Date(timeIntervalSince1970: um / 1000), art: art)
    }
    let app = befehl["app"]
    let angaben = Dateiangaben(
        app: Dateiangaben.App(
            fassung: app?.feld("fassung")?.wort ?? "", loopVersion: app?.feld("loop_version")?.wort ?? "", bau: app?.feld("bau")?.wort ?? "",
            iphone: app?.feld("iphone")?.wort ?? "", ios: app?.feld("ios")?.wort ?? ""),
        sensorwerte: sensorwerte, durchgaenge: texte("durchgaenge"), startprotokoll: texte("startprotokoll"))
    var zuletzt: Gesendet.Zuletzt?
    if case .felder(let inhalt)? = befehl["zuletzt"] {
        zuletzt = Gesendet.Zuletzt(um: erstellt, inhalt: inhalt)
    }
    let fest = Festgehalten(
        protokoll: p.ohneHaengende(Set(texte("rechnungen").compactMap { UUID(uuidString: $0) })), sendestand: Sendestand(p), zuletzt: zuletzt)
    guard let beide = fest.dateien(angaben, erstellt: erstellt) else {
        return .null
    }
    return .liste(beide.map { .liste([.text($0.name), .text(String(decoding: $0.inhalt, as: UTF8.self))]) })
}

func tue(_ befehl: Felder) -> JSONWert {
    let was = befehl["tu"]?.wort ?? ""
    if was == "dateien" {
        return dateien(befehl)
    }
    if was == "neu" {
        rohr.ende = false
        let neueHuelle = RohrHuelle(rohr, gespielt)
        let neuerLoop = RohrLoop(rohr, gespielt)
        let uhr = Uhr(
            jetzt: { gespielt.jetzt }, zone: { gespielt.zone },
            laufzeit: { .tausendstel(Int((gespielt.jetzt.timeIntervalSince1970 * 1000).rounded())) })
        let neuer = Kern(platte: RohrPlatte(rohr), uhr: uhr, loop: neuerLoop, huelle: neueHuelle, eigenerWecker: false)
        neueHuelle.lage = { [weak neuer] in neuer.map(lage) ?? [:] }
        (kern, huelle, loop) = (neuer, neueHuelle, neuerLoop)
        ruhe(neuer)
        return .null
    }
    guard let kern else {
        return .null
    }
    defer {
        ruhe(kern)
    }
    switch was {
    case "empfange":
        kern.empfange(befehl["text"]?.wort ?? "")
    case "rueckkehr":
        kern.kehreZurueck()
    case "hintergrund":
        kern.geheInDenHintergrund()
    case "minute":
        kern.neueMinute()
    case "eigene":
        kern.melde(.eigene)
    case "zeitzone":
        kern.melde(.zeitzone)
    case "ereignis":
        if let ereignis = ereignis(befehl["ereignis"]) {
            kern.melde(ereignis)
        }
    case "gesendet":
        if let ziel = befehl["mit"]?.wort.flatMap(Ereignis.Ziel.init) {
            kern.melde(.teilen(.gesendet(mit: ziel, ausEnde: befehl["aus_ende"] == .wahrheit(true))))
        }
    case "fristen":
        kern.inDerSchlange { kern.pruefeFristen() }
    case "abgleich_fertig":
        kern.inDerSchlange { loop?.gleicheFertigAb() }
    case "zahl":
        guard let id = befehl["id"]?.wort.flatMap({ UUID(uuidString: $0) }), let nummer = befehl["rechnung"]?.ganze,
              let ergebnis = befehl["ergebnis"].flatMap(ergebnis) else {
            return .wahrheit(false)
        }
        let gefragt = kern.inDerSchlange { kern.reihe.istGefragt(id, nummer: nummer) }
        kern.inDerSchlange { kern.trageEin(id, nummer, ergebnis) }
        return .wahrheit(gefragt)
    case "stand":
        return kern.stand(.minute).flatMap { JSONLeser.lies(Data($0.utf8)) } ?? .null
    case "fremdes":
        guard case .felder(var felder)? = befehl["p"] else {
            return .null
        }
        felder["format"] = .zahl(1)
        let daten = Data(JSONWert.felder(felder).festerText.utf8)
        guard case .lesbar(let p, _) = Befund<Protokoll>(daten) else {
            return .wahrheit(false)
        }
        var umwelt = gespielt.umwelt
        umwelt.rechnungen = kern.inDerSchlange { kern.reihe.rechnende }
        return .wahrheit(kern.buch.bucheAusDerApp(Fremdes(neu: p), umwelt: umwelt).antwort.ok)
    case "zone":
        // Welche Zeitzone nimmt der Kern fuer eine Zeit, und wohin fuehrt das Verstellen?
        guard let jetzt = Zeitpunkt(datum: gespielt.jetzt, zone: gespielt.zone), let zeit = zeitpunkt(befehl["zeit"]) else {
            return .null
        }
        var lage = Lage(jetzt: jetzt, zone: gespielt.zone)
        for name in liste(befehl["zonen"]).compactMap(\.wort).reversed() {
            if let zone = TimeZone(identifier: name), let mehr = lage.zeitzonen.ergaenzt(zone: zone, jetzt: gespielt.jetzt) {
                lage.zeitzonen = mehr
            }
        }
        return lage.abgeleitet(von: zeit, plus: .minuten(befehl["minuten"]?.ganze ?? 0)).map { .text($0.text) } ?? .null
    default:
        FileHandle.standardError.write(Data("unbekannt: \(was)\n".utf8))
    }
    return .null
}

while let befehl = rohr.lies() {
    if case .felder(let u)? = befehl["u"] {
        gespielt.setze(u)
    }
    let antwort = tue(befehl)
    var alles: Felder = ["fertig": antwort]
    if let kern, !rohr.ende {
        alles.merge(kern.inDerSchlange { lage(kern) }) { _, neu in neu }
    }
    if rohr.ende {
        // Diese App gibt es nicht mehr. Der naechste Befehl ist `neu`.
        kern = nil
        huelle = nil
        loop = nil
    }
    rohr.sage(alles)
}
