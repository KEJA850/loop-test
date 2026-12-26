import Foundation

/// Der ganze Kern: nimmt die Auftraege der Seite an, bucht, laesst Loop rechnen und schickt den Stand.
///
/// Alles laeuft der Reihe nach in einer Warteschlange, auch `laden` und was eine weggeworfene Seite noch schickte.
/// Loops Rechnung laeuft daneben und haelt sie nie auf. Es darf nur einen Kern je Ordner geben.
///
/// Erst nach dem ersten Entsperren anlegen (T13). Er liest dabei das Protokoll, gibt Loop die geltenden Werte und
/// gleicht ab, auch ohne Seite.
public final class Kern: @unchecked Sendable {
    // Alles hier unten wird nur in `schlange` angefasst, ausser `eingang`.
    private let schlange = DispatchQueue(label: "Kern", qos: .userInitiated)
    private let eingang = Eingang()
    private let platte: any Platte
    private let uhr: Uhr
    private let loop: any Loopanschluss
    /// Die Huelle besitzt den Kern, nicht umgekehrt.
    private weak var huelle: (any Huelle)?
    let buch: Buchhalter
    private(set) var reihe = Rechenreihe()
    private var wirkung: Wirkung?
    private(set) var laufend = 0
    private var eigenesAblage: Ablage<Eigenes>
    private var gesendetAblage: Ablage<Gesendet>
    private var eigenes: Eigenes? {
        didSet {
            gewaehlt.inhalt = eigenes?.aussehen
        }
    }
    private let gewaehlt = Kasten<Aussehen>()
    private var gesendet: Gesendet?
    /// Der teuerste Teil des Stands, darum nur einmal je Standnummer.
    private var sendestand: (stand: Int, inhalt: Sendestand)?
    /// Was die Huelle gerade in Dateien schreibt. Es zaehlt als gesendet, nicht was bis dahin dazukommt.
    private let wirdGeteilt = Kasten<Festgehalten>()
    /// Solange gebaut wird, faengt kein zweites Teilen an.
    private var baut = false
    /// Die Nummer des letzten `laden`. Dieselbe noch einmal ist dieselbe Seite.
    private var geladenMit: UUID?
    /// Diese Seite hat geladen, aber noch nicht gezeichnet.
    private var zaehltVersuch = false
    private var hatGestartet = false
    private var wartenAufDasEnde: [@Sendable () -> Void] = []
    /// In Tests mit gespielter Uhr aus. Dort sieht der Test selbst nach den Fristen.
    private let eigenerWecker: Bool

    private static let startzaehler = "start.json"

    public convenience init(platte: any Platte, uhr: Uhr, loop: any Loopanschluss, huelle: any Huelle) {
        self.init(platte: platte, uhr: uhr, loop: loop, huelle: huelle, eigenerWecker: true)
    }

    init(platte: any Platte, uhr: Uhr, loop: any Loopanschluss, huelle: any Huelle, eigenerWecker: Bool) {
        self.eigenerWecker = eigenerWecker
        self.platte = platte
        self.uhr = uhr
        self.loop = loop
        self.huelle = huelle
        buch = Buchhalter(platte: platte, uhr: uhr) { [weak huelle] zeile in
            huelle?.melde(zeile)
        }
        eigenesAblage = Ablage(platte: platte, name: "eigenes", fruehereStaende: 0, ohneLesbarenStand: .neuBeginnen)
        gesendetAblage = Ablage(platte: platte, name: "gesendet", fruehereStaende: 0, ohneLesbarenStand: .neuBeginnen)
        schlange.async {
            self.beginneFallsLesbar()
        }
    }

    // MARK: Von aussen. Alles kehrt sofort zurueck.

    /// Eine Nachricht der Seite, so wie sie kommt.
    public func empfange(_ text: String) {
        eingang.lege(Data(text.utf8))
        schlange.async {
            if let naechste = self.eingang.nimm() {
                self.bearbeite(naechste)
                self.meldeFertig()
            }
        }
    }

    /// Die App ist wieder vorne. Davor `NSTimeZone.resetSystemTimeZone()` aufrufen.
    public func kehreZurueck() {
        schlange.async {
            self.beginneFallsLesbar()
            self.buch.pruefeZeitzone(umwelt: self.umwelt)
            self.schicke(.rueckkehr)
            self.gleicheAb()
        }
    }

