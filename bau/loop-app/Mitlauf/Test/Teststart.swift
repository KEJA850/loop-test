import Kern
import LoopKit
import UIKit

/// Baut die Testfassung zusammen, wo Loop sonst seinen Startbildschirm anlegt (Bauplan T13, T19).
enum Teststart {
    /// Solange die App lebt. Loops Teile halten Beobachter nur schwach.
    @MainActor private static var teile: [AnyObject] = []

    /// PFLICHT-03-5, in `launchHomeScreen` vor `refreshDeviceData()`. Laeuft auch im Hintergrund, ganz ohne Webansicht.
    ///
    /// Der Kern liest beim Anlegen das Protokoll, gibt Loop Insulinsorte, Werte und Pumpenuhr und gleicht dann ab.
    /// Bis dahin rechnet Loop keinen Durchgang.
    /// - Parameter uhrAbstand: wie weit die Uhr am iPhone laut Loop danebenliegt, vom letzten Mal.
    static func baueFenster(geraete: DeviceDataManager, bluetooth: BluetoothProvider, uhrAbstand: TimeInterval) -> UIViewController {
        // `launchHomeScreen` laeuft immer auf dem Hauptthread und prueft das selbst, sagt es dem Compiler aber nicht.
        MainActor.assumeIsolated {
            baue(geraete, bluetooth, uhrAbstand)
        }
    }

    @MainActor
    private static func baue(_ geraete: DeviceDataManager, _ bluetooth: BluetoothProvider, _ uhrAbstand: TimeInterval) -> UIViewController {
        let ordner = Testordner.mitlauf
        let platte = EchtePlatte(ordner: ordner)
        try? platte.legeOrdnerAn()
        #if PRUEFBAU
        Pruefseite.bereiteVor(platte)
        #endif

        let verbindung = Sensorverbindung(geraete: geraete, bluetooth: bluetooth)
        let zucker = Testspeicher(geraete.glucoseStore)
        let betrieb = Testbetrieb(
            meldungen: Testmeldungen(), sensor: verbindung, zucker: zucker, uhr: Wanduhr(),
            merker: Betriebsmerker(), gebaut: gebaut, uhrAbstand: uhrAbstand,
            liveAnzeige: UserDefaults.standard.liveActivity?.enabled ?? false, schalteLiveAnzeige: { Liveschalter.setze($0) }
        )
        let loop = Loopspeicher(geraete: geraete, sensorVerbunden: { betrieb.umwelt.sensorVerbunden }, melde: { betrieb.melde($0) })
        let teilordner = FileManager.default.temporaryDirectory.appendingPathComponent("Teilen", isDirectory: true)
        let geraet = Geraet()
        let huellenuhr = Echtuhr()
        let datei = TestDatei(quelle: zucker, ordner: teilordner, durchgaenge: Tagesdateien(ordner: ordner), uhr: huellenuhr) {
            betrieb.melde($0)
        }
        let huelle = Apphuelle(
            ordner: ordner, teilordner: teilordner, platte: platte, uhr: .iPhone, loop: loop, welt: betrieb,
            dateibau: datei, iphone: geraet, huellenuhr: huellenuhr,
            seite: { name in
                Bundle.main.url(forResource: name, withExtension: nil).flatMap { try? Data(contentsOf: $0) }
            }
        )
        // Hoert schon zu, bevor Loop zum ersten Mal rechnet (T10).
        let mitschrift = MitschriftDurchgang(quelle: geraete.dosingDecisionStore, ablage: MitschriftAblage(ordner: ordner) { betrieb.melde($0) }) {
            betrieb.melde($0)
        }
        mitschrift.beginne()
        Mitlaufdurchgang.verbinde(kern: huelle.kern)
        betrieb.protokoll = { [weak huelle] in huelle?.kern.zustand ?? .unlesbar }
        betrieb.aussehen = { [weak huelle] in huelle?.kern.aussehen }
        betrieb.beiAenderung = { [weak huelle] in huelle?.meldeZucker() }
        betrieb.beiEreignis = { [weak huelle] in huelle?.melde($0) }
        let ansicht = Webansicht(huelle: huelle, iphone: geraet)
        #if PRUEFBAU
        let spielsensor = Spielsensor(geraete: geraete, bluetooth: bluetooth, verbindung: verbindung)
        geraet.pruefsensor = spielsensor
        geraet.pruefzeilen = spielsensor.zeilen { [weak ansicht] seite in
            ansicht?.topmostViewController.present(seite, animated: true)
        }
        teile.append(spielsensor)
        #endif
        teile += [betrieb, huelle, verbindung, geraet, mitschrift]

        beobachte(geraete)
        betrieb.starte(vorne: UIApplication.shared.applicationState != .background)
        verbindung.beobachte { [weak betrieb] in betrieb?.bluetooth($0) }
        return ansicht
    }

    @MainActor
    private static func beobachte(_ geraete: DeviceDataManager) {
        let zentrale = NotificationCenter.default
        // Loop meldet es erst, wenn der Wert gespeichert ist (GlucoseStore.swift:694-703), aus seiner eigenen Warteschlange.
        _ = zentrale.addObserver(forName: GlucoseStore.glucoseSamplesDidChange, object: geraete.glucoseStore, queue: nil) { _ in
            DispatchQueue.main.async {
                Testbetrieb.aktueller?.werteNeu()
            }
        }
        _ = zentrale.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: nil) { _ in
            DispatchQueue.main.async {
                Testbetrieb.aktueller?.geoeffnet()
            }
        }
    }

    /// Fehlt der Bautag, gilt der Ablauf des Profils minus 90 Tage. Das ist nur ohne TestFlight so.
    private static var gebaut: Date? {
        var datum = AppExpirationAlerter.buildDate() ?? BuildDetails.default.profileExpiration?.addingTimeInterval(-Double(Baualter.laufzeit) * 86_400)
        #if PRUEFBAU
        if Bautagstoerung.tage > 0 {
            datum = Date().addingTimeInterval(-Double(Bautagstoerung.tage) * 86_400)
        }
        #endif
        return datum
    }
}
