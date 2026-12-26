import Foundation
import Kern
import UIKit

/// Tippt der Reihe nach in der Seite, wie von Hand. Dieselben Schritte laufen am PC in Chrome (probe/).
///
/// Ein Schritt ist `tu`, `tu=w`, `text:…` (warten, bis es dasteht), `schreibe:feld=…`, `warte:Sekunden`, `ja?` (tippt „Ja“,
/// falls die Frage dasteht), `ende` (ab hier gilt D2_ENDE), `wegwerfen` oder `stumm`. Dazwischen `;`.
@MainActor
final class Drehbuch {
    private var schritte: [String]
    private weak var ansicht: Webansicht?
    private let aufbau: Aufbau
    private let programm: String
    /// `laeuft 3: feld=dosis`, `fertig` oder `gescheitert: …`
    private(set) var stand = "laeuft 0"
    private var nummer = 0
    private var versuche = 0

    init(_ text: String, _ ansicht: Webansicht, _ aufbau: Aufbau) {
        schritte = text.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
        self.ansicht = ansicht
        self.aufbau = aufbau
        programm = Bundle.main.url(forResource: "Drehbuch", withExtension: "js").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }

    func beginne() {
        weiter(nach: 0.2)
    }

    private func weiter(nach sekunden: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + sekunden) { [weak self] in
            MainActor.assumeIsolated {
                self?.tue()
            }
        }
    }

    private func istGetan() {
        schritte.removeFirst()
        nummer += 1
        versuche = 0
        weiter(nach: 0.05)
    }

    private func tue() {
        guard let schritt = schritte.first else {
            stand = "fertig"
            return
        }
        stand = "laeuft \(nummer): \(schritt)"
        if schritt.hasPrefix("warte:") {
            schritte.removeFirst()
            nummer += 1
            weiter(nach: Double(schritt.dropFirst(6)) ?? 1)
            return
        }
        switch schritt {
        case "ende":
            aufbau.huelle.pruefschalter.platte.beendeBei(aufbau.vorgaben.ende, nach: aufbau.vorgaben.endeDavor)
            istGetan()
        case "wegwerfen":
            aufbau.huelle.lauf.wirfSeiteWeg()
            istGetan()
        case "stumm":
            aufbau.huelle.pruefschalter.stummNachRueckkehr = true
            istGetan()
        default:
            guard aufbau.huelle.lauf.zustand == .steht else {
                nochEinmal("keine Seite")
                return
            }
            frage(schritt)
        }
    }

    private func frage(_ schritt: String) {
        ansicht?.frageSeite(programm, ["was": Self.angaben(schritt)]) { [weak self] antwort in
            guard let self else {
                return
            }
            if antwort == "" || schritt == "ja?" && antwort == "noch nicht" && self.versuche > 20 {
                self.istGetan()
            } else {
                self.nochEinmal(antwort ?? "keine Antwort")
            }
        }
    }

    /// Bis zu 25 Sekunden, der erste Start im Simulator ist langsam.
    private func nochEinmal(_ grund: String) {
        versuche += 1
        guard versuche < 250 else {
            stand = "gescheitert: \(schritte.first ?? "") (\(grund))"
            return
        }
        weiter(nach: 0.1)
    }

    private static func angaben(_ schritt: String) -> String {
        var felder: [String: String]
        if schritt.hasPrefix("text:") {
            felder = ["art": "text", "w": String(schritt.dropFirst(5))]
        } else {
            let schreibt = schritt.hasPrefix("schreibe:")
            let teile = (schreibt ? String(schritt.dropFirst(9)) : schritt).split(separator: "=", maxSplits: 1).map(String.init)
            felder = ["art": schreibt ? "schreibe" : "tippe", "tu": teile.first == "ja?" ? "ja" : teile.first ?? ""]
            if teile.count > 1 {
                felder["w"] = teile[1]
            }
        }
        let daten = (try? JSONSerialization.data(withJSONObject: felder)) ?? Data()
        return String(decoding: daten, as: UTF8.self)
    }
}
