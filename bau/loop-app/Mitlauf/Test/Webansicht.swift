import UIKit
import WebKit

// Die duenne Schicht um `Seitenlauf`: WebKit, Szene und Tastatur. Entschieden wird hier nichts.

/// Der ganze Bildschirm von „Loop Test“ (T19): die Seite in einer Webansicht, oder die Notseite.
///
/// Ein Fenster von Loop entsteht daneben nie. Links von aussen, Wischen zurueck und Vorschauen gibt es nicht.
final class Webansicht: UIViewController {
    private let huelle: Apphuelle
    private let iphone: Geraet
    /// Unter der Tastatur endet sie frueher. Die Seite merkt die neue Groesse selbst (`neuVermessen`).
    private let platz = UIView()
    private var unterkante: NSLayoutConstraint?
    private var seite: Seitenfenster?
    private var notseite: Notseite?
    private var tastatur = CGRect.zero
    private var beobachter: [any NSObjectProtocol] = []
    private var hatBegonnen = false

    init(huelle: Apphuelle, iphone: Geraet) {
        self.huelle = huelle
        self.iphone = iphone
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("gibt es nicht")
    }

    // MARK: Ansicht

    #if PRUEFBAU
    /// Nur fuer die Messung der Schrift im Simulator (d2/App): „Loop Test“ hat keinen Streifen, und auf dem kleinsten iPhone zaehlt jeder Punkt.
    /// In einer App auf einem iPhone setzt das niemand, dort steht der Streifen immer da.
    var ohneStreifen = false
    #endif

    override func viewDidLoad() {
        super.viewDidLoad()
        // Dieselbe Farbe wie die Seite, damit beim Bauen nichts weiss aufblitzt.
        view.backgroundColor = Self.grund
        platz.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(platz)
        let unterkante = platz.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        self.unterkante = unterkante
        var oben = view.topAnchor
        #if PRUEFBAU
        if !ohneStreifen {
            let streifen = Pruefstreifen { [weak self] in
                self?.zeigePruefbau()
            }
            streifen.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(streifen)
            NSLayoutConstraint.activate([
                streifen.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                streifen.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                streifen.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ])
            oben = streifen.bottomAnchor
        }
        #endif
        NSLayoutConstraint.activate([
            platz.topAnchor.constraint(equalTo: oben),
            platz.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            platz.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            unterkante,
        ])
        huelle.lauf.flaeche = self
        iphone.ansicht = self
        beobachte()
    }

