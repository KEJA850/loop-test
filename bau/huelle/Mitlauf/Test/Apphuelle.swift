import Foundation
import Kern

/// Sensor, Loop und iOS, so weit sie nichts mit der Seite zu tun haben. In der App baut das der Betrieb (T20, T21, T23 bis T25),
/// im kleinen Mac-Projekt ist es gespielt.
protocol Testwelt: AnyObject, Sendable {
    /// Alles, was gerade bekannt ist. Der Kern fragt aus seiner eigenen Warteschlange, bei jedem Stand.
    var umwelt: Umwelt { get }

    /// Eine Zeile fuers Startprotokoll. Von ueberall.
    func melde(_ zeile: String)

    /// `einrichtungFertig`, `sensorSuchen`, `aussehenGeaendert`, `zuckerHinweisWeg`. Alles andere macht die Huelle.
    @MainActor func erfuelle(_ wunsch: Wunsch)

    /// Ruft einmal, sobald Loops Zuckerspeicher bereit ist oder einen Fehler meldet (GlucoseStore.onReady).
    @MainActor func wennZuckerBereit(_ tu: @escaping @MainActor () -> Void)
}

enum Fotowahl: Sendable {
    /// Schon verkleinert, als JPEG.
    case bild(Data)
    case abgebrochen
    case gehtNicht
}

/// Was nur UIKit kann. In der App steht es in Geraet.swift.
@MainActor
protocol Iphone: Zeitbitte, Teilmenue {
    func oeffneEinstellungen()
    func waehleFoto(_ fertig: @escaping @MainActor (Fotowahl) -> Void)
}

/// Verbindet Seite, Kern und iOS. Es gibt sie einmal, so lange die App lebt, denn es darf nur einen Kern geben.
///
/// Entscheiden tut sie nichts: Ueber die Seite entscheidet `Seitenlauf`, ueber Eintraege der Kern.
@MainActor
final class Apphuelle {
    let kern: Kern
    let lauf: Seitenlauf
    let notseite: Notseitenlauf
    let quelle: Seitenquelle
    private let welt: any Testwelt
    private let iphone: any Iphone
    private let fotos: Fotoablage
    private let ordner: URL
    private let teilordner: URL
    private let teilablauf: Teilablauf
    #if PRUEFBAU
    let pruefschalter: Pruefschalter
    let prozessbeginn: Double?
    #endif

    /// - Parameters:
    ///   - ordner: wo der Kern seine Dateien hat. Das Foto liegt darin unter `bild`.
    ///   - teilordner: nur fuer Kopien beim Teilen.
    ///   - platte: gehoert zu `ordner`.
    ///   - seite: liest eine Datei der Seite aus dem App-Paket.
    init(
        ordner: URL, teilordner: URL, platte: any Platte, uhr: Uhr, loop: any Loopanschluss, welt: any Testwelt,
        dateibau: any Dateibau, iphone: any Iphone, huellenuhr: any Huellenuhr, fristen: Seitenlauf.Fristen = .init(),
        seite: @escaping @Sendable (String) -> Data?
    ) {
        self.ordner = ordner
        self.teilordner = teilordner
        // Kopien vom letzten Mal. Beim App-Start liest sie niemand mehr.
        try? FileManager.default.removeItem(at: teilordner)
        self.welt = welt
        self.iphone = iphone
        let fotos = Fotoablage(ordner: ordner.appendingPathComponent("bild", isDirectory: true))
        self.fotos = fotos
        quelle = Seitenquelle(lies: seite, foto: { fotos.lies($0) })
        let empfang = Kernempfang(welt: welt, fotos: fotos)
        var platte = platte
        #if PRUEFBAU
        let pruefschalter = Pruefschalter(uhr: huellenuhr)
        self.pruefschalter = pruefschalter
        prozessbeginn = huellenuhr.prozessbeginn
        platte = Stoerplatte(platte, pruefschalter.platte)
        let dateibau: any Dateibau = Stoerbau(dateibau, pruefschalter)
        empfang.suche = pruefschalter.suche
        #endif
        let kern = Kern(platte: platte, uhr: uhr, loop: loop, huelle: empfang)
        self.kern = kern
        dateibau.verbinde(kern)
        // Der Kern haelt seine Huelle nicht fest.
        let weg = Kernanschluss(kern, empfang)
        let zeit = Hintergrundzeit(iphone) { welt.melde($0) }
        let eigene = Weiche()
        lauf = Seitenlauf(
            kern: weg, uhr: huellenuhr, zeit: zeit, fristen: fristen,
            erfuelle: { eigene.erfuelle?($0) }, melde: { welt.melde($0) }
        )
        teilablauf = Teilablauf(bau: dateibau, menue: iphone) { eigene.ereignis?($0) }
        let lauf = lauf
        notseite = Notseitenlauf(
            jetzt: { Zeitpunkt(datum: huellenuhr.wanduhr, zone: .current) },
            istUnlesbar: { lauf.istUnlesbar },
            schicke: { lauf.schickeSelbst($0) }
        )
        empfang.verbinde(self)
        eigene.erfuelle = { [weak self] in self?.erfuelle($0) }
        eigene.ereignis = { [weak self] in self?.lauf.nimm($0) }
        lauf.beiAntwort = { [weak self] in self?.notseite.nimm($0) }
        lauf.beiEreignis = { [weak self] in self?.notseite.nimm($0) }
        #if PRUEFBAU
        lauf.pruefschalter = pruefschalter
        #endif
        welt.wennZuckerBereit { [weak lauf] in
            lauf?.zuckerIstBereit()
        }
    }

