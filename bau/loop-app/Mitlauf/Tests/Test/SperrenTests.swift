import LoopCore
import LoopKit
import LoopKitUI
import MockKit
import MockKitUI
import UIKit
import UserNotifications
import XCTest
@testable import Loop

// Loops eigene Tests haben auch eine Klasse MockPumpManager (DoseEnactorTests.swift:24). Gemeint ist hier die gespielte Pumpe aus MockKit.
private typealias Probepumpe = MockKit.MockPumpManager

/// Kein Weg darf eine Pumpe anlegen, verbinden oder etwas abgeben (Bauplan T9, Abschnitt 5). Jeder Fall nennt seine Sperre.
///
/// Als Pumpe dient Loops gespielte. Sie ist die einzige, die Loop ohne Modul laden kann, und sie nimmt jeden Befehl sofort an.
/// Fehlt eine Sperre, ist sie also wirklich da, und der Fall wird rot.
@MainActor
final class SperrenTests: XCTestCase {
    private final class Bluetooth: BluetoothProvider {
        let bluetoothAuthorization = BluetoothAuthorization.denied
        let bluetoothState = BluetoothState.poweredOff
        func authorizeBluetooth(_ completion: @escaping (BluetoothAuthorization) -> Void) { completion(.denied) }
        func addBluetoothObserver(_ observer: BluetoothObserver, queue: DispatchQueue) {}
        func removeBluetoothObserver(_ observer: BluetoothObserver) {}
    }

