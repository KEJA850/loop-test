import Foundation

/// Womit iOS um Zeit gebeten wird. In der App ist es `UIApplication`.
@MainActor
protocol Zeitbitte: AnyObject {
    /// `nil`: iOS gibt gerade keine. `ablauf` ruft iOS, kurz bevor die Zeit um ist. Danach muss sie beendet sein,
    /// sonst beendet iOS die App.
    func bitte(ablauf: @escaping @MainActor () -> Void) -> Int?
    func beende(_ kennung: Int)
}

/// Haelt die App wach, bis alles gebucht, gerechnet und abgeglichen ist (bruecke.md 7.1).
///
/// Gebeten wird schon beim Annehmen eines Auftrags, nicht erst beim Verlassen der App. Fuer alles zusammen laeuft nie mehr
/// als eine Bitte. Jede wird genau einmal beendet, auch wenn iOS die Zeit abbricht.
@MainActor
final class Hintergrundzeit {
    struct Halt: Hashable {
        fileprivate let nummer: Int
    }

    private let zeitbitte: any Zeitbitte
    private let melde: @MainActor (String) -> Void
    private var offene: Set<Halt> = []
    private var laufende: Int?
    private var naechste = 0
    /// Unterscheidet eine alte Bitte von der jetzigen. Der Ablauf-Aufruf der alten beendet sonst die neue.
    private var runde = 0
    private var schonAbgelaufen = false

    init(_ zeitbitte: any Zeitbitte, melde: @escaping @MainActor (String) -> Void) {
        self.zeitbitte = zeitbitte
        self.melde = melde
    }

    var haelt: Bool {
        !offene.isEmpty
    }

    func halte() -> Halt {
        naechste += 1
        let halt = Halt(nummer: naechste)
        offene.insert(halt)
        if laufende == nil {
            bitte()
        }
        return halt
    }

    private func bitte() {
        runde += 1
        let diese = runde
        schonAbgelaufen = false
        laufende = zeitbitte.bitte { [weak self] in
            self?.laeuftAb(diese)
        }
        // iOS darf den Ablauf melden, bevor es die Kennung hergibt.
        if schonAbgelaufen {
            beende()
        }
    }

    /// Zweimal schadet nicht.
    func lasse(_ halt: Halt) {
        offene.remove(halt)
        if offene.isEmpty {
            beende()
        }
    }

    private func laeuftAb(_ diese: Int) {
        guard diese == runde, !schonAbgelaufen else {
            return
        }
        schonAbgelaufen = true
        guard laufende != nil else {
            return
        }
        melde("Zeit im Hintergrund abgelaufen, \(offene.count) offen")
        beende()
    }

    private func beende() {
        guard let kennung = laufende else {
            return
        }
        laufende = nil
        zeitbitte.beende(kennung)
    }
}
