import Foundation
import Kern
import Testing
@testable import Huelle

/// Alles durcheinander: sperren, wegwerfen, haengen, langsame Uebergaben, langsamer Kern, Ereignisse. Danach Ruhe.
/// Was immer gelten muss, wird nach jedem Schritt nachgesehen.
@MainActor
struct ZufallTests {
    static let laeufe = Int(ProcessInfo.processInfo.environment["LAEUFE"] ?? "") ?? 3000

    @Test func stoerungenAnJederStelle() {
        for start in 0..<Self.laeufe {
            var wuerfel = Wuerfel(UInt64(start))
            guard lauf(start, &wuerfel) else {
                Issue.record("Startzahl \(start)")
                return
            }
        }
    }

    private func lauf(_ start: Int, _ wuerfel: inout Wuerfel) -> Bool {
        let w = Spielwelt(zuckerBereit: wuerfel.zahl(0...1) == 0)
        w.kern.antwortetGleich = false
        w.lauf.starte(wuerfel.zahl(0...3) == 0 ? .hinten : .vorne)
        var geschickt = 0
        var stimmt = true
        func pruefe(_ was: Bool, _ satz: String, _ schritt: Int) {
            if !was, stimmt {
                stimmt = false
                Issue.record("\(satz), Schritt \(schritt)")
            }
        }
        for schritt in 0..<60 {
            tue(&wuerfel, w, &geschickt)
            pruefe(w.gebaut.allSatisfy { $0.lage == .vorne }, "Seite nicht ganz vorne gebaut", schritt)
            pruefe(w.uebergeben.allSatisfy { $0.lage != .hinten }, "Stand im Hintergrund geschickt", schritt)
            let nummern = w.uebergeben.map(\.laufend)
            pruefe(zip(nummern, nummern.dropFirst()).allSatisfy { $0 < $1 }, "Reihenfolge der Staende", schritt)
            pruefe(w.zeitbitte.offene.count <= 1, "mehr als eine Bitte um Zeit", schritt)
            pruefe(Set(w.zeitbitte.beendet).count == w.zeitbitte.beendet.count, "Zeit zweimal beendet", schritt)
        }
        // Ab hier geht alles wieder. Dann steht in absehbarer Zeit etwas da, und nichts ist liegen geblieben.
        w.fehler = []
        w.uebergabeDauer = 0
        w.uebergabeErgebnis = .angekommen
        w.kern.antwortetGleich = true
        w.kern.beschaeftigt = false
        w.kern.arbeite()
        w.istVerdeckt = false
        w.entsperre()
        w.uhr.vor(130)
        if w.lauf.zustand == .notseite {
            w.lauf.versucheNochmal()
            w.uhr.vor(2)
        }
        pruefe(w.lauf.zustand == .steht, "am Ende steht nichts da: \(w.lauf.zustand)", 99)
        pruefe(w.kern.ereignisse.count == geschickt, "Ereignis verloren oder doppelt", 99)
        pruefe(w.zeitbitte.offene.isEmpty, "Bitte um Zeit nie beendet", 99)
        pruefe(w.zeitbitte.beendet.count == w.zeitbitte.gebeten, "Bitten und Enden passen nicht", 99)
        pruefe(w.seite?.laufend == w.kern.laufend, "Die Seite hat nicht den letzten Stand", 99)
        return stimmt
    }

    private func tue(_ wuerfel: inout Wuerfel, _ w: Spielwelt, _ geschickt: inout Int) {
        switch wuerfel.zahl(0...19) {
        case 0...3:
            w.uhr.vor(Double(wuerfel.zahl(1...80)) / 10)
        case 4...6:
            w.kern.arbeite()
        case 7:
            w.sperre(Double(wuerfel.zahl(0...400)) / 10)
        case 8:
            w.lauf.kommtNachVorne()
        case 9, 10:
            w.entsperre()
        case 11:
            w.lauf.wirdInaktiv()
        case 12:
            w.lauf.istAbgestuerzt(w.gebaut.last?.nummer ?? 0)
        case 13:
            let alle: [Spielseite.Fehler] = [
                .schicktKeinLaden, .zeichnetNichts, .kannDenStandNichtNehmen, .kannNichtZeichnen, .stuerztAmStandAb, .haengt,
            ]
            w.fehler.append(alle[wuerfel.zahl(0...alle.count - 1)])
        case 14:
            w.seite?.fehler = .haengt
        case 15:
            w.lauf.nimm(.sensorNichtGefunden(erst: false))
            geschickt += 1
        case 16:
            w.uebergabeDauer = [nil, 0, 0.4, 3][wuerfel.zahl(0...3)]
        case 17:
            w.seite?.schicke(["einstellungen_oeffnen", "teilen", "eintrag_anlegen", "sichern"][wuerfel.zahl(0...3)])
        case 18:
            w.kern.schicke("zucker")
        default:
            w.istVerdeckt = wuerfel.zahl(0...1) == 0
        }
    }
}
