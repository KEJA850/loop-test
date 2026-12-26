import Foundation
import Kern

// Alles, was die Huelle ueber die Seite entscheidet: wann neu bauen, wann aufgeben, was in welcher Reihenfolge (bruecke.md 7).
// Nur Foundation, darum laeuft es am PC mit gespielter Uhr und gespielter Webansicht. WebKit steht in Webansicht.swift.

/// Wie eine Uebergabe an die Seite ausging.
enum Uebergabe: Equatable, Sendable {
    case angekommen
    /// Die Seite kennt `vomKern` nicht oder ist daran gescheitert.
    case fehler(String)
    /// WebKit sagt, dass es diese Seite nicht mehr gibt.
    case seiteWeg
}

/// Die Webansicht, so weit die Entscheidungen sie kennen muessen.
@MainActor
protocol Seitenflaeche: AnyObject {
    /// Wirft die alte Webansicht ganz weg und baut eine neue. Nie nur neu laden (bruecke.md 7.1).
    /// Unter dieser Nummer meldet sie danach alles, was von dieser Seite kommt.
    func baueSeite(_ nummer: Int)

    /// Ruft in der Seite `vomKern(text)`. Meldet sich genau einmal, ausser die Seite ist schon weggeworfen.
    func uebergib(_ text: String, _ nummer: Int, fertig: @escaping @MainActor (Uebergabe) -> Void)

    /// Wirft die Webansicht weg und zeigt die Notseite.
    func zeigeNotseite()

    /// Hell oder dunkel, wie gewaehlt.
    func setze(_ modus: Standkopf.Modus)

    /// Liegt gerade etwas von iOS oder der „Pruefbau“ darueber? Dann zeichnet die Seite vielleicht nicht.
    var istVerdeckt: Bool { get }
}

/// Der Kern, so weit die Huelle ihn anspricht.
@MainActor
protocol Kernweg: AnyObject {
    func empfange(_ text: String)
    func kehreZurueck()
    func geheInDenHintergrund()
    func neueMinute()
    func melde(_ ereignis: Ereignis)
    func melde(_ anlass: Umweltanlass)
    /// Einmal, sobald alles gebucht, gerechnet und abgeglichen ist.
    func wennFertig(_ tu: @escaping @MainActor () -> Void)
}

@MainActor
final class Seitenlauf {
    /// Sekunden. Vorlaeufig, am iPhone nachzumessen (bruecke.md 10.1 Nr. 8).
    struct Fristen {
        /// Der erste Start der Webansicht dauert manchmal lange.
        var bisLaden = 30.0
        /// Von `laden` bis zur Antwort. Die Seite fragt nach 15 Sekunden selbst noch einmal.
        var bisAntwort = 30.0
        var bisBild = 10.0
        var nachRueckkehr = 5.0
        /// So lange darf Loops Zuckerspeicher die erste Nachricht aufhalten.
        var bisZucker = 5.0
        /// So lange wartet zum Beispiel „iPhone-Einstellungen oeffnen“ auf die Antwort davor.
        var bisWunsch = 2.0
        /// Eine Uebergabe dauert Bruchteile einer Sekunde. Kommt so lange nichts zurueck, haengt die Seite.
        var bisUebergabe = 15.0
    }

    enum Lage: Equatable {
        case hinten
        /// Zu sehen, aber nicht bedienbar: kurz nach der Rueckkehr, im Kontrollzentrum, unter einer Frage von iOS.
        case sichtbar
        case vorne
    }

    enum Zustand: Equatable {
        /// Keine Webansicht. Sie entsteht, sobald die App ganz vorne ist.
        case keine
        case laedt
        case wartetAufAntwort
        case wartetAufBild
        case steht
        case notseite
    }

