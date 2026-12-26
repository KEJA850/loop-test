import Foundation
import Kern

// Der Betrieb der Testfassung: Sensor, Mitteilungen, Hinweise und Live-Anzeige (Bauplan T20, T21, T23 bis T25).
// Hier steht, was wann passiert. Was dafuer Loop oder iOS braucht, steckt hinter den vier Protokollen und ist im Test gespielt.

/// iOS zeigt Mitteilungen und fragt danach. In der App: Testmeldungen.swift.
@MainActor
protocol Meldungsdienst: AnyObject {
    /// Ersetzt eine geplante mit derselben Kennung.
    /// - Parameters:
    ///   - um: `nil` heisst sofort.
    ///   - fertig: ob iOS sie angenommen hat.
    func melde(_ meldung: Meldung, _ text: Meldungstext, um: Date?, fertig: @escaping @MainActor (Bool) -> Void)
    func nimmGeplanteZurueck(_ meldung: Meldung)
    /// Die, die schon dasteht. Eine geplante bleibt.
    func nimmGezeigteZurueck(_ meldung: Meldung)
    /// `unbekannt`, wenn noch nie gefragt wurde.
    func stand(_ fertig: @escaping @MainActor (Lagenquelle.Mitteilungen) -> Void)
    func frage(_ fertig: @escaping @MainActor () -> Void)
}

/// Der Dexcom G7, so wie Loop ihn fuehrt. In der App: Sensorverbindung.swift.
@MainActor
protocol Sensordienst: AnyObject {
    var objektDa: Bool { get }
    var zustand: Sensorzustand { get }
    /// Hat iOS die Frage nach Bluetooth schon gestellt?
    var bluetoothGefragt: Bool { get }
    /// Tut nichts, wenn Loop Bluetooth schon beobachtet. Sonst kommt beim ersten Mal die Frage von iOS.
    func erlaubeBluetooth(_ fertig: @escaping @MainActor () -> Void)
    func legeAn()
    /// Verwirft das Objekt. Danach muss es rund 3 Sekunden ruhen, bevor ein neues entsteht.
    func verwirf(_ fertig: @escaping @MainActor () -> Void)
}

/// Loops Zuckerspeicher. In der App: Testspeicher.swift.
@MainActor
protocol Zuckerquelle: AnyObject {
    /// Einmal, sobald er bereit ist oder einen Fehler meldet.
    func wennBereit(_ tu: @escaping @MainActor () -> Void)
    /// Der letzte ueberhaupt und alle ab `ab`, der aelteste zuerst.
    func hole(ab: Date, _ fertig: @escaping @MainActor (_ letzter: Zuckerwert?, _ werte: [Zuckerwert]) -> Void)
    func zaehle(ab: Date, _ fertig: @escaping @MainActor (Int) -> Void)
}

protocol Betriebsuhr: AnyObject, Sendable {
    /// Von ueberall, auch aus der Warteschlange des Kerns.
    var jetzt: Date { get }
    var zone: TimeZone { get }
    /// Meldet sich einmal, nie frueher.
    @MainActor func wecke(um: Date, _ tu: @escaping @MainActor () -> Void)
}

@MainActor
final class Testbetrieb: Testwelt {
    /// So lange haelt sich der alte Bluetooth-Teil des G7 noch fest, und der neue hat dieselbe Kennung (T21).
    static let ruhe: TimeInterval = 3
    /// Ueber 2 Minuten falsch (TrustedTimeChecker.swift:29).
    static let uhrGrenze: TimeInterval = 120

    /// Nur einer, solange die App lebt. Loops geaenderte Stellen melden sich ueber ihn.
    static weak var aktueller: Testbetrieb?

    // Aus der Warteschlange des Kerns gelesen, geschrieben nur auf dem Hauptthread.
    private nonisolated let brett = Brett()

    private let meldungen: any Meldungsdienst
    private let sensor: any Sensordienst
    private let zucker: any Zuckerquelle
    private nonisolated let uhr: any Betriebsuhr
    private let merker: Betriebsmerker
    /// Schaltet Loops Live-Anzeige ein oder aus, wenn sie anders steht.
    private let schalteLiveAnzeige: @MainActor (Bool) -> Void

    /// Neuer Messwert oder anderer Zustand von Sensor oder Bluetooth. In der App: `apphuelle.meldeZucker()`.
    var beiAenderung: (@MainActor () -> Void)?
    /// Ende einer Suche. In der App: `apphuelle.melde(_:)`.
    var beiEreignis: (@MainActor (Ereignis) -> Void)?
    /// Der Stand des Protokolls. In der App: `kern.zustand`.
    var protokoll: (@MainActor () -> Kernzustand)?
    /// Die Wahl im Blatt „Aussehen“. In der App: `kern.aussehen`.
    var aussehen: (@MainActor () -> Aussehen?)?

