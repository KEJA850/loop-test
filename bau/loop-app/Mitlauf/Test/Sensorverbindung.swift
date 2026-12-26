import Foundation
import LoopKit
import LoopKitUI

/// Der Dexcom G7 in Loop (Bauplan T21). Die Dexcom-App laeuft daneben weiter, Loop liest nur mit.
@MainActor
final class Sensorverbindung: Sensordienst {
    /// Kennung des Steckmoduls (G7CGMManager.swift:253).
    static let g7 = "G7CGMManager"

    private let geraete: DeviceDataManager
    private let bluetooth: BluetoothProvider
    private let beobachter = Bluetoothbeobachter()

    init(geraete: DeviceDataManager, bluetooth: BluetoothProvider) {
        self.geraete = geraete
        self.bluetooth = bluetooth
    }

    var objektDa: Bool {
        geraete.cgmManager != nil
    }

    /// Direkt vom Objekt. Was Loop gespeichert hat, hinkt einen Moment nach.
    var zustand: Sensorzustand {
        Sensorzustand(rawState: geraete.cgmManager?.rawState ?? [:])
    }

    var bluetoothGefragt: Bool {
        bluetooth.bluetoothAuthorization != .notDetermined
    }

    func erlaubeBluetooth(_ fertig: @escaping @MainActor () -> Void) {
        bluetooth.authorizeBluetooth { _ in
            DispatchQueue.main.async {
                fertig()
            }
        }
    }

    /// Wie Loops eigene Einrichtung (G7UICoordinator.swift:86-91), nur dass der Typ ueber seine Kennung kommt.
    /// Ein leeres Objekt sucht von selbst und nimmt den Sensor, der gerade laeuft.
    func legeAn() {
        guard geraete.cgmManager == nil else {
            return
        }
        guard let typ = geraete.cgmManagerTypeByIdentifier(Self.g7), let objekt = typ.init(rawState: [:]) else {
            Startprotokoll.schreibe("Das Modul für den Dexcom G7 fehlt")
            return
        }
        geraete.cgmManagerOnboarding(didCreateCGMManager: objekt)
        geraete.cgmManagerOnboarding(didOnboardCGMManager: objekt)
    }

    /// Nie `cgmManagerWantsDeletion` direkt: Das verlangt Loops eigene Warteschlange und liesse die App sonst abstuerzen.
    func verwirf(_ fertig: @escaping @MainActor () -> Void) {
        guard let altes = geraete.cgmManager else {
            fertig()
            return
        }
        altes.notifyDelegateOfDeletion {
            // Loop hat das Verwerfen schon auf den Hauptthread gelegt, das hier kommt danach.
            DispatchQueue.main.async {
                fertig()
            }
        }
    }

    /// Ab jetzt jede Aenderung, dazu einmal der Stand von jetzt.
    func beobachte(_ melde: @escaping @MainActor (Bluetoothlage.Meldung) -> Void) {
        let bluetooth = bluetooth
        beobachter.melde = { zustand in
            melde(Self.meldung(zustand, bluetooth.bluetoothAuthorization))
        }
        bluetooth.addBluetoothObserver(beobachter, queue: .main)
        melde(Self.meldung(bluetooth.bluetoothState, bluetooth.bluetoothAuthorization))
    }

    /// Loop meldet „aus“ und „nicht erlaubt“ mit derselben Kennung. Fuer uns sind es zwei Dinge (T23).
    static func meldung(_ zustand: BluetoothState, _ erlaubnis: BluetoothAuthorization) -> Bluetoothlage.Meldung {
        switch (erlaubnis, zustand) {
        case (.denied, _), (.restricted, _), (_, .unauthorized): return .verboten
        case (_, .poweredOff): return .aus
        case (_, .poweredOn): return .an
        case (_, .unknown), (_, .resetting), (_, .unsupported): return .moment
        }
    }
}

/// Loop haelt seine Beobachter nur schwach, darum besitzt ihn `Sensorverbindung`.
private final class Bluetoothbeobachter: BluetoothObserver {
    var melde: (@MainActor (BluetoothState) -> Void)?

    func bluetoothDidUpdateState(_ state: BluetoothState) {
        let melde = melde
        DispatchQueue.main.async {
            melde?(state)
        }
    }
}
