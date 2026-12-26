#if PRUEFBAU
import Foundation
import Kern

/// Schreibt ein erfundenes Protokoll, bevor der Kern es zum ersten Mal liest (T21a). Nichts davon ist echt.
///
/// Der Kern prueft es beim Lesen wie jedes andere. Waechter und Pruefungen bekommen keine Ausnahme.
enum Erfundenes {
    /// Sieben Eintraege am Tag, darunter ein verzoegerter Bolus und „Weniger“, dazu jeden Tag ein Fingertest und eine Notiz.
    static func protokoll(tage: Int, jetzt: Date, zone: TimeZone) -> Data? {
        let beginn = jetzt.addingTimeInterval(-Double(tage) * 86_400)
        var schreiber = Schreiber(zone: zone)
        for tag in 0..<max(0, tage) {
            schreiber.tag(ab: beginn.addingTimeInterval(Double(tag) * 86_400 + 60), nummer: tag)
        }
        return schreiber.fertig(beginn: beginn, jetzt: jetzt)
    }

    private struct Schreiber {
        let zone: TimeZone
        var eintraege: [[String: Any]] = []
        var pumpe: [[String: Any]] = []
        var fingertests: [[String: Any]] = []
        var notizen: [[String: Any]] = []

        init(zone: TimeZone) {
            self.zone = zone
        }

        private func text(_ datum: Date) -> String {
            Zeitpunkt(datum: datum, zone: zone)?.text ?? ""
        }

        mutating func tag(ab: Date, nummer: Int) {
            func um(_ stunden: Double) -> Date {
                ab.addingTimeInterval(stunden * 3600)
            }
            eintraege.append(mahlzeit(um(1), gramm: 40 + nummer % 20, dosis: 4))
            eintraege.append(korrektur(um(4), dosis: 1))
            eintraege.append(mahlzeit(um(6), gramm: 60 + nummer % 15, dosis: 6))
            eintraege.append(mahlzeit(um(9), gramm: 20, dosis: 2))
            pumpe.append(weniger(um(10)))
            eintraege.append(mahlzeit(um(13), gramm: 70 - nummer % 10, dosis: 7, verzoegert: true))
            eintraege.append(korrektur(um(17), dosis: 0.5))
            fingertests.append([
                "id": UUID().uuidString, "zeit": text(um(2)), "wert": 100 + nummer, "eingabe": text(um(2)), "geloescht": NSNull(),
            ])
            notizen.append([
                "id": UUID().uuidString, "zeit": text(um(3)), "eingabe": text(um(3)), "seite": "Heute",
                "text": "Erfunden, Tag \(nummer + 1).", "zucker": "kein Wert", "umstand": NSNull(), "geaendert": NSNull(),
                "geloescht": NSNull(),
            ])
        }

        private func mahlzeit(_ zeit: Date, gramm: Int, dosis: Double, verzoegert: Bool = false) -> [String: Any] {
            var felder = korrektur(zeit, dosis: dosis)
            felder["art"] = "mahlzeit"
            felder["gramm"] = gramm
            felder["essen_zeit"] = text(zeit)
            felder["tempo"] = "normal"
            if verzoegert {
                felder["verzoegert"] = ["spaeter": 3, "dauer_h": 2, "abgebrochen": NSNull(), "geplant": NSNull()] as [String: Any]
                felder["vergleich"] = "keiner"
                felder["loop"] = NSNull()
                felder["ohne_vergleich"] = "verz"
                felder["bewertungen"] = [Any]()
            }
            return felder
        }