    /// Fuer die Seite „Pruefbau“ und das Mac-Projekt.
    struct Messung: Equatable {
        var gebaut = 0.0
        var bisLaden: Double?
        var bisBild: Double?
        /// Von der Uebergabe eines Stands bis `gezeichnet`.
        var letztesBild: Double?
        var laengstesBild = 0.0
        var letzterStand = 0
        var groessterStand = 0
        var gebauteSeiten = 0
        var start = Startzeiten()
        /// „Seite steht nach …“, wie im Startprotokoll.
        var startzeile = ""
    }

    private enum Sendung {
        case stand(String, laufend: Int?)
        case wunsch(Wunsch, seit: Double)
    }

    static let versuche = 3
    /// So viele Abstuerze einer schon gezeichneten Seite in so vielen Sekunden, dann Notseite. Sonst flackerte sie ohne Ende.
    static let abstuerze = 3
    static let absturzzeit = 60.0

    private let kern: any Kernweg
    private let uhr: any Huellenuhr
    private let zeit: Hintergrundzeit
    private let fristen: Fristen
    private let erfuelle: @MainActor (Wunsch) -> Void
    private let melde: @MainActor (String) -> Void
    weak var flaeche: (any Seitenflaeche)?
    /// Jede Antwort des Kerns, auch die an niemanden mehr. Kommt vor dem Wunsch dazu.
    var beiAntwort: (@MainActor (Standkopf.Antwort) -> Void)?
    var beiEreignis: (@MainActor (Ereignis) -> Void)?
    #if PRUEFBAU
    var pruefschalter: Pruefschalter?
    #endif

    private(set) var lage = Lage.hinten
    private(set) var zustand = Zustand.keine
    private(set) var messung = Messung()
    private(set) var istUnlesbar = false
    private var seite = 0
    /// War sie beim letzten Nachsehen verdeckt? Danach bekommt sie noch einmal Zeit. Jede Wartezeit fragt fuer sich.
    private var warBeimBildVerdeckt = false
    private var warBeimUebergebenVerdeckt = false
    private var ladenummer: UUID?
    /// Die Antwort auf ihr `laden` trug diese Nummer. Meldet die Seite eine kleinere, hat sie den Stand nie genommen.
    private var antwortLaufend: Int?
    /// So hoch muss `laufend` im naechsten `gezeichnet` wenigstens sein.
    private var erwartet: Int?
    /// Wie oft hintereinander eine Seite nicht einmal `laden` geschickt oder danach nicht gezeichnet hat.
    private var ohneLaden = 0
    private var ohneBild = 0
    private var gestorben: [Double] = []
    private var ausgang: [Sendung] = []
    private var unterwegs = false
    private var uebergeben: [(laufend: Int, um: Double)] = []
    private var modus: Standkopf.Modus?
    private var ereignisse: [Ereignis] = []
    /// Nachrichten der Seite, solange Loops Zuckerspeicher noch nicht bereit ist.
    private var eingang: [(text: String, halt: Hintergrundzeit.Halt)] = []
    private var zuckerBereit = false
    private lazy var frist = Vordergrundfrist(uhr) { [weak self] in self?.fristUm() }
    private lazy var uebergabefrist = Vordergrundfrist(uhr) { [weak self] in self?.uebergabeUm() }
    private lazy var minute = Minutentakt(uhr) { [weak self] in self?.kern.neueMinute() }

    init(
        kern: any Kernweg, uhr: any Huellenuhr, zeit: Hintergrundzeit, fristen: Fristen = Fristen(),
        erfuelle: @escaping @MainActor (Wunsch) -> Void, melde: @escaping @MainActor (String) -> Void
    ) {
        self.kern = kern
        self.uhr = uhr
        self.zeit = zeit
        self.fristen = fristen
        self.erfuelle = erfuelle
        self.melde = melde
    }

    // MARK: Was iOS meldet