    /// Die App geht ordentlich in den Hintergrund. Ein Laden, das noch laeuft, zaehlt dann nicht als gescheitert.
    public func geheInDenHintergrund() {
        schlange.async {
            self.nimmLadeversuchZurueck()
        }
    }

    /// Jede volle Minute, solange die App vorne ist.
    public func neueMinute() {
        schlange.async {
            self.beginneFallsLesbar()
            self.schicke(.minute)
            self.gleicheAb()
        }
    }

    /// Neuer Messwert, anderer Zustand von Sensor oder Bluetooth, anderer Tag, andere Zeitzone, sonst etwas.
    public func melde(_ anlass: Umweltanlass) {
        schlange.async {
            self.beginneFallsLesbar()
            if anlass == .zeitzone {
                self.buch.pruefeZeitzone(umwelt: self.umwelt)
            }
            self.schicke(anlass.anlass)
        }
    }

    /// Teilen, Foto oder Suche sind zu Ende.
    public func melde(_ ereignis: Ereignis) {
        schlange.async {
            self.verarbeite(ereignis)
        }
    }

    /// Vor jedem Durchgang von Loop: Eine laufende Pause muss bis jetzt gelten (T13).
    public func gleicheVorDemDurchgangAb() {
        schlange.async {
            self.gleicheAb()
        }
    }

    /// Meldet sich einmal, sobald alles gebucht, gerechnet und abgeglichen ist. Davor darf iOS die App nicht anhalten:
    /// Bei jeder Nachricht der Seite `beginBackgroundTask`, hier `endBackgroundTask`.
    public func wennFertig(_ tu: @escaping @Sendable () -> Void) {
        schlange.async {
            self.wartenAufDasEnde.append(tu)
            self.meldeFertig()
        }
    }

    /// Diese Dateien teilt „Dateien an Kevin senden“.
    public var dateinamen: [String] {
        buch.dateinamen
    }

    /// Datendatei und Notizen, so wie alles bei „teilen“ dastand (T26). Nach `Wunsch.datenTeilen` aufrufen, sobald die
    /// Angaben beisammen sind. Das dauert nach drei Monaten ein wenig, darum nicht auf dem Hauptfaden.
    /// `nil`: Es wird gerade nichts geteilt.
    public func teildateien(_ angaben: Dateiangaben) -> [Teildatei]? {
        guard let fest = wirdGeteilt.inhalt, let jetzt = uhr.lage?.jetzt else {
            return nil
        }
        return fest.dateien(angaben, erstellt: jetzt)
    }

    /// Was sie im Blatt „Aussehen“ gewaehlt hat. Neu nach `Wunsch.aussehenGeaendert`, lesen darf man es von ueberall.
    /// `nil`: noch nicht gelesen oder gerade gesperrt. Dann bleibt die Live-Anzeige, wie sie steht (T13).
    public var aussehen: Aussehen? {
        gewaehlt.inhalt
    }

    /// Das Protokoll, wie es auf der Platte steht. Fuer Mitteilungen und Dateien der Huelle.
    public var zustand: Kernzustand {
        buch.zustand
    }

    /// Der Stand von jetzt, ohne ihn zu schicken.
    func stand(_ anlass: Anlass) -> String? {
        schlange.sync { text(anlass, laufend: max(1, laufend), antwort: nil, ereignis: nil) }
    }

    /// Wartet, bis alles bis hierher erledigt ist. Nur fuer Tests und wenn iOS die App gleich anhaelt.
    public func warte() {
        schlange.sync {}
    }

    // MARK: App-Start

    /// Beim App-Start, und wenn da noch alles gesperrt war, spaeter: Werte an Loop, dann abgleichen (T13).
    private func beginneFallsLesbar() {
        guard !hatGestartet, case .bereit = buch.zustand else {
            return
        }
        hatGestartet = true
        gibLoopDieWerte()
        gleicheAb()
        let bild = liesEigenes().bild
        if eigenes != nil {
            huelle?.erfuelle(.bilderAufraeumen(behalte: bild))
        }
    }

    // MARK: Auftraege

