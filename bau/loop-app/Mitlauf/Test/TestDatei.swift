import Foundation
import Kern

/// Was fuer die zwei Dateien nur Loop und der Betrieb wissen. In der App erfuellt es Loop 2, im kleinen Mac-Projekt ist es gespielt.
protocol Dateiquelle: AnyObject, Sendable {
    /// Alle Werte aus Loops Zuckerspeicher ab dieser Zeit, in jeder Reihenfolge. `nil`: Der Speicher war nicht lesbar.
    /// `fertig` darf von ueberall kommen.
    func sensorwerte(ab beginn: Date, _ fertig: @escaping @Sendable ([Sensorwert]?) -> Void)

    /// Alle Zeilen aus dem Startprotokoll (T25). Wird nie auf dem Hauptthread gefragt.
    func startzeilen() -> [String]
}

/// Sammelt fuer „Daten an Kevin senden“ alles ein und legt Datendatei und Notizen ab (T26).
///
/// Was darin steht, weiss der Kern (`Kern.teildateien`). Fehlt etwas Wichtiges, gibt es keine Datei: Eine ohne Zuckerwerte
/// zaehlte sonst als gesendet, und Kevin merkte es erst am PC.
@MainActor
final class TestDatei: Dateibau {
    /// Nach 90 Tagen sind es rund 26.000 Werte. So lange darf Loops Speicher dafuer brauchen, vorlaeufig.
    static let geduld = 60.0

    private let quelle: any Dateiquelle
    private let ordner: URL
    private let durchgaenge: Tagesdateien
    private let uhr: any Huellenuhr
    private let melde: @Sendable (String) -> Void
    /// Der Kern gehoert der `Apphuelle`.
    private weak var kern: Kern?
    private let arbeit = DispatchQueue(label: "TestDatei", qos: .userInitiated)
    /// Was zu einem abgebrochenen oder zu langsamen Lauf noch kommt, zaehlt nicht mehr.
    private var lauf = 0
    private var fertig: (@MainActor ([URL]?) -> Void)?

    /// - Parameter ordner: nur fuers Teilen. Wird bei jedem Bauen geleert.
    init(
        quelle: any Dateiquelle, ordner: URL, durchgaenge: Tagesdateien, uhr: any Huellenuhr,
        melde: @escaping @Sendable (String) -> Void
    ) {
        self.quelle = quelle
        self.ordner = ordner
        self.durchgaenge = durchgaenge
        self.uhr = uhr
        self.melde = melde
    }

    func verbinde(_ kern: Kern) {
        self.kern = kern
    }

    func baue(_ fertig: @escaping @MainActor ([URL]?) -> Void) {
        lauf += 1
        self.fertig = fertig
        guard let kern, case .bereit(let protokoll) = kern.zustand, let beginn = protokoll.testBeginn else {
            beende(nil, "Datei: kein Protokoll")
            return
        }
        let dieser = lauf
        stelleWecker(dieser)
        quelle.sensorwerte(ab: beginn.datum) { [weak self] werte in
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    self?.sindDa(werte, dieser)
                }
            }
        }
    }

    func brichAb() {
        lauf += 1
        fertig = nil
    }

    private func stelleWecker(_ dieser: Int) {
        let faellig = uhr.sekunden + Self.geduld
        uhr.wecke(in: Self.geduld) { [weak self] in
            guard let self, dieser == self.lauf else {
                return
            }
            // Hielt iOS die App unterwegs an, war auch Loops Speicher still. Dann noch einmal von vorn warten.
            if self.uhr.sekunden - faellig > 2 {
                self.stelleWecker(dieser)
            } else {
                self.beende(nil, "Datei: Zuckerwerte kamen nicht")
            }
        }
    }

    private func sindDa(_ werte: [Sensorwert]?, _ dieser: Int) {
        guard dieser == lauf else {
            return
        }
        guard let werte, let kern else {
            beende(nil, "Datei: Zuckerspeicher nicht lesbar")
            return
        }
        let (quelle, ordner, durchgaenge) = (quelle, ordner, durchgaenge)
        // Lesen und Zusammenstellen dauern nach drei Monaten ein wenig. Auf dem Hauptthread stuende so lange alles still.
        arbeit.async { [weak self] in
            let tage = durchgaenge.alle()
            let angaben = Dateiangaben(
                app: Appangaben.jetzt(), sensorwerte: werte, durchgaenge: tage.zeilen,
                startprotokoll: quelle.startzeilen() + tage.unlesbar.map { "Durchgänge vom \($0.dropLast(4)) gerade nicht lesbar" }
            )
            let dateien = kern.teildateien(angaben).flatMap { gebaut in
                Self.lege(gebaut.map { ($0.name, $0.inhalt) }, in: ordner)
            }
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    if let self, dieser == self.lauf {
                        self.beende(dateien, dateien == nil ? "Datei: nicht geschrieben" : nil)
                    }
                }
            }
        }
    }

    private func beende(_ dateien: [URL]?, _ zeile: String?) {
        lauf += 1
        if let zeile {
            melde(zeile)
        }
        let fertig = fertig
        self.fertig = nil
        fertig?(dateien)
    }

    /// Beide oder keine.
    nonisolated static func lege(_ dateien: [(name: String, inhalt: Data)], in ordner: URL) -> [URL]? {
        Rohdateien.leere(ordner)
        var orte: [URL] = []
        for datei in dateien {
            let ort = ordner.appendingPathComponent(datei.name)
            guard (try? datei.inhalt.write(to: ort, options: Fotoablage.schreibart)) != nil else {
                Rohdateien.leere(ordner)
                return nil
            }
            orte.append(ort)
        }
        return orte.isEmpty ? nil : orte
    }
}