    /// Der Umweg, weil `self` beim Anlegen der Teile noch nicht fertig ist.
    @MainActor
    private final class Weiche {
        var erfuelle: (@MainActor (Wunsch) -> Void)?
        var ereignis: (@MainActor (Ereignis) -> Void)?
    }

    // MARK: Von Sensor und Suche

    /// Neuer Messwert oder anderer Zustand von Sensor oder Bluetooth.
    func meldeZucker() {
        kern.melde(.zucker)
    }

    /// iOS meldet einen neuen Tag oder eine andere Uhr. Davor hat die Webansicht die gemerkte Zeitzone geleert.
    func melde(_ anlass: Umweltanlass) {
        kern.melde(anlass)
    }

    /// Ende der Suche, auch im Hintergrund. Nie direkt an den Kern, sonst geht es dort verloren (bruecke.md 4.2).
    func melde(_ ereignis: Ereignis) {
        lauf.nimm(ereignis)
    }

    // MARK: Was iOS der Webansicht meldet

    /// Einmal, sobald sie dasteht.
    func starte(_ lage: Seitenlauf.Lage) {
        lauf.starte(lage)
        teilablauf.istVorne(lage != .hinten)
    }

    /// Davor `NSTimeZone.resetSystemTimeZone()`.
    func kommtNachVorne() {
        lauf.kommtNachVorne()
        teilablauf.istVorne(true)
    }

    func wirdAktiv(lebt: Bool) {
        lauf.wirdAktiv(lebt: lebt)
        teilablauf.istVorne(true)
    }

    func wirdInaktiv() {
        lauf.wirdInaktiv()
    }

    func gehtNachHinten() {
        teilablauf.istVorne(false)
        lauf.gehtNachHinten()
        #if PRUEFBAU
        beendeSuche()
        #endif
    }

    #if PRUEFBAU
    /// „Suche endet im Hintergrund“: Die Seite erfaehrt es erst nach der Rueckkehr.
    private func beendeSuche() {
        let umwelt = welt.umwelt
        guard pruefschalter.sucheEndetHinten, let beginn = umwelt.sucheSeit else {
            return
        }
        pruefschalter.sucheEndetHinten = false
        pruefschalter.suche.lassAblaufen(beginn)
        melde(.sensorNichtGefunden(erst: !umwelt.sensorVerbunden))
    }
    #endif

    /// „Dateien an Kevin senden“ auf der Notseite.
    func sendeDateien() {
        notseite.sendeDateien()
    }

    /// „Nochmal versuchen“
    func versucheNochmal() {
        lauf.versucheNochmal()
    }

    // MARK: Wuensche des Kerns

    private func erfuelle(_ wunsch: Wunsch) {
        switch wunsch {
        case .einstellungenOeffnen:
            iphone.oeffneEinstellungen()
        case .fotoWaehlen:
            iphone.waehleFoto { [weak self] wahl in
                self?.nimm(wahl)
            }
        case .datenTeilen(let ausEnde):
            teilablauf.teile(ausEnde: ausEnde)
        case .rohdateienTeilen(let namen):
            teilablauf.teile(fertige: Rohdateien.kopiere(namen, von: ordner, nach: teilordner))
        case .teilenAbbrechen:
            teilablauf.brichAb()
        case .einrichtungFertig, .sensorSuchen, .aussehenGeaendert, .zuckerHinweisWeg:
            welt.erfuelle(wunsch)
        case .bilderAufraeumen, .bildLoeschen, .gezeichnet:
            // Die Bilder raeumt schon `Kernempfang` weg, `gezeichnet` liest `Seitenlauf` beim Ankommen.
            break
        }
    }