    private func bearbeite(_ daten: Data) {
        beginneFallsLesbar()
        let name = Auftrag.name(daten)
        guard let nummer = Auftrag.nummer(daten) else {
            // Worauf sollte die Antwort zeigen? Es kommt nur ein Stand.
            huelle?.melde("Auftrag ohne Nummer")
            schicke(.eigene)
            return
        }
        if Nebenauftrag.kennt(name) {
            bearbeiteNeben(daten, nummer, name)
        } else {
            buche(daten, nummer)
        }
    }

    private func buche(_ daten: Data, _ nummer: UUID) {
        let ergebnis = buch.nimm(daten, umwelt: umwelt)
        var antwort = ergebnis.antwort
        if antwort.ok, antwort.auftrag == KevinBestaetigt.name {
            antwort = bestaetige(antwort)
        }
        // Noch vor der Antwort: Ab jetzt zaehlt `rechnet`, und „Wirkt noch“ ist leer.
        let rechnung = neueRechnung(ergebnis)
        if ergebnis.nachher != .nichts {
            reihe.verlangeAbgleich()
        }
        schicke(.antwort, antwort: antwort)
        // Erst jetzt alles Uebrige, der Reihe nach (bruecke.md 3.2 Nr. 10).
        if ergebnis.nachher == .werte {
            gibLoopDieWerte()
        }
        if antwort.ok, antwort.geschrieben, antwort.auftrag == EinrichtungFertig.name {
            huelle?.erfuelle(.einrichtungFertig)
        }
        if antwort.ok, antwort.auftrag == HinweisWeg.name, HinweisWeg.giltDemZucker(daten) {
            huelle?.erfuelle(.zuckerHinweisWeg)
        }
        if let rechnung {
            reihe.stelleAn(.rechnung(rechnung))
        } else if ergebnis.nachher != .nichts {
            reihe.stelleAn(.abgleich)
        }
        arbeite()
    }

    /// Ist gerade eine Dosis dazugekommen, zu der Loop rechnen soll?
    private func neueRechnung(_ ergebnis: Rueckmeldung) -> UUID? {
        guard ergebnis.antwort.geschrieben, ergebnis.antwort.auftrag == EintragAnlegen.name, let id = ergebnis.antwort.id,
              case .bereit(let p) = ergebnis.zustand,
              p.eintraege.contains(where: { $0.jetzt.id == id && $0.jetzt.vergleich == .rechnet }) else {
            return nil
        }
        reihe.merke(id, jetzt: uhr.laufzeit())
        return id
    }

    private func bearbeiteNeben(_ daten: Data, _ nummer: UUID, _ name: String) {
        var ablehnung: Ablehnung?
        var danach: [Wunsch] = []
        var antwortet = true
        do throws(Ablehnung) {
            let auftrag = try Nebenauftrag(daten)
            antwortet = auftrag.bekommtAntwort
            danach = try tue(auftrag, nummer)
        } catch {
            ablehnung = error
            antwortet = true
            meldeAblehnung(name, error)
        }
        guard antwortet else {
            bitte(danach)
            return
        }
        let antwort = Antwort(
            nummer: nummer, auftrag: name, ok: ablehnung == nil, schonGebucht: false, geschrieben: false,
            grund: ablehnung?.grund, was: ablehnung?.was, id: nil
        )
        schicke(antwort.ok && name == "laden" ? .laden : .antwort, antwort: antwort)
        bitte(danach)
        arbeite()
    }

