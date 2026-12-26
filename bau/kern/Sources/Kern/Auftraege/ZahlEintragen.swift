import Foundation

/// Loops Zahl oder der Grund, warum es keine gibt. Kommt nie von der Seite (bruecke.md 5, Schritt 3).
struct ZahlEintragen: Handlung {
    static let name = "zahl_eintragen"
    static let phase = Phase.bereit
    static let nachher = Nachher.abgleich

    private static let schritt = 0.05

    let id: UUID
    private let zahl: Rechenergebnis.Zahl?
    private let grund: OhneVergleich?
    private let fehler: String?

    init(id: UUID, _ ergebnis: Rechenergebnis) {
        self.id = id
        switch ergebnis {
        case .zahl(let zahl) where zahl.istBrauchbar:
            self.zahl = zahl
            grund = nil
            fehler = nil
        case .zahl:
            zahl = nil
            grund = .unklar
            fehler = "Zahl unbrauchbar"
        case .keine(let warum, let fehlerart):
            zahl = nil
            grund = warum
            fehler = fehlerart.map { String($0.prefix(200)) }.flatMap { $0.isEmpty ? nil : $0 }
        }
    }

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        guard var eintrag = p.eintraege.first(where: { $0.jetzt.id == id }) else {
            throw Ablehnung(.gibtEsNicht, "id")
        }
        // Inzwischen geloescht, oder der Vergleich ist weggefallen: Dann ist nichts mehr einzutragen.
        guard eintrag.jetzt.geloescht == nil, eintrag.jetzt.vergleich == .rechnet else {
            return id
        }
        let test = p.fingertests.first { $0.id == zahl?.fingertestId }
        if let zahl, test?.geloescht == nil {
            eintrag.jetzt.vergleich = .da
            eintrag.jetzt.ohneVergleich = nil
            eintrag.jetzt.loop = Self.loopzahl(zahl, test)
        } else {
            eintrag.jetzt.vergleich = .keiner
            // Mit einer Zahl kommt man nur hierher, wenn ihr Fingertest inzwischen geloescht ist.
            eintrag.jetzt.ohneVergleich = grund ?? .finger
            eintrag.jetzt.loopFehler = fehler
        }
        p.ersetze(eintrag)
        return id
    }

    private static func loopzahl(_ zahl: Rechenergebnis.Zahl, _ test: Fingertest?) -> Loopzahl {
        // Abgerundet, wie Loop es anzeigt. Der winzige Zuschlag faengt 0,1500000001 und 0,1499999999 ab.
        let ie = Menge.gerundet((zahl.ieGenau / schritt + 1e-6).rounded(.down) * schritt)
        return Loopzahl(
            ie: ie,
            ieGenau: zahl.ieGenau,
            begrenzt: zahl.begrenzt,
            nullGrund: ie == 0 ? zahl.nullGrund ?? .klein : nil,
            berechnet: zahl.berechnet,
            zucker: zahl.zucker,
            zuckerZeit: zahl.zuckerZeit,
            insulinAktiv: zahl.insulinAktiv,
            essenAktiv: zahl.essenAktiv,
            fingertest: test.map { Loopzahl.Fingerwert(zeit: $0.zeit, wert: $0.wert) },
            fingertestId: test?.id
        )
    }
}

extension Rechenergebnis.Zahl {
    /// Mit einer kaputten Zahl waere das ganze Protokoll nicht mehr zu schreiben.
    fileprivate var istBrauchbar: Bool {
        (0...30).contains(ieGenau) && insulinAktiv.isFinite && essenAktiv.isFinite
    }
}