    private var lage: Betriebslage {
        didSet { brett.haenge(lage) }
    }
    private var eingerichtet = false
    private var legtGleichAn = false
    /// Innen `nil`: Es ist keine geplant. Aussen `nil`: Das weiss gerade niemand, zum Beispiel nach dem App-Start.
    private var geplantUm: Date??
    private var geweckteZeit: Date?
    private var fragt = false
    private var zuckerIstBereit = false
    private var wartenAufZucker: [@MainActor () -> Void] = []
    private var testBeginn: Date?

    init(
        meldungen: any Meldungsdienst, sensor: any Sensordienst, zucker: any Zuckerquelle, uhr: any Betriebsuhr, merker: Betriebsmerker,
        gebaut: Date?, uhrAbstand: TimeInterval, liveAnzeige: Bool, schalteLiveAnzeige: @escaping @MainActor (Bool) -> Void
    ) {
        self.meldungen = meldungen
        self.sensor = sensor
        self.zucker = zucker
        self.uhr = uhr
        self.merker = merker
        self.schalteLiveAnzeige = schalteLiveAnzeige
        var lage = Betriebslage()
        lage.suche = merker.suche
        lage.jeVerbunden = merker.jeVerbunden
        lage.uhrFalsch = abs(uhrAbstand) > Self.uhrGrenze
        lage.quelle.bau = gebaut.map { Baualter(gebaut: $0, zone: uhr.zone) }
        lage.quelle.zuckerSteigtSeit = merker.zuckerSteigtSeit
        lage.liveAnzeige = liveAnzeige
        lage.zustand = sensor.zustand
        self.lage = lage
        brett.haenge(lage)
        zucker.wennBereit { [weak self] in
            self?.holeWerte(erstesMal: true)
        }
    }

    // MARK: App-Start und Oeffnen

    /// Sobald Kern und Huelle verbunden sind, auch im Hintergrund.
    func starte(vorne: Bool) {
        Self.aktueller = self
        Startprotokoll.loopLaeuft()
        lieProtokoll()
        if vorne {
            geoeffnet()
        } else {
            fragNachMitteilungen(nil)
            legeAnFallsNoetig()
            rechneNeu()
        }
    }

    /// Jedes Mal, wenn die App in den Vordergrund kommt.
    func geoeffnet() {
        lieProtokoll()
        lage.zustand = sensor.zustand
        lage.suche?.richteNach(jetzt: uhr.jetzt)
        merker.suche = lage.suche
        holeWerte(erstesMal: false)
        guard eingerichtet, !fragt else {
            fragNachMitteilungen(nil)
            rechneNeu()
            return
        }
        // Die App endete vielleicht mitten in einer der zwei Fragen, oder das iPhone ist neu (T20, T28).
        frageNach { [weak self] in
            self?.legeAnFallsNoetig()
            self?.rechneNeu()
        }
        rechneNeu()
    }

    private func lieProtokoll() {
        guard case .bereit(let p)? = protokoll?() else {
            return
        }
        eingerichtet = p.einrichtung == nil
        testBeginn = eingerichtet ? p.testBeginn?.datum : nil
        lage.quelle.letzteEingabe = (p.eintraege.map(\.jetzt.eingabe.datum) + p.pumpe.map(\.eingabe.datum)).max()
        zaehleWerte()
    }

    /// Zuerst Mitteilungen, dann Bluetooth, jede nur, wenn iOS noch keine Antwort hat.
    private func frageNach(_ danach: @escaping @MainActor () -> Void) {
        fragt = true
        fragNachMitteilungen { [weak self] in
            self?.sensor.erlaubeBluetooth { [weak self] in
                self?.fragt = false
                danach()
            }
        }
    }

    private func fragNachMitteilungen(_ danach: (@MainActor () -> Void)?) {
        meldungen.stand { [weak self] stand in
            guard let self else {
                return
            }
            guard stand == .unbekannt, let danach else {
                self.merkeMitteilungen(stand)
                danach?()
                return
            }
            self.meldungen.frage { [weak self] in
                self?.meldungen.stand { [weak self] stand in
                    self?.merkeMitteilungen(stand)
                    danach()
                }
            }
        }
    }