    /// Loop legt diese Ansicht erst an, wenn alles bereit ist. Die Meldungen der Szene sind da vielleicht schon vorbei.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hatBegonnen else {
            return
        }
        hatBegonnen = true
        switch view.window?.windowScene?.activationState {
        case .foregroundActive: huelle.starte(.vorne)
        case .foregroundInactive: huelle.starte(.sichtbar)
        default: huelle.starte(.hinten)
        }
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        .portrait
    }

    override var shouldAutorotate: Bool {
        false
    }

    private static let grund = UIColor { eigenschaften in
        eigenschaften.userInterfaceStyle == .dark
            ? UIColor(red: 0x0C / 255, green: 0x14 / 255, blue: 0x19 / 255, alpha: 1)
            : UIColor(red: 0xEE / 255, green: 0xF2 / 255, blue: 0xF4 / 255, alpha: 1)
    }

    // MARK: Was iOS meldet

    private func beobachte() {
        auf(UIScene.willEnterForegroundNotification) { ich, meldung in
            guard ich.istEigeneSzene(meldung) else {
                return
            }
            // iOS merkt sich die alte Zeitzone im Arbeitsspeicher der App (bruecke.md 4.2).
            NSTimeZone.resetSystemTimeZone()
            ich.huelle.kommtNachVorne()
        }
        auf(UIScene.didActivateNotification) { ich, meldung in
            guard ich.istEigeneSzene(meldung) else {
                return
            }
            // Ist die Seite weg, hat WebKit auch ihre Adresse vergessen. Am iPhone nachsehen, ob das immer stimmt.
            ich.huelle.wirdAktiv(lebt: ich.seite?.ansicht.url != nil)
        }
        auf(UIScene.willDeactivateNotification) { ich, meldung in
            if ich.istEigeneSzene(meldung) {
                ich.huelle.wirdInaktiv()
            }
        }
        auf(UIScene.didEnterBackgroundNotification) { ich, meldung in
            if ich.istEigeneSzene(meldung) {
                ich.huelle.gehtNachHinten()
            }
        }
        auf(NSNotification.Name.NSSystemTimeZoneDidChange) { ich, _ in
            NSTimeZone.resetSystemTimeZone()
            ich.huelle.melde(.zeitzone)
        }
        auf(NSNotification.Name.NSCalendarDayChanged) { ich, _ in
            ich.huelle.melde(.mitternacht)
        }
        auf(NSNotification.Name.NSSystemClockDidChange) { ich, _ in
            ich.huelle.melde(.zeitzone)
        }
        auf(UIResponder.keyboardWillChangeFrameNotification) { ich, meldung in
            ich.folgeDerTastatur(meldung)
        }
    }

    /// Manche dieser Meldungen kommen nicht vom Hauptthread. Dorthin bringt sie die Hauptschlange.
    private func auf(_ name: Notification.Name, _ tu: @escaping @MainActor (Webansicht, Notification) -> Void) {
        beobachter.append(
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] meldung in
                nonisolated(unsafe) let meldung = meldung
                MainActor.assumeIsolated {
                    if let self, self.hatBegonnen {
                        tu(self, meldung)
                    }
                }
            })
    }

    private func istEigeneSzene(_ meldung: Notification) -> Bool {
        guard let szene = view.window?.windowScene else {
            return true
        }
        return meldung.object as? UIScene === szene
    }

    // MARK: Tastatur

    private func folgeDerTastatur(_ meldung: Notification) {
        guard let rahmen = meldung.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            return
        }
        tastatur = rahmen
        let dauer = meldung.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0
        stelleHoehe()
        UIView.animate(withDuration: dauer) {
            self.view.layoutIfNeeded()
        }
    }

    private func stelleHoehe() {
        // Der Rahmen gilt fuer den ganzen Bildschirm, die Ansicht hat ihre eigenen Masse.
        let hier = view.convert(tastatur, from: view.window?.windowScene?.screen.coordinateSpace ?? view)
        unterkante?.constant = -Tastatur.verdeckt(ansicht: view.bounds, tastatur: hier)
    }

    // MARK: Etwas darueber

    #if PRUEFBAU
    private func zeigePruefbau() {
        guard presentedViewController == nil else {
            return
        }
        let blatt = Pruefbau(Pruefseite(huelle, sensor: iphone.pruefsensor, zeilen: iphone.pruefzeilen))
        present(UINavigationController(rootViewController: blatt), animated: true, completion: nil)
    }

    /// Nur fuer Lauf D2: fuehrt ein Programm in der Seite aus und gibt zurueck, was es sagt. In `test` gibt es das nicht.
    /// Wo die Seite auf dem Bildschirm liegt.
    var seitenrahmen: CGRect? {
        seite.map { view.convert($0.ansicht.bounds, from: $0.ansicht) }
    }

    func frageSeite(_ programm: String, _ angaben: [String: Any], _ fertig: @escaping @MainActor (String?) -> Void) {
        guard let seite else {
            fertig(nil)
            return
        }
        seite.ansicht.callAsyncJavaScript(programm, arguments: angaben, in: nil, in: .page) { ergebnis in
            switch ergebnis {
            case .success(let wert):
                fertig(wert as? String)
            case .failure:
                fertig(nil)
            }
        }
    }
    #endif
}

// MARK: Seite bauen und wegwerfen

