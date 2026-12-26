#if PRUEFBAU
import HealthKit
import Kern
import LoopKit
import LoopKitUI
import MockKit
import UIKit

/// Loops gespielter Sensor fuer den Pruefbau (Bauplan T21a). In der Fassung `test` gibt es diese Datei nicht.
///
/// Beim ersten Wert ersetzt er den Dexcom G7. Danach die App loeschen, bevor „Loop Test“ auf dasselbe iPhone kommt.
@MainActor
final class Spielsensor: Pruefsensor, CompletionDelegate {
    private let geraete: DeviceDataManager
    private let bluetooth: BluetoothProvider
    private let verbindung: Sensorverbindung
    private var takt: Timer?
    private var minute = 0
    private var alteWerte = "?"

    init(geraete: DeviceDataManager, bluetooth: BluetoothProvider, verbindung: Sensorverbindung) {
        self.geraete = geraete
        self.bluetooth = bluetooth
        self.verbindung = verbindung
    }

    /// Liefert den gespielten Sensor, auch wenn gerade noch der G7 da ist.
    private func hole(_ dann: @escaping @MainActor (MockCGMManager) -> Void) {
        if let da = geraete.cgmManager as? MockCGMManager {
            dann(da)
            return
        }
        verbindung.verwirf { [geraete] in
            let neuer = MockCGMManager()
            geraete.cgmManager = neuer
            dann(neuer)
        }
    }

    // MARK: Pruefsensor

    func gib(_ art: Messwert.Art, pfeil: String?) {
        let trend = pfeil.flatMap { zeichen in Zuckerpfeil.allCases.first { $0.zeichen == zeichen } }.flatMap { GlucoseTrend(rawValue: $0.rawValue) }
        switch art {
        case .zahl(let zahl): gib(Double(zahl), nil, trend)
        case .tief: gib(40, .belowRange, nil)
        case .hoch: gib(400, .aboveRange, nil)
        }
    }

    var laeuftVonSelbst: Bool {
        get { takt != nil }
        set {
            takt?.invalidate()
            takt = nil
            guard newValue else {
                return
            }
            naechster()
            takt = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.naechster()
                }
            }
        }
    }

    private func naechster() {
        minute += 1
        gib(Double(Spielwerte.mgdl(minute: minute)), nil, GlucoseTrend(rawValue: Spielwerte.pfeil(minute: minute).rawValue))
    }

    private func gib(
        _ mgdl: Double, _ bereich: GlucoseCondition?, _ trend: GlucoseTrend?, um: Date = Date(), kalibriert: Bool = false
    ) {
        let wert = NewGlucoseSample(
            date: um, quantity: HKQuantity(unit: .milligramsPerDeciliter, doubleValue: mgdl), condition: bereich, trend: trend,
            trendRate: nil, isDisplayOnly: kalibriert, wasUserEntered: kalibriert, syncIdentifier: "pruefbau \(UUID().uuidString)"
        )
        hole { sensor in
            // Sonst bestimmt er den naechsten Wert und seinen Pfeil selbst, nach anderen Grenzen.
            sensor.dataSource.model = .noData
            sensor.injectGlucoseSamples([wert], futureSamples: [])
        }
    }

    // MARK: Zeilen auf der Seite „Pruefbau“

    /// - Parameter zeige: oeffnet eine Seite ueber der Seite „Pruefbau“.
    func zeilen(_ zeige: @escaping @MainActor (UIViewController) -> Void) -> [Pruefzeile] {
        [
            Pruefzeile(titel: "Sensor", stand: { [geraete] in geraete.cgmManager.map { type(of: $0).pluginIdentifier } ?? "keiner" }, tu: {}),
            Pruefzeile(titel: "Kurve des gespielten Sensors einstellen", tu: { [weak self] in self?.oeffneEinstellungen(zeige) }),
            Pruefzeile(titel: "Kalibrierter Wert 130", tu: { [weak self] in self?.gib(130, nil, .flat, kalibriert: true) }),
            Pruefzeile(titel: "Zehn Werte von vor 100 Tagen", tu: { [weak self] in self?.gibAlte() }),
            Pruefzeile(titel: "Werte älter als 30 Tage", stand: { [weak self] in self?.alteWerte ?? "?" }, tu: { [weak self] in self?.zaehleAlte() }),
            Pruefzeile(
                titel: "Loops Datenbank beim nächsten Start",
                stand: { ["heil", "gelöscht", "unlesbar"][Datenbankstoerung.naechsterStart.rawValue] },
                tu: { Datenbankstoerung.naechsterStart = Datenbankstoerung(rawValue: Datenbankstoerung.naechsterStart.rawValue + 1) ?? .keine }
            ),
            Pruefzeile(
                titel: "Protokoll beim nächsten Start",
                stand: { ["heil", "neuestes unlesbar", "alle vier unlesbar"][Protokollstoerung.naechsterStart.rawValue] },
                tu: { Protokollstoerung.naechsterStart = Protokollstoerung(rawValue: Protokollstoerung.naechsterStart.rawValue + 1) ?? .keine }
            ),
            Pruefzeile(
                titel: "Bau ist alt (ab dem nächsten Start)", stand: { Bautagstoerung.tage == 0 ? "aus" : "\(Bautagstoerung.tage) Tage" },
                tu: {
                    let stufe = Bautagstoerung.stufen.firstIndex(of: Bautagstoerung.tage) ?? 0
                    Bautagstoerung.tage = Bautagstoerung.stufen[(stufe + 1) % Bautagstoerung.stufen.count]
                }
            ),
        ]
    }

    /// `allowDebugFeatures` ausdruecklich an: Sonst fehlt dort „Simulator Settings“, weil T2 Loops Schalter wegnimmt.
    private func oeffneEinstellungen(_ zeige: @escaping @MainActor (UIViewController) -> Void) {
        hole { [weak self] sensor in
            guard let self, let mitSeite = sensor as DeviceManager as? CGMManagerUI else {
                return
            }
            var seite = mitSeite.settingsViewController(
                bluetoothProvider: self.bluetooth, displayGlucosePreference: self.geraete.displayGlucosePreference, colorPalette: .default,
                allowDebugFeatures: true
            )
            seite.completionDelegate = self
            zeige(seite)
        }
    }

    nonisolated func completionNotifyingDidComplete(_ object: CompletionNotifying) {
        let seite = object as? UIViewController
        DispatchQueue.main.async {
            seite?.dismiss(animated: true)
        }
    }

    private func gibAlte() {
        for i in 0..<10 {
            gib(120, nil, .flat, um: Date().addingTimeInterval(-100 * 86_400 - Double(i) * 300))
        }
    }

    private func zaehleAlte() {
        geraete.glucoseStore.getGlucoseSamples(start: nil, end: Date().addingTimeInterval(-30 * 86_400)) { [weak self] ergebnis in
            let anzahl = (try? ergebnis.get())?.count
            DispatchQueue.main.async {
                self?.alteWerte = anzahl.map(String.init) ?? "nicht lesbar"
            }
        }
    }
}
#endif
