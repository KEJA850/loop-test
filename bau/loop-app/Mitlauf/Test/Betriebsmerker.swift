import Foundation

/// Die kleinen Merker in den Einstellungen der App (Bauplan T13, letzte Tabelle).
///
/// Fehlt einer oder hat er den falschen Typ, gilt er als nicht da. Schlimmstenfalls kommt eine Mitteilung ein zweites Mal.
/// Nur auf dem Hauptthread benutzen.
final class Betriebsmerker {
    private enum Name: String {
        case suche = "mitlauf.suche"
        case jeVerbunden = "mitlauf.je-verbunden"
        case wertezeiten = "mitlauf.wertezeiten"
        case gemeldet = "mitlauf.gemeldet"
        case bluetooth = "mitlauf.bluetoothlage"
        case ablaufGemeldet = "mitlauf.ablauf-gemeldet"
        case zuckerSteigt = "mitlauf.zucker-steigt"
    }

    private let ablage: UserDefaults

    init(_ ablage: UserDefaults = .standard) {
        self.ablage = ablage
    }

    /// Nur solange die Suche noch kein Ergebnis hat.
    var suche: Sensorsuche? {
        get { lies(.suche) }
        set { schreibe(newValue, .suche) }
    }

    /// Wurde in diesem Test je ein Sensor gefunden?
    var jeVerbunden: Bool {
        get { ablage.object(forKey: Name.jeVerbunden.rawValue) as? Bool ?? false }
        set { setze(newValue, .jeVerbunden, war: jeVerbunden) }
    }

    var wertezeiten: Wertezeiten {
        get { lies(.wertezeiten) ?? Wertezeiten() }
        set { schreibe(newValue, .wertezeiten) }
    }

    var gemeldet: GemeldeteAnlaesse {
        get { lies(.gemeldet) ?? GemeldeteAnlaesse() }
        set { schreibe(newValue, .gemeldet) }
    }

    /// Wie Bluetooth zuletzt stand, auch vor dem App-Start.
    var bluetooth: Bluetoothlage {
        get { (ablage.object(forKey: Name.bluetooth.rawValue) as? String).flatMap(Bluetoothlage.init(rawValue:)) ?? .unbekannt }
        set { setze(newValue.rawValue, .bluetooth, war: bluetooth.rawValue) }
    }

    /// Der Bau, fuer den „App laeuft ab“ schon geplant oder geschickt ist.
    var ablaufGemeldetFuer: Date? {
        get { ablage.object(forKey: Name.ablaufGemeldet.rawValue) as? Date }
        set { ablage.set(newValue, forKey: Name.ablaufGemeldet.rawValue) }
    }

    var zuckerSteigtSeit: Date? {
        get { ablage.object(forKey: Name.zuckerSteigt.rawValue) as? Date }
        set { ablage.set(newValue, forKey: Name.zuckerSteigt.rawValue) }
    }

    private func setze<Wert: Equatable>(_ neu: Wert, _ name: Name, war alt: Wert) {
        if neu != alt || ablage.object(forKey: name.rawValue) == nil {
            ablage.set(neu, forKey: name.rawValue)
        }
    }

    private func lies<Wert: Decodable>(_ name: Name) -> Wert? {
        (ablage.object(forKey: name.rawValue) as? Data).flatMap { try? JSONDecoder().decode(Wert.self, from: $0) }
    }

    private func schreibe<Wert: Codable & Equatable>(_ neu: Wert?, _ name: Name) {
        guard neu != lies(name) else {
            return
        }
        ablage.set(neu.flatMap { try? JSONEncoder().encode($0) }, forKey: name.rawValue)
    }
}