    /// Erst die neue Datei unter neuem Namen, dann `eigenes.json`, dann die alte weg (bruecke.md 2.2).
    private func nimm(_ wahl: Fotowahl) {
        switch wahl {
        case .bild(let daten):
            lauf.nimm(fotos.lege(daten).map(Ereignis.fotoDa) ?? .fotoGehtNicht)
        case .abgebrochen:
            lauf.nimm(.fotoAbgebrochen)
        case .gehtNicht:
            lauf.nimm(.fotoGehtNicht)
        }
    }
}

/// Was der Kern von der Huelle sieht. Er ruft aus seiner eigenen Warteschlange, die Reihenfolge bleibt.
final class Kernempfang: Huelle, @unchecked Sendable {
    private let welt: any Testwelt
    private let fotos: Fotoablage
    #if PRUEFBAU
    /// Steht, bevor es den Kern gibt.
    var suche: Suchschalter?
    #endif
    @MainActor private weak var ziel: Apphuelle?

    init(welt: any Testwelt, fotos: Fotoablage) {
        self.welt = welt
        self.fotos = fotos
    }

    @MainActor
    func verbinde(_ ziel: Apphuelle) {
        self.ziel = ziel
    }

    var umwelt: Umwelt {
        var umwelt = welt.umwelt
        let fotos = fotos
        umwelt.bildDa = { fotos.istDa($0) }
        #if PRUEFBAU
        umwelt.sucheSeit = suche?.beginn(umwelt.sucheSeit) ?? umwelt.sucheSeit
        #endif
        return umwelt
    }

    func anSeite(_ text: String) {
        // Hier und nicht auf dem Hauptthread: Nach 90 Tagen ist er lang.
        let kopf = Standkopf(text)
        aufDemHauptthread { ziel in
            #if PRUEFBAU
            let (text, kopf) = ziel.pruefschalter.umgeschrieben(text, kopf)
            ziel.pruefschalter.mitleser?(text)
            ziel.pruefschalter.zurSeite(kopf) { [weak ziel] in
                ziel?.lauf.nimmStand(text, kopf)
            }
            #else
            ziel.lauf.nimmStand(text, kopf)
            #endif
        }
    }

    func melde(_ zeile: String) {
        welt.melde(zeile)
    }

    func erfuelle(_ wunsch: Wunsch) {
        switch wunsch {
        case .bilderAufraeumen(let behalte):
            fotos.raeumeAuf(behalte: behalte)
        case .bildLoeschen(let kennung):
            fotos.loesche(kennung)
        default:
            break
        }
        aufDemHauptthread { ziel in
            #if PRUEFBAU
            ziel.pruefschalter.zurSeite(nil) { [weak ziel] in
                ziel?.lauf.nimmWunsch(wunsch)
            }
            #else
            ziel.lauf.nimmWunsch(wunsch)
            #endif
        }
    }

    /// Die Hauptschlange haelt die Reihenfolge ein. Ein `Task` verspricht das nicht.
    private func aufDemHauptthread(_ tu: @escaping @MainActor @Sendable (Apphuelle) -> Void) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let ziel = self.ziel {
                    tu(ziel)
                }
            }
        }
    }
}

/// Der echte Kern, vom Hauptthread aus gesehen.
@MainActor
final class Kernanschluss: Kernweg {
    private let kern: Kern
    /// Der Kern haelt sie nur schwach.
    private let empfang: Kernempfang

    init(_ kern: Kern, _ empfang: Kernempfang) {
        self.kern = kern
        self.empfang = empfang
    }

    func empfange(_ text: String) {
        kern.empfange(text)
    }

    func kehreZurueck() {
        kern.kehreZurueck()
    }

    func geheInDenHintergrund() {
        kern.geheInDenHintergrund()
    }

    func neueMinute() {
        kern.neueMinute()
    }

    func melde(_ ereignis: Ereignis) {
        kern.melde(ereignis)
    }

    func melde(_ anlass: Umweltanlass) {
        kern.melde(anlass)
    }

    func wennFertig(_ tu: @escaping @MainActor () -> Void) {
        kern.wennFertig {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    tu()
                }
            }
        }
    }
}
