import Foundation
import HealthKit
@testable import Kern
import LoopCore
@testable import Loop
import LoopKit
import XCTest

/// Loop mit echten Speichern, echter Rechnung und unserem Anschluss, ohne Pumpe, ohne Sensor und ohne Apple Health.
/// Das Protokoll baut der Test, daraus macht der Kern seine Soll-Liste, genau wie in der App.
final class Probewelt: @unchecked Sendable {
    let cache: PersistenceController
    let dosen: DoseStore
    let essen: CarbStore
    let zucker: GlucoseStore
    let rechner: LoopDataManager
    let speicher: Loopspeicher
    let meldungen = Merkliste()
    var protokoll: Protokoll

    /// Dieselben Angaben wie in DeviceDataManager.swift:249-342, nur ohne Apple Health.
    init(_ protokoll: Protokoll, cache: PersistenceController? = nil, aufzeichnung: any DosingDecisionStoreProtocol = MockDosingDecisionStore()) {
        self.protokoll = protokoll
        let cache = cache ?? Self.neueDatenbank()
        self.cache = cache
        let woche = TimeInterval(7 * 24 * 3600), herkunft = "com.test.probe", verlauf = TemporaryScheduleOverrideHistory()
        essen = CarbStore(
            cacheStore: cache, cacheLength: woche, defaultAbsorptionTimes: LoopCoreConstants.defaultCarbAbsorptionTimes, overrideHistory: verlauf,
            carbAbsorptionModel: FeatureFlags.nonlinearCarbModelEnabled ? .nonlinear : .linear, provenanceIdentifier: herkunft
        )
        dosen = DoseStore(
            cacheStore: cache, cacheLength: woche, insulinModelProvider: PresetInsulinModelProvider(defaultRapidActingModel: nil),
            longestEffectDuration: ExponentialInsulinModelPreset.rapidActingAdult.effectDuration, basalProfile: nil, insulinSensitivitySchedule: nil,
            overrideHistory: verlauf, provenanceIdentifier: herkunft
        )
        zucker = GlucoseStore(cacheStore: cache, cacheLength: woche, provenanceIdentifier: herkunft)
        rechner = LoopDataManager(
            lastLoopCompleted: nil, basalDeliveryState: nil, settings: LoopSettings(), overrideHistory: verlauf,
            analyticsServicesManager: AnalyticsServicesManager(), localCacheDuration: woche, doseStore: dosen, glucoseStore: zucker, carbStore: essen,
            dosingDecisionStore: aufzeichnung, latestStoredSettingsProvider: MockLatestStoredSettingsProvider(), pumpInsulinType: nil,
            automaticDosingStatus: AutomaticDosingStatus(automaticDosingEnabled: false, isAutomaticDosingAllowed: false), trustedTimeOffset: { 0 }
        )
        let liste = meldungen
        speicher = Loopspeicher(
            rechner: rechner, dosen: dosen, essen: essen, zucker: zucker, herkunft: herkunft, sensorVerbunden: { true }, melde: { liste.merke($0) }
        )
    }

    /// Dieselbe Datenbank, sonst alles neu: wie nach einem App-Neustart.
    func neuGestartet() -> Probewelt {
        Probewelt(protokoll, cache: cache)
    }

    static func neueDatenbank() -> PersistenceController {
        PersistenceController(directoryURL: FileManager.default.temporaryDirectory.appendingPathComponent("probe-\(UUID().uuidString)", isDirectory: true))
    }

    // MARK: Was der Kern tut

    var jetzt: Zeitpunkt {
        zeitpunkt(Date())
    }

    func setzeWerte(file: StaticString = #filePath, line: UInt = #line) throws {
        speicher.setze(try XCTUnwrap(protokoll.loopwerte(jetzt: jetzt), "Werte unvollstaendig", file: file, line: line))
    }

    @discardableResult
    func gleicheAb(ohne rechnungen: Set<UUID> = []) async -> Wirkung? {
        await withCheckedContinuation { weiter in
            speicher.gleicheAb(protokoll.loopsoll(jetzt: jetzt, ohne: rechnungen)) { weiter.resume(returning: $0) }
        }
    }

    func rechne(_ id: UUID) async -> Rechenergebnis {
        let auftrag = protokoll.rechenauftrag(id, nummer: 1, soll: protokoll.loopsoll(jetzt: jetzt, ohne: [id]), jetzt: jetzt)
        return await withCheckedContinuation { weiter in
            speicher.rechne(auftrag) { weiter.resume(returning: $0) }
        }
    }