    /// Tut, was der Kern selbst kann, und gibt zurueck, worum er danach die Huelle bittet.
    private func tue(_ auftrag: Nebenauftrag, _ nummer: UUID) throws(Ablehnung) -> [Wunsch] {
        let zustand = buch.zustand
        guard zustand != .unlesbar || auftrag.gehtOhneProtokoll else {
            throw Ablehnung(.falschePhase, "unlesbar")
        }
        switch auftrag {
        case .laden:
            if geladenMit != nummer {
                geladenMit = nummer
                zaehleLadeversuch()
            }
            return []
        case .standHolen:
            return []
        case .sichern(let rest):
            // Wartet schon eine neuere, zaehlt nur die.
            if !eingang.wartet("sichern") {
                _ = buch.sichere(rest)
            }
            return []
        case .sicherungVerwerfen:
            buch.verwirfEingabe(umwelt: umwelt)
            return []
        case .gezeichnet(let zeichen):
            if zeichen.ok {
                vergissLadeversuche()
            }
            return [.gezeichnet(laufend: zeichen.laufend, ok: zeichen.ok, zeichen: zeichen.zeichen)]
        case .fehlerMelden(let fehler):
            huelle?.melde("Seite, \(fehler.ort): \(fehler.text)")
            return []
        case .sensorSuchen:
            guard case .bereit(let p) = zustand, p.einrichtung == nil else {
                throw Ablehnung(.falschePhase, "einrichtung")
            }
            return [.sensorSuchen]
        case .teilen(let teilen):
            return [try beginneTeilen(teilen, zustand)]
        case .teilenAbbrechen:
            baut = false
            return [.teilenAbbrechen]
        case .einstellungenOeffnen:
            return [.einstellungenOeffnen]
        case .fotoWaehlen:
            return [.fotoWaehlen]
        case .fotoEntfernen, .aussehenSetzen, .lieblingsessenSetzen, .lieblingsessenLoeschen, .notizartZeigen:
            return try aendereEigenes(auftrag)
        }
    }

    private func bitte(_ wuensche: [Wunsch]) {
        for wunsch in wuensche {
            huelle?.erfuelle(wunsch)
        }
    }

    /// Bei den Auftraegen, die buchen, meldet es schon der Buchhalter.
    private func meldeAblehnung(_ name: String, _ ablehnung: Ablehnung) {
        let was = ablehnung.was.map { " " + $0 } ?? ""
        huelle?.melde("Auftrag \(name) abgelehnt: \(ablehnung.grund.rawValue)\(was)")
    }

    // MARK: eigenes.json

    private func aendereEigenes(_ auftrag: Nebenauftrag) throws(Ablehnung) -> [Wunsch] {
        let alt = liesEigenes()
        var neu = alt
        switch auftrag {
        case .fotoEntfernen:
            neu.bild = nil
        case .aussehenSetzen(let gewaehlt):
            neu.aussehen.design = gewaehlt.design ?? alt.aussehen.design
            neu.aussehen.modus = gewaehlt.modus ?? alt.aussehen.modus
            neu.aussehen.aussen = gewaehlt.aussen ?? alt.aussehen.aussen
        case .lieblingsessenSetzen(let essen):
            neu.setze(essen)
        case .lieblingsessenLoeschen(let id):
            neu.lieblingsessen = alt.lieblingsessen.filter { $0.id != id }
        case .notizartZeigen(let wahl):
            neu.zeige(wahl.art, wahl.zeigen)
        default:
            return []
        }
        guard speichere(neu) else {
            throw Ablehnung(.speichern)
        }
        return wuensche(nach: alt, neu)
    }

    private func wuensche(nach alt: Eigenes, _ neu: Eigenes) -> [Wunsch] {
        var wuensche: [Wunsch] = alt.aussehen == neu.aussehen ? [] : [.aussehenGeaendert]
        // Erst wenn der neue Name auf der Platte steht, darf das alte Bild weg.
        if let weg = alt.bild, weg != neu.bild {
            wuensche.append(.bildLoeschen(weg))
        }
        return wuensche
    }

    private func liesEigenes() -> Eigenes {
        if let eigenes {
            return eigenes
        }
        let abWerk = Eigenes.abWerk(aussen: true)
        guard let jetzt = uhr.lage?.jetzt else {
            return abWerk
        }
        let gelesen = eigenesAblage.lies(jetzt: jetzt)
        switch gelesen.ergebnis {
        case .da(let gefunden, _):
            eigenes = gefunden
        case .neu:
            // War sie kaputt, bleibt die Live-Anzeige, wie sie steht. Sonst stuende der Zucker wieder auf dem
            // Sperrbildschirm, obwohl sie ihn dort nicht wollte.
            eigenes = gelesen.meldungen.isEmpty ? abWerk : .abWerk(aussen: umwelt.liveAnzeige)
            meldeUnlesbar("eigenes.json", gelesen.meldungen)
        case .nichtLesbar:
            // Gerade gesperrt. Beim naechsten Mal noch einmal versuchen.
            return .abWerk(aussen: umwelt.liveAnzeige)
        }
        return eigenes ?? abWerk
    }