    /// Einmal, sobald es die Oberflaeche gibt. Sie kann entstehen, wenn die App laengst vorne ist.
    func starte(_ lage: Lage) {
        uhr.wecke(in: fristen.bisZucker) { [weak self] in
            self?.lassNachrichtenDurch()
        }
        messung.start.merke(.fenster, uhr.sekunden)
        if lage == .hinten {
            // Vom Sensor geweckt: Nur die Zeitzone nachsehen (bruecke.md 2.3).
            kern.melde(.zeitzone)
            return
        }
        kommtNachVorne()
        if lage == .vorne {
            wirdAktiv(lebt: true)
        }
    }

    /// `sceneWillEnterForeground`. Davor hat die Webansicht die gemerkte Zeitzone geleert (bruecke.md 4.2).
    func kommtNachVorne() {
        guard lage == .hinten else {
            return
        }
        setzeLage(.sichtbar)
        #if PRUEFBAU
        pruefschalter?.istZurueck()
        #endif
        kern.kehreZurueck()
        minute.starte()
        if zustand == .steht || zustand == .notseite {
            gibEreignisseFrei()
        }
    }

    /// `sceneDidBecomeActive`.
    /// - Parameter lebt: ob WebKit noch eine Seite hat. Die Meldung, dass sie weg ist, kommt manchmal gar nicht.
    func wirdAktiv(lebt: Bool) {
        if lage == .hinten {
            kommtNachVorne()
        }
        setzeLage(.vorne)
        if zustand == .keine {
            baue()
        } else if !lebt, zustand == .steht {
            melde("Webansicht war weg, ohne Meldung von iOS")
            baue()
        }
    }

    /// `sceneWillResignActive`
    func wirdInaktiv() {
        if lage == .vorne {
            setzeLage(.sichtbar)
        }
    }

    /// `sceneDidEnterBackground`
    func gehtNachHinten() {
        guard lage != .hinten else {
            return
        }
        setzeLage(.hinten)
        minute.halte()
        // Bei der Rueckkehr kommt einmal alles. Was iOS oeffnen sollte, geht von hier aus nicht mehr.
        let uebrig = nimmWuensche()
        ausgang = []
        uebergabefrist.loesche()
        for wunsch in uebrig where !Self.oeffnetEtwas(wunsch) {
            erfuelle(wunsch)
        }
        let halt = zeit.halte()
        kern.geheInDenHintergrund()
        kern.wennFertig { [zeit] in
            zeit.lasse(halt)
        }
    }

    /// `webViewWebContentProcessDidTerminate`
    func istAbgestuerzt(_ nummer: Int) {
        guard nummer == seite, zustand != .keine, zustand != .notseite else {
            return
        }
        guard lage == .vorne else {
            // iOS nimmt sich den Speicher einer App im Hintergrund. Daran ist die Seite nicht schuld.
            melde("Webansicht im Hintergrund weggeworfen")
            vergissSeite()
            return
        }
        melde("Webansicht abgestuerzt")
        guard zustand == .steht else {
            istGescheitert()
            return
        }
        if istEineSchleife() {
            gibAuf()
        } else {
            baue()
        }
    }

    /// Eine Seite, die schon stand, ist wieder weg. Dreimal in einer Minute ist kein Zufall mehr.
    private func istEineSchleife() -> Bool {
        gestorben = gestorben.filter { uhr.sekunden - $0 < Self.absturzzeit } + [uhr.sekunden]
        return gestorben.count >= Self.abstuerze
    }

    /// Loops Zuckerspeicher ist bereit oder hat einen Fehler gemeldet.
    func zuckerIstBereit() {
        lassNachrichtenDurch()
    }

    // MARK: Von der Seite