extension Webansicht: Seitenflaeche {
    /// Teilen-Menue, Fotowahl und „Pruefbau“ gehen alle von hier aus auf.
    var istVerdeckt: Bool {
        presentedViewController != nil
    }

    func baueSeite(_ nummer: Int) {
        entferneAlles()
        let neue = Seitenfenster(nummer: nummer, huelle: huelle, rahmen: platz.bounds)
        seite = neue
        lege(neue.ansicht)
        neue.lade()
    }

    func uebergib(_ text: String, _ nummer: Int, fertig: @escaping @MainActor (Uebergabe) -> Void) {
        guard let seite, seite.nummer == nummer else {
            fertig(.seiteWeg)
            return
        }
        seite.uebergib(text, fertig: fertig)
    }

    func zeigeNotseite() {
        entferneAlles()
        let neue = Notseite(huelle: huelle)
        notseite = neue
        lege(neue)
    }

    func setze(_ modus: Standkopf.Modus) {
        // Am ganzen Fenster, dann passen auch die Raender und was darueber aufgeht.
        switch modus {
        case .auto: overrideUserInterfaceStyle = .unspecified
        case .hell: overrideUserInterfaceStyle = .light
        case .dunkel: overrideUserInterfaceStyle = .dark
        }
    }

    private func entferneAlles() {
        seite?.wirfWeg()
        seite = nil
        notseite?.removeFromSuperview()
        notseite = nil
    }

    private func lege(_ ansicht: UIView) {
        ansicht.translatesAutoresizingMaskIntoConstraints = false
        platz.addSubview(ansicht)
        NSLayoutConstraint.activate([
            ansicht.topAnchor.constraint(equalTo: platz.topAnchor),
            ansicht.bottomAnchor.constraint(equalTo: platz.bottomAnchor),
            ansicht.leadingAnchor.constraint(equalTo: platz.leadingAnchor),
            ansicht.trailingAnchor.constraint(equalTo: platz.trailingAnchor),
        ])
    }
}

// MARK: Eine Webansicht mit ihrer Nummer

/// Genau eine Seite. Sie wird nie neu geladen, nur weggeworfen.
@MainActor
final class Seitenfenster: NSObject {
    static let kanal = "kern"

    let nummer: Int
    let ansicht: WKWebView
    private let huelle: Apphuelle

    init(nummer: Int, huelle: Apphuelle, rahmen: CGRect) {
        self.nummer = nummer
        self.huelle = huelle
        let einstellung = WKWebViewConfiguration()
        // Beides muss stehen, bevor die Webansicht entsteht (bruecke.md 7.1).
        einstellung.setURLSchemeHandler(Adressen(huelle, nummer), forURLScheme: Seitenquelle.schema)
        // Nichts davon soll auf der Platte landen. Gesichert wird nur ueber den Kern.
        einstellung.websiteDataStore = .nonPersistent()
        // Keine Links aus Telefonnummern oder Uhrzeiten.
        einstellung.dataDetectorTypes = []
        einstellung.allowsInlineMediaPlayback = true
        ansicht = WKWebView(frame: rahmen, configuration: einstellung)
        super.init()
        // WebKit haelt den Empfaenger fest. Ueber den Umweg bleibt die weggeworfene Seite nicht im Speicher.
        einstellung.userContentController.add(Empfaenger(self), name: Self.kanal)
        ansicht.navigationDelegate = self
        ansicht.uiDelegate = self
        ansicht.isOpaque = false
        ansicht.backgroundColor = .clear
        ansicht.allowsBackForwardNavigationGestures = false
        ansicht.allowsLinkPreview = false
        // Die Webansicht als Ganzes rollt nie, gerollt wird nur im Blatt. Die Raender macht die Seite selbst.
        ansicht.scrollView.isScrollEnabled = false
        ansicht.scrollView.bounces = false
        ansicht.scrollView.contentInsetAdjustmentBehavior = .never
        ansicht.scrollView.delegate = self
        #if PRUEFBAU
        ansicht.isInspectable = true
        #endif
    }

