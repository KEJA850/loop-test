import Foundation
import HealthKit
import Kern
import LoopKit

/// Holt Loops Vorschlag und das aktive Insulin und Essen (Bauplan T16). Gerechnet wird nur in Loop.
///
/// Vorher muss der Abgleich durch sein. Loops Zahl geht von hier nur an den Kern, nie in einen Bildschirm.
struct TestVorschlag {
    let rechner: LoopDataManager
    let dosen: DoseStore
    let essen: CarbStore
    let zucker: GlucoseStore
    let sensorVerbunden: @Sendable () -> Bool

    /// So oft faengt die Rechnung neu an, wenn mittendrin ein Zuckerwert ankommt.
    private static let versuche = 3

    /// Ohne Pumpe kaeme sonst nie ein Vorschlag, Loop hielte die Pumpendaten fuer veraltet (Bauplan T11).
    /// In der fertigen App darf es das nie geben, dort ist genau das ein Schutz.
    func stempleFrisch() {
        dosen.addPumpEvents([], lastReconciliation: Date()) { _ in }
    }

    // MARK: Vorschlag

    /// Was Loop in einem Zug gerechnet hat.
    private struct Rechnung {
        var jetzt: Date
        var quelle: Vorschlagsregeln.Quelle
        var sensor: GlucoseSampleValue?
        var ergebnis: Result<ManualBolusRecommendation, Abbruch>
        var maximalerBolus: Double?
        var gegenwirkung: [GlucoseEffectVelocity]
    }

    private struct Abbruch: Error {
        let hindernis: Vorschlagsregeln.Hindernis
    }

    func rechne(_ auftrag: Rechenauftrag, istVorbei: () -> Bool = { false }) async -> Rechenergebnis {
        for _ in 1...Self.versuche {
            guard !istVorbei() else {
                break
            }
            stempleFrisch()
            let davor = zucker.latestGlucose
            let rechnung = await rechneEinmal(auftrag)
            // Kam mittendrin ein neuer Wert, passt der Zucker vielleicht nicht zum Rest der Rechnung.
            guard Self.istDerselbe(davor, rechnung.sensor), Self.istDerselbe(davor, zucker.latestGlucose) else {
                continue
            }
            return await werteAus(rechnung)
        }
        return Vorschlagsregeln.grund(.anderes("neuer Zucker mitten in der Rechnung"), sensorVerbunden: true)
    }

    private func rechneEinmal(_ auftrag: Rechenauftrag) async -> Rechnung {
        await withCheckedContinuation { weiter in
            rechner.mitlaufStand(alles: true) { stand, fehler in
                let jetzt = Date()
                let sensor = zucker.latestGlucose
                let quelle = Vorschlagsregeln.quelle(sensor: sensor?.startDate, fingertest: auftrag.fingertest, jetzt: jetzt)
                weiter.resume(returning: Rechnung(
                    jetzt: jetzt,
                    quelle: quelle,
                    sensor: sensor,
                    ergebnis: Self.vorschlag(stand, fehler, quelle, auftrag.essen, jetzt),
                    maximalerBolus: rechner.settings.maximumBolus,
                    gegenwirkung: stand.insulinCounteractionEffects
                ))
            }
        }
    }

    /// Dieselben Aufrufe wie auf Loops Bolus-Bildschirm (BolusEntryViewModel.swift:712-734).
    private static func vorschlag(
        _ stand: LoopState, _ fehler: LoopError?, _ quelle: Vorschlagsregeln.Quelle, _ essen: Loopessen?, _ jetzt: Date
    ) -> Result<ManualBolusRecommendation, Abbruch> {
        if let hindernis = Vorschlagsregeln.stoert(fehler.map(\.hindernis), quelle) {
            return .failure(Abbruch(hindernis: hindernis))
        }
        do {
            let vorschlag: ManualBolusRecommendation?
            switch quelle {
            case .sensor:
                vorschlag = try stand.recommendBolus(
                    consideringPotentialCarbEntry: essen.map { NewCarbEntry($0, jetzt) },
                    replacingCarbEntry: nil,
                    considerPositiveVelocityAndRC: FeatureFlags.usePositiveMomentumAndRCForManualBoluses
                )
            case .fingertest(let test):
                vorschlag = try stand.recommendBolusForManualGlucose(
                    NewGlucoseSample(test),
                    consideringPotentialCarbEntry: essen.map { NewCarbEntry($0, jetzt) },
                    replacingCarbEntry: nil,
                    considerPositiveVelocityAndRC: FeatureFlags.usePositiveMomentumAndRCForManualBoluses
                )
            }
            // Ohne Fehler und ohne Zahl kommt Loop nur zurueck, wenn es einen Bolus fuer unterwegs haelt.
            return vorschlag.map { .success($0) } ?? .failure(Abbruch(hindernis: .anderes("kein Vorschlag")))
        } catch let fehler as LoopError {
            return .failure(Abbruch(hindernis: fehler.hindernis))
        } catch {
            return .failure(Abbruch(hindernis: .anderes("\(type(of: error))")))
        }
    }