        private func korrektur(_ zeit: Date, dosis: Double) -> [String: Any] {
            let wann = text(zeit)
            let loop: [String: Any] = [
                "ie": 1.2, "ie_genau": 1.23, "begrenzt": false, "null_grund": NSNull(), "berechnet": wann, "zucker": 142,
                "zucker_zeit": text(zeit.addingTimeInterval(-100)), "insulin_aktiv": 0.8, "essen_aktiv": 0, "fingertest": NSNull(),
                "fingertest_id": NSNull(),
            ]
            return [
                "id": UUID().uuidString, "art": "korrektur", "zeit": wann, "eingabe": wann, "gramm": NSNull(),
                "essen_zeit": NSNull(), "tempo": NSNull(), "gegen_unterzucker": false, "dosis": dosis, "womit": "pumpe",
                "verzoegert": NSNull(), "vergleich": "da", "loop": loop, "ohne_vergleich": NSNull(), "loop_fehler": NSNull(),
                "bewertungen": [["zeit": wann, "note": "passend"]], "geloescht": NSNull(), "frueher": [Any](),
            ]
        }

        private func weniger(_ zeit: Date) -> [String: Any] {
            let ende = text(zeit.addingTimeInterval(5400))
            return [
                "id": UUID().uuidString, "art": "weniger", "beginn": text(zeit), "ende": ende, "ende_eingabe": NSNull(),
                "geplant": ende, "rate": 0.4, "prozent": NSNull(), "eingabe": text(zeit), "geloescht": NSNull(),
            ]
        }

        func fertig(beginn: Date, jetzt: Date) -> Data? {
            let ab = text(beginn)
            func wert(_ name: String, _ zeilen: [[Any]]) -> [String: Any] {
                ["name": name, "ab": ab, "eingabe": ab, "zeilen": zeilen, "nur": false]
            }
            let abstand = zone.secondsFromGMT(for: beginn) / 60
            let antwort: [String: Any] = ["um": ab, "iphone_abstand": zone.secondsFromGMT(for: jetzt) / 60, "vom_hinweis": false, "nachgefragt": false]
            let felder: [String: Any] = [
                "format": Protokoll.format, "stand": 1000, "geschrieben": text(jetzt), "test_beginn": ab, "einrichtung": NSNull(),
                "eintraege": eintraege, "pumpe": pumpe, "fingertests": fingertests,
                "werte": [
                    wert("Basalrate", [["00:00", 0.8], ["06:00", 0.95]]), wert("Kohlenhydrate zu Insulin", [["00:00", 10]]),
                    wert("Korrekturfaktor", [["00:00", 45]]), wert("Korrekturbereich", [["00:00", 100, 110]]),
                    wert("Sicherheitsgrenze", [["00:00", 80]]), wert("Maximaler Bolus", [["00:00", 10]]),
                    wert("Maximale Basalrate", [["00:00", 3]]),
                ],
                "insulin": [["name": "Lyumjev", "ab": ab, "eingabe": ab, "nur": false] as [String: Any]],
                "pumpenuhr": [["abstand": abstand, "ab": ab, "eingabe": ab, "nur": false] as [String: Any]],
                "umstaende": [Any](), "notizen": notizen, "tage": [Any](),
                "zeitzonen": [["ab": ab, "zone": zone.identifier]],
                "merker": ["uhr_antwort": antwort, "aenderung_fehlt": NSNull()] as [String: Any],
                "gebucht": [Any](), "rest": ["folge": 0, "inhalt": NSNull()] as [String: Any],
            ]
            return try? JSONSerialization.data(withJSONObject: felder, options: [.sortedKeys])
        }
    }

    /// Legt es an die Stelle des jetzigen. Nur vor dem Anlegen des Kerns rufen. Was da war, bleibt umbenannt liegen.
    static func lege(_ protokoll: Data, in platte: any Platte) -> Bool {
        do throws(Plattenfehler) {
            if platte.lies(Stoerplatte.hauptdatei) != .fehlt {
                try platte.benenneUm(Stoerplatte.hauptdatei, in: "protokoll-vor-dem-pruefen-\(UUID().uuidString).json")
            }
            try platte.schreibe(protokoll, in: Stoerplatte.entwurf)
            try platte.ersetze(Stoerplatte.hauptdatei, durch: Stoerplatte.entwurf)
            return true
        } catch {
            return false
        }
    }
}
#endif