    func zahl(_ id: UUID, file: StaticString = #filePath, line: UInt = #line) async throws -> Rechenergebnis.Zahl {
        let ergebnis = await rechne(id)
        return try XCTUnwrap(ergebnis.zahl, "\(ergebnis) \(meldungen.alle)", file: file, line: line)
    }

    func wirkung(file: StaticString = #filePath, line: UInt = #line) async throws -> Wirkung {
        let gelesen = await gleicheAb()
        return try XCTUnwrap(gelesen, "\(meldungen.alle)", file: file, line: line)
    }

    /// Bis alles erledigt ist, was jetzt schon auf Loops Rechenfaden wartet. Danach steht fest, ob er gerechnet hat.
    func bisLoopRuht() async {
        await withCheckedContinuation { weiter in
            rechner.mitlaufStand(alles: false) { _, _ in weiter.resume() }
        }
    }

    /// Ein ganzer Durchgang von Loop, bis zu seiner Meldung am Ende.
    func durchgang() async {
        speicher.bereiteDurchgangVor()
        await withCheckedContinuation { weiter in
            let einmal = Einmal()
            einmal.beobachter = NotificationCenter.default.addObserver(forName: .LoopDataUpdated, object: rechner, queue: nil) { meldung in
                guard meldung.userInfo?[LoopDataManager.LoopUpdateContextKey] as? Int == LoopDataManager.LoopUpdateContext.loopFinished.rawValue else {
                    return
                }
                einmal.beobachter.map(NotificationCenter.default.removeObserver)
                weiter.resume()
            }
            rechner.loop()
        }
    }

    /// Wie lange Loop an einem Durchgang rechnet, von „Loop running“ bis zum Ergebnis.
    ///
    /// Nicht laenger, denn danach hoeren in der laufenden App auch Loops eigene Mitteilungen mit (AlertManager.swift:91-97).
    /// Am Mac dauerten allein die bis zu 14 Sekunden, das sagt nichts ueber uns.
    func rechenzeit() async -> TimeInterval {
        let einmal = Einmal()
        einmal.beobachter = NotificationCenter.default.addObserver(forName: .LoopRunning, object: rechner, queue: nil) { _ in
            einmal.beginn = Date()
        }
        await durchgang()
        einmal.beobachter.map(NotificationCenter.default.removeObserver)
        guard let beginn = einmal.beginn, let ende = rechner.lastLoopCompleted, ende >= beginn else {
            return .infinity
        }
        return ende.timeIntervalSince(beginn)
    }

    private final class Einmal: @unchecked Sendable {
        var beobachter: (any NSObjectProtocol)?
        var beginn: Date?
    }

    // MARK: Zucker

    func gib(_ werte: [(zeit: Date, wert: Double)], kalibriert: Set<Int> = []) async throws {
        let neue = werte.enumerated().map { nummer, wert in
            NewGlucoseSample(
                date: wert.zeit, quantity: HKQuantity(unit: .milligramsPerDeciliter, doubleValue: wert.wert), condition: nil, trend: nil, trendRate: nil,
                isDisplayOnly: kalibriert.contains(nummer), wasUserEntered: false, syncIdentifier: UUID().uuidString
            )
        }
        let rechner = rechner
        _ = try await withCheckedThrowingContinuation { (weiter: CheckedContinuation<Int, Error>) in
            rechner.addGlucoseSamples(neue) { weiter.resume(with: $0.map(\.count)) }
        }
    }

    // MARK: Nachsehen

    func gespeicherteDosen() async throws -> [DoseEntry] {
        try await dosen.getDoses(start: Date().addingTimeInterval(-48 * 3600))
    }

    func gespeichertesEssen() async throws -> [StoredCarbEntry] {
        try await essen.getCarbEntries(start: Date().addingTimeInterval(-48 * 3600))
    }
}

/// Wartet, bis es so weit ist, und hoert dann sofort auf. Die Minute bedeutet nichts: Die Macs bei GitHub haengen manchmal
/// sekundenlang, und nur wer nie fertig wird, soll rot werden.
func warte(bis fertig: () -> Bool) async -> Bool {
    let ende = Date().addingTimeInterval(60)
    while Date() < ende {
        if fertig() {
            return true
        }
        try? await Task.sleep(nanoseconds: 5_000_000)
    }
    return fertig()
}

/// Was der Anschluss ins Startprotokoll schreibt.
final class Merkliste: @unchecked Sendable {
    private let schloss = NSLock()
    private var zeilen: [String] = []

    func merke(_ zeile: String) {
        schloss.withLock { zeilen.append(zeile) }
    }

    var alle: [String] {
        schloss.withLock { zeilen }
    }
}

// MARK: - Protokoll bauen

