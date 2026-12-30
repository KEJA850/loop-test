import UIKit

enum Systemuhr {
    /// Zählt auch, während das iPhone schläft, und niemand kann sie verstellen.
    static let finger = Fingeruhr(
        laufzeit: {
            var zeit = timespec()
            guard clock_gettime(CLOCK_MONOTONIC_RAW, &zeit) == 0 else { return .nan }
            return Double(zeit.tv_sec) + Double(zeit.tv_nsec) / 1e9
        },
        wachzeit: { ProcessInfo.processInfo.systemUptime }
    )
}

/// Eine Seite aus lauter Flächen. Sie schreibt auf, was iOS mit ihr macht.
final class Seite: UIViewController {
    typealias Platz = (CGRect) -> CGRect

    private let name: String
    private let buch: Meldebuch
    private var inhalt: [(ansicht: UIView, platz: Platz)] = []

    init(_ name: String, _ buch: Meldebuch) {
        self.name = name
        self.buch = buch
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { return nil }

    func lege(_ ansicht: UIView, _ platz: @escaping Platz) {
        inhalt.append((ansicht, platz))
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        inhalt.forEach { view.addSubview($0.ansicht) }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        for (ansicht, platz) in inhalt where ansicht.superview === view { ansicht.frame = platz(view.bounds) }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        buch.schreibe("Seite „\(name)“: viewDidAppear")
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        buch.schreibe("Seite „\(name)“: viewWillDisappear")
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        buch.schreibe("Seite „\(name)“: viewDidDisappear")
    }
}

/// Spielt eine Lage: baut auf, wartet auf den Finger, lässt etwas geschehen, räumt auf.
@MainActor
final class Buehne {
    /// So lange nach dem Aufsetzen geschieht es.
    static let danach = 0.5

    private let lage: Lage
    private let arten: [Strenge]
    private let szene: UIWindowScene
    private let fenster: Meldefenster
    private let buch: Meldebuch
    private let uhr: Fingeruhr
    private let datei: String?
    private let schild = UILabel(frame: CGRect(x: 0, y: 0, width: 2, height: 2))

    private var stand = Stand()
    private var knoepfe: [Fingerknopf] = []
    private var rollfeld: UIScrollView?
    private var gerolltAb = 0.0
    private var grund: Seite?
    private var decke: Meldefenster?
    private var ausgeloest = false
    /// Laufzeit, zu der das Ereignis kam
    private var geschahUm: Double?
    private var rundeSchliesst = false

    init(_ szene: UIWindowScene, _ umgebung: [String: String]) {
        self.szene = szene
        lage = umgebung["FP_LAGE"].flatMap(Lage.init(rawValue:)) ?? .ruhig
        let genannt = (umgebung["FP_ARTEN"] ?? "").split(separator: ",").compactMap { Strenge(rawValue: String($0)) }
        arten = genannt.isEmpty ? [.nachsichtig] : genannt
        datei = umgebung["FP_DATEI"]
        uhr = Systemuhr.finger
        buch = Meldebuch(uhr)
        fenster = Meldefenster(szene, "Haupt", buch)
        schild.accessibilityIdentifier = "stand"
        schild.isAccessibilityElement = true
        let mass = fenster.bounds.size
        stand.lage = lage.rawValue
        stand.geraet = "iOS \(UIDevice.current.systemVersion), \(Int(mass.width)) x \(Int(mass.height))"
    }

    func beginne() {
        fenster.rootViewController = Seite("leer", buch)
        fenster.makeKeyAndVisible()
        // Direkt im Fenster, damit es auch unter einem Blatt noch zu lesen ist.
        fenster.addSubview(schild)
        spaeter(0.3) { $0.baue() }
        schlage()
    }

    private func spaeter(_ sekunden: Double, _ tun: @escaping @MainActor (Buehne) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + sekunden) { [weak self] in
            MainActor.assumeIsolated {
                if let self { tun(self) }
            }
        }
    }

    // MARK: Aufbauen

    private var art: Strenge { arten[min(stand.runde, arten.count - 1)] }

    private func flaeche(_ name: String, _ strenge: Strenge) -> Fingerknopf {
        let knopf = Fingerknopf(name, Fingerregel(strenge), uhr: uhr, empfaenger: buch) { [buch] in buch.zaehle(name) }
        knoepfe.append(knopf)
        return knopf
    }

    private static func streifen(_ hoehe: Double, _ dicke: Double = 70) -> Seite.Platz {
        { CGRect(x: 30, y: $0.height * hoehe, width: $0.width - 60, height: dicke) }
    }

