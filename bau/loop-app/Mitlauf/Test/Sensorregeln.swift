import Foundation
import Kern

/// Was im `rawState` des Sensors steht (Bauplan T21).
///
/// Der G7 kommt als Steckmodul, Loops App kennt seinen Typ nicht. Darum geht alles ueber die Felder, die Loop selbst
/// speichert: G7CGMManagerState.swift:47-58.
struct Sensorzustand: Equatable, Sendable {
    /// Hat das Objekt schon einen bestimmten Sensor? Wenn nicht, sucht es.
    var hatSensor = false
    /// Wann der Sensor gestartet wurde.
    var aktiviert: Date?
    var aufwaermzeit = Sensorzustand.ueblicheAufwaermzeit
    var letzterKontakt: Date?

    /// G7Sensor.swift:68. Beim 15-Tage-Sensor sind es 62 Minuten, das steht erst kurz nach dem Finden fest.
    static let ueblicheAufwaermzeit: TimeInterval = 27 * 60

    init() {}

    /// - Parameter gespeichert: `rawValue` des Objekts, also `managerIdentifier` und `state`. `nil`: Es gibt keins.
    init(gespeichert: [String: Any]?) {
        self.init(rawState: gespeichert?["state"] as? [String: Any] ?? [:])
    }

    init(rawState: [String: Any]) {
        hatSensor = (rawState["sensorID"] as? String).map { !$0.isEmpty } ?? false
        aktiviert = rawState["activatedAt"] as? Date
        letzterKontakt = rawState["latestConnect"] as? Date
        if let version = rawState["extendedVersion"] as? Data, let sekunden = Self.aufwaermzeit(version) {
            aufwaermzeit = sekunden
        }
    }

    /// Alles ausser der Zeit des letzten Kontakts.
    func istGleich(_ anderer: Sensorzustand) -> Bool {
        var a = self, b = anderer
        a.letzterKontakt = nil
        b.letzterKontakt = nil
        return a == b
    }

    /// Byte 6 und 7 der Antwort 0x52, in Sekunden (ExtendedVersionMessage.swift:21-39).
    private static func aufwaermzeit(_ version: Data) -> TimeInterval? {
        let bytes = [UInt8](version)
        guard bytes.count >= 15, bytes[0] == 0x52 else {
            return nil
        }
        let sekunden = Int(bytes[6]) | Int(bytes[7]) << 8
        // Eine unsinnige Zahl liesse „waermt auf“ stundenlang stehen.
        return (60...(3 * 3600)).contains(sekunden) ? TimeInterval(sekunden) : nil
    }

    /// Ende des Aufwaermens, wenn es gerade gilt: Der Sensor ist gestartet, und seither kam noch kein Wert.
    ///
    /// Er sendet nur alle 5 Minuten. Darum gilt es bis 10 Minuten nach dem Ende, sonst stuende dazwischen kurz
    /// „Schau in die Dexcom-App“ da.
    func waermtAufBis(letzterWert: Date?, jetzt: Date) -> Date? {
        guard hatSensor, let aktiviert, aktiviert <= jetzt.addingTimeInterval(60) else {
            return nil
        }
        if let letzterWert, letzterWert >= aktiviert {
            return nil
        }
        let ende = aktiviert.addingTimeInterval(aufwaermzeit)
        return jetzt < ende.addingTimeInterval(Livezeiten.nachDemAufwaermen) ? ende : nil
    }
}

/// Eine Suche nach einem Sensor (Bauplan T21, Vertrag 4.1).
///
/// Gemerkt wird nur der Beginn, dazu was schon gemeldet ist. Ob noch gesucht wird, rechnet jeder Stand neu.
struct Sensorsuche: Codable, Equatable, Sendable {
    static let dauer: TimeInterval = 15 * 60

    enum Ende: Equatable, Sendable {
        case verbunden(erst: Bool)
        case nichtGefunden(erst: Bool)
    }

    var seit: Date
    /// Gab es davor noch nie einen Sensor?
    var erst: Bool
    var nichtGefundenGemeldet = false

    init(seit: Date, erst: Bool) {
        self.seit = seit
        self.erst = erst
    }