    private final class Fenster: AlertPresenter {
        func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)?) { completion?() }
        func dismissTopMost(animated: Bool, completion: (() -> Void)?) { completion?() }
        func dismissAlert(_ alertToDismiss: UIAlertController, animated: Bool, completion: (() -> Void)?) { completion?() }
    }

    private let fenster = Fenster()
    private var gespeichertePumpe = PersistedProperty<PumpManager.RawValue>(key: "PumpManagerState")
    private var vorher: PumpManager.RawValue?
    private var uhrpruefung: TrustedTimeChecker!

    /// Loops Teile rechnen damit, dass es sie gibt, solange die App laeuft, und halten einander teils nur `unowned`
    /// (ExtensionDataManager.swift:15, WatchDataManager.swift:17). Darum gibt der Test nie eines frei.
    private static var gebaut: [DeviceDataManager] = []

    override func setUp() async throws {
        vorher = gespeichertePumpe.wrappedValue
        gespeichertePumpe.wrappedValue = nil
        uhrpruefung = try await laufendeUhrpruefung()
    }

    /// Die Tests laufen in der echten App, und die hat ihre Uhrpruefung schon gestartet. Ein zweites `ntpClient.start()`
    /// (TrustedTimeChecker.swift:49) beendet die App. Mit den Sperren hat sie nichts zu tun, also darf es dieselbe sein.
    private func laufendeUhrpruefung() async throws -> TrustedTimeChecker {
        let app = try XCTUnwrap((UIApplication.shared.delegate as? AppDelegate)?.loopAppManager, "Die Tests laufen nicht in der App")
        // Loop legt sie an, sobald das Fenster da ist. Die Tests koennen schneller sein.
        for _ in 0..<600 {
            if let da = Mirror(reflecting: app).descendant("trustedTimeChecker") as? TrustedTimeChecker {
                return da
            }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        return try XCTUnwrap(nil, "Loop ist nach einer Minute noch nicht gestartet")
    }

    override func tearDown() async throws {
        gespeichertePumpe.wrappedValue = vorher
        UserDefaults.appGroup?.intentExtensionOverrideToSet = nil
    }

    /// Genau so, wie die App es beim Start baut (LoopAppManager.swift:180-222), mit eigener Datenbank.
    private func neueGeraete() -> DeviceDataManager {
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("sperren-\(UUID().uuidString)", isDirectory: true)
        let cache = PersistenceController(directoryURL: ordner)
        let bluetooth = Bluetooth(), analyse = AnalyticsServicesManager()
        let meldungen = AlertManager(
            alertPresenter: fenster,
            userNotificationAlertScheduler: UserNotificationAlertScheduler(userNotificationCenter: UNUserNotificationCenter.current()),
            bluetoothProvider: bluetooth,
            analyticsServicesManager: analyse
        )
        let geraete = DeviceDataManager(
            pluginManager: PluginManager(),
            alertManager: meldungen,
            settingsManager: SettingsManager(cacheStore: cache, expireAfter: .days(7), alertMuter: meldungen.alertMuter),
            loggingServicesManager: LoggingServicesManager(),
            analyticsServicesManager: analyse,
            bluetoothProvider: bluetooth,
            alertPresenter: fenster,
            automaticDosingStatus: AutomaticDosingStatus(automaticDosingEnabled: false, isAutomaticDosingAllowed: false),
            cacheStore: cache,
            localCacheDuration: .days(7),
            overrideHistory: TemporaryScheduleOverrideHistory(),
            trustedTimeChecker: uhrpruefung
        )
        Self.gebaut.append(geraete)
        return geraete
    }

    // MARK: Keine Pumpe

    func testGespeichertePumpeBeimStartErgibtKeine() {
        gespeichertePumpe.wrappedValue = Probepumpe().rawValue
        XCTAssertNil(neueGeraete().pumpManager, "Sperre 04")
        for alte in ["Omnipod", "Omnipod-Dash", "Omni"] {
            gespeichertePumpe.wrappedValue = ["managerIdentifier": alte, "state": [String: Any]()]
            XCTAssertNil(neueGeraete().pumpManager, "Sperre 04 und 16, \(alte)")
        }
    }

    func testZugewiesenePumpeWirdVerworfen() {
        let geraete = neueGeraete()
        geraete.pumpManager = Probepumpe()
        XCTAssertNil(geraete.pumpManager, "Sperre 03")
        XCTAssertNil(geraete.rawPumpManager, "Sperre 03: auch nicht gespeichert")
        geraete.pumpManagerOnboarding(didCreatePumpManager: Probepumpe())
        XCTAssertNil(geraete.pumpManager, "Sperre 03, aus der Einrichtung")
    }

    func testKeinePumpeZurAuswahlUndKeineLadbar() {
        let geraete = neueGeraete(), kennung = Probepumpe.pluginIdentifier
        XCTAssertTrue(geraete.availablePumpManagers.isEmpty, "Sperre 02")
        XCTAssertNil(geraete.pluginManager.getPumpManagerTypeByIdentifier(kennung), "Sperre 01")
        XCTAssertNil(geraete.pumpManagerTypeByIdentifier(kennung), "Sperre 16")
        XCTAssertNil(geraete.pumpManagerFromRawValue(Probepumpe().rawValue), "Sperre 16")
        let plan = BasalRateSchedule(dailyItems: [RepeatingScheduleValue(startTime: 0, value: 1.0)])!
        let werte = PumpManagerSetupSettings(maxBasalRateUnitsPerHour: 2, maxBolusUnits: 5, basalSchedule: plan)
        guard case .failure = geraete.setupPumpManagerUI(withIdentifier: kennung, initialSettings: werte, prefersToSkipUserInteraction: true) else {
            return XCTFail("Sperre 16: Die gespielte Pumpe liess sich einrichten")
        }
        XCTAssertNil(geraete.pumpManager)
    }

    // MARK: Keine Abgabe

    func testBolusErgibtEinenFehler() async {
        let geraete = neueGeraete()
        geraete.pumpManager = Probepumpe()
        do {
            try await geraete.enactBolus(units: 1, activationType: .manualNoRecommendation)
            XCTFail("Sperre 05")
        } catch {}
        do {
            try await geraete.deliverBolus(amountInUnits: 1)
            XCTFail("Sperre 05, Weg der Dienste")
        } catch {}
    }

    func testFernbolusErgibtEinenFehler() async {
        let geraete = neueGeraete()
        geraete.loopManager.mutateSettings { $0.maximumBolus = 10 }
        do {
            try await geraete.servicesManager.deliverRemoteBolus(amountInUnits: 1)
            XCTFail("Sperre 09")
        } catch {
            guard case ServicesManager.BolusActionError.invalidBolus = error else {
                return XCTFail("Sperre 09 fehlt, erst eine spaetere hielt: \(error)")
            }
        }
    }

    func testEmpfehlungDerAutomatikGehtInsLeere() async {
        let geraete = neueGeraete()
        let empfehlung = AutomaticDoseRecommendation(basalAdjustment: TempBasalRecommendation(unitsPerHour: 5, duration: 1800), bolusUnits: 1)
        let fehler: LoopError? = await withCheckedContinuation { weiter in
            geraete.loopDataManager(geraete.loopManager, didRecommend: (recommendation: empfehlung, date: Date())) { weiter.resume(returning: $0) }
        }
        XCTAssertNil(fehler, "Sperre 06: Ohne sie kaeme configurationError")
    }

    func testAutomatikBleibtAus() {
        let geraete = neueGeraete()
        geraete.loopManager.mutateSettings { $0.dosingEnabled = true }
        XCTAssertFalse(geraete.loopManager.settings.dosingEnabled, "Sperre 08")
        XCTAssertFalse(geraete.loopManager.dosingEnabled, "Sperre 08")
        XCTAssertFalse(geraete.automaticDosingEnabled)
    }

    // MARK: Wege dorthin

    func testKeineVerbindungZurUhr() throws {
        let uhr = try XCTUnwrap(Mirror(reflecting: neueGeraete()).descendant("watchManager") as? WatchDataManager)
        let sitzung = try XCTUnwrap(Mirror(reflecting: uhr).children.first { $0.label == "watchSession" }).value
        XCTAssertTrue(Mirror(reflecting: sitzung).children.isEmpty, "Sperre 10")
    }

    func testLinksWerdenAbgelehnt() throws {
        let links = DeeplinkManager(rootViewController: RootNavigationController())
        for ziel in Deeplink.allCases {
            XCTAssertFalse(links.handle(try XCTUnwrap(URL(string: "looptest://\(ziel.rawValue)"))), "Sperre 11, \(ziel)")
            XCTAssertFalse(links.handle(ziel), "Sperre 20, \(ziel)")
        }
    }

    func testSiriVoreinstellungBewirktNichts() async throws {
        let geraete = neueGeraete()
        let einstellung = TemporaryScheduleOverrideSettings(unit: .milligramsPerDeciliter, targetRange: nil, insulinNeedsScaleFactor: 2)
        let voreinstellung = TemporaryScheduleOverridePreset(symbol: "P", name: "Probe", settings: einstellung, duration: .indefinite)
        geraete.loopManager.mutateSettings { $0.overridePresets = [voreinstellung] }
        UserDefaults.appGroup?.intentExtensionOverrideToSet = "Probe"
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(UserDefaults.appGroup?.intentExtensionOverrideToSet, "Probe", "Sperre 14: Loop hat zugehoert und den Wunsch geleert")
        XCTAssertNil(geraete.loopManager.settings.scheduleOverride, "Sperre 14 und 18")
        await geraete.loopManager.enactOverride(voreinstellung.createOverride(enactTrigger: .remote("Probe")))
        XCTAssertNil(geraete.loopManager.settings.scheduleOverride, "Sperre 18, Fernbefehl")
    }

    func testSiriEssenOeffnetNichts() {
        let app = LoopAppManager()
        var gerufen = false
        let ging = app.userActivity(NSUserActivity.forNewCarbEntry()) { _ in gerufen = true }
        XCTAssertFalse(ging, "Sperre 15")
        XCTAssertFalse(gerufen, "Sperre 15")
    }
}