    private func baue() {
        knoepfe = []
        (ausgeloest, geschahUm, rundeSchliesst) = (false, nil, false)
        buch.beginne(art.rawValue)
        buch.beimAufsetzen = { [weak self] name in self?.aufgesetzt(name) }
        buch.beimZaehlen = { [weak self] name in self?.gezaehlt(name) }
        let grund = Seite("Grund", buch)
        self.grund = grund
        if lage.istBlatt {
            let blatt = blattMitFlaechen()
            fenster.rootViewController = grund
            // Erst muss der Grund selbst im Fenster stehen.
            spaeter(0.3) { buehne in
                buehne.buch.schreibe("present Blatt")
                grund.present(blatt, animated: false) { [weak buehne] in buehne?.bereit() }
            }
            return
        }
        switch lage {
        case .rollfeld, .fremdesRollfeld: legeRollfeld(auf: grund)
        case .zeichen: legeTasten(auf: grund)
        case .rand:
            grund.lege(flaeche("Fläche A", art)) { CGRect(x: 0, y: $0.height - 60, width: $0.width, height: 60) }
        default: legeFlaechen(auf: grund)
        }
        fenster.rootViewController = grund
        spaeter(0.4) { $0.bereit() }
    }

    private func legeFlaechen(auf seite: Seite) {
        seite.lege(flaeche("Fläche A", lage.istDarunter || lage == .haengt || lage == .vorlesen || lage == .zweiFinger ? .nachsichtig : art), Self.streifen(0.25))
        seite.lege(flaeche("Fläche B", .streng), Self.streifen(0.72))
        seite.lege(flaeche("Fläche C", .streng), Self.streifen(0.85))
    }

    private func blattMitFlaechen() -> Seite {
        let blatt = Seite("Blatt", buch)
        legeFlaechen(auf: blatt)
        blatt.modalPresentationStyle = .pageSheet
        return blatt
    }

    private func legeRollfeld(auf seite: Seite) {
        let feld = lage == .rollfeld ? Rollfeld(frame: .zero) : UIScrollView(frame: .zero)
        let knopf = flaeche("Fläche A", art)
        knopf.frame = CGRect(x: 30, y: 500, width: 260, height: 70)
        feld.addSubview(knopf)
        feld.contentSize = CGSize(width: 300, height: 2400)
        feld.contentOffset = CGPoint(x: 0, y: 250)
        seite.lege(feld) { $0 }
        rollfeld = feld
    }

    private func legeTasten(auf seite: Seite) {
        for (stelle, zeichen) in ["1", "2", "3", "4", "5", "6", "7", "8", "9", ",", "0", "x"].enumerated() {
            seite.lege(flaeche(zeichen, .streng)) { rahmen in
                let breite = (rahmen.width - 24) / 3
                return CGRect(x: 12 + breite * CGFloat(stelle % 3), y: rahmen.height * 0.5 + 62 * CGFloat(stelle / 3), width: breite - 6, height: 56)
            }
        }
    }

    private func bereit() {
        gerolltAb = Double(rollfeld?.contentOffset.y ?? 0)
        buch.schreibe("bereit, \(lage.rawValue), \(art.rawValue)")
        stand.bereit = true
        zeige()
        if lage == .vorlesen { spaeter(0.5) { $0.liesVor() } }
    }

    // MARK: Was geschieht

    private func aufgesetzt(_ name: String) {
        guard name == "Fläche A", !ausgeloest, !lage.istDarunter else { return }
        ausgeloest = true
        spaeter(Self.danach) { $0.geschehe() }
    }

    private func gezaehlt(_ name: String) {
        guard name == "Fläche C", !ausgeloest else { return }
        if lage.istDarunter {
            ausgeloest = true
            geschehe()
            buch.bedeckt = true
        } else if lage == .haengt {
            ausgeloest = true
            geschahUm = uhr.laufzeit()
            for knopf in knoepfe where knopf.name != "Fläche C" { knopf.regel.ruhtBis = uhr.laufzeit() + 1.5 }
            spaeter(0.05) {
                $0.buch.schreibe("App hängt 2,5 Sekunden")
                Thread.sleep(forTimeInterval: 2.5)
                $0.buch.schreibe("App läuft wieder")
            }
        }
    }

    private func geschehe() {
        geschahUm = uhr.laufzeit()
        guard let grund, let knopf = knoepfe.first else { return }
        buch.esGeschieht(lage.rawValue)
        switch lage {
        case .blattZu: grund.dismiss(animated: true) { [buch] in buch.schreibe("dismiss fertig") }
        case .blattSofortZu: grund.dismiss(animated: false) { [buch] in buch.schreibe("dismiss fertig") }
        case .blattZuUndNeues:
            grund.dismiss(animated: true) { [buch] in
                buch.schreibe("dismiss fertig, present neues Blatt")
                grund.present(Seite("Neues Blatt", buch), animated: true) { buch.esSteht() }
            }
        case .seiteDarueber, .unterSeite: zeigeDarueber(.fullScreen, grund)
        case .blattDarueber, .unterBlatt: zeigeDarueber(.pageSheet, grund)
        case .frageDarueber, .unterFrage:
            let frage = UIAlertController(title: "Frage", message: "Eine Frage liegt darüber.", preferredStyle: .alert)
            frage.addAction(UIAlertAction(title: "Gut", style: .default, handler: nil))
            grund.present(frage, animated: true) { [buch] in buch.esSteht() }
        case .fensterDarueber, .unterFenster:
            let neues = Meldefenster(szene, "Decke", buch)
            neues.windowLevel = .alert
            neues.rootViewController = Seite("Decke", buch)
            neues.makeKeyAndVisible()
            decke = neues
            buch.esSteht()
        case .flaecheWeg: knopf.removeFromSuperview()
        case .flaecheVersteckt: knopf.isHidden = true
        case .flaecheTaub: knopf.isUserInteractionEnabled = false
        case .andereWurzel: fenster.rootViewController = Seite("Andere Wurzel", buch)
        case .ruhig, .rollfeld, .fremdesRollfeld, .blattSchieben, .haengt, .vorlesen, .rand, .zeichen, .zweiFinger: break
        }
    }

