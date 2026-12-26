import Foundation
import HealthKit
import Kern
import LoopCore
import LoopKit

/// Loop, so wie der Kern ihn sieht: Werte setzen, abgleichen, rechnen (Vertrag bruecke.md 5, Bauplan T12, T13, T15, T16).
///
/// Alles laeuft in einer Reihe, immer nur eines zugleich. Der Kern bekommt auf jedes `gleicheAb` und `rechne` genau eine Antwort.
final class Loopspeicher: Loopanschluss, @unchecked Sendable {
    /// Laenger rechnet Loop nie (bruecke.md 5).
    static let rechenfrist: TimeInterval = 10
    /// Der Kern zeigt die Zahl schon nach 5 Sekunden ohne ihn. Hier geht es nur darum, dass die Reihe nicht stehen bleibt.
    static let abgleichfrist: TimeInterval = 20

    private let rechner: LoopDataManager
    private let abgleich: TestAbgleichLoop
    private let vorschlag: TestVorschlag
    private let melde: @Sendable (String) -> Void
    private let reihe = Arbeitsreihe()
    private let schloss = NSLock()

    // Alles hier unten nur mit `schloss`.
    /// Wie oft der Kern Werte geschickt hat, und welche davon Loop hat. Rechnen darf Loop nur mit den neuesten.
    private var geschickt = 0
    private var gesetzt = 0
    /// In Loops Speicher oder an den Werten hat sich etwas geaendert, und Loop hat noch nicht neu gerechnet.
    private var mussNeuRechnen = true
    /// Seit dem App-Start ist mindestens ein Abgleich ganz durch.
    private var istAbgeglichen = false
    private var letzteMeldung = ""

    init(
        rechner: LoopDataManager, dosen: DoseStore, essen: CarbStore, zucker: GlucoseStore, herkunft: String = HKSource.default().bundleIdentifier,
        sensorVerbunden: @escaping @Sendable () -> Bool, melde: @escaping @Sendable (String) -> Void
    ) {
        self.rechner = rechner
        self.melde = melde
        abgleich = TestAbgleichLoop(dosen: dosen, essen: essen, herkunft: herkunft)
        vorschlag = TestVorschlag(rechner: rechner, dosen: dosen, essen: essen, zucker: zucker, sensorVerbunden: sensorVerbunden)
    }

    /// Vorher duerfen keine Durchgaenge laufen: Loop rechnete sonst mit alten Dosen, alten Werten und dem falschen Insulin.
    var istBereit: Bool {
        schloss.withLock { istAbgeglichen && gesetzt > 0 && gesetzt == geschickt }
    }

    // MARK: Loopanschluss

    func setze(_ werte: Loopwerte) {
        let nummer = schloss.withLock {
            geschickt += 1
            return geschickt
        }
        // Verfaellt nie: Ohne die neuen Werte waere jede Zahl danach falsch.
        reihe.stelleAn(frist: Self.abgleichfrist, sonst: (), verfaellt: false) { [weak self] _ in
            await self?.uebernimm(werte, nummer)
        } fertig: { _ in }
    }

    func gleicheAb(_ soll: Loopsoll, fertig: @escaping @Sendable (Wirkung?) -> Void) {
        reihe.stelleAn(frist: Self.abgleichfrist, sonst: nil) { [weak self] lauf in
            guard let self, await self.schreibe(soll, lauf), self.hatNeuesteWerte else {
                return nil
            }
            return await self.liesWirkung()
        } fertig: { fertig($0) }
    }

    func rechne(_ auftrag: Rechenauftrag, fertig: @escaping @Sendable (Rechenergebnis) -> Void) {
        reihe.stelleAn(frist: Self.rechenfrist, sonst: .keine(grund: .unklar, fehler: "zu lange gerechnet")) { [weak self] lauf in
            guard let self else {
                return .keine(grund: .unklar, fehler: "App endet")
            }
            guard self.hatNeuesteWerte else {
                return .keine(grund: .unklar, fehler: "Werte fehlen in Loop")
            }
            guard await self.schreibe(auftrag.soll, lauf) else {
                return .keine(grund: .unklar, fehler: "Abgleich gescheitert")
            }
            return await self.vorschlag.rechne(auftrag, istVorbei: { lauf.istVorbei })
        } fertig: { fertig($0) }
    }

    // MARK: Vor jedem Durchgang

    /// Gleich danach darf Loop rechnen (T11). Der Abgleich ist da schon durch.
    func bereiteDurchgangVor() {
        vorschlag.stempleFrisch()
        rechner.mitlaufVergiss(alles: schloss.withLock { mussNeuRechnen })
    }

    // MARK: Einzelne Schritte