    func nimm(_ text: String, von nummer: Int) {
        guard nummer == seite, zustand != .keine, zustand != .notseite else {
            // Was ankam, solange sie galt, hat der Kern schon. Ein spaetes `laden` von ihr zaehlte dort als neuer Versuch.
            melde("Nachricht einer weggeworfenen Seite")
            return
        }
        #if PRUEFBAU
        guard let text = pruefschalter == nil ? text : pruefschalter?.vonDerSeite(text) else {
            return
        }
        #endif
        let kopf = Auftragskopf(text)
        // Vor dem Weitergeben: Die Antwort darauf muss schon wissen, zu welchem `laden` sie gehoert.
        if let kopf, kopf.auftrag == "laden" {
            nimmLaden(kopf.nummer)
        }
        // Schon jetzt um Zeit bitten, nicht erst beim Verlassen (bruecke.md 7.1).
        gibWeiter(text)
        if let kopf, kopf.auftrag == "gezeichnet" {
            nimmBild(laufend: kopf.inhalt.laufend ?? 0, ok: kopf.inhalt.ok == true, zeichen: kopf.inhalt.zeichen ?? 0)
        }
    }

    /// Eigener Auftrag, zum Beispiel von der Notseite. Die Antwort kommt ueber `beiAntwort`.
    func schickeSelbst(_ text: String) {
        gibWeiter(text)
    }

    private func gibWeiter(_ text: String) {
        let halt = zeit.halte()
        guard zuckerBereit else {
            eingang.append((text, halt))
            return
        }
        anDenKern(text, halt)
    }

    private func lassNachrichtenDurch() {
        zuckerBereit = true
        let wartende = eingang
        eingang = []
        for (text, halt) in wartende {
            anDenKern(text, halt)
        }
    }

    private func anDenKern(_ text: String, _ halt: Hintergrundzeit.Halt) {
        kern.empfange(text)
        kern.wennFertig { [zeit] in
            zeit.lasse(halt)
        }
    }

    /// Schritte, die nur die Webansicht selbst sieht.
    func merke(_ schritt: Startzeiten.Schritt, von nummer: Int) {
        if nummer == seite {
            messung.start.merke(schritt, uhr.sekunden)
        }
    }

    private func nimmLaden(_ nummer: UUID) {
        messung.start.merke(.laden, uhr.sekunden)
        if messung.bisLaden == nil {
            messung.bisLaden = uhr.sekunden - messung.gebaut
        }
        if ladenummer == nummer, zustand == .wartetAufAntwort || zustand == .wartetAufBild {
            // Dieselbe Seite fragt nach: alle 15 Sekunden, bis eine Antwort kommt (Entscheidung 27), oder weil die nicht passte.
            // Die Zeit laeuft weiter. Sonst kaeme bei einem stummen Kern nie die Notseite.
            return
        }
        ladenummer = nummer
        antwortLaufend = nil
        erwartet = nil
        zustand = .wartetAufAntwort
        frist.setze(fristen.bisAntwort)
    }

    private func nimmBild(laufend: Int, ok: Bool, zeichen: Int) {
        guard ok else {
            nichtGezeichnet(laufend)
            return
        }
        merkeZeichendauer(laufend)
        guard let erwartet, laufend >= erwartet, zeichen > 0 else {
            return
        }
        self.erwartet = nil
        frist.loesche()
        guard zustand == .wartetAufBild else {
            return
        }
        zustand = .steht
        ohneLaden = 0
        ohneBild = 0
        if messung.bisBild == nil {
            messung.bisBild = uhr.sekunden - messung.gebaut
            messung.start.merke(.bild, uhr.sekunden)
            // Nur die erste Seite nach dem App-Start hat auch den App-Start davor.
            messung.startzeile = messung.start.zeile(beginn: messung.gebauteSeiten == 1 ? uhr.prozessbeginn : nil)
            melde(messung.startzeile)
        }
        gibEreignisseFrei()
    }

    /// Die Seite sagt selbst, dass es nicht geht.
    private func nichtGezeichnet(_ laufend: Int) {
        melde("Seite kann nicht zeichnen")
        guard let antwortLaufend, laufend >= antwortLaufend else {
            // Sie konnte den Stand gar nicht erst nehmen.
            istGescheitert()
            return
        }
        // Sie hat die Eingabe schon beiseitegelegt und „Heute“ versucht. Einmal bekommt sie noch eine neue Webansicht,
        // klappt es dann wieder nicht, kommt die Notseite (Entscheidung 30).
        if zustand == .steht, istEineSchleife() {
            gibAuf()
            return
        }
        ohneBild = max(ohneBild + 1, Self.versuche - 1)
        versucheOderGibAuf()
    }