    private func speichere(_ neu: Eigenes) -> Bool {
        guard neu != eigenes else {
            return true
        }
        guard let jetzt = uhr.lage?.jetzt else {
            return false
        }
        let geschrieben = eigenesAblage.schreibe(neu, jetzt: jetzt) == .gespeichert
        // Nach einem Fehler zaehlt, was wirklich dort steht. Das naechste Mal wird neu gelesen.
        eigenes = geschrieben ? neu : nil
        return geschrieben
    }

    // MARK: Senden

    private func beginneTeilen(_ teilen: Nebenauftrag.Teilen, _ zustand: Kernzustand) throws(Ablehnung) -> Wunsch {
        guard (teilen.was == .rohdateien) == (zustand == .unlesbar) else {
            throw Ablehnung(.falschePhase, "was")
        }
        guard !baut else {
            throw Ablehnung(.beschaeftigt)
        }
        baut = true
        guard case .bereit(let p) = zustand else {
            return .rohdateienTeilen(dateien: buch.dateinamen)
        }
        wirdGeteilt.inhalt = Festgehalten(
            protokoll: p.ohneHaengende(reihe.rechnende), sendestand: jetzigerSendestand(p), zuletzt: liesGesendet().zuletzt)
        return .datenTeilen(ausEnde: teilen.ausEnde)
    }

    private func verarbeite(_ ereignis: Ereignis) {
        switch ereignis {
        case .teilen(let ergebnis):
            // Das Menue ist offen oder es ist alles vorbei. Gebaut wird jedenfalls nicht mehr.
            baut = false
            if case .gesendet(_, let ausEnde) = ergebnis {
                merkeGesendet(ausEnde: ausEnde)
            }
            if ergebnis != .menueOffen {
                wirdGeteilt.inhalt = nil
            }
        case .fotoDa(let kennung):
            var neu = liesEigenes()
            let alt = neu
            neu.bild = kennung
            guard speichere(neu) else {
                huelle?.erfuelle(.bildLoeschen(kennung))
                schicke(.ereignis, ereignis: .fotoGehtNicht)
                return
            }
            bitte(wuensche(nach: alt, neu))
        case .fotoAbgebrochen, .fotoGehtNicht, .sensorVerbunden, .sensorNichtGefunden:
            break
        }
        schicke(.ereignis, ereignis: ereignis)
    }

    /// Scheitert das Schreiben, gilt es als nicht gesendet. Eine Datei zu viel schadet nicht.
    private func merkeGesendet(ausEnde: Bool) {
        guard case .bereit(let p) = buch.zustand, let jetzt = uhr.lage?.jetzt else {
            return
        }
        let inhalt = wirdGeteilt.inhalt?.sendestand ?? jetzigerSendestand(p)
        var neu = liesGesendet()
        neu.zuletzt = Gesendet.Zuletzt(um: jetzt, inhalt: inhalt.inhalt)
        if ausEnde {
            neu.ende = Gesendet.Ende(um: jetzt, abdruck: inhalt.abdruck, bestaetigt: false)
        }
        _ = speichere(neu)
    }

    /// Zweimal schadet nicht.
    private func bestaetige(_ antwort: Antwort) -> Antwort {
        func mit(geschrieben: Bool, _ grund: Ablehnungsgrund? = nil, _ was: String? = nil) -> Antwort {
            Antwort(
                nummer: antwort.nummer, auftrag: antwort.auftrag, ok: grund == nil, schonGebucht: false, geschrieben: geschrieben,
                grund: grund, was: was, id: nil
            )
        }
        var neu = liesGesendet()
        guard case .bereit(let p) = buch.zustand, jetzigerSendestand(p).testEnde(neu.ende) > 0 else {
            return mit(geschrieben: false, .passtNicht, "test_ende")
        }
        guard neu.ende?.bestaetigt == false else {
            return mit(geschrieben: false)
        }
        neu.ende?.bestaetigt = true
        return speichere(neu) ? mit(geschrieben: true) : mit(geschrieben: false, .speichern)
    }

    private func jetzigerSendestand(_ p: Protokoll) -> Sendestand {
        if let sendestand, sendestand.stand == p.stand {
            return sendestand.inhalt
        }
        let neu = Sendestand(p)
        sendestand = (p.stand, neu)
        return neu
    }

