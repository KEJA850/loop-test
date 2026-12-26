import Foundation
import Kern

/// Loops Durchgaenge in der Testfassung: dieselben Tagesdateien, aus denen die Huelle die Datendatei fuer Kevin baut (T10, T26).
struct MitschriftAblage: Durchgangsablage {
    private let dateien: Tagesdateien
    private let ordner: URL
    private let platte: EchtePlatte
    private let melde: (String) -> Void

    /// - Parameter ordner: der Ordner des Kerns, wie bei `Tagesdateien`.
    init(ordner: URL, melde: @escaping (String) -> Void) {
        dateien = Tagesdateien(ordner: ordner)
        self.ordner = ordner.appendingPathComponent(Tagesdateien.ordnername, isDirectory: true)
        platte = EchtePlatte(ordner: self.ordner)
        self.melde = melde
    }

    func haengeAn(_ zeilen: [String], am tag: Tag) -> Plattenfehler? {
        dateien.haengeAn(zeilen, am: tag)
    }

    func zeilen(am tag: Tag) -> [String]? {
        let name = tag.text + ".txt"
        let da = Zeilendatei(platte: platte, name: name).zeilen()
        guard da?.isEmpty ?? true, istKaputt(name) else {
            return da
        }
        // Nie loeschen. Der neue Name ist kein Tag, darum liest ihn auch niemand mit.
        let daneben = "\(tag.text)-kaputt-\(Int(Date().timeIntervalSince1970)).txt"
        guard (try? platte.benenneUm(name, in: daneben)) != nil else {
            return nil
        }
        melde("Durchgänge vom \(tag.text) waren unlesbar, die Datei liegt daneben")
        return []
    }

    /// Geht auf, laesst sich aber nicht lesen. Geht sie gar nicht erst auf, ist sie nur gesperrt und bleibt liegen (T13).
    ///
    /// Selbst nachgesehen: Im ersten Mac-Lauf ging eine unlesbare hier als leer durch. Warum, ist offen (`bau/loop/abstimmung.md`).
    private func istKaputt(_ name: String) -> Bool {
        let griff = open(ordner.appendingPathComponent(name).path, O_RDONLY)
        guard griff >= 0 else {
            return false
        }
        defer {
            close(griff)
        }
        var stueck = [UInt8](repeating: 0, count: 65_536)
        while true {
            let anzahl = read(griff, &stueck, stueck.count)
            if anzahl == 0 {
                return false
            }
            if anzahl < 0, errno != EINTR {
                return true
            }
        }
    }
}
