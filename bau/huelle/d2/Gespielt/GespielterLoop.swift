import Foundation
import Kern
#if canImport(Huelle)
@testable import Huelle
#endif

/// Statt Loop, nur fuer Lauf D2. Rechnet nichts Richtiges: Die Zahl haengt nur an den Gramm.
///
/// Er sieht nach, ob die Dosis wirklich schon auf der Platte steht, wenn er rechnen soll. Das ist die wichtigste Regel
/// von allen (bruecke.md 1 Nr. 7).
final class GespielterLoop: Loopanschluss, @unchecked Sendable {
    private let schlange = DispatchQueue(label: "GespielterLoop")
    private let platte: any Platte
    private let melde: @Sendable (String) -> Void
    /// Sekunden je Rechnung und je Abgleich.
    private let rechnet: Double
    private let gleicht: Double
    private let schloss = NSLock()
    private var werteGesetzt = 0
    private var gerechnet: [UUID] = []
    private var zuFrueh: [UUID] = []

    init(platte: any Platte, rechnet: Double = 1.0, gleicht: Double = 0.2, melde: @escaping @Sendable (String) -> Void) {
        self.platte = platte
        self.rechnet = rechnet
        self.gleicht = gleicht
        self.melde = melde
    }

    /// Fuer diese Eintraege sollte er rechnen, bevor sie auf der Platte standen. Muss immer leer bleiben.
    var vorDerDosis: [UUID] {
        schloss.lock()
        defer { schloss.unlock() }
        return zuFrueh
    }

    var rechnungen: Int {
        schloss.lock()
        defer { schloss.unlock() }
        return gerechnet.count
    }

    func setze(_ werte: Loopwerte) {
        schloss.lock()
        werteGesetzt += 1
        schloss.unlock()
        melde("Loop bekommt \(werte.werte.count) Werte")
    }

    func gleicheAb(_ soll: Loopsoll, fertig: @escaping @Sendable (Wirkung?) -> Void) {
        // Krumm wie bei Loop. Gerundet wird im Kern.
        let insulin = soll.dosen.reduce(0) { $0 + $1.menge } / 4.13
        let essen = Double(soll.essen.reduce(0) { $0 + $1.gramm }) / 4.13
        schlange.asyncAfter(deadline: .now() + gleicht) {
            fertig(
                Wirkung(
                    um: Date(), insulin: min(insulin, 20), essen: min(essen, 200),
                    insulinKurve: (0..<25).map { min(insulin, 20) * Double(24 - $0) / 24 },
                    essenKurve: (0..<25).map { min(essen, 200) * Double(24 - $0) / 24 }
                ))
        }
    }

    func rechne(_ auftrag: Rechenauftrag, fertig: @escaping @Sendable (Rechenergebnis) -> Void) {
        let stehtDa: Bool
        if case .inhalt(let daten) = platte.lies("protokoll.json") {
            stehtDa = String(decoding: daten, as: UTF8.self).contains(auftrag.id.uuidString)
        } else {
            stehtDa = false
        }
        schloss.lock()
        gerechnet.append(auftrag.id)
        if !stehtDa {
            zuFrueh.append(auftrag.id)
        }
        schloss.unlock()
        if !stehtDa {
            melde("FEHLER: Loop sollte vor der Dosis rechnen")
        }
        let gramm = auftrag.essen?.gramm ?? 0
        schlange.asyncAfter(deadline: .now() + rechnet) {
            guard let jetzt = Zeitpunkt(datum: Date(), zone: .current), let davor = Zeitpunkt(datum: Date() - 120, zone: .current) else {
                fertig(.keine(grund: .unklar, fehler: "keine Zeit"))
                return
            }
            fertig(
                .zahl(
                    .init(
                        ieGenau: Double(gramm) / 10 + 0.4321, begrenzt: false, nullGrund: nil, berechnet: jetzt, zucker: 122,
                        zuckerZeit: davor, insulinAktiv: 0.8, essenAktiv: 0, fingertestId: nil)))
        }
    }
}