    private func liesGesendet() -> Gesendet {
        if let gesendet {
            return gesendet
        }
        guard let jetzt = uhr.lage?.jetzt else {
            return .nie
        }
        let gelesen = gesendetAblage.lies(jetzt: jetzt)
        meldeUnlesbar("gesendet.json", gelesen.meldungen)
        switch gelesen.ergebnis {
        case .da(let gefunden, _):
            gesendet = gefunden
        case .neu:
            gesendet = .nie
        case .nichtLesbar:
            break
        }
        return gesendet ?? .nie
    }

    private func speichere(_ neu: Gesendet) -> Bool {
        guard let jetzt = uhr.lage?.jetzt else {
            return false
        }
        let geschrieben = gesendetAblage.schreibe(neu, jetzt: jetzt) == .gespeichert
        gesendet = geschrieben ? neu : nil
        return geschrieben
    }

    private func meldeUnlesbar(_ name: String, _ meldungen: [Dateimeldung]) {
        if !meldungen.isEmpty {
            huelle?.melde("\(name) nicht lesbar")
        }
    }

    // MARK: start.json

    private struct Startzaehler: Codable {
        let versuche: Int
    }

    /// Fehlt sie oder ist sie nicht lesbar, gilt 0.
    private var ladeversuche: Int {
        guard case .inhalt(let daten) = platte.lies(Self.startzaehler),
              let gelesen = try? Form.lies(Startzaehler.self, aus: daten) else {
            return 0
        }
        return min(max(gelesen.versuche, 0), 1_000)
    }

    /// Bevor die Seite die angefangene Eingabe bekommt: Stuerzt sie daran ab, weiss es der naechste Start.
    private func zaehleLadeversuch() {
        zaehltVersuch = true
        schreibe(Startzaehler(versuche: ladeversuche + 1))
    }

    private func nimmLadeversuchZurueck() {
        guard zaehltVersuch else {
            return
        }
        zaehltVersuch = false
        let versuche = ladeversuche
        if versuche > 1 {
            schreibe(Startzaehler(versuche: versuche - 1))
        } else {
            vergissLadeversuche()
        }
    }

    private func vergissLadeversuche() {
        if platte.lies(Self.startzaehler) != .fehlt {
            try? platte.entferne(Self.startzaehler)
        }
    }

    private func schreibe(_ zaehler: Startzaehler) {
        guard let daten = try? Form.schreibe(zaehler) else {
            return
        }
        let entwurf = "start.neu"
        do throws(Plattenfehler) {
            try platte.schreibe(daten, in: entwurf)
            try platte.ersetze(Self.startzaehler, durch: entwurf)
        } catch {
            huelle?.melde("start.json nicht geschrieben: \(error.nummer)")
        }
    }

    // MARK: Loop

    private func gibLoopDieWerte() {
        guard case .bereit(let p) = buch.zustand, let jetzt = uhr.lage?.jetzt, let werte = p.loopwerte(jetzt: jetzt) else {
            return
        }
        loop.setze(werte)
    }

    /// Auch in der Einrichtung: Dann soll in Loops Speicher nichts von uns stehen.
    private func gleicheAb() {
        guard case .bereit = buch.zustand else {
            return
        }
        reihe.stelleAn(.abgleich)
        arbeite()
    }

    /// Laesst Loop das Naechste tun. Jeder liest das Protokoll erst, wenn er dran ist.
    private func arbeite() {
        beendeAbgelaufene()
        // Ohne Protokoll beginnt er nichts, sonst wartete die Reihe fuer immer auf ein Ende.
        while case .bereit(let p) = buch.zustand, let jetzt = uhr.lage?.jetzt, let naechstes = reihe.beginne(jetzt: uhr.laufzeit()) {
            let soll = p.loopsoll(jetzt: jetzt, ohne: reihe.rechnende)
            switch naechstes {
            case .abgleich(let lauf):
                loop.gleicheAb(soll) { [weak self] wirkung in
                    guard let self else {
                        return
                    }
                    self.schlange.async {
                        self.abgeglichen(lauf, wirkung)
                    }
                }
            case .rechnung(let id, let nummer):
                loop.rechne(p.rechenauftrag(id, nummer: nummer, soll: soll, jetzt: jetzt)) { [weak self] ergebnis in
                    guard let self else {
                        return
                    }
                    self.schlange.async {
                        self.trageEin(id, nummer, ergebnis)
                    }
                }
            }
        }
        stelleWecker()
        meldeFertig()
    }