    private func werteAus(_ rechnung: Rechnung) async -> Rechenergebnis {
        func keine(_ hindernis: Vorschlagsregeln.Hindernis) -> Rechenergebnis {
            Vorschlagsregeln.grund(hindernis, sensorVerbunden: sensorVerbunden())
        }
        let vorschlag: ManualBolusRecommendation
        switch rechnung.ergebnis {
        case .success(let gerechnet):
            vorschlag = gerechnet
        case .failure(let abbruch):
            return keine(abbruch.hindernis)
        }
        guard Vorschlagsregeln.istBrauchbar(vorschlag.amount, maximalerBolus: rechnung.maximalerBolus) else {
            return keine(.anderes("Vorschlag unbrauchbar"))
        }
        // Nie aus `LoopState`: Nach zwei Stunden ohne Sensorwert stuende dort ein altes aktives Insulin.
        guard let insulin = await aktivesInsulin(rechnung.jetzt), let essen = await aktivesEssen(rechnung.jetzt, rechnung.gegenwirkung) else {
            return keine(.anderes("aktives Insulin oder Essen fehlt"))
        }
        let zone = TimeZone.current
        guard let berechnet = Zeitpunkt(datum: rechnung.jetzt, zone: zone) else {
            return keine(.anderes("Uhrzeit"))
        }
        var zahl = Rechenergebnis.Zahl(
            ieGenau: vorschlag.amount,
            begrenzt: Vorschlagsregeln.istBegrenzt(vorschlag.amount, maximalerBolus: rechnung.maximalerBolus),
            nullGrund: vorschlag.nullGrund,
            berechnet: berechnet,
            zucker: 0,
            zuckerZeit: nil,
            insulinAktiv: insulin,
            essenAktiv: essen,
            fingertestId: nil
        )
        switch rechnung.quelle {
        case .fingertest(let test):
            zahl.zucker = test.wert
            zahl.fingertestId = test.id
        case .sensor:
            guard let sensor = rechnung.sensor, let zeit = Zeitpunkt(datum: sensor.startDate, zone: zone) else {
                return keine(.keinZucker)
            }
            zahl.zucker = sensor.quantity.inMgProDl
            zahl.zuckerZeit = zeit
        }
        return .zahl(zahl)
    }

    private static func istDerselbe(_ a: GlucoseSampleValue?, _ b: GlucoseSampleValue?) -> Bool {
        a?.startDate == b?.startDate && a?.quantity == b?.quantity && a?.syncIdentifier == b?.syncIdentifier
    }

    // MARK: „Wirkt noch“

    /// - Parameter alles: Wahr, wenn sich seit dem letzten Lesen etwas geaendert hat.
    func wirkung(alles: Bool) async -> Wirkung? {
        let gegenwirkung: [GlucoseEffectVelocity] = await withCheckedContinuation { weiter in
            rechner.mitlaufStand(alles: alles) { stand, _ in
                weiter.resume(returning: stand.insulinCounteractionEffects)
            }
        }
        let jetzt = Date()
        let von = jetzt.addingTimeInterval(-Wirkungskurve.rand)
        let bis = jetzt.addingTimeInterval(Wirkungskurve.dauer + Wirkungskurve.rand)
        guard let insulin = await aktivesInsulin(jetzt), let essen = await aktivesEssen(jetzt, gegenwirkung),
              let insulinreihe = await insulinreihe(von, bis), let essensreihe = await essensreihe(von, bis, gegenwirkung) else {
            return nil
        }
        return Wirkung(
            um: jetzt,
            insulin: insulin,
            essen: essen,
            insulinKurve: Wirkungskurve.insulin(insulinreihe, ab: jetzt),
            essenKurve: Wirkungskurve.essen(essensreihe, ab: jetzt)
        )
    }

