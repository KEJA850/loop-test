import Foundation

/// Wie lange jeder Schritt dauert, bis die Seite zum ersten Mal dasteht. So laesst sich sagen, was iOS braucht und was wir.
///
/// Steht bei jeder neu gebauten Seite im Startprotokoll (T25) und auf der Seite „Pruefbau“. Darin sind nur Sekunden.
struct Startzeiten: Equatable {
    enum Schritt: Int, CaseIterable {
        /// Unser Fenster ist da. Davor laeuft iOS und in der echten App Loops eigener Start.
        case fenster
        /// Die App ist ganz vorne, ab hier darf eine Webansicht entstehen.
        case bauen
        /// Die Webansicht ist angelegt und soll laden.
        case angelegt
        /// WebKit laeuft und fragt nach `index.html`. Davor liegt fast nur, was iOS zum Starten von WebKit braucht.
        case gefragt
        /// Alle Dateien der Seite sind uebergeben.
        case uebergeben
        /// `laden` ist angekommen: Die Seite ist gelesen und laeuft.
        case laden
        /// Die Antwort des Kerns ist da.
        case antwort
        case bild

        /// Was von dem Schritt davor bis zu diesem dauerte.
        var name: String {
            switch self {
            case .fenster: return "App-Start"
            case .bauen: return "ganz vorne"
            case .angelegt: return "Webansicht angelegt"
            case .gefragt: return "WebKit gestartet"
            case .uebergeben: return "Dateien übergeben"
            case .laden: return "Seite gelesen"
            case .antwort: return "Kern"
            case .bild: return "gezeichnet"
            }
        }
    }

    private(set) var um: [Schritt: Double] = [:]

    /// Nur das erste Mal zaehlt. Die Seite fragt vielleicht zweimal nach.
    mutating func merke(_ schritt: Schritt, _ sekunden: Double) {
        if um[schritt] == nil {
            um[schritt] = sekunden
        }
    }

    /// Jeder Schritt mit seiner eigenen Dauer. Fehlt einer, steckt er im naechsten.
    ///
    /// - Parameter beginn: wann der Prozess entstand, auf derselben Uhr. `nil`: nicht bekannt.
    func dauern(beginn: Double?) -> [(schritt: Schritt, sekunden: Double)] {
        var davor = beginn
        return Schritt.allCases.compactMap { schritt in
            guard let jetzt = um[schritt] else {
                return nil
            }
            defer { davor = jetzt }
            return davor.map { (schritt, max(0, jetzt - $0)) }
        }
    }

    /// „Seite steht nach 9,84 s: App-Start 0,40, ganz vorne 0,02, …“
    func zeile(beginn: Double?) -> String {
        let dauern = dauern(beginn: beginn)
        let teile = dauern.map { "\($0.schritt.name) \(Self.text($0.sekunden))" }
        return "Seite steht nach \(Self.text(dauern.reduce(0) { $0 + $1.sekunden })) s: " + teile.joined(separator: ", ")
    }

    static func text(_ sekunden: Double) -> String {
        String(format: "%.2f", sekunden).replacingOccurrences(of: ".", with: ",")
    }
}

/// Sekunden, die nie zurueckspringen. Schlaeft das iPhone, stehen sie.
///
/// Nicht `ProcessInfo.systemUptime`: Dafuer verlangt Apple beim Hochladen eine eigene Begruendung in der App.
enum Laufzeit {
    static func jetzt() -> Double {
        var zeit = timespec()
        #if canImport(Darwin)
        clock_gettime(CLOCK_UPTIME_RAW, &zeit)
        #else
        clock_gettime(CLOCK_MONOTONIC, &zeit)
        #endif
        return Double(zeit.tv_sec) + Double(zeit.tv_nsec) / 1e9
    }

    /// Wann dieser Prozess entstand, auf derselben Uhr. Nur fuer die Startzeiten, darum schadet eine verstellte Uhr nicht.
    static let prozessbeginn: Double? = {
        #if canImport(Darwin)
        var angaben = kinfo_proc()
        var groesse = MemoryLayout<kinfo_proc>.stride
        var frage = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&frage, u_int(frage.count), &angaben, &groesse, nil, 0) == 0 else {
            return nil
        }
        let beginn = angaben.kp_proc.p_starttime
        let her = Date().timeIntervalSince1970 - Double(beginn.tv_sec) - Double(beginn.tv_usec) / 1e6
        // Weckt der Sensor die App, liegt der Beginn vielleicht Stunden zurueck. Dann sagt er nichts ueber den Start.
        return (0...120).contains(her) ? jetzt() - her : nil
        #else
        return nil
        #endif
    }()
}