    private func meldeFertig() {
        guard reihe.istLeer, eingang.istLeer else {
            return
        }
        let alle = wartenAufDasEnde
        wartenAufDasEnde = []
        for tu in alle {
            tu()
        }
    }

    private func abgeglichen(_ lauf: Int, _ neue: Wirkung?) {
        let warLeer = geltendeWirkung == nil
        let brauchbar = neue.flatMap { $0.istBrauchbar ? $0 : nil }
        switch reihe.abgleichFertig(lauf: lauf, gelungen: brauchbar != nil) {
        case .veraltet:
            return
        case .zahl:
            wirkung = brauchbar
            schicke(.zahl)
        case .nichts:
            wirkung = brauchbar
            if warLeer, geltendeWirkung != nil, zeigtWirkung {
                schicke(.eigene)
            }
        }
        arbeite()
    }

    /// In der Einrichtung gibt es „Wirkt noch“ nicht.
    private var zeigtWirkung: Bool {
        guard case .bereit(let p) = buch.zustand else {
            return false
        }
        return p.einrichtung == nil
    }

    /// Kommt die Zahl zu spaet oder fragt niemand mehr danach, wird sie still verworfen.
    func trageEin(_ id: UUID, _ nummer: Int, _ ergebnis: Rechenergebnis) {
        // Hielt iOS die App unterwegs an, ist die Zeit auch um, wenn sich der Wecker noch nicht gemeldet hat.
        beendeAbgelaufene()
        guard reihe.istGefragt(id, nummer: nummer) else {
            arbeite()
            return
        }
        schreibe(ergebnis, zu: id)
        arbeite()
    }

    private func schreibe(_ ergebnis: Rechenergebnis, zu id: UUID) {
        let gebucht = buch.bucheAusDerApp(ZahlEintragen(id: id, ergebnis), umwelt: umwelt)
        if !gebucht.antwort.ok {
            huelle?.melde("Loops Zahl nicht gespeichert, sie wird nie gezeigt")
        }
        reihe.rechnungVorbei(id, jetzt: uhr.laufzeit())
    }

    /// Was zu lange rechnet oder zu lange wartet, bekommt keine Zahl mehr. Loop rechnete sonst mit dem Zucker von jetzt
    /// fuer eine Dosis von vorhin.
    private func beendeAbgelaufene() {
        for (id, _) in reihe.abgelaufene(jetzt: uhr.laufzeit()) {
            schreibe(.keine(grund: .unklar, fehler: "zu lange gerechnet"), zu: id)
        }
    }

    // MARK: Fristen

    private func stelleWecker() {
        guard eigenerWecker, let frist = reihe.naechsteFrist else {
            return
        }
        let rest = frist.plus(uhr.laufzeit().umgekehrt).plus(.tausendstel(50))
        schlange.asyncAfter(deadline: .now() + max(0.05, rest.inSekunden)) { [weak self] in
            self?.pruefeFristen()
        }
    }

    /// Fuehrt etwas in der Warteschlange aus und wartet darauf. Nur fuer Tests.
    func inDerSchlange<Ergebnis>(_ tu: () -> Ergebnis) -> Ergebnis {
        schlange.sync(execute: tu)
    }

    /// 10 Sekunden je Rechnung, 30 bis sie dran ist, 5 fuer den Abgleich danach (bruecke.md 5).
    func pruefeFristen() {
        arbeite()
        if reihe.zahlMussHinaus(jetzt: uhr.laufzeit()) {
            schicke(.zahl)
        }
    }

    // MARK: Der Stand

    private var umwelt: Umwelt {
        var umwelt = huelle?.umwelt ?? Umwelt()
        umwelt.rechnungen = reihe.rechnende
        return umwelt
    }

    /// Gefuellt nur, wenn Loop jede Aenderung kennt und frisch gelesen ist (bruecke.md 4.1).
    private var geltendeWirkung: Wirkung? {
        guard reihe.istAbgeglichen, let wirkung, let lage = uhr.lage, wirkung.istFrisch(lage.jetzt.datum) else {
            return nil
        }
        return wirkung
    }