    private func merkeZeichendauer(_ laufend: Int) {
        if let treffer = uebergeben.last(where: { $0.laufend == laufend }) {
            let dauer = uhr.sekunden - treffer.um
            messung.letztesBild = dauer
            messung.laengstesBild = max(messung.laengstesBild, dauer)
        }
        uebergeben.removeAll { $0.laufend <= laufend }
    }

    // MARK: Vom Kern

    /// Jeder Stand, in der Reihenfolge des Kerns.
    func nimmStand(_ text: String, _ kopf: Standkopf?) {
        guard let kopf else {
            melde("Stand ohne lesbaren Kopf")
            return
        }
        istUnlesbar = kopf.istUnlesbar
        if let antwort = kopf.antwort {
            beiAntwort?(antwort)
        }
        // Im Hintergrund schickt die Huelle nichts (bruecke.md 4.2).
        guard lage != .hinten else {
            return
        }
        if let neuer = kopf.modus, neuer != modus {
            modus = neuer
            flaeche?.setze(neuer)
        }
        switch zustand {
        case .keine, .laedt, .notseite:
            // Vor ihrem `laden` uebergeht die Seite alles, und mit der Antwort darauf kommt ohnehin der ganze Stand.
            return
        case .wartetAufAntwort, .wartetAufBild, .steht:
            break
        }
        messung.letzterStand = text.utf8.count
        messung.groessterStand = max(messung.groessterStand, text.utf8.count)
        ausgang.append(.stand(text, laufend: kopf.laufend))
        if let antwort = kopf.antwort, antwort.nummer == ladenummer {
            beantwortet(antwort, kopf)
        } else if kopf.anlass == "rueckkehr" {
            verlangeLebenszeichen(kopf.laufend)
        }
        schicke()
    }

    private func beantwortet(_ antwort: Standkopf.Antwort, _ kopf: Standkopf) {
        guard antwort.ok else {
            // Ein abgelehntes `laden` ist ein Fehler im Bau. Die Seite bliebe fuer immer leer.
            melde("laden abgelehnt: \(antwort.grund ?? "")")
            istGescheitert()
            return
        }
        guard zustand == .wartetAufAntwort else {
            return
        }
        zustand = .wartetAufBild
        messung.start.merke(.antwort, uhr.sekunden)
        antwortLaufend = kopf.laufend
        erwartet = kopf.laufend
        frist.setze(fristen.bisBild)
    }

    private func verlangeLebenszeichen(_ laufend: Int) {
        switch zustand {
        case .steht:
            erwartet = laufend
            frist.setze(fristen.nachRueckkehr)
        case .wartetAufBild:
            frist.lassWenigstens(fristen.nachRueckkehr)
        case .wartetAufAntwort:
            // Sie schickt jetzt ihr `laden` noch einmal (bruecke.md 4.2). Tut sie das nicht, haengt sie.
            frist.setze(fristen.bisAntwort)
        case .keine, .laedt, .notseite:
            break
        }
    }

    /// Worum der Kern bittet, immer nach der Antwort an die Seite. Zuerst muss die wirklich angekommen sein,
    /// sonst faellt sie in den Hintergrund, weil iOS schon etwas anderes zeigt (bruecke.md 3.5).
    func nimmWunsch(_ wunsch: Wunsch) {
        if case .gezeichnet = wunsch {
            // Das hat die Huelle schon beim Ankommen gelesen, damit ein langsamer Kern nie wie eine haengende Seite aussieht.
            return
        }
        if case .teilenAbbrechen = wunsch {
            ausgang.removeAll { sendung in
                if case .wunsch(.datenTeilen(_), _) = sendung {
                    return true
                }
                return false
            }
        }
        guard Self.wartetAufAntwort(wunsch), !ausgang.isEmpty || unterwegs else {
            fuehreAus(wunsch)
            return
        }
        ausgang.append(.wunsch(wunsch, seit: uhr.sekunden))
        uhr.wecke(in: fristen.bisWunsch) { [weak self] in
            self?.lassWuenscheDurch()
        }
    }

