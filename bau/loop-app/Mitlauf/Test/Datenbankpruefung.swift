import Foundation
#if canImport(CoreData)
import CoreData
#endif

/// Ist eine von Loops drei Datenbanken kaputt, stuerzt Loop bei jedem Start ab (Bauplan T13). Darum sieht die App vorher nach
/// und legt nur eine wirklich kaputte Datei beiseite. Danach legt Loop eine neue an. Geloescht wird nie.
enum Datenbankpruefung {
    /// SQLite: 11 heisst beschaedigt, 26 heisst keine Datenbank.
    static let kaputteNummern: Set<Int> = [11, 26]
    static let sqliteFehler = "NSSQLiteErrorDomain"

    #if canImport(CoreData)
    /// PFLICHT-03-4, vor `PersistenceController.controllerInAppGroupDirectory()` in LoopAppManager.swift.
    static func vorDemStart() {
        let datenbanken = Self.datenbanken
        #if PRUEFBAU
        Datenbankstoerung.wende(auf: datenbanken)
        Protokollstoerung.wende(auf: Testordner.mitlauf)
        #endif
        pruefe(datenbanken, jetzt: Date()) { datei in
            _ = try NSPersistentStoreCoordinator.metadataForPersistentStore(ofType: NSSQLiteStoreType, at: datei)
        }
    }

    /// Loops Daten in der App-Gruppe, seine Warnungen und das Geraeteprotokoll (LoopCore/PersistenceController.swift:12-21,
    /// AlertManager.swift:73-83 mit AlertStore.swift:56-59, DeviceDataManager.swift:258-268).
    private static var datenbanken: [URL] {
        let dateien = FileManager.default
        let gruppe = dateien.containerURL(forSecurityApplicationGroupIdentifier: Bundle.main.appGroupSuiteName)
        let dokumente = dateien.urls(for: .documentDirectory, in: .userDomainMask).first
        return [
            gruppe?.appendingPathComponent("com.loopkit.LoopKit").appendingPathComponent("Model.sqlite"),
            dokumente?.appendingPathComponent("AlertStore").appendingPathComponent("AlertStore.sqlite"),
            dokumente?.appendingPathComponent("DeviceLog").appendingPathComponent("Storage.sqlite"),
        ].compactMap { $0 }
    }
    #endif

    /// - Parameter oeffne: wirft, wenn sich die Datenbank nicht oeffnen laesst.
    /// - Returns: was beiseite gelegt wurde.
    @discardableResult
    static func pruefe(_ dateien: [URL], jetzt: Date, oeffne: (URL) throws -> Void) -> [URL] {
        dateien.filter { datei in
            guard FileManager.default.fileExists(atPath: datei.path) else {
                return false
            }
            do {
                try oeffne(datei)
                return false
            } catch {
                return istKaputt(error as NSError) && legeBeiseite(datei, jetzt)
            }
        }
    }

    /// Bei vollem Speicher oder einer gesperrten Datei ist nichts kaputt. Laege sie dann beiseite, fehlten alle Zuckerwerte.
    static func istKaputt(_ fehler: NSError) -> Bool {
        if fehler.domain == NSCocoaErrorDomain, fehler.code == CocoaError.Code.fileReadCorruptFile.rawValue {
            return true
        }
        if let nummer = fehler.userInfo[sqliteFehler] as? Int, istKaputt(nummer) {
            return true
        }
        if fehler.domain == sqliteFehler, istKaputt(fehler.code) {
            return true
        }
        return (fehler.userInfo[NSUnderlyingErrorKey] as? NSError).map(istKaputt) ?? false
    }

    /// Im unteren Byte steht die Art, darueber nur, wo es war.
    private static func istKaputt(_ nummer: Int) -> Bool {
        kaputteNummern.contains(nummer & 0xFF)
    }

    /// Die Hauptdatei zuletzt: Endet die App dazwischen, ist sie beim naechsten Start noch da und noch kaputt.
    private static func legeBeiseite(_ datei: URL, _ jetzt: Date) -> Bool {
        let stamm = datei.deletingPathExtension().lastPathComponent
        let ordner = datei.deletingLastPathComponent()
        let neu = "\(stamm)-kaputt-\(zeit(jetzt)).sqlite"
        for anhang in ["-wal", "-shm", ""] {
            let von = ordner.appendingPathComponent(datei.lastPathComponent + anhang)
            guard FileManager.default.fileExists(atPath: von.path) else {
                continue
            }
            do {
                try FileManager.default.moveItem(at: von, to: ordner.appendingPathComponent(neu + anhang))
            } catch {
                return false
            }
        }
        return true
    }

    /// In Weltzeit, damit zwei nie gleich heissen.
    private static func zeit(_ datum: Date) -> String {
        var kalender = Calendar(identifier: .gregorian)
        kalender.timeZone = TimeZone(secondsFromGMT: 0) ?? kalender.timeZone
        let t = kalender.dateComponents([.year, .month, .day, .hour, .minute, .second], from: datum)
        return String(
            format: "%04d-%02d-%02dT%02d%02d%02d", t.year ?? 0, t.month ?? 0, t.day ?? 0, t.hour ?? 0, t.minute ?? 0, t.second ?? 0
        )
    }
}

#if PRUEFBAU
/// Zwei Schalter auf der Seite „Pruefbau“, die erst beim naechsten App-Start wirken (T21a).
enum Datenbankstoerung: Int, CaseIterable {
    case keine
    /// Nur Loops grosse Datenbank.
    case loeschen
    /// Alle drei: die ersten 100 Byte ueberschreiben. Bliebe `-wal` liegen, liesse sich die Datei trotzdem oeffnen.
    case unlesbar

    private static let merker = "pruefbau.datenbank_beim_start"

    static var naechsterStart: Datenbankstoerung {
        get { Datenbankstoerung(rawValue: UserDefaults.standard.integer(forKey: merker)) ?? .keine }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: merker) }
    }

    /// Wirkt genau einmal.
    static func wende(auf datenbanken: [URL]) {
        let stoerung = naechsterStart
        naechsterStart = .keine
        switch stoerung {
        case .keine:
            break
        case .loeschen:
            if let grosse = datenbanken.first {
                entferne(grosse, auch: ["", "-wal", "-shm"])
            }
        case .unlesbar:
            for datei in datenbanken where FileManager.default.fileExists(atPath: datei.path) {
                mache(datei)
                entferne(datei, auch: ["-wal", "-shm"])
            }
        }
    }

    private static func entferne(_ datei: URL, auch anhaenge: [String]) {
        for anhang in anhaenge {
            try? FileManager.default.removeItem(at: datei.deletingLastPathComponent().appendingPathComponent(datei.lastPathComponent + anhang))
        }
    }

    /// Ueberschreibt die ersten 100 Byte.
    static func mache(_ datei: URL) {
        guard let griff = try? FileHandle(forWritingTo: datei) else {
            return
        }
        defer {
            try? griff.close()
        }
        try? griff.seek(toOffset: 0)
        try? griff.write(contentsOf: Data(repeating: 0x2A, count: 100))
    }
}
#endif