    /// Stellt jemand die Uhr zurueck, laege der Beginn in der Zukunft und die Suche dauerte Stunden.
    mutating func richteNach(jetzt: Date) {
        if seit > jetzt.addingTimeInterval(60) {
            seit = jetzt
        }
    }

    var ende: Date {
        seit.addingTimeInterval(Self.dauer)
    }

    /// Kam seit dem Beginn ein Wert, der danach gemessen ist?
    func hatErgebnis(letzterWert: Date?) -> Bool {
        letzterWert.map { $0 > seit } ?? false
    }

    func laeuft(letzterWert: Date?, waermtAuf: Bool, bluetooth: Bluetoothlage, jetzt: Date) -> Bool {
        !hatErgebnis(letzterWert: letzterWert) && !waermtAuf && !bluetooth.fehlt && jetzt <= ende
    }

    /// Was jetzt zu melden ist, je Suche jedes hoechstens einmal. Nach `verbunden` gibt es die Suche nicht mehr.
    func neuesEnde(letzterWert: Date?, waermtAuf: Bool, bluetooth: Bluetoothlage, jetzt: Date) -> Ende? {
        if hatErgebnis(letzterWert: letzterWert) {
            return .verbunden(erst: erst)
        }
        guard !nichtGefundenGemeldet, !waermtAuf, bluetooth.fehlt || jetzt > ende else {
            return nil
        }
        return .nichtGefunden(erst: erst)
    }
}

/// Bluetooth, so weit es die App angeht.
enum Bluetoothlage: String, Codable, Sendable {
    /// Gleich nach dem App-Start oder noch nie gefragt.
    case unbekannt
    case an
    case aus
    /// Bluetooth laeuft, aber diese App darf es nicht benutzen. Die Dexcom-App hat dann Werte.
    case verboten

    var fehlt: Bool {
        self == .aus || self == .verboten
    }

    /// Was iOS meldet. „Moment“ ist jeder Zwischenzustand.
    enum Meldung: Sendable {
        case an
        case aus
        case verboten
        case moment
    }

    /// Nach einem Zwischenzustand gilt weiter, was vorher galt.
    func nach(_ meldung: Meldung) -> Bluetoothlage {
        switch meldung {
        case .an: return .an
        case .aus: return .aus
        case .verboten: return .verboten
        case .moment: return self
        }
    }
}

/// Was beim Tippen auf „Verbinden“ oder „Neu suchen“ zu tun ist (Bauplan T21).
enum Suchschritt: Equatable, Sendable {
    /// Ein neuer Sensor waermt auf. Ihn zu verwerfen hiesse, ihn neu zu suchen.
    case nichts
    /// Das Objekt sucht schon, nur die 15 Minuten zaehlen neu.
    case nurNeuZaehlen
    case anlegen
    case verwerfenUndAnlegen

    static func beimTippen(objektDa: Bool, hatSensor: Bool, waermtAuf: Bool, wirdGleichAngelegt: Bool) -> Suchschritt {
        if wirdGleichAngelegt {
            return .nurNeuZaehlen
        }
        guard objektDa else {
            return .anlegen
        }
        if waermtAuf {
            return .nichts
        }
        return hatSensor ? .verwerfenUndAnlegen : .nurNeuZaehlen
    }

    /// Das Objekt bleibt immer angelegt. Fehlt es nach Schritt 4, zum Beispiel weil die App mitten in „Neu suchen“
    /// endete, kommt es wieder. Vor der Frage zu Bluetooth darf es nicht entstehen, sie kaeme sonst von selbst.
    static func fehltDasObjekt(eingerichtet: Bool, objektDa: Bool, bluetoothGefragt: Bool, wirdGleichAngelegt: Bool) -> Bool {
        eingerichtet && !objektDa && bluetoothGefragt && !wirdGleichAngelegt
    }
}

/// Ein Messwert, wie ihn Loops Speicher kennt, ohne Loops Typen.
struct Zuckerwert: Equatable, Sendable {
    enum Bereich: Equatable, Sendable {
        case darunter
        case darueber
    }

    var zeit: Date
    var mgdl: Double
    /// `condition` des Messwerts. Loop speichert dann 40 oder 400.
    var bereich: Bereich?
    /// Nummer aus `GlucoseTrend`, `nil`: Der Sensor hat keinen mitgeschickt.
    var pfeil: Int?