    private var hatNeuesteWerte: Bool {
        schloss.withLock { gesetzt > 0 && gesetzt == geschickt }
    }

    /// Alle Werte in einem Zug, auf dem Hauptfaden wie bei Loop selbst.
    @MainActor
    private func uebernimm(_ werte: Loopwerte, _ nummer: Int) {
        guard let plaene = Loopplaene(werte) else {
            sage("Werte passen nicht, Loop bekommt keine")
            return
        }
        // Zuerst die Sorte: Ohne sie rechnet Loop wie mit NovoRapid, und nach jedem App-Start ist sie weg.
        rechner.pumpInsulinType = plaene.insulin.typ
        rechner.mutateSettings { $0.uebernimm(plaene) }
        var soll = rechner.settings
        soll.uebernimm(plaene)
        guard soll == rechner.settings else {
            sage("Loop hat die Werte nicht uebernommen")
            return
        }
        schloss.withLock {
            gesetzt = max(gesetzt, nummer)
            mussNeuRechnen = true
        }
    }

    private func schreibe(_ soll: Loopsoll, _ lauf: Arbeitsreihe.Lauf) async -> Bool {
        let ergebnis = await abgleich.fuehreAus(soll, istVorbei: { lauf.istVorbei })
        // Loop entscheidet selbst, ob der Rest einer laufenden Rate zaehlt. Bei einer Pause oder ohne Umstellung leer (T14).
        rechner.basalDeliveryState = soll.laufendeRate.map { .tempBasal(DoseEntry($0)) }
        switch ergebnis {
        case .gleich, .nurPauseLaenger:
            schloss.withLock { istAbgeglichen = true }
            return true
        case .geaendert:
            schloss.withLock {
                istAbgeglichen = true
                mussNeuRechnen = true
            }
            return true
        case .gescheitert(let warum):
            schloss.withLock { mussNeuRechnen = true }
            sage(warum)
            return false
        }
    }

    private func liesWirkung() async -> Wirkung? {
        let alles = schloss.withLock { mussNeuRechnen }
        let wirkung = await vorschlag.wirkung(alles: alles)
        if alles, wirkung != nil {
            schloss.withLock { mussNeuRechnen = false }
        }
        return wirkung
    }

    /// Ins Startprotokoll, jede Meldung nur einmal hintereinander. Nie mit Werten darin.
    private func sage(_ zeile: String) {
        let istNeu = schloss.withLock {
            defer { letzteMeldung = zeile }
            return letzteMeldung != zeile
        }
        if istNeu {
            melde(zeile)
        }
    }
}

// MARK: - Umrechnen

extension LoopSettings {
    /// Nur was wir setzen. Alles andere bleibt, wie Loop es hat.
    fileprivate mutating func uebernimm(_ plaene: Loopplaene) {
        func eintraege(_ zeilen: [Loopplaene.Zeile]) -> [RepeatingScheduleValue<Double>] {
            zeilen.map { RepeatingScheduleValue(startTime: $0.ab, value: $0.wert) }
        }
        let bereiche = plaene.korrekturbereich.map {
            RepeatingScheduleValue(startTime: $0.ab, value: DoubleRange(minValue: $0.von, maxValue: $0.bis))
        }
        basalRateSchedule = BasalRateSchedule(dailyItems: eintraege(plaene.basalrate), timeZone: plaene.zone)
        carbRatioSchedule = CarbRatioSchedule(unit: .gram(), dailyItems: eintraege(plaene.kohlenhydrate), timeZone: plaene.zone)
        insulinSensitivitySchedule = InsulinSensitivitySchedule(
            unit: .milligramsPerDeciliter, dailyItems: eintraege(plaene.korrekturfaktor), timeZone: plaene.zone
        )
        glucoseTargetRangeSchedule = GlucoseRangeSchedule(unit: .milligramsPerDeciliter, dailyItems: bereiche, timeZone: plaene.zone)
        suspendThreshold = GlucoseThreshold(unit: .milligramsPerDeciliter, value: plaene.sicherheitsgrenze)
        maximumBolus = plaene.maximalerBolus
        maximumBasalRatePerHour = plaene.maximaleBasalrate
    }
}

extension DoseEntry {
    /// `automatic` ausdruecklich auf falsch: Leer zaehlt bei Loop als wahr, und dann wollte es sie abbrechen.
    fileprivate init(_ laufende: LaufendeRate) {
        self.init(
            type: .tempBasal,
            startDate: laufende.beginn.datum,
            endDate: laufende.ende.datum,
            value: laufende.rate,
            unit: .unitsPerHour,
            automatic: false,
            manuallyEntered: true
        )
    }
}
