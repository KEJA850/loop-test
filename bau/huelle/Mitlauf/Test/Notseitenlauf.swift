import Foundation
import Kern

/// Was auf der Notseite steht und was ihre zwei Knoepfe tun. Gezeichnet wird sie in Notseite.swift.
///
/// „Dateien an Kevin senden“ geht denselben Weg wie in der Seite: ein Auftrag `teilen` an den Kern. So zaehlt es genauso
/// als gesendet (T19).
@MainActor
final class Notseitenlauf {
    enum Meldung: Equatable {
        case keine
        case wirdVorbereitet
        case hatNichtGeklappt
        case uebergeben(String)
        case nurGesichert
        case anderesZiel

        var text: String {
            switch self {
            case .keine: return ""
            case .wirdVorbereitet: return "Datei wird vorbereitet"
            case .hatNichtGeklappt: return "Hat nicht geklappt. Deine Daten sind noch da."
            case .uebergeben(let ziel): return "An \(ziel) übergeben."
            case .nurGesichert: return "Nur auf deinem iPhone gespeichert, Kevin hat sie noch nicht."
            case .anderesZiel: return "Bitte per AirDrop oder Nachrichten schicken."
            }
        }
    }

    private let schicke: @MainActor (String) -> Void
    private let jetzt: @MainActor () -> Zeitpunkt?
    private let istUnlesbar: @MainActor () -> Bool
    var beiAenderung: (@MainActor () -> Void)?
    private(set) var meldung = Meldung.keine {
        didSet {
            beiAenderung?()
        }
    }
    private var wartetAuf: UUID?
    private var schonGewechselt = false
    private var rohdateien = false

    init(
        jetzt: @escaping @MainActor () -> Zeitpunkt?, istUnlesbar: @escaping @MainActor () -> Bool,
        schicke: @escaping @MainActor (String) -> Void
    ) {
        self.jetzt = jetzt
        self.istUnlesbar = istUnlesbar
        self.schicke = schicke
    }

    var darfSenden: Bool {
        meldung != .wirdVorbereitet
    }

    /// Bei jedem neuen Erscheinen.
    func beginne() {
        wartetAuf = nil
        meldung = .keine
    }

    func sendeDateien() {
        guard darfSenden else {
            return
        }
        schonGewechselt = false
        rohdateien = istUnlesbar()
        meldung = .wirdVorbereitet
        sende()
    }

    private func sende() {
        guard let jetzt = jetzt() else {
            meldung = .hatNichtGeklappt
            return
        }
        let nummer = UUID()
        wartetAuf = nummer
        let was = rohdateien ? "rohdateien" : "daten"
        schicke(
            #"{"bruecke":1,"auftrag":"teilen","nummer":"\#(nummer.uuidString)","jetzt":"\#(jetzt.text)","#
                + #""inhalt":{"was":"\#(was)","aus_ende":false}}"#)
    }

    func nimm(_ antwort: Standkopf.Antwort) {
        guard antwort.nummer == wartetAuf else {
            return
        }
        wartetAuf = nil
        guard !antwort.ok else {
            return
        }
        switch antwort.grund {
        case "falsche_phase" where !schonGewechselt:
            // Eben noch gesperrt und jetzt lesbar, oder umgekehrt.
            schonGewechselt = true
            rohdateien.toggle()
            sende()
        case "beschaeftigt":
            // Es wird schon gebaut, das Ergebnis kommt noch.
            break
        default:
            meldung = .hatNichtGeklappt
        }
    }

    func nimm(_ ereignis: Ereignis) {
        guard case .teilen(let ergebnis) = ereignis else {
            return
        }
        switch ergebnis {
        case .menueOffen, .abgebrochen: meldung = .keine
        case .gesendet(let ziel, _): meldung = .uebergeben(ziel.rawValue)
        case .nurGesichert: meldung = .nurGesichert
        case .anderesZiel: meldung = .anderesZiel
        case .kaputt: meldung = .hatNichtGeklappt
        }
    }
}