    func lade() {
        guard let adresse = URL(string: Seitenquelle.start) else {
            return
        }
        huelle.lauf.merke(.angelegt, von: nummer)
        ansicht.load(URLRequest(url: adresse))
    }

    func uebergib(_ text: String, fertig: @escaping @MainActor (Uebergabe) -> Void) {
        // Der Stand geht als Angabe hinueber, nie als Programmtext.
        ansicht.callAsyncJavaScript("vomKern(text)", arguments: ["text": text], in: nil, in: .page) { ergebnis in
            switch ergebnis {
            case .success:
                fertig(.angekommen)
            case .failure(let fehler):
                fertig(Self.deute(fehler))
            }
        }
    }

    private static func deute(_ fehler: any Error) -> Uebergabe {
        let fehler = fehler as NSError
        guard fehler.domain == WKError.errorDomain else {
            return .fehler("\(fehler.domain) \(fehler.code)")
        }
        switch WKError.Code(rawValue: fehler.code) {
        case .webContentProcessTerminated, .webViewInvalidated:
            return .seiteWeg
        default:
            // Nur die Nummer. In der Meldung koennte etwas Getipptes stehen.
            return .fehler("WebKit \(fehler.code)")
        }
    }

    func wirfWeg() {
        ansicht.configuration.userContentController.removeScriptMessageHandler(forName: Self.kanal)
        ansicht.navigationDelegate = nil
        ansicht.uiDelegate = nil
        ansicht.scrollView.delegate = nil
        ansicht.stopLoading()
        ansicht.removeFromSuperview()
    }

    fileprivate func nimm(_ text: String) {
        huelle.lauf.nimm(text, von: nummer)
    }
}

extension Seitenfenster: WKNavigationDelegate, WKUIDelegate {
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        huelle.lauf.istAbgestuerzt(nummer)
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        let darf = navigationAction.targetFrame?.isMainFrame == true && Seitenquelle.darfHin(navigationAction.request.url)
        decisionHandler(darf ? .allow : .cancel)
    }

    /// Kein zweites Fenster, egal wohin.
    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        nil
    }
}

extension Seitenfenster: UIScrollViewDelegate {
    /// iOS schiebt die Seite beim Tippen manchmal selbst hoch, auch wenn Rollen aus ist.
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView.contentOffset != .zero {
            scrollView.contentOffset = .zero
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        nil
    }
}

/// Damit WebKit die Seite nicht festhaelt.
@MainActor
private final class Empfaenger: NSObject, WKScriptMessageHandler {
    private weak var fenster: Seitenfenster?

    init(_ fenster: Seitenfenster) {
        self.fenster = fenster
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Seitenfenster.kanal, message.frameInfo.isMainFrame, let text = message.body as? String else {
            return
        }
        fenster?.nimm(text)
    }
}

/// Beantwortet `seite://app/…`. Alles liegt da, darum ist jede Antwort sofort fertig, und es gibt nichts abzubrechen.
@MainActor
private final class Adressen: NSObject, WKURLSchemeHandler {
    private let huelle: Apphuelle
    private let nummer: Int

    init(_ huelle: Apphuelle, _ nummer: Int) {
        self.huelle = huelle
        self.nummer = nummer
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        huelle.lauf.merke(.gefragt, von: nummer)
        guard let adresse = urlSchemeTask.request.url, let datei = huelle.quelle.datei(adresse),
              let antwort = HTTPURLResponse(url: adresse, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: datei.kopfzeilen) else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        urlSchemeTask.didReceive(antwort)
        urlSchemeTask.didReceive(datei.inhalt)
        urlSchemeTask.didFinish()
        // Das Programm der Seite kommt als Letztes.
        if adresse.lastPathComponent == "seite.js" {
            huelle.lauf.merke(.uebergeben, von: nummer)
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {}
}
