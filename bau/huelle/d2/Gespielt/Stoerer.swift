import Foundation
#if canImport(Huelle)
@testable import Huelle
#endif
import Kern

/// Macht der Seite das Leben schwer, waehrend jemand tippt: abwechselnd neuer Zucker und eine verspaetete Antwort, um die sie nie gebeten hat.
/// Den Minutenwechsel macht `stoere:` in Drehbuch.js.
@MainActor
final class Stoerer {
    private let huelle: Apphuelle
    private let gibZucker: @MainActor (Int) -> Void
    private var schritt = 0

    init(_ huelle: Apphuelle, gibZucker: @escaping @MainActor (Int) -> Void) {
        self.huelle = huelle
        self.gibZucker = gibZucker
    }

    func beginne() {
        #if PRUEFBAU
        // Was danach kommt, wartet mit und faellt dann auf einmal herein.
        huelle.pruefschalter.verzoegerung = 1
        #endif
        weiter()
    }

    private func weiter() {
        schritt += 1
        if schritt.isMultiple(of: 2) {
            gibZucker(100 + schritt % 60)
        } else if let jetzt = Zeitpunkt(datum: Date(), zone: .current)?.text {
            huelle.lauf.schickeSelbst(
                #"{"bruecke":1,"auftrag":"stand_holen","nummer":"\#(UUID().uuidString)","jetzt":"\#(jetzt)","inhalt":{"warum":"alt"}}"#)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            MainActor.assumeIsolated {
                self?.weiter()
            }
        }
    }
}
