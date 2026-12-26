import Foundation
import HealthKit
import Kern
import LoopKit

/// Schreibt die Soll-Liste des Kerns in Loops Speicher (Bauplan T13).
///
/// Anlegen, Aendern, Loeschen, Abbruch und anderes Insulin sind derselbe Vorgang: lesen, vergleichen, nur den Unterschied
/// schreiben, noch einmal lesen. Loop meldet nicht jeden Fehler beim Schreiben, darum gilt nur, was danach wirklich dasteht.
struct TestAbgleichLoop {
    enum Ergebnis: Equatable {
        case gleich
        /// Eine laufende Pause ist laenger geworden, sonst nichts.
        case nurPauseLaenger
        case geaendert
        /// Loops Speicher ist vielleicht halb fertig. Der naechste Abgleich holt es nach.
        case gescheitert(String)
    }

    let dosen: DoseStore
    let essen: CarbStore
    /// Muss dieselbe sein wie in Loops Speichern, sonst faende Loop beim Aendern das alte Essen nicht (CarbStore.swift:830).
    let herkunft: String

    init(dosen: DoseStore, essen: CarbStore, herkunft: String = HKSource.default().bundleIdentifier) {
        self.dosen = dosen
        self.essen = essen
        self.herkunft = herkunft
    }

    func fuehreAus(_ soll: Loopsoll, istVorbei: () -> Bool = { false }) async -> Ergebnis {
        do {
            let plan = try await vergleiche(soll)
            guard !plan.istLeer else {
                return .gleich
            }
            guard !istVorbei() else {
                return .gescheitert("Abgleich dauerte zu lange")
            }
            try await schreibe(plan)
            guard try await vergleiche(soll).istLeer else {
                return .gescheitert("Abgleich steht nicht in Loops Speicher")
            }
            return plan.nurPauseLaenger ? .nurPauseLaenger : .geaendert
        } catch {
            return .gescheitert("Abgleich: \(type(of: error))")
        }
    }

    private func vergleiche(_ soll: Loopsoll) async throws -> Abgleichplan {
        let ab = soll.ab.datum
        let istDosen = try await dosen.getDoses(start: ab).compactMap(Dosisbild.init)
        let istEssen = try await gespeichertesEssen(ab: ab).compactMap(Essensbild.init)
        return Abgleichplan(soll: soll, dosen: istDosen, essen: istEssen)
    }

    private func gespeichertesEssen(ab: Date) async throws -> [SyncCarbObject] {
        try await withCheckedThrowingContinuation { weiter in
            essen.getSyncCarbObjects(start: ab) { ergebnis in
                switch ergebnis {
                case .success(let gefunden):
                    weiter.resume(returning: gefunden)
                case .failure(let fehler):
                    weiter.resume(throwing: fehler)
                }
            }
        }
    }

    private func schreibe(_ plan: Abgleichplan) async throws {
        for kennung in plan.dosenWeg {
            try await loesche(kennung)
        }
        // Aendert, was es unter dieser Kennung schon gibt, auch Geloeschtes, und schreibt nicht in Apple Health.
        try await dosen.syncDoseEntries(plan.dosenHin.map(\.eintrag))
        let weg = plan.essenWeg.map { $0.objekt(herkunft, geloescht: true) }
        try await essen.syncCarbObjects(weg + plan.essenHin.map { $0.objekt(herkunft, geloescht: false) })
    }

    private func loesche(_ kennung: String) async throws {
        // Fuer das Loeschen zaehlt nur die Kennung.
        let dosis = DoseEntry(type: .bolus, startDate: Date(), value: 0, unit: .units, syncIdentifier: kennung)
        try await withCheckedThrowingContinuation { (weiter: CheckedContinuation<Void, Error>) in
            dosen.deleteDose(dosis) { fehler in
                if let fehler {
                    weiter.resume(throwing: fehler)
                } else {
                    weiter.resume()
                }
            }
        }
    }
}

// MARK: - Umrechnen

extension Dosisbild {
    /// `nil`: ohne Kennung, also sicher nicht von uns.
    init?(_ eintrag: DoseEntry) {
        guard let kennung = eintrag.syncIdentifier else {
            return nil
        }
        self.kennung = kennung
        switch eintrag.type {
        case .bolus: art = .bolus
        case .suspend: art = .pause
        case .tempBasal: art = .rate
        case .basal, .resume: art = .andere
        }
        beginn = eintrag.startDate
        ende = eintrag.endDate
        menge = eintrag.deliveredUnits ?? eintrag.programmedUnits
        rate = eintrag.type == .tempBasal ? eintrag.unitsPerHour : 0
        planrate = eintrag.scheduledBasalRate?.doubleValue(for: DoseEntry.unitsPerHour)
        insulin = eintrag.insulinType.flatMap(Insulinname.init)
        istVonHand = eintrag.manuallyEntered && eintrag.automatic == false && !eintrag.isMutable
    }

    var eintrag: DoseEntry {
        let istRate = art == .rate
        return DoseEntry(
            type: istRate ? .tempBasal : art == .pause ? .suspend : .bolus,
            startDate: beginn,
            endDate: ende,
            value: istRate ? rate : menge,
            unit: istRate ? .unitsPerHour : .units,
            // Selbst angeben. Loop rundete sonst auf Zwanzigstel (DoseEntry.swift:148-153).
            deliveredUnits: menge,
            syncIdentifier: kennung,
            scheduledBasalRate: planrate.map { HKQuantity(unit: DoseEntry.unitsPerHour, doubleValue: $0) },
            insulinType: insulin?.typ,
            automatic: false,
            manuallyEntered: true
        )
    }
}

extension Essensbild {
    init?(_ objekt: SyncCarbObject) {
        guard let kennung = objekt.syncIdentifier else {
            return nil
        }
        self.kennung = kennung
        zeit = objekt.startDate
        gramm = objekt.grams
        dauer = objekt.absorptionTime
    }

    fileprivate func objekt(_ herkunft: String, geloescht: Bool) -> SyncCarbObject {
        let jetzt = Date()
        return SyncCarbObject(
            absorptionTime: dauer,
            createdByCurrentApp: true,
            foodType: nil,
            grams: gramm,
            startDate: zeit,
            uuid: nil,
            provenanceIdentifier: herkunft,
            syncIdentifier: kennung,
            syncVersion: 1,
            userCreatedDate: zeit,
            userUpdatedDate: nil,
            userDeletedDate: geloescht ? jetzt : nil,
            operation: geloescht ? .delete : .create,
            addedDate: jetzt,
            supercededDate: nil
        )
    }
}

extension Insulinname {
    var typ: InsulinType {
        switch self {
        case .novoRapid: return .novolog
        case .humalog: return .humalog
        case .apidra: return .apidra
        case .fiasp: return .fiasp
        case .lyumjev: return .lyumjev
        }
    }

    init?(_ typ: InsulinType) {
        switch typ {
        case .novolog: self = .novoRapid
        case .humalog: self = .humalog
        case .apidra: self = .apidra
        case .fiasp: self = .fiasp
        case .lyumjev: self = .lyumjev
        case .afrezza: return nil
        }
    }
}
