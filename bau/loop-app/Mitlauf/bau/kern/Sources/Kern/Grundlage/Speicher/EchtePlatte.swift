import Foundation

/// Ein Ordner auf der wirklichen Platte, zum Beispiel in „Application Support“.
public final class EchtePlatte: Platte {

    public enum Schutz: Sendable {
        /// Fuer alles mit Eintraegen: erst nach dem ersten Entsperren lesbar.
        case abErstemEntsperren
        /// Nur fuers Startprotokoll: Es wird schon davor geschrieben (Bauplan T25).
        case ohne
    }

    private let ordner: URL
    private let schutz: Schutz

    public init(ordner: URL, schutz: Schutz = .abErstemEntsperren) {
        self.ordner = ordner
        self.schutz = schutz
    }

    /// Einmal beim Start. Gibt es den Ordner schon, passiert nichts.
    public func legeOrdnerAn() throws(Plattenfehler) {
        do {
            try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        } catch {
            throw Plattenfehler(nummer: errno)
        }
    }

    public func lies(_ name: String) -> Lesung {
        let datei = open(pfad(name), O_RDONLY)
        guard datei >= 0 else {
            let nummer = errno
            return nummer == ENOENT ? .fehlt : .fehler(Plattenfehler(nummer: nummer))
        }
        let griff = FileHandle(fileDescriptor: datei, closeOnDealloc: true)
        do {
            return .inhalt(try griff.readToEnd() ?? Data())
        } catch {
            return .fehler(Plattenfehler(art: .anderer, nummer: errno))
        }
    }

    public func schreibe(_ inhalt: Data, in name: String) throws(Plattenfehler) {
        try schreibe(inhalt, in: name, art: O_TRUNC)
    }

    public func haengeAn(_ inhalt: Data, an name: String) throws(Plattenfehler) {
        try schreibe(inhalt, in: name, art: O_APPEND)
    }

    private func schreibe(_ inhalt: Data, in name: String, art: Int32) throws(Plattenfehler) {
        let datei = open(pfad(name), O_WRONLY | O_CREAT | art, 0o600)
        guard datei >= 0 else {
            throw Plattenfehler(nummer: errno)
        }
        defer {
            _ = close(datei)
        }
        try setzeSchutz(name)
        try Self.schreibeAlles(inhalt) { stueck in
            let anzahl = stueck.withUnsafeBytes { write(datei, $0.baseAddress, $0.count) }
            return (anzahl, errno)
        }
        guard Self.bisAufDiePlatte(datei) else {
            throw Plattenfehler(nummer: errno)
        }
    }

    /// Das System darf weniger schreiben als verlangt oder unterbrochen werden. Dann geht es mit dem Rest weiter.
    static func schreibeAlles(_ inhalt: Data, _ schreibe: (Data) -> (anzahl: Int, fehler: Int32)) throws(Plattenfehler) {
        var rest = inhalt
        while !rest.isEmpty {
            let ergebnis = schreibe(rest)
            if ergebnis.anzahl > 0 {
                rest = rest.dropFirst(ergebnis.anzahl)
            } else if ergebnis.anzahl == 0 || ergebnis.fehler != EINTR {
                throw Plattenfehler(nummer: ergebnis.fehler)
            }
        }
    }

    public func ersetze(_ ziel: String, durch quelle: String) throws(Plattenfehler) {
        guard rename(pfad(quelle), pfad(ziel)) == 0 else {
            throw Plattenfehler(nummer: errno)
        }
    }

    public func benenneUm(_ alt: String, in neu: String) throws(Plattenfehler) {
        // Es schreibt nur eine Stelle in diesen Ordner, darum reicht vorher nachsehen.
        guard access(pfad(neu), F_OK) != 0 else {
            throw Plattenfehler(nummer: EEXIST)
        }
        try ersetze(neu, durch: alt)
    }

    public func entferne(_ name: String) throws(Plattenfehler) {
        guard unlink(pfad(name)) == 0 || errno == ENOENT else {
            throw Plattenfehler(nummer: errno)
        }
    }

    public func sichereOrdner() throws(Plattenfehler) {
        let griff = open(ordner.path, O_RDONLY)
        guard griff >= 0 else {
            throw Plattenfehler(nummer: errno)
        }
        defer {
            _ = close(griff)
        }
        guard Self.bisAufDiePlatte(griff) else {
            throw Plattenfehler(nummer: errno)
        }
    }

    private func pfad(_ name: String) -> String {
        ordner.appendingPathComponent(name).path
    }

    /// `fsync` reicht bei Apple nur bis in den Speicher der Platte, erst `F_FULLFSYNC` geht ganz durch.
    private static func bisAufDiePlatte(_ datei: Int32) -> Bool {
        #if canImport(Darwin)
        if fcntl(datei, F_FULLFSYNC) == 0 {
            return true
        }
        #endif
        return fsync(datei) == 0
    }

    private func setzeSchutz(_ name: String) throws(Plattenfehler) {
        #if os(iOS)
        let stufe: FileProtectionType = schutz == .ohne ? .none : .completeUntilFirstUserAuthentication
        do {
            try FileManager.default.setAttributes([.protectionKey: stufe], ofItemAtPath: pfad(name))
        } catch {
            throw Plattenfehler(nummer: errno)
        }
        #endif
    }
}

extension Plattenfehler {
    /// Aus der Fehlernummer des Systems. Vor dem ersten Entsperren meldet iOS EPERM.
    init(nummer: Int32) {
        switch nummer {
        case EPERM, EACCES:
            self.init(art: .gesperrt, nummer: nummer)
        case ENOSPC, EDQUOT:
            self.init(art: .voll, nummer: nummer)
        case EEXIST:
            self.init(art: .gibtEsSchon, nummer: nummer)
        default:
            self.init(art: .anderer, nummer: nummer)
        }
    }
}