    private func merkeMitteilungen(_ stand: Lagenquelle.Mitteilungen) {
        guard lage.quelle.mitteilungen != stand else {
            return
        }
        lage.quelle.mitteilungen = stand
        // Was davor geplant wurde, hat iOS vielleicht verworfen.
        geplantUm = nil
        planeKeineWerte()
        planeAblauf()
        beiAenderung?()
    }

    // MARK: Wuensche des Kerns

    func erfuelle(_ wunsch: Wunsch) {
        switch wunsch {
        case .einrichtungFertig:
            lieProtokoll()
            beginneSuche()
            frageNach { [weak self] in
                self?.suche()
            }
        case .sensorSuchen:
            let schritt = naechsterSchritt
            guard schritt != .nichts else {
                rechneNeu()
                return
            }
            beginneSuche()
            sensor.erlaubeBluetooth { [weak self] in
                self?.suche()
            }
        case .aussehenGeaendert:
            richteLiveAnzeige(uhr.jetzt)
        case .zuckerHinweisWeg:
            setzeZuckerSteigt(nil)
        default:
            break
        }
    }

    /// Bis Schritt 4 fertig ist, bleibt sie aus. Der Kern kennt die Wahl erst kurz nach dem App-Start, nach einem Neustart
    /// des iPhones erst nach dem Entsperren. Bis dahin bleibt alles, wie es steht (T13), danach stimmt es von selbst.
    private func richteLiveAnzeige(_ jetzt: Date) {
        if let gewaehlt = aussehen?() {
            lage.design = gewaehlt.design.rawValue
            lage.dunkel = gewaehlt.modus.dunkel
            if eingerichtet {
                lage.liveAnzeige = gewaehlt.aussen
            }
        }
        Livelage.setze(lage.livelage(jetzt))
        schalteLiveAnzeige(lage.liveAnzeige)
    }

    // MARK: Sensor suchen

    private var naechsterSchritt: Suchschritt {
        .beimTippen(
            objektDa: sensor.objektDa, hatSensor: sensor.zustand.hatSensor, waermtAuf: lage.waermtAufBis(uhr.jetzt) != nil,
            wirdGleichAngelegt: legtGleichAn
        )
    }

    /// Die 15 Minuten zaehlen ab dem Tippen, nicht ab der Antwort auf eine Frage von iOS.
    private func beginneSuche() {
        lage.suche = Sensorsuche(seit: uhr.jetzt, erst: !lage.jeVerbunden)
        merker.suche = lage.suche
        merker.wertezeiten.getippt = uhr.jetzt
        rechneNeu()
    }

    private func suche() {
        switch naechsterSchritt {
        case .nichts, .nurNeuZaehlen:
            break
        case .anlegen:
            sensor.legeAn()
        case .verwerfenUndAnlegen:
            legtGleichAn = true
            sensor.verwirf { [weak self] in
                guard let self else {
                    return
                }
                self.uhr.wecke(um: self.uhr.jetzt.addingTimeInterval(Self.ruhe)) { [weak self] in
                    self?.legeNachRuheAn()
                }
            }
        }
        sensorZustandNeu()
        rechneNeu()
    }

    private func legeNachRuheAn() {
        legtGleichAn = false
        if !sensor.objektDa {
            sensor.legeAn()
        }
        sensorZustandNeu()
        rechneNeu()
    }

    /// Fehlt das Objekt, sucht niemand. Beim Neuanlegen beginnt darum auch die Suche von vorn.
    private func legeAnFallsNoetig() {
        guard Suchschritt.fehltDasObjekt(
            eingerichtet: eingerichtet, objektDa: sensor.objektDa, bluetoothGefragt: sensor.bluetoothGefragt, wirdGleichAngelegt: legtGleichAn
        ) else {
            return
        }
        beginneSuche()
        sensor.legeAn()
        sensorZustandNeu()
    }

    // MARK: Was Loop und iOS melden

    /// PFLICHT-05-14: `cgmManagerDidUpdateState` in DeviceDataManager.swift.
    func sensorZustandNeu() {
        let neu = sensor.zustand
        let gleich = neu.istGleich(lage.zustand)
        lage.zustand = neu
        guard !gleich || neu.hatSensor && !lage.jeVerbunden else {
            // Bei jeder Verbindung aendert sich nur die Zeit des Kontakts. Dafuer braucht die Seite keinen neuen Stand.
            return
        }
        // Ein gefundener Sensor zaehlt, auch solange er aufwaermt (Vertrag 4.1, `verbunden`).
        if neu.hatSensor {
            merkeVerbunden()
        }
        rechneNeu()
    }