let probezone = TimeZone(secondsFromGMT: 3600)!

func zeitpunkt(_ datum: Date) -> Zeitpunkt {
    Zeitpunkt(datum: datum, zone: probezone)!
}

/// Minuten vor jetzt, auf den Zeitpunkt des Tests bezogen.
func vor(_ minuten: Double, _ jetzt: Date) -> Zeitpunkt {
    zeitpunkt(jetzt.addingTimeInterval(-minuten * 60))
}

struct Probewerte {
    var basalrate: [Wertzeile] = [Wertzeile(ab: "00:00", zahlen: [0.8])]
    var kohlenhydrate: [Wertzeile] = [Wertzeile(ab: "00:00", zahlen: [10])]
    var korrekturfaktor: [Wertzeile] = [Wertzeile(ab: "00:00", zahlen: [45])]
    var korrekturbereich: [Wertzeile] = [Wertzeile(ab: "00:00", zahlen: [100, 110])]
    var sicherheitsgrenze = 75.0
    var maximalerBolus = 10.0
    var maximaleBasalrate = 2.0
    var insulin = Insulinname.lyumjev
    var pumpenuhr = 60
}

extension Protokoll {
    static func probe(_ w: Probewerte = Probewerte(), jetzt: Date) -> Protokoll {
        let beginn = zeitpunkt(jetzt.addingTimeInterval(-3 * 24 * 3600))
        var p = Protokoll.leer(jetzt: beginn, zeitzonen: Zeitzonenliste().ergaenzt(zone: probezone, jetzt: beginn.datum)!)
        p.testBeginn = beginn
        p.einrichtung = nil
        let einzeln = { (zahl: Double) in [Wertzeile(ab: "00:00", zahlen: [zahl])] }
        let alle: [(Wertname, [Wertzeile])] = [
            (.basalrate, w.basalrate), (.kohlenhydrate, w.kohlenhydrate), (.korrekturfaktor, w.korrekturfaktor), (.korrekturbereich, w.korrekturbereich),
            (.sicherheitsgrenze, einzeln(w.sicherheitsgrenze)), (.maximalerBolus, einzeln(w.maximalerBolus)), (.maximaleBasalrate, einzeln(w.maximaleBasalrate)),
        ]
        p.werte = alle.map { Wertstand(name: $0.0, ab: beginn, eingabe: beginn, zeilen: $0.1, nur: false) }
        p.insulin = [Insulinstand(name: w.insulin, ab: beginn, eingabe: beginn, nur: false)]
        p.pumpenuhr = [Pumpenuhrstand(abstand: w.pumpenuhr, ab: beginn, eingabe: beginn, nur: false)]
        return p
    }

    @discardableResult
    mutating func trageEin(
        _ zeit: Zeitpunkt, dosis: Double? = nil, gramm: Int? = nil, essenZeit: Zeitpunkt? = nil, tempo: Tempo = .normal, verzoegert: Verzoegert? = nil
    ) -> UUID {
        let id = UUID()
        let art: Eintragsart = dosis == nil ? .nurEssen : gramm == nil ? .korrektur : .mahlzeit
        eintraege.append(Eintrag(jetzt: Eintragsstand(
            id: id, art: art, zeit: zeit, eingabe: zeit, gramm: gramm, essenZeit: gramm == nil ? nil : essenZeit ?? zeit, tempo: gramm == nil ? nil : tempo,
            gegenUnterzucker: false, dosis: dosis, womit: dosis == nil ? nil : .pumpe, verzoegert: verzoegert, vergleich: dosis == nil ? nil : .keiner, loop: nil,
            ohneVergleich: dosis == nil ? nil : verzoegert == nil ? .nachtrag : .verz, loopFehler: nil, bewertungen: [], geloescht: nil
        ), frueher: []))
        return id
    }

    @discardableResult
    mutating func stelleUm(_ art: Pumpenart, _ beginn: Zeitpunkt, geplant: Zeitpunkt? = nil, ende: Zeitpunkt? = nil, rate: Double? = nil, prozent: Int? = nil) -> UUID {
        let id = UUID()
        let schluss = ende ?? geplant
        pumpe.append(Pumpenaenderung(
            id: id, art: art, beginn: beginn, ende: schluss, endeEingabe: ende, geplant: geplant, rate: rate, prozent: prozent, eingabe: beginn, geloescht: nil
        ))
        return id
    }
}

extension Rechenergebnis {
    var zahl: Zahl? {
        guard case .zahl(let zahl) = self else {
            return nil
        }
        return zahl
    }

    var grund: OhneVergleich? {
        guard case .keine(let grund, _) = self else {
            return nil
        }
        return grund
    }
}