    /// Ganze Zahl wie in der Dexcom-App. Eine kaputte gibt es nicht.
    private var zahl: Int? {
        mgdl.isFinite && (1...1000).contains(mgdl) ? Int(mgdl.rounded()) : nil
    }

    var art: Messwert.Art? {
        switch bereich {
        case .darunter:
            return .tief
        case .darueber:
            return .hoch
        case nil:
            guard let zahl else {
                return nil
            }
            // Ausserhalb des Messbereichs hat der Sensor nie eine Zahl gemessen, auch wenn `condition` fehlt.
            return zahl < 40 ? .tief : zahl > 400 ? .hoch : .zahl(zahl)
        }
    }

    func messwert(_ zone: TimeZone) -> Messwert? {
        guard let art, let zeit = Zeitpunkt(datum: zeit, zone: zone) else {
            return nil
        }
        return Messwert(zeit: zeit, art: art)
    }

    var fuerDieLiveAnzeige: Liveanzeige.Messung? {
        guard let art else {
            return nil
        }
        let pfeil = pfeil.flatMap(Zuckerpfeil.init(rawValue:))
        switch art {
        case .zahl(let zahl): return Liveanzeige.Messung(art: .zahl(zahl), zeit: zeit, pfeil: pfeil)
        case .tief: return Liveanzeige.Messung(art: .tief, zeit: zeit)
        case .hoch: return Liveanzeige.Messung(art: .hoch, zeit: zeit)
        }
    }
}

extension Zuckerwert {
    /// Derselbe Wert fuer die Datendatei (T26, DATENFORMAT.md unter „zucker“).
    ///
    /// Anders als in der Anzeige steht eine Zahl unter 40 ohne `condition` als Zahl da: Damit hat Loop gerechnet.
    /// - Parameter nurAnzeige: Loops `isDisplayOnly`, nach einer Kalibrierung. Geht vor `tief` und `hoch`.
    func fuerDieDatendatei(nurAnzeige: Bool) -> Sensorwert? {
        if nurAnzeige {
            return zahl.map { Sensorwert(zeit: zeit, art: .kalibriert($0)) }
        }
        switch bereich {
        case .darunter: return Sensorwert(zeit: zeit, art: .tief)
        case .darueber: return Sensorwert(zeit: zeit, art: .hoch)
        case nil: return zahl.map { Sensorwert(zeit: zeit, art: .zahl($0)) }
        }
    }
}

/// Woraus der Kern `zucker` und `sensor` baut (Vertrag 4.1).
struct Sensorstand: Equatable, Sendable {
    var zucker: Zucker
    /// Nur solange die Suche noch kein Ergebnis hat. Danach waere „nicht gefunden“ bei jedem alten Wert wahr.
    var sucheSeit: Date?
    var ersterWertGegen: Date?

    init(letzter: Zuckerwert?, zustand: Sensorzustand, suche: Sensorsuche?, jetzt: Date, zone: TimeZone) {
        let messwert = letzter?.messwert(zone)
        let offen = suche.flatMap { $0.hatErgebnis(letzterWert: letzter?.zeit) ? nil : $0 }
        sucheSeit = offen?.seit
        if let ende = zustand.waermtAufBis(letzterWert: letzter?.zeit, jetzt: jetzt) {
            zucker = .waermt(letzter: messwert)
            ersterWertGegen = ende
            return
        }
        guard offen == nil, let messwert, let letzter, Zuckeranzeige.zeigtZahl(gemessen: letzter.zeit, jetzt: jetzt) else {
            // Auch waehrend der Suche: „Sensor wird gesucht“ geht vor dem letzten Wert, egal wie alt er ist.
            zucker = .alt(letzter: messwert)
            return
        }
        guard case .zahl = messwert.art else {
            zucker = .frisch(messwert, pfeil: nil, wort: nil)
            return
        }
        let pfeil = letzter.pfeil.flatMap(Zuckerpfeil.init(rawValue:))
        zucker = .frisch(messwert, pfeil: pfeil?.zeichen, wort: pfeil?.wort)
    }
}