    private func schicke(_ anlass: Anlass, antwort: Antwort? = nil, ereignis: Ereignis? = nil) {
        laufend += 1
        guard let text = text(anlass, laufend: laufend, antwort: antwort, ereignis: ereignis) else {
            huelle?.melde("Stand nicht darstellbar")
            return
        }
        huelle?.anSeite(text)
    }

    private func text(_ anlass: Anlass, laufend: Int, antwort: Antwort?, ereignis: Ereignis?) -> String? {
        guard var lage = uhr.lage else {
            return nil
        }
        let sicherung = angefangeneEingabe(anlass)
        lage.umwelt = umwelt
        let zustand = buch.zustand
        var inhalt: Sendestand?
        if case .bereit(let p) = zustand, p.einrichtung == nil {
            inhalt = jetzigerSendestand(p)
        }
        let bau = Standbau(
            lage: lage, eigenes: liesEigenes(), gesendet: liesGesendet(), sendestand: inhalt, wirkung: geltendeWirkung
        )
        let nachricht = bau.nachricht(
            zustand, laufend: laufend, anlass: anlass, antwort: antwort, ereignis: ereignis, sicherung: sicherung
        )
        return (try? Form.schreibe(nachricht)).map { String(decoding: $0, as: UTF8.self) }
    }

    /// Den Inhalt bekommt die Seite nur beim Laden. Sonst nur, wo die Folge gerade steht.
    private func angefangeneEingabe(_ anlass: Anlass) -> OffeneEingabe {
        guard anlass == .laden else {
            return OffeneEingabe(folge: buch.eingabe?.folge ?? 0, inhalt: nil, erledigt: [])
        }
        let essen = Set(liesEigenes().lieblingsessen.map(\.id))
        return buch.eingabeFuerDieSeite(versuche: ladeversuche, lieblingsessen: essen, umwelt: umwelt)
    }
}

/// Was sich aussen geaendert hat, ohne dass jemand etwas eingetragen hat.
public enum Umweltanlass: Sendable {
    case zucker
    case mitternacht
    case zeitzone
    case eigene

    fileprivate var anlass: Anlass {
        switch self {
        case .zucker: return .zucker
        case .mitternacht: return .mitternacht
        case .zeitzone: return .zeitzone
        case .eigene: return .eigene
        }
    }
}

/// Etwas, das auch ausserhalb der Warteschlange gelesen wird.
private final class Kasten<Inhalt: Sendable>: @unchecked Sendable {
    private let schloss = NSLock()
    private var bisher: Inhalt?

    var inhalt: Inhalt? {
        get {
            schloss.lock()
            defer { schloss.unlock() }
            return bisher
        }
        set {
            schloss.lock()
            defer { schloss.unlock() }
            bisher = newValue
        }
    }
}

/// Nachrichten der Seite, bis sie dran sind.
private final class Eingang: @unchecked Sendable {
    private let schloss = NSLock()
    private var wartende: ArraySlice<Data> = []

    func lege(_ daten: Data) {
        schloss.lock()
        defer { schloss.unlock() }
        wartende.append(daten)
    }

    var istLeer: Bool {
        schloss.lock()
        defer { schloss.unlock() }
        return wartende.isEmpty
    }

    func nimm() -> Data? {
        schloss.lock()
        defer { schloss.unlock() }
        return wartende.popFirst()
    }

    /// Kommt dahinter noch ein Auftrag mit diesem Namen?
    func wartet(_ name: String) -> Bool {
        schloss.lock()
        let alle = wartende
        schloss.unlock()
        return alle.contains { Auftrag.name($0) == name }
    }
}

extension Protokoll {
    func rechenauftrag(_ id: UUID, nummer: Int, soll: Loopsoll, jetzt: Zeitpunkt) -> Rechenauftrag {
        let eintrag = eintraege.first { $0.jetzt.id == id }?.jetzt
        return Rechenauftrag(
            id: id,
            nummer: nummer,
            soll: soll,
            essen: eintrag.flatMap(Self.essen),
            fingertest: frischerFingertest(jetzt)
        )
    }
}

extension HinweisWeg {
    static func giltDemZucker(_ daten: Data) -> Bool {
        guard case .felder(let felder)? = JSONLeser.lies(daten), case .felder(let inhalt)? = felder["inhalt"] else {
            return false
        }
        return inhalt["hinweis"] == .text(Hinweis.zuckerSteigt.rawValue)
    }
}