    private func zeigeDarueber(_ wie: UIModalPresentationStyle, _ grund: Seite) {
        let darueber = Seite("Darüber", buch)
        darueber.modalPresentationStyle = wie
        grund.present(darueber, animated: true) { [buch] in buch.esSteht() }
    }

    private func liesVor() {
        func loeseAus(_ name: String) { _ = knoepfe.first { $0.name == name }?.accessibilityActivate() }
        loeseAus("Fläche A")
        loeseAus("Fläche B")
        // Ruht noch: nichts. Danach verdeckt: wieder nichts, auch bei Fläche A.
        knoepfe.first { $0.name == "Fläche C" }?.regel.ruhtBis = uhr.laufzeit() + 60
        loeseAus("Fläche C")
        if let grund { zeigeDarueber(.fullScreen, grund) }
        spaeter(1.5) {
            loeseAus("Fläche A")
            loeseAus("Fläche B")
            $0.geschahUm = $0.uhr.laufzeit()
            $0.schliesseRunde()
        }
    }

    // MARK: Takt und Ende

    private func schlage() {
        if stand.bereit, !stand.fertig { pruefeEnde() }
        zeige()
        spaeter(0.15) { $0.schlage() }
    }

    private func pruefeEnde() {
        guard !rundeSchliesst else { return }
        switch lage {
        case .zeichen, .zweiFinger, .vorlesen:
            // Hier zählt der Test selbst mit, zu Ende ist nie etwas.
            if lage == .zeichen { buch.schliesseZahl() }
            return
        case .haengt:
            // Der vierte Finger kommt erst, wenn der Test gesehen hat, dass die App wieder läuft.
            guard geschahUm != nil, !buch.liegt, buch.stille > (buch.runde.beruehrungen.count >= 4 ? 1 : 30) else { return }
        case .unterSeite, .unterBlatt, .unterFrage, .unterFenster:
            guard let geschahUm else { return }
            let darunter = buch.runde.beruehrungen.filter(\.bedeckt).count
            guard !buch.liegt, darunter >= 3 && buch.stille > 1 || uhr.laufzeit() - geschahUm > 30 else { return }
        case .rollfeld, .fremdesRollfeld, .blattSchieben, .rand:
            // Das Feld rollt nach dem Loslassen noch aus.
            guard !buch.runde.beruehrungen.isEmpty, !buch.liegt, buch.stille > 1 else { return }
        default:
            guard let geschahUm else { return }
            let vergangen = uhr.laufzeit() - geschahUm
            guard vergangen > 1, !buch.liegt && buch.stille > 0.7 || vergangen > 6 else { return }
        }
        schliesseRunde()
    }

    private func schliesseRunde() {
        guard !rundeSchliesst else { return }
        rundeSchliesst = true
        stand.bereit = false
        buch.vergissLiegende()
        stand.davor.append(buch.schliesse(haengend: knoepfe.filter(\.liegtEiner).map(\.name), gerollt: Double(rollfeld?.contentOffset.y ?? 0) - gerolltAb))
        buch.beginne("Aufräumen")
        buch.bedeckt = false
        decke?.isHidden = true
        decke = nil
        rollfeld = nil
        fenster.makeKeyAndVisible()
        grund?.dismiss(animated: false, completion: nil)
        stand.runde += 1
        if stand.runde >= arten.count {
            stand.fertig = true
            zeige()
        } else {
            spaeter(0.6) { $0.baue() }
        }
    }

    // MARK: Das Schild

    private func zeige() {
        for knopf in knoepfe where knopf.window != nil {
            let ort = knopf.convert(knopf.bounds, to: nil)
            stand.orte[knopf.name] = [Double(ort.minX), Double(ort.minY), Double(ort.width), Double(ort.height)]
        }
        stand.jetzt = buch.runde
        if lage == .zeichen {
            // Hier zählen nur die Zahlen. Hunderte Finger im Schild machten jede Abfrage langsam.
            stand.jetzt.beruehrungen = []
            stand.jetzt.zeilen = []
        }
        stand.zahlen = buch.zahlen
        let schreiber = JSONEncoder()
        schreiber.outputFormatting = [.sortedKeys]
        guard let daten = try? schreiber.encode(stand) else { return }
        let text = String(decoding: daten, as: UTF8.self)
        guard text != schild.accessibilityLabel else { return }
        schild.accessibilityLabel = text
        // Der zweite Weg zum Test, falls iOS das Schild unter einem Blatt nicht zeigt. Geht nur im Simulator.
        if let datei { try? daten.write(to: URL(fileURLWithPath: datei), options: .atomic) }
    }
}
