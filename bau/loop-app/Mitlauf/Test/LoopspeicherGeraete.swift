import Kern
import LoopKit

extension Loopspeicher {
    /// So legt ihn die App an, sobald `launchManagers` durch ist.
    convenience init(geraete: DeviceDataManager, sensorVerbunden: @escaping @Sendable () -> Bool, melde: @escaping @Sendable (String) -> Void) {
        self.init(
            rechner: geraete.loopManager, dosen: geraete.doseStore, essen: geraete.carbStore, zucker: geraete.glucoseStore,
            sensorVerbunden: sensorVerbunden, melde: melde
        )
        Mitlaufdurchgang.kenne(self)
    }
}