    /// Nach jeder Aenderung in Loops Zuckerspeicher.
    func werteNeu() {
        holeWerte(erstesMal: false)
    }

    func bluetooth(_ meldung: Bluetoothlage.Meldung) {
        let neu = lage.bluetooth.nach(meldung)
        let zuletzt = merker.bluetooth
        guard neu != lage.bluetooth || neu != zuletzt else {
            return
        }
        lage.quelle.bluetooth = neu
        if neu == .an, zuletzt.fehlt {
            merker.wertezeiten.bluetoothWieder = uhr.jetzt
            // Der G7-Teil sucht dann von selbst weiter, und so steht es auch im Blatt. Also zaehlen die 15 Minuten neu.
            if let suche = lage.suche, !suche.hatErgebnis(letzterWert: lage.letzter?.zeit) {
                lage.suche = Sensorsuche(seit: uhr.jetzt, erst: suche.erst)
                merker.suche = lage.suche
            }
        }
        if neu != .unbekannt {
            merker.bluetooth = neu
        }
        if neu.fehlt {
            if eingerichtet, merker.gemeldet.meldeBluetooth(neu) {
                let text = neu == .aus ? TestTexte.bluetoothAus : TestTexte.bluetoothVerboten
                meldungen.melde(.bluetooth, Meldungstext(text), um: nil) { _ in }
            }
        } else if neu == .an, merker.gemeldet.bluetooth != nil {
            merker.gemeldet.vergissBluetooth()
            meldungen.nimmGezeigteZurueck(.bluetooth)
        }
        rechneNeu()
    }

    /// Loops eigene Pruefung der Uhr gegen eine Uhr im Netz (TrustedTimeChecker.swift).
    func uhrIstFalsch(_ falsch: Bool) {
        guard falsch != lage.uhrFalsch || falsch != merker.gemeldet.uhrFalsch else {
            return
        }
        lage.uhrFalsch = falsch
        if falsch {
            if eingerichtet, merker.gemeldet.meldeUhr() {
                meldungen.melde(.uhrFalsch, Meldungstext(TestTexte.uhrFalsch), um: nil) { _ in }
            }
        } else {
            merker.gemeldet.vergissUhr()
            meldungen.nimmGezeigteZurueck(.uhrFalsch)
        }
        beiAenderung?()
    }

    /// Loops Suche nach vergessenem Essen. Kommt nur ohne `MISSED_MEAL_NOTIFICATIONS_DISABLED` (Bauplan Abschnitt 8).
    func zuckerSteigt() {
        setzeZuckerSteigt(uhr.jetzt)
    }

    private func setzeZuckerSteigt(_ seit: Date?) {
        merker.zuckerSteigtSeit = seit
        lage.quelle.zuckerSteigtSeit = seit
        beiAenderung?()
    }

    // MARK: Zuckerwerte

    private func holeWerte(erstesMal: Bool) {
        zucker.hole(ab: uhr.jetzt.addingTimeInterval(-Betriebslage.vorrat)) { [weak self] letzter, werte in
            guard let self else {
                return
            }
            let davor = self.lage.letzter
            self.lage.letzter = letzter
            self.lage.werte = werte
            if letzter != nil {
                self.merkeVerbunden()
            }
            if davor != letzter, let letzter {
                self.merker.wertezeiten.letzterWert = letzter.zeit
                // Es steht nicht mehr „seit 20 Minuten keine“ da, wenn gerade einer kam.
                self.meldungen.nimmGezeigteZurueck(.keineWerte)
            }
            if erstesMal {
                self.zuckerIstBereit = true
                let wartende = self.wartenAufZucker
                self.wartenAufZucker = []
                wartende.forEach { $0() }
            }
            self.zaehleWerte()
            self.rechneNeu()
        }
    }

    private func merkeVerbunden() {
        if !lage.jeVerbunden {
            lage.jeVerbunden = true
            merker.jeVerbunden = true
        }
    }

    private func zaehleWerte() {
        guard zuckerIstBereit, let testBeginn else {
            return
        }
        zucker.zaehle(ab: testBeginn) { [weak self] anzahl in
            if self?.lage.anzahl != anzahl {
                self?.lage.anzahl = anzahl
            }
        }
    }

    // MARK: Nach jeder Aenderung

    private func rechneNeu() {
        let jetzt = uhr.jetzt
        let waermt = lage.waermtAufBis(jetzt)
        beendeSuche(waermt: waermt != nil, jetzt)
        if let waermt {
            merker.wertezeiten.aufwaermenBis = waermt
        }
        planeKeineWerte()
        richteLiveAnzeige(jetzt)
        weckeZumWechsel(jetzt)
        beiAenderung?()
    }

