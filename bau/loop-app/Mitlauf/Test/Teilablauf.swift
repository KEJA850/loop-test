import Foundation
import Kern

/// Baut Datendatei und Notizen (T26). In der App macht das `TestDatei.swift`.
@MainActor
protocol Dateibau: AnyObject {
    /// `fertig` hoechstens einmal. `nil`: ging nicht.
    func baue(_ fertig: @escaping @MainActor ([URL]?) -> Void)
    func brichAb()
    /// Einmal, sobald es den Kern gibt. Er weiss, was in die Dateien gehoert.
    func verbinde(_ kern: Kern)
}

extension Dateibau {
    func verbinde(_ kern: Kern) {}
}

/// Das Teilen-Menue von iOS.
@MainActor
protocol Teilmenue: AnyObject {
    /// `offen` einmal: Steht es da? `rueckmeldung` bei jedem Aufruf von iOS.
    func zeige(
        _ dateien: [URL], offen: @escaping @MainActor (Bool) -> Void,
        rueckmeldung: @escaping @MainActor (Teilablauf.Rueckmeldung) -> Void
    )
    func schliesse()
}

/// Dateien bauen, Menue zeigen, sagen, was daraus wurde (bruecke.md 3.5, T26).
@MainActor
final class Teilablauf {
    /// Was iOS meldet, wenn sie im Menue etwas gewaehlt hat.
    struct Rueckmeldung: Equatable, Sendable {
        /// Zum Beispiel `com.apple.UIKit.activity.AirDrop`. `nil`: nichts gewaehlt.
        var ziel: String?
        var fertig: Bool
        var fehler: Bool
        /// iOS meldet sich auch, wenn sie nur ein Ziel abbricht und das Menue noch dasteht.
        var menueNochDa: Bool
    }

    private enum Zustand: Equatable {
        case ruht
        case baut
        case wartetAufVorne([URL])
        case oeffnet
        case offen
    }

    private let bau: any Dateibau
    private let menue: any Teilmenue
    private let melde: @MainActor (Ereignis) -> Void
    private var zustand = Zustand.ruht
    private var istVorne = false
    private var ausEnde = false
    /// Was zu einem abgebrochenen Lauf noch kommt, zaehlt nicht mehr.
    private var lauf = 0

    init(bau: any Dateibau, menue: any Teilmenue, melde: @escaping @MainActor (Ereignis) -> Void) {
        self.bau = bau
        self.menue = menue
        self.melde = melde
    }

    var laeuft: Bool {
        zustand != .ruht
    }

    /// Datendatei und Notizen.
    func teile(ausEnde: Bool) {
        guard beginne(ausEnde: ausEnde) else {
            return
        }
        let dieser = lauf
        bau.baue { [weak self] dateien in
            self?.sindGebaut(dateien, dieser)
        }
    }

    /// Dateien, die schon daliegen.
    func teile(fertige dateien: [URL]) {
        guard beginne(ausEnde: false) else {
            return
        }
        sindGebaut(dateien, lauf)
    }

    private func beginne(ausEnde: Bool) -> Bool {
        // Der Kern laesst kein zweites zu, solange er vom ersten nichts gehoert hat. Steht noch ein altes Menue da, gilt das neue.
        if zustand == .baut {
            return false
        }
        if zustand != .ruht {
            menue.schliesse()
        }
        lauf += 1
        zustand = .baut
        self.ausEnde = ausEnde
        return true
    }

    private func sindGebaut(_ dateien: [URL]?, _ dieser: Int) {
        guard dieser == lauf, zustand == .baut else {
            return
        }
        guard let dateien, !dateien.isEmpty else {
            beende(.kaputt)
            return
        }
        if istVorne {
            oeffne(dateien)
        } else {
            zustand = .wartetAufVorne(dateien)
        }
    }

    /// Ein Menue geht nur auf, solange die App zu sehen ist.
    func istVorne(_ jetzt: Bool) {
        istVorne = jetzt
        if jetzt, case .wartetAufVorne(let dateien) = zustand {
            oeffne(dateien)
        }
    }

