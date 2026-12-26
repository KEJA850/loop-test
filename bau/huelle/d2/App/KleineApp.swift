import Kern
import UIKit

// Die kleine App fuer Lauf D2: Huelle, Kern und Seite, ohne Loop. Loop und Sensor sind gespielt (d2/Gespielt).
// Sie laeuft nur im Simulator und kommt auf kein iPhone.

@main
final class KleineApp: UIResponder, UIApplicationDelegate {
    /// Lebt so lange wie die App. Es darf nur einen Kern geben, auch wenn iOS das Fenster wegnimmt und neu verbindet.
    private(set) lazy var aufbau = Aufbau(Vorgaben(ProcessInfo.processInfo.environment))

    static var aufbau: Aufbau? {
        (UIApplication.shared.delegate as? KleineApp)?.aufbau
    }

    func application(
        _ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let einstellung = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        einstellung.delegateClass = Fenster.self
        return einstellung
    }
}

final class Fenster: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var anzeige: Standanzeige?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let szene = scene as? UIWindowScene, let aufbau = KleineApp.aufbau else {
            return
        }
        let fenster = UIWindow(windowScene: szene)
        let ansicht = Webansicht(huelle: aufbau.huelle, iphone: aufbau.geraet)
        ansicht.ohneStreifen = aufbau.vorgaben.ohneStreifen
        fenster.rootViewController = ansicht
        fenster.makeKeyAndVisible()
        window = fenster
        anzeige = Standanzeige(fenster, aufbau, ansicht)
    }
}

/// Womit der Test die App startet, alles als Umgebung.
struct Vorgaben {
    /// Frisch anfangen: `leer` fuer die Einrichtung, sonst so viele erfundene Tage. `nil`: weiter mit dem, was daliegt.
    let neu: String?
    let ende: Plattenschalter.Ende
    let endeDavor: Int
    let zeichnenScheitert: Int
    let stumm: Bool
    let drehbuch: String
    let ohneStreifen: Bool
    /// Das Schild sagt, wo die Tasten liegen und was in den Feldern steht.
    let zeigtTasten: Bool

    init(_ umgebung: [String: String]) {
        func zahl(_ name: String) -> Int {
            umgebung[name].flatMap { Int($0) } ?? 0
        }
        neu = umgebung["D2_NEU"]
        ende = Plattenschalter.Ende(rawValue: zahl("D2_ENDE")) ?? .nie
        endeDavor = zahl("D2_ENDE_DAVOR")
        zeichnenScheitert = zahl("D2_ZEICHNEN_SCHEITERT")
        stumm = umgebung["D2_STUMM"] == "1"
        drehbuch = umgebung["D2_DREHBUCH"] ?? ""
        ohneStreifen = umgebung["D2_OHNE_STREIFEN"] == "1"
        zeigtTasten = umgebung["D2_TASTEN"] == "1"
    }
}

/// Alles, was in Loop aus drei Teilen kommt, hier an einer Stelle.
@MainActor
final class Aufbau {
    let huelle: Apphuelle
    let geraet = Geraet()
    let loop: GespielterLoop
    let vorgaben: Vorgaben
    let platte: EchtePlatte
    private let welt: GespielteWelt
    private let sensor: Zuckerspiel
    let aufpasser = Aufpasser()

    init(_ vorgaben: Vorgaben) {
        self.vorgaben = vorgaben
        let ablage = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let ordner = ablage.appendingPathComponent("Mitlauf", isDirectory: true)
        let teilordner = FileManager.default.temporaryDirectory.appendingPathComponent("teilen", isDirectory: true)
        let platte = EchtePlatte(ordner: ordner)
        self.platte = platte
        if vorgaben.neu != nil {
            // Nur in dieser App und nur im Simulator. In „Loop Test“ loescht niemand das Protokoll.
            try? FileManager.default.removeItem(at: ordner)
            Merkzettelblock().setze(0, "speichern_scheitert")
        }
        let welt = GespielteWelt(verbunden: vorgaben.neu != "leer")
        self.welt = welt
        do throws(Plattenfehler) {
            try platte.legeOrdnerAn()
        } catch {
            welt.melde("Ordner nicht angelegt: \(error.nummer)")
        }
        if let tage = vorgaben.neu.flatMap({ Int($0) }), let protokoll = Erfundenes.protokoll(tage: tage, jetzt: Date(), zone: .current) {
            _ = Erfundenes.lege(protokoll, in: platte)
        }
        Pruefseite.bereiteVor(platte)
        loop = GespielterLoop(platte: platte) { zeile in
            welt.melde(zeile)
        }
        let dateien = TestDatei(quelle: welt, ordner: teilordner, durchgaenge: Tagesdateien(ordner: ordner), uhr: Echtuhr()) { welt.melde($0) }
        huelle = Apphuelle(
            ordner: ordner, teilordner: teilordner, platte: platte, uhr: .iPhone, loop: loop, welt: welt,
            dateibau: dateien, iphone: geraet, huellenuhr: Echtuhr(),
            seite: { name in
                Bundle.main.url(forResource: name, withExtension: nil).flatMap { try? Data(contentsOf: $0) }
            })
        sensor = Zuckerspiel(welt)
        geraet.pruefsensor = sensor
        welt.beiZucker = { [weak huelle] in huelle?.meldeZucker() }
        welt.beiEreignis = { [weak huelle] in huelle?.melde($0) }
        huelle.pruefschalter.zeichnenScheitert = vorgaben.zeichnenScheitert
        huelle.pruefschalter.mitleser = { [aufpasser, platte] in aufpasser.lies($0, platte) }
    }
}

/// „Gespielter Zucker“ auf der Seite „Pruefbau“.
@MainActor
final class Zuckerspiel: Pruefsensor {
    private let welt: GespielteWelt
    private var letzter = 122

    init(_ welt: GespielteWelt) {
        self.welt = welt
    }

    func gib(_ art: Messwert.Art, pfeil: String?) {
        if case .zahl(let zahl) = art {
            letzter = zahl
        }
        welt.gib(art, pfeil: pfeil)
    }

    var laeuftVonSelbst = false {
        didSet {
            if laeuftVonSelbst, !oldValue {
                laufe()
            }
        }
    }

    private func laufe() {
        guard laeuftVonSelbst else {
            return
        }
        gib(.zahl(letzter < 150 ? letzter + 3 : 100), pfeil: "→")
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in
            MainActor.assumeIsolated {
                self?.laufe()
            }
        }
    }
}