    private static func oeffnetEtwas(_ wunsch: Wunsch) -> Bool {
        wunsch == .einstellungenOeffnen || wunsch == .fotoWaehlen
    }

    private static func wartetAufAntwort(_ wunsch: Wunsch) -> Bool {
        switch wunsch {
        case .einstellungenOeffnen, .fotoWaehlen, .datenTeilen, .rohdateienTeilen, .einrichtungFertig:
            return true
        default:
            return false
        }
    }

    private func fuehreAus(_ wunsch: Wunsch) {
        if lage == .hinten, Self.oeffnetEtwas(wunsch) {
            return
        }
        erfuelle(wunsch)
    }

    private func lassWuenscheDurch() {
        let faellig = nimmWuensche { self.uhr.sekunden - $0 >= self.fristen.bisWunsch - 0.01 }
        for wunsch in faellig {
            melde("Antwort noch nicht angekommen, geht trotzdem weiter")
            fuehreAus(wunsch)
        }
    }

    private func nimmWuensche(_ gilt: (Double) -> Bool = { _ in true }) -> [Wunsch] {
        var genommen: [Wunsch] = []
        ausgang.removeAll { sendung in
            guard case .wunsch(let wunsch, let seit) = sendung, gilt(seit) else {
                return false
            }
            genommen.append(wunsch)
            return true
        }
        return genommen
    }

    // MARK: Ereignisse

    /// Das Ende von Teilen, Foto oder Suche. Im Hintergrund und solange keine Seite dasteht, wartet es (bruecke.md 4.2).
    func nimm(_ ereignis: Ereignis) {
        ereignisse.append(ereignis)
        if lage != .hinten, zustand == .steht || zustand == .notseite {
            gibEreignisseFrei()
        }
    }

    private func gibEreignisseFrei() {
        let alle = ereignisse
        ereignisse = []
        for ereignis in alle {
            kern.melde(ereignis)
            beiEreignis?(ereignis)
        }
    }

    // MARK: Zur Seite, eines nach dem anderen

    private func schicke() {
        guard lage != .hinten, !unterwegs, !ausgang.isEmpty else {
            return
        }
        switch ausgang.removeFirst() {
        case .wunsch(let wunsch, _):
            fuehreAus(wunsch)
            schicke()
        case .stand(let text, let laufend):
            unterwegs = true
            uebergabefrist.setze(fristen.bisUebergabe)
            if let laufend {
                uebergeben.append((laufend, uhr.sekunden))
            }
            let diese = seite
            flaeche?.uebergib(text, diese) { [weak self] ergebnis in
                self?.istUebergeben(ergebnis, diese)
            }
        }
    }

    private func istUebergeben(_ ergebnis: Uebergabe, _ nummer: Int) {
        guard nummer == seite, unterwegs else {
            return
        }
        unterwegs = false
        uebergabefrist.loesche()
        switch ergebnis {
        case .angekommen:
            break
        case .fehler(let art):
            // Was daraus wird, entscheidet das fehlende `gezeichnet`.
            melde("Uebergabe an die Seite: \(art)")
        case .seiteWeg:
            istAbgestuerzt(nummer)
            return
        }
        schicke()
    }

    // MARK: Neu bauen oder aufgeben

    /// „Nochmal versuchen“ auf der Notseite.
    func versucheNochmal() {
        guard zustand == .notseite else {
            return
        }
        ohneLaden = 0
        ohneBild = 0
        gestorben = []
        baue()
    }

    /// Fuer die Seite „Pruefbau“ und Tests im Simulator: als haette iOS sie weggenommen.
    func wirfSeiteWeg() {
        guard zustand != .notseite, zustand != .keine else {
            return
        }
        melde("Seite von Hand weggeworfen")
        baue()
    }

