import Foundation
import Kern

/// Loops Durchgaenge in der Testfassung: dieselben Tagesdateien, aus denen die Huelle die Datendatei fuer Kevin baut (T10, T26).
struct MitschriftAblage: Durchgangsablage {
    /// Die Datei laesst sich oeffnen, aber nicht lesen. Bei allem anderen, zum Beispiel gesperrt, bleibt sie liegen (T13).
    private static let kaputt: Set<Int32> = [EIO, EISDIR]

    private let dateien: Tagesdateien
    private let platte: EchtePlatte
    private let melde: (String) -> Void

    /// - Parameter ordner: der Ordner des Kerns, wie bei `Tagesdateien`.
    init(ordner: URL, melde: @escaping (String) -> Void) {
        dateien = Tagesdateien(ordner: ordner)
        platte = EchtePlatte(ordner: ordner.appendingPathComponent(Tagesdateien.ordnername, isDirectory: true))
        self.melde = melde
    }

    func haengeAn(_ zeilen: [String], am tag: Tag) -> Plattenfehler? {
        dateien.haengeAn(zeilen, am: tag)
    }

    func zeilen(am tag: Tag) -> [String]? {
        let name = tag.text + ".txt"
        if let da = Zeilendatei(platte: platte, name: name).zeilen() {
            return da
        }
        guard case .fehler(let fehler) = platte.lies(name), Self.kaputt.contains(fehler.nummer) else {
            return nil
        }
        // Nie loeschen. Der neue Name ist kein Tag, darum liest ihn auch niemand mit.
        let daneben = "\(tag.text)-kaputt-\(Int(Date().timeIntervalSince1970)).txt"
        guard (try? platte.benenneUm(name, in: daneben)) != nil else {
            return nil
        }
        melde("Durchgänge vom \(tag.text) waren unlesbar, die Datei liegt daneben")
        return []
    }
}
