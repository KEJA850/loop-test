import Foundation

/// Die vier Mitteilungen der Testfassung (Bauplan T23). Alles andere, was Loop melden will, wird gespeichert, nie gezeigt.
enum Meldung: String, CaseIterable, Sendable {
    case keineWerte = "mitlauf.keine-werte"
    case bluetooth = "mitlauf.bluetooth"
    case uhrFalsch = "mitlauf.uhr"
    case ablauf = "mitlauf.ablauf"

    /// Damit ersetzt eine neue die alte gleicher Art.
    var kennung: String {
        rawValue
    }
}

struct Meldungstext: Equatable, Sendable {
    var titel: String
    var text: String
}

/// Wann „Keine Zuckerwerte“ kommt, rechnet nur diese eine Stelle.
struct Wertezeiten: Codable, Equatable, Sendable {
    static let wartezeit: TimeInterval = 20 * 60

    var letzterWert: Date?
    /// Tippen auf „Verbinden“, „Neu suchen“ oder „Nochmal suchen“, auch wenn es noch nie einen Wert gab.
    var getippt: Date?
    /// Nur, wenn es vorher aus oder nicht erlaubt war. Loop meldet „an“ auch bei jedem App-Start.
    var bluetoothWieder: Date?
    var aufwaermenBis: Date?

    /// `nil`: nichts planen und eine geplante herausnehmen.
    func meldeUm(bluetooth: Bluetoothlage, eingerichtet: Bool, jetzt: Date) -> Date? {
        guard eingerichtet, !bluetooth.fehlt else {
            return nil
        }
        // Eine Zeit in der Zukunft gibt es nur mit verstellter Uhr. Sie schoebe die Mitteilung sonst um Stunden hinaus.
        // Das Ende des Aufwaermens darf in der Zukunft liegen.
        let vergangene = [letzterWert, getippt, bluetoothWieder].compactMap { $0 }.map { min($0, jetzt) }
        guard let spaetester = (vergangene + [aufwaermenBis].compactMap { $0 }).max() else {
            return nil
        }
        let um = spaetester.addingTimeInterval(Self.wartezeit)
        // Schon vorbei: Dann kam sie bereits.
        return um > jetzt ? um : nil
    }
}

/// Je Anlass nur einmal, ueber den Neustart hinweg. Loop meldet dieselbe Stoerung immer wieder.
struct GemeldeteAnlaesse: Codable, Equatable, Sendable {
    /// Bei Bluetooth steht dabei, welcher der zwei Texte es war: Loop hat fuer „aus“ und „nicht erlaubt“ dieselbe Kennung.
    private(set) var bluetooth: Bluetoothlage?
    private(set) var uhrFalsch = false

    /// Wahr, wenn die Mitteilung jetzt hinausgehen soll.
    mutating func meldeBluetooth(_ lage: Bluetoothlage) -> Bool {
        guard lage.fehlt, bluetooth != lage else {
            return false
        }
        bluetooth = lage
        return true
    }

    mutating func meldeUhr() -> Bool {
        defer { uhrFalsch = true }
        return !uhrFalsch
    }

    mutating func vergissBluetooth() {
        bluetooth = nil
    }

    mutating func vergissUhr() {
        uhrFalsch = false
    }
}

/// Bis wann der Bau laeuft (Bauplan T23, T29): TestFlight beendet ihn 90 Tage nach dem Bauen.
struct Baualter: Equatable, Sendable {
    static let laufzeit = 90
    static let warnung = 20
    static let updateAb = 60

    let gebaut: Date
    let zone: TimeZone

    private var kalender: Calendar {
        var kalender = Calendar(identifier: .gregorian)
        kalender.timeZone = zone
        return kalender
    }

    private func nach(_ tagen: Int) -> Date {
        kalender.date(byAdding: .day, value: tagen, to: gebaut) ?? gebaut.addingTimeInterval(Double(tagen) * 86_400)
    }

    var ablauf: Date {
        nach(Self.laufzeit)
    }

    /// Um 10 Uhr am Tag, ab dem gewarnt wird, nicht nachts um die Uhrzeit des Baus.
    var warnungUm: Date {
        let tag = kalender.startOfDay(for: nach(Self.laufzeit - Self.warnung))
        return kalender.date(bySettingHour: 10, minute: 0, second: 0, of: tag) ?? tag
    }

    func laeuftBaldAb(_ jetzt: Date) -> Bool {
        kalender.startOfDay(for: jetzt) >= kalender.startOfDay(for: nach(Self.laufzeit - Self.warnung))
    }

    func zeitFuerUpdate(_ jetzt: Date) -> Bool {
        kalender.startOfDay(for: jetzt) >= kalender.startOfDay(for: nach(Self.updateAb))
    }
}

enum Ablaufplan: Equatable, Sendable {
    /// Bei jedem App-Start neu, immer mit derselben Kennung. So ersetzt ein neuer Bau die Mitteilung des alten.
    case plane(Date)
    /// Der Tag ist schon vorbei, und zu diesem Bau kam noch keine.
    case sofort
    case nichts

    /// - Parameter gemeldetFuer: der Bau, fuer den zuletzt eine geplant oder geschickt wurde.
    static func beimStart(_ bau: Baualter, gemeldetFuer: Date?, jetzt: Date) -> Ablaufplan {
        if bau.warnungUm > jetzt {
            return .plane(bau.warnungUm)
        }
        return gemeldetFuer == bau.gebaut ? .nichts : .sofort
    }
}
