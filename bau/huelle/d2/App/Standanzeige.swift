import Kern
import UIKit

/// Liest jeden Stand mit, der zur Seite geht. Loops Zahl darf nie darin stehen, bevor die Dosis auf der Platte liegt.
@MainActor
final class Aufpasser {
    private(set) var verstoesse = 0

    func lies(_ text: String, _ platte: EchtePlatte) {
        guard let stand = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any],
              let protokoll = stand["protokoll"] as? [String: Any], let eintraege = protokoll["eintraege"] as? [[String: Any]] else {
            return
        }
        let rechnende = eintraege.filter { $0["vergleich"] as? String == "rechnet" }
        verstoesse += rechnende.filter { !($0["loop"] is NSNull) || !($0["ohne_vergleich"] is NSNull) }.count
        if !rechnende.isEmpty, !(stand["wirkt"] is NSNull) {
            verstoesse += 1
        }
        // Der letzte Eintrag mit Loops Zahl muss mit Dosis und Zahl auf der Platte stehen.
        guard let letzter = eintraege.last(where: { $0["loop"] is [String: Any] }), let kennung = letzter["id"] as? String,
              case .inhalt(let daten) = platte.lies("protokoll.json") else {
            return
        }
        if !String(decoding: daten, as: UTF8.self).contains(kennung) {
            verstoesse += 1
        }
    }
}

/// Das Drehbuch spielt in der echten Webansicht.
@MainActor
final class Simulatorbuehne: Drehbuchbuehne {
    private let aufbau: Aufbau
    private weak var ansicht: Webansicht?
    private let programm: String
    private let stoerer: Stoerer

    init(_ aufbau: Aufbau, _ ansicht: Webansicht) {
        self.aufbau = aufbau
        self.ansicht = ansicht
        stoerer = Stoerer(aufbau.huelle) { [geraet = aufbau.geraet] in geraet.pruefsensor?.gib(.zahl($0), pfeil: "→") }
        programm = Bundle.main.url(forResource: "Drehbuch", withExtension: "js").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }

    var zustand: Seitenlauf.Zustand {
        aufbau.huelle.lauf.zustand
    }

    var gebauteSeiten: Int {
        aufbau.huelle.lauf.messung.gebauteSeiten
    }

    func frage(_ angaben: String, _ fertig: @escaping @MainActor (String?) -> Void) {
        guard let ansicht else {
            fertig(nil)
            return
        }
        ansicht.frageSeite(programm, ["was": angaben], fertig)
    }

    func tue(_ befehl: String) {
        let huelle = aufbau.huelle
        switch befehl {
        case "ende": huelle.pruefschalter.platte.beendeBei(aufbau.vorgaben.ende, nach: aufbau.vorgaben.endeDavor)
        case "wegwerfen": huelle.lauf.wirfSeiteWeg()
        case "stumm": huelle.pruefschalter.stummNachRueckkehr = true
        case "stoere": stoerer.beginne()
        default: break
        }
    }
}

/// Ein Schild, das nur der Test liest: was gespeichert ist, wie weit das Drehbuch ist und wie lange alles dauerte.
@MainActor
final class Standanzeige {
    private let schild = UILabel()
    private let aufbau: Aufbau
    private weak var ansicht: Webansicht?
    private let buehne: Simulatorbuehne
    private let drehbuch: Drehbuch
    private var tasten: String?

    init(_ fenster: UIWindow, _ aufbau: Aufbau, _ ansicht: Webansicht) {
        self.aufbau = aufbau
        self.ansicht = ansicht
        buehne = Simulatorbuehne(aufbau, ansicht)
        drehbuch = Drehbuch(aufbau.vorgaben.drehbuch, buehne, Echtuhr())
        schild.accessibilityIdentifier = "d2-stand"
        schild.isAccessibilityElement = true
        // Zu sehen ist es nicht, der Test muss es trotzdem finden.
        schild.frame = CGRect(x: 0, y: 0, width: 2, height: 2)
        fenster.addSubview(schild)
        erneuere()
        drehbuch.beginne()
    }

    private func erneuere() {
        if aufbau.vorgaben.zeigtTasten {
            buehne.frage(#"{"art":"tasten"}"#) { [weak self] in self?.tasten = $0 }
        }
        schild.accessibilityLabel = text()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            MainActor.assumeIsolated {
                self?.erneuere()
            }
        }
    }

    private func text() -> String {
        let lauf = aufbau.huelle.lauf
        var felder: [String: Any] = [
            "zustand": "\(lauf.zustand)", "seiten": lauf.messung.gebauteSeiten, "drehbuch": drehbuch.stand,
            "verstoesse": aufbau.aufpasser.verstoesse + aufbau.loop.vorDerDosis.count, "rechnungen": aufbau.loop.rechnungen,
            "stand_byte": lauf.messung.groessterStand, "bis_laden": lauf.messung.bisLaden ?? -1,
            "darueber": ansicht?.presentedViewController.map { "\(type(of: $0))" } ?? "",
            "startzeile": lauf.messung.startzeile, "messungen": drehbuch.messungen, "bis_bild": lauf.messung.bisBild ?? -1, "laengstes_bild": lauf.messung.laengstesBild,
        ]
        if let tasten, let rahmen = ansicht?.seitenrahmen {
            felder["tasten"] = tasten
            felder["seite_links"] = Double(rahmen.minX)
            felder["seite_oben"] = Double(rahmen.minY)
        }
        if case .bereit(let protokoll) = aufbau.huelle.kern.zustand {
            let gebucht = protokoll.eintraege.filter { $0.jetzt.geloescht == nil }
            felder["eintraege"] = gebucht.count
            felder["kennungen"] = Set(gebucht.map(\.jetzt.id)).count
            felder["letzte_dosis"] = gebucht.last?.jetzt.dosis ?? 0
            felder["letzter_vergleich"] = gebucht.last?.jetzt.vergleich?.rawValue ?? ""
            felder["pumpe"] = protokoll.pumpe.count
        }
        let daten = (try? JSONSerialization.data(withJSONObject: felder, options: [.sortedKeys])) ?? Data()
        return String(decoding: daten, as: UTF8.self)
    }
}
