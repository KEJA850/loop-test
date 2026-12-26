import Foundation

/// Abgleiche und Rechnungen bei Loop, immer nur eines zugleich und in der Reihenfolge, in der sie kamen (bruecke.md 5).
///
/// Wer etwas anstellt, bekommt immer genau eine Antwort, auch wenn Loop nie zurueckkommt: Nach `frist` gibt es `sonst`.
/// Was dann noch wartet, faengt gar nicht mehr an. Was schon laeuft, fragt zwischen zwei Schritten `istVorbei` und hoert auf.
final class Arbeitsreihe: @unchecked Sendable {
    /// Eine angestellte Arbeit.
    final class Lauf: @unchecked Sendable {
        private let schloss = NSLock()
        private var vorbei = false

        /// Wartet niemand mehr darauf? Dann nichts mehr schreiben.
        var istVorbei: Bool {
            schloss.withLock { vorbei }
        }

        /// Wahr nur beim ersten Mal.
        fileprivate func beende() -> Bool {
            schloss.withLock {
                defer { vorbei = true }
                return !vorbei
            }
        }
    }

    private struct Auftrag {
        let nummer: Int
        /// Falsch: Diese Arbeit laeuft auch dann noch, wenn niemand mehr auf sie wartet.
        let verfaellt: Bool
        let lauf: Lauf
        let arbeit: @Sendable () async -> Void
    }

    private let schlange = DispatchQueue(label: "Loop Test, Arbeit bei Loop", qos: .userInitiated)
    private var wartende: [Auftrag] = []
    private var laufend: Int?
    private var letzteNummer = 0
    /// Kommt eine Arbeit so lange nicht zurueck, macht die naechste ohne sie weiter.
    private let aufgabe: TimeInterval

    init(aufgabe: TimeInterval = 60) {
        self.aufgabe = aufgabe
    }

    func stelleAn<Ergebnis: Sendable>(
        frist: TimeInterval, sonst: Ergebnis, verfaellt: Bool = true, _ arbeit: @escaping @Sendable (Lauf) async -> Ergebnis,
        fertig: @escaping @Sendable (Ergebnis) -> Void
    ) {
        let lauf = Lauf()
        schlange.async {
            self.letzteNummer += 1
            self.wartende.append(Auftrag(nummer: self.letzteNummer, verfaellt: verfaellt, lauf: lauf) {
                let ergebnis = await arbeit(lauf)
                if lauf.beende() {
                    fertig(ergebnis)
                }
            })
            self.beginne()
        }
        schlange.asyncAfter(deadline: .now() + frist) {
            if lauf.beende() {
                fertig(sonst)
            }
        }
    }

    private func beginne() {
        guard laufend == nil else {
            return
        }
        while !wartende.isEmpty {
            let auftrag = wartende.removeFirst()
            if auftrag.verfaellt, auftrag.lauf.istVorbei {
                continue
            }
            laufend = auftrag.nummer
            Task(priority: .userInitiated) {
                await auftrag.arbeit()
                self.schlange.async { self.zurueck(auftrag.nummer) }
            }
            schlange.asyncAfter(deadline: .now() + aufgabe) { self.zurueck(auftrag.nummer) }
            return
        }
    }

    private func zurueck(_ nummer: Int) {
        guard laufend == nummer else {
            return
        }
        laufend = nil
        beginne()
    }
}