    /// Entstehen darf eine Webansicht nur, solange die App ganz vorne ist (bruecke.md 7.1). Sonst holt es `wirdAktiv` nach.
    private func baue() {
        vergissSeite()
        guard lage == .vorne else {
            return
        }
        seite += 1
        zustand = .laedt
        messung.gebaut = uhr.sekunden
        messung.bisLaden = nil
        messung.bisBild = nil
        if messung.gebauteSeiten > 0 {
            messung.start = Startzeiten()
        }
        messung.start.merke(.bauen, uhr.sekunden)
        messung.gebauteSeiten += 1
        #if PRUEFBAU
        pruefschalter?.neueSeite()
        #endif
        frist.setze(fristen.bisLaden)
        flaeche?.baueSeite(seite)
    }

    /// Ab hier gilt nichts mehr, was sie noch schickt oder was fuer sie bestimmt war.
    private func vergissSeite() {
        zustand = .keine
        ladenummer = nil
        antwortLaufend = nil
        erwartet = nil
        unterwegs = false
        uebergeben = []
        frist.loesche()
        uebergabefrist.loesche()
        let uebrig = nimmWuensche()
        ausgang = []
        for wunsch in uebrig {
            fuehreAus(wunsch)
        }
    }

    private func istGescheitert() {
        if zustand == .laedt {
            ohneLaden += 1
        } else {
            ohneBild += 1
        }
        versucheOderGibAuf()
    }

    private func versucheOderGibAuf() {
        if ohneLaden >= Self.versuche || ohneBild >= Self.versuche {
            gibAuf()
        } else {
            baue()
        }
    }

    private func gibAuf() {
        melde("Notseite")
        vergissSeite()
        zustand = .notseite
        flaeche?.zeigeNotseite()
        // Auf eine Seite, die es nicht gibt, soll nichts warten: Ein Senden zaehlt trotzdem.
        gibEreignisseFrei()
    }

    // MARK: Fristen

    private func setzeLage(_ neue: Lage) {
        lage = neue
        frist.zaehle(neue == .vorne)
        uebergabefrist.zaehle(neue == .vorne)
    }

    /// Unter dem Teilen-Menue oder der Fotowahl zaehlt keine Wartezeit, und danach beginnt sie noch einmal.
    /// Gefragt wird erst, wenn eine um ist. So kann kein vergessenes „wieder frei“ alles fuer immer anhalten.
    private func giltNochNicht(_ warVerdeckt: ReferenceWritableKeyPath<Seitenlauf, Bool>) -> Bool {
        let verdeckt = flaeche?.istVerdeckt == true
        defer { self[keyPath: warVerdeckt] = verdeckt }
        return verdeckt || self[keyPath: warVerdeckt]
    }

    private func fristUm() {
        guard !giltNochNicht(\.warBeimBildVerdeckt) else {
            frist.setze(fristen.nachRueckkehr)
            return
        }
        switch zustand {
        case .keine, .notseite:
            break
        case .laedt:
            melde("Seite meldet sich nicht")
            istGescheitert()
        case .wartetAufAntwort:
            // Der Kern schweigt. Eine neue Seite bekaeme auch nichts, und weiss bleiben darf sie nicht.
            melde("Kern antwortet nicht auf laden")
            gibAuf()
        case .wartetAufBild:
            melde("Seite zeichnet nicht")
            istGescheitert()
        case .steht:
            melde("Seite antwortet nach der Rueckkehr nicht")
            baue()
        }
    }

    private func uebergabeUm() {
        guard unterwegs else {
            return
        }
        guard !giltNochNicht(\.warBeimUebergebenVerdeckt) else {
            uebergabefrist.setze(fristen.nachRueckkehr)
            return
        }
        melde("Seite nimmt nichts mehr an")
        if zustand == .steht {
            baue()
        } else {
            istGescheitert()
        }
    }
}