    private func oeffne(_ dateien: [URL]) {
        zustand = .oeffnet
        let dieser = lauf
        menue.zeige(
            dateien,
            offen: { [weak self] offen in
                self?.stehtDa(offen, dieser)
            },
            rueckmeldung: { [weak self] rueckmeldung in
                self?.nimm(rueckmeldung, dieser)
            }
        )
    }

    private func stehtDa(_ offen: Bool, _ dieser: Int) {
        guard dieser == lauf, zustand == .oeffnet else {
            return
        }
        guard offen else {
            beende(.kaputt)
            return
        }
        zustand = .offen
        melde(.teilen(.menueOffen))
    }

    private func nimm(_ rueckmeldung: Rueckmeldung, _ dieser: Int) {
        guard dieser == lauf, zustand == .offen || zustand == .oeffnet else {
            return
        }
        if !rueckmeldung.fertig, rueckmeldung.menueNochDa {
            return
        }
        beende(Self.ergebnis(rueckmeldung, ausEnde: ausEnde))
    }

    private func beende(_ ergebnis: Ereignis.Teilen) {
        zustand = .ruht
        lauf += 1
        melde(.teilen(ergebnis))
    }

    /// `teilen_abbrechen`: Sie hat „Schliessen“ getippt, solange „Datei wird vorbereitet“ dastand.
    func brichAb() {
        switch zustand {
        case .ruht:
            return
        case .baut:
            bau.brichAb()
            zustand = .ruht
            lauf += 1
        case .wartetAufVorne:
            zustand = .ruht
            lauf += 1
        case .oeffnet, .offen:
            // Es ging im selben Moment auf. Der Kern haelt den Stand dafuer noch fest, darum hoert er davon.
            menue.schliesse()
            beende(.abgebrochen)
        }
    }

    // MARK: Was zaehlt als gesendet?

    static let airDrop = "com.apple.UIKit.activity.AirDrop"
    static let nachrichten = "com.apple.UIKit.activity.Message"
    /// „In Dateien sichern“. Diese zwei Namen stehen in keiner Beschreibung von Apple, am iPhone nachsehen.
    static let dateien = ["com.apple.DocumentManagerUICore.SaveToFiles", "com.apple.CloudDocsUI.AddToiCloudDrive"]

    /// Nur ein gemeldeter Erfolg mit AirDrop oder Nachrichten zaehlt (T26).
    static func ergebnis(_ rueckmeldung: Rueckmeldung, ausEnde: Bool) -> Ereignis.Teilen {
        if rueckmeldung.fehler {
            return .kaputt
        }
        guard rueckmeldung.fertig else {
            return .abgebrochen
        }
        switch rueckmeldung.ziel {
        case airDrop:
            return .gesendet(mit: .airDrop, ausEnde: ausEnde)
        case nachrichten:
            return .gesendet(mit: .nachrichten, ausEnde: ausEnde)
        case .some(let ziel) where dateien.contains(ziel):
            return .nurGesichert
        default:
            return .anderesZiel
        }
    }
}

/// Die vier Protokolldateien so, wie sie sind (T10). Geteilt werden Kopien, die echten fasst hier niemand an.
enum Rohdateien {
    static func kopiere(_ namen: [String], von ordner: URL, nach ziel: URL) -> [URL] {
        leere(ziel)
        return namen.compactMap { name in
            let kopie = ziel.appendingPathComponent(name)
            // Was gesperrt oder nicht da ist, bleibt weg.
            guard let inhalt = try? Data(contentsOf: ordner.appendingPathComponent(name)), (try? inhalt.write(to: kopie)) != nil else {
                return nil
            }
            return kopie
        }
    }

    /// Ein leerer Ordner nur fuers Teilen. Alte Kopien verschwinden erst beim naechsten Mal, denn AirDrop liest sie noch.
    static func leere(_ ziel: URL) {
        try? FileManager.default.removeItem(at: ziel)
        try? FileManager.default.createDirectory(at: ziel, withIntermediateDirectories: true)
    }
}