    private func aktivesInsulin(_ jetzt: Date) async -> Double? {
        await withCheckedContinuation { weiter in
            dosen.insulinOnBoard(at: jetzt) { ergebnis in
                weiter.resume(returning: ergebnis.wert?.value)
            }
        }
    }

    private func aktivesEssen(_ jetzt: Date, _ gegenwirkung: [GlucoseEffectVelocity]) async -> Double? {
        await withCheckedContinuation { weiter in
            essen.carbsOnBoard(at: jetzt, effectVelocities: gegenwirkung) { ergebnis in
                weiter.resume(returning: ergebnis.wert?.value)
            }
        }
    }

    private func insulinreihe(_ von: Date, _ bis: Date) async -> [Wirkungskurve.Punkt]? {
        await withCheckedContinuation { weiter in
            dosen.getInsulinOnBoardValues(start: von, end: bis) { ergebnis in
                weiter.resume(returning: ergebnis.wert?.map { Wirkungskurve.Punkt(zeit: $0.startDate, wert: $0.value) })
            }
        }
    }

    private func essensreihe(_ von: Date, _ bis: Date, _ gegenwirkung: [GlucoseEffectVelocity]) async -> [Wirkungskurve.Punkt]? {
        await withCheckedContinuation { weiter in
            essen.getCarbsOnBoardValues(start: von, end: bis, effectVelocities: gegenwirkung) { ergebnis in
                weiter.resume(returning: ergebnis.wert?.map { Wirkungskurve.Punkt(zeit: $0.startDate, wert: $0.value) })
            }
        }
    }
}

// MARK: - Umrechnen

extension DoseStoreResult {
    fileprivate var wert: T? {
        guard case .success(let wert) = self else {
            return nil
        }
        return wert
    }
}

extension CarbStoreResult {
    fileprivate var wert: T? {
        guard case .success(let wert) = self else {
            return nil
        }
        return wert
    }
}

extension HKQuantity {
    /// Ganze mg/dL. Umgerechnet wird nie etwas, der Sensor misst schon so (Bauplan, Grundregel 12).
    var inMgProDl: Int {
        Int(doubleValue(for: .milligramsPerDeciliter).rounded())
    }
}

extension NewCarbEntry {
    fileprivate init(_ essen: Loopessen, _ jetzt: Date) {
        self.init(
            date: jetzt,
            quantity: HKQuantity(unit: .gram(), doubleValue: Double(essen.gramm)),
            startDate: essen.zeit.datum,
            foodType: nil,
            absorptionTime: essen.tempo.dauer
        )
    }
}

extension NewGlucoseSample {
    /// Dieselben Angaben wie auf Loops Bolus-Bildschirm (BolusEntryViewModel.swift:261-270), nur mit der echten Zeit des Tests.
    fileprivate init(_ test: Fingertest) {
        self.init(
            date: test.zeit.datum,
            quantity: HKQuantity(unit: .milligramsPerDeciliter, doubleValue: Double(test.wert)),
            condition: nil,
            trend: nil,
            trendRate: nil,
            isDisplayOnly: false,
            wasUserEntered: true,
            syncIdentifier: test.id.uuidString
        )
    }
}

extension ManualBolusRecommendation {
    /// Zaehlt nur bei 0 IE. Ohne Hinweis von Loop war die Menge einfach zu klein (DoseMath.swift:66-81).
    fileprivate var nullGrund: NullGrund? {
        switch notice {
        case .glucoseBelowSuspendThreshold: return .tief
        case .allGlucoseBelowTarget: return .unterBereich
        case .predictedGlucoseInRange: return .bereich
        case .currentGlucoseBelowTarget, .predictedGlucoseBelowTarget, nil: return .klein
        }
    }
}

extension LoopError {
    fileprivate var hindernis: Vorschlagsregeln.Hindernis {
        switch self {
        case .missingDataError(.glucose):
            return .keinZucker
        case .glucoseTooOld:
            return .zuckerZuAlt
        case .missingDataError(let was):
            return .anderes("\(issueId) \(was.rawValue)")
        case .configurationError(let was):
            return .anderes("\(issueId) \(was.rawValue)")
        case .connectionError, .invalidFutureGlucose, .pumpDataTooOld, .recommendationExpired, .pumpSuspended, .pumpManagerError:
            return .anderes(issueId)
        case .unknownError(let fehler):
            return .anderes("\(issueId) \(type(of: fehler))")
        }
    }
}