    private func beendeSuche(waermt: Bool, _ jetzt: Date) {
        guard zuckerIstBereit, let suche = lage.suche,
              let ende = suche.neuesEnde(letzterWert: lage.letzter?.zeit, waermtAuf: waermt, bluetooth: lage.bluetooth, jetzt: jetzt) else {
            return
        }
        switch ende {
        case .verbunden(let erst):
            lage.suche = nil
            beiEreignis?(.sensorVerbunden(erst: erst))
        case .nichtGefunden(let erst):
            lage.suche?.nichtGefundenGemeldet = true
            beiEreignis?(.sensorNichtGefunden(erst: erst))
        }
        merker.suche = lage.suche
    }

    private func planeKeineWerte() {
        let um = merker.wertezeiten.meldeUm(bluetooth: lage.bluetooth, eingerichtet: eingerichtet, jetzt: uhr.jetzt)
        guard um != geplantUm else {
            return
        }
        geplantUm = um
        if let um {
            meldungen.melde(.keineWerte, Meldungstext(TestTexte.keineWerte), um: um) { _ in }
        } else {
            meldungen.nimmGeplanteZurueck(.keineWerte)
        }
    }

    private func planeAblauf() {
        // Ohne Erlaubnis kaeme sie nie an, gaelte aber als gemeldet.
        guard eingerichtet, lage.quelle.mitteilungen == .erlaubt, let bau = lage.quelle.bau else {
            return
        }
        let text = Meldungstext(TestTexte.ablauf(am: Self.langerTag(bau.ablauf, uhr.zone)))
        let um: Date?
        switch Ablaufplan.beimStart(bau, gemeldetFuer: merker.ablaufGemeldetFuer, jetzt: uhr.jetzt) {
        case .nichts:
            return
        case .sofort:
            um = nil
        case .plane(let zeit):
            um = zeit
        }
        meldungen.melde(.ablauf, text, um: um) { [weak self] angenommen in
            if angenommen {
                self?.merker.ablaufGemeldetFuer = bau.gebaut
            }
        }
    }

    /// Ende der Suche oder des Aufwaermens. Laeuft die App dann nicht, holt es der naechste Start nach.
    private func weckeZumWechsel(_ jetzt: Date) {
        guard let um = lage.naechsterWechsel(jetzt), um != geweckteZeit else {
            return
        }
        geweckteZeit = um
        uhr.wecke(um: um.addingTimeInterval(1)) { [weak self] in
            self?.rechneNeu()
        }
    }

    /// „23. März 2027“, auch auf einem iPhone in einer anderen Sprache.
    static func langerTag(_ datum: Date, _ zone: TimeZone) -> String {
        let monate = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
        var kalender = Calendar(identifier: .gregorian)
        kalender.timeZone = zone
        let teile = kalender.dateComponents([.year, .month, .day], from: datum)
        return "\(teile.day ?? 1). \(monate[max(1, min(12, teile.month ?? 1)) - 1]) \(teile.year ?? 0)"
    }

    // MARK: Testwelt

    /// Der Kern fragt aus seiner eigenen Warteschlange, bei jedem Stand. Darum wird hier nur gerechnet, nie gewartet.
    nonisolated var umwelt: Umwelt {
        // Immer die Uhr von jetzt: Zwischen zwei Meldungen wird ein Wert alt, ohne dass etwas geschieht.
        brett.jetzt.umwelt(jetzt: uhr.jetzt, zone: uhr.zone)
    }

    nonisolated func melde(_ zeile: String) {
        Startprotokoll.schreibe(zeile)
    }

    func wennZuckerBereit(_ tu: @escaping @MainActor () -> Void) {
        if zuckerIstBereit {
            tu()
        } else {
            wartenAufZucker.append(tu)
        }
    }
}

extension Meldungstext {
    init(_ paar: (titel: String, text: String)) {
        self.init(titel: paar.titel, text: paar.text)
    }
}

/// Die letzte Lage, fuer jeden Thread.
private final class Brett: @unchecked Sendable {
    private let schloss = NSLock()
    private var lage = Betriebslage()

    func haenge(_ neu: Betriebslage) {
        schloss.lock()
        lage = neu
        schloss.unlock()
    }

    var jetzt: Betriebslage {
        schloss.lock()
        defer { schloss.unlock() }
        return lage
    }
}
