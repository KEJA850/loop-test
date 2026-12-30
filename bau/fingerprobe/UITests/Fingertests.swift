import XCTest

/// Rot wird es nur, wenn eine Fläche falsch zählt oder das Werkzeug nicht trägt. Wie sich iOS verhält, wird gemessen und ausgedruckt.
@MainActor
final class Fingertests: Probefall {
    /// Welcher Weg zwei überlappende Finger bringt. `nil`, solange es niemand ausprobiert hat.
    private static var jederFuerSich: Bool?

    // MARK: Trägt das Werkzeug?

    /// Ein Finger, dann zwei. Bei zweien kann XCTest den späteren doppelt aufsetzen lassen. Darum zählt überall nur, was iOS dem Fenster meldete.
    func test01Werkzeug() throws {
        starte(.zweiFinger)
        let a = try mitte("Fläche A", bereit())
        punkt(a).tap()
        var stand = try ruhe(mehrAls: 0)
        XCTAssertEqual(stand.jetzt.beruehrungen.map(\.flaeche), ["Fläche A"], "Der gewöhnliche Weg bringt genau einen Finger")
        try spiele([Finger(a, 0.1, 0.3)], jederFuerSich: false)
        stand = try ruhe(mehrAls: 1)
        XCTAssertEqual(stand.jetzt.beruehrungen.map(\.flaeche), ["Fläche A", "Fläche A"], "Der innere Weg bringt genau einen Finger")
        stand = try findeWeg(stand)
        pruefeZaehlung(stand)
        drucke(stand.jetzt, stand)
    }

    /// Versetzt und überlappend, einmal als ein Auftrag, einmal jeder für sich. Es gilt der erste Weg, der genau zwei Finger bringt.
    @discardableResult
    private func findeWeg(_ anfang: Stand) throws -> Stand {
        var stand = anfang, moeglich: Bool?
        let a = try mitte("Fläche A", stand), b = try mitte("Fläche B", stand)
        for (name, einzeln, bAb) in [("ein Auftrag, versetzt", false, 0.5), ("jeder für sich, versetzt", true, 0.5), ("ein Auftrag, gleichzeitig", false, 0.1), ("jeder für sich, gleichzeitig", true, 0.1)] {
            let davor = stand.jetzt.beruehrungen.count
            do {
                try spiele([Finger(a, 0.1, 0.9), Finger(b, bAb, 1.3)], jederFuerSich: einzeln)
                stand = try ruhe(mehrAls: davor)
            } catch {
                // Einer der Wege reicht. Geht keiner, wird es unten rot.
                print("FP-WERKZEUG \(name): geht nicht, \(error)")
                continue
            }
            let neue = Array(stand.jetzt.beruehrungen[davor...]), ueberlappt = Self.ueberlappt(neue)
            let zeiten = neue.map { String(format: "%@ %.2f bis %.2f", $0.flaeche, $0.auf - neue[0].auf, ($0.bis ?? $0.auf) - neue[0].auf) }
            print("FP-WERKZEUG \(name): geplant 2, gemeldet \(neue.count), \(ueberlappt ? "überlappt" : "NICHT ÜBERLAPPT"): \(zeiten.joined(separator: "; "))")
            guard bAb > 0.1, ueberlappt else { continue }
            if neue.count == 2, Self.jederFuerSich == nil { Self.jederFuerSich = einzeln }
            moeglich = moeglich ?? einzeln
        }
        if Self.jederFuerSich == nil { Self.jederFuerSich = moeglich }
        guard let weg = Self.jederFuerSich else { throw Fehler.werkzeug("Kein Weg bringt zwei Finger, die sich überlappen") }
        print("FP-WERKZEUG Es gilt: \(weg ? "jeder für sich" : "ein Auftrag")")
        return stand
    }

    private static func ueberlappt(_ finger: [Beruehrung]) -> Bool {
        finger.contains { einer in finger.contains { $0.finger != einer.finger && $0.flaeche != einer.flaeche && $0.auf < (einer.bis ?? 0) && einer.auf < ($0.bis ?? 0) } }
    }

    private func gefundenerWeg() throws -> Bool {
        if let weg = Self.jederFuerSich { return weg }
        starte(.zweiFinger)
        try findeWeg(bereit())
        app.terminate()
        guard let weg = Self.jederFuerSich else { throw Fehler.werkzeug("kein Weg") }
        return weg
    }

    /// Nichts lag darüber, nichts ruhte: Jede Fläche zählt genau so oft, wie auf ihr ein Finger losließ.
    private func pruefeZaehlung(_ stand: Stand, _ was: String = "", file: StaticString = #filePath, line: UInt = #line) {
        for flaeche in ["Fläche A", "Fläche B", "Fläche C"] {
            XCTAssertEqual(stand.jetzt.gezaehlt[flaeche] ?? 0, stand.jetzt.losgelassen(flaeche), "\(was) \(flaeche)", file: file, line: line)
        }
    }

    // MARK: Der Finger liegt, und etwas geschieht

    /// Die größte offene Frage: Was meldet iOS einem liegenden Finger dann? Eine nachsichtige Fläche muss so oder so genau einmal zählen, eine strenge nie.
    private func liegend(_ lage: Lage, streng: Int = 0) throws {
        let arten = [Strenge.nachsichtig, .streng]
        starte(lage, arten)
        for (nummer, art) in arten.enumerated() {
            let ort = try mitte("Fläche A", bereit(nummer))
            punkt(ort).press(forDuration: 2.5)
            let stand = try bis("Ende der Runde \(nummer)", 40) { $0.davor.count > nummer }, runde = stand.davor[nummer]
            drucke(runde, stand)
            XCTAssertEqual(runde.beruehrungen.filter { $0.flaeche == "Fläche A" }.count, 1, "Der Finger kam nicht an, \(art)")
            XCTAssertTrue(runde.lagDabei, "Es geschah erst nach dem Finger, damit ist nichts gezeigt, \(art)")
            XCTAssertEqual(runde.gezaehlt["Fläche A"] ?? 0, art == .nachsichtig ? 1 : streng, "\(lage) \(art)")
            XCTAssertEqual(runde.haengend, [], "Eine Fläche glaubt, der Finger liege noch")
        }
    }

    func test10Ruhig() throws { try liegend(.ruhig, streng: 1) }
    func test11BlattZu() throws { try liegend(.blattZu) }
    func test12BlattSofortZu() throws { try liegend(.blattSofortZu) }
    func test13BlattZuUndNeues() throws { try liegend(.blattZuUndNeues) }
    func test14SeiteDarueber() throws { try liegend(.seiteDarueber) }
    func test15BlattDarueber() throws { try liegend(.blattDarueber) }
    func test16FrageDarueber() throws { try liegend(.frageDarueber) }
    func test17FensterDarueber() throws { try liegend(.fensterDarueber) }
    func test18FlaecheWeg() throws { try liegend(.flaecheWeg) }
    func test19FlaecheVersteckt() throws { try liegend(.flaecheVersteckt) }
    func test20FlaecheTaub() throws { try liegend(.flaecheTaub) }
    func test21AndereWurzel() throws { try liegend(.andereWurzel) }

    /// Der Finger geht weg, während das Blatt noch zugeht. Meldet iOS das Loslassen dann nicht, darf der Tipp trotzdem nicht verloren gehen.
    func test23LosWaehrendDasBlattZugeht() throws {
        for lage in [Lage.blattZu, .seiteDarueber] {
            starte(lage)
            let da = try bereit()
            try punkt(mitte("Fläche A", da)).press(forDuration: 0.8)
            let stand = try bis("Ende der Runde", 40) { !$0.davor.isEmpty }, runde = stand.davor[0]
            drucke(runde, stand, "kurz")
            XCTAssertTrue(runde.lagDabei, "Es geschah erst nach dem Finger, damit ist nichts gezeigt")
            XCTAssertEqual(runde.gezaehlt["Fläche A"] ?? 0, 1, "\(lage)")
            XCTAssertEqual(runde.haengend, [])
            app.terminate()
        }
    }

    /// Auf dem Blatt liegen zwei Finger, einer je Fläche, und es geht zu.
    func test22BlattZuMitZweiFingern() throws {
        let weg = try gefundenerWeg()
        starte(.blattZu)
        let da = try bereit()
        try spiele([Finger(mitte("Fläche A", da), 0.1, 2.6), Finger(mitte("Fläche B", da), 0.3, 2.6)], jederFuerSich: weg)
        let stand = try bis("Ende der Runde", 40) { !$0.davor.isEmpty }, runde = stand.davor[0]
        drucke(runde, stand, "zwei Finger")
        XCTAssertTrue(runde.beruehrungen.contains { $0.flaeche == "Fläche B" }, "Der zweite Finger kam nicht an")
        XCTAssertTrue(runde.lagDabei, "Es geschah erst nach den Fingern")
        XCTAssertEqual(runde.gezaehlt["Fläche A"] ?? 0, runde.beruehrungen.filter { $0.flaeche == "Fläche A" }.count)
        XCTAssertEqual(runde.gezaehlt["Fläche B"] ?? 0, 0)
        XCTAssertEqual(runde.haengend, [])
    }

    // MARK: Der Finger wandert

    private func wandernd(_ lage: Lage, _ schritte: [(art: Strenge, punkte: Double, soll: ClosedRange<Int>)]) throws {
        starte(lage, schritte.map(\.art))
        for (nummer, schritt) in schritte.enumerated() {
            let ort = try mitte("Fläche A", bereit(nummer))
            punkt(ort).press(forDuration: 0.2, thenDragTo: punkt(CGPoint(x: ort.x, y: ort.y + schritt.punkte)), withVelocity: .slow, thenHoldForDuration: 0.2)
            let stand = try bis("Ende der Runde \(nummer)", 40) { $0.davor.count > nummer }, runde = stand.davor[nummer]
            drucke(runde, stand, String(format: "%.0f Punkte, gerollt %.0f", schritt.punkte, runde.gerollt))
            XCTAssertEqual(runde.beruehrungen.filter { $0.flaeche == "Fläche A" }.count, 1, "Der Finger kam nicht an")
            XCTAssertTrue(schritt.soll.contains(runde.gezaehlt["Fläche A"] ?? 0), "\(lage) \(schritt.art) \(schritt.punkte): \(runde.gezaehlt)")
            XCTAssertEqual(runde.haengend, [])
        }
    }

    /// 5 Punkte nehmen einer nachsichtigen Fläche den Finger nie weg, auch nicht in einem Feld, das rollt. Weit weggezogen zählt nichts.
    func test30Rollfeld() throws {
        try wandernd(.rollfeld, [(.nachsichtig, 5, 1...1), (.streng, 5, 0...1), (.nachsichtig, 60, 0...0), (.streng, 60, 0...0)])
    }

    /// Zum Vergleich ein gewöhnliches Feld von Apple, wie es in fremden Seiten vorkommt.
    /// Nimmt es den Finger beim Rollen schon nach wenigen Punkten weg, zählt die nachsichtige Fläche das. Ob es so ist, wird hier gemessen.
    func test31FremdesRollfeld() throws {
        try wandernd(.fremdesRollfeld, [(.nachsichtig, 5, 1...1), (.streng, 5, 0...1), (.nachsichtig, 60, 0...1), (.streng, 60, 0...0)])
    }

    /// Ein Blatt lässt sich nach unten wegziehen. Nimmt es dabei den Finger? Auch das wird gemessen.
    func test32BlattSchieben() throws {
        try wandernd(.blattSchieben, [(.nachsichtig, 5, 1...1), (.nachsichtig, 60, 0...1), (.streng, 60, 0...0)])
    }

    // MARK: Darunter

    /// Was verdeckt ist, nimmt nichts an. Drei Finger, genau dort, wo darunter die Flächen liegen.
    private func darunter(_ lage: Lage) throws {
        starte(lage)
        let da = try bereit()
        let orte = try ["Fläche A", "Fläche B", "Fläche C"].map { try mitte($0, da) }
        punkt(orte[2]).tap()
        // Solange es noch hereinkommt, kann iOS einen Finger verschlucken. Eine feste Pause reichte auf einem langsamen Mac nicht.
        try bis("ganz da", 40) { $0.jetzt.steht }
        Thread.sleep(forTimeInterval: 1)
        try spiele(orte.enumerated().map { Finger($1, 0.1 + 0.6 * Double($0), 0.2 + 0.6 * Double($0)) }, jederFuerSich: false)
        let stand = try bis("Ende der Runde", 60) { !$0.davor.isEmpty }, runde = stand.davor[0]
        drucke(runde, stand)
        let bedeckt = runde.beruehrungen.filter(\.bedeckt)
        XCTAssertEqual(bedeckt.count, 3, "Die drei Finger kamen nicht an, solange etwas darüber lag")
        XCTAssertEqual(bedeckt.map(\.flaeche), ["", "", ""])
        XCTAssertEqual(runde.gezaehlt, ["Fläche C": 1], "Nur der Finger davor zählt")
    }

    func test40UnterSeite() throws { try darunter(.unterSeite) }
    func test41UnterBlatt() throws { try darunter(.unterBlatt) }
    func test42UnterFrage() throws { try darunter(.unterFrage) }
    func test43UnterFenster() throws { try darunter(.unterFenster) }

    // MARK: Zeit, Rand, Vorlesen

    /// Fläche C lässt A und B 1,5 Sekunden ruhen, dann hängt die App 2,5 Sekunden. Die Finger dazwischen erfährt sie erst danach.
    ///
    /// Pausen zwischen Fingern in einem Auftrag spielt XCTest nicht mit, sie folgen gleich aufeinander. Darum ist der letzte Finger ein eigener Auftrag.
    func test50Haenger() throws {
        starte(.haengt)
        let da = try bereit(), a = try mitte("Fläche A", da), b = try mitte("Fläche B", da), c = try mitte("Fläche C", da)
        try spiele([Finger(c, 0.1, 0.2), Finger(a, 0.3, 0.4), Finger(b, 0.5, 0.6)], jederFuerSich: false)
        try bis("App läuft wieder", 30) { $0.jetzt.beruehrungen.count >= 3 && !$0.jetzt.beruehrungen.contains { $0.ende.isEmpty } }
        punkt(b).tap()
        let stand = try bis("Ende der Runde", 60) { !$0.davor.isEmpty }, runde = stand.davor[0], finger = runde.beruehrungen
        drucke(runde, stand)
        XCTAssertEqual(finger.map(\.flaeche), ["Fläche C", "Fläche A", "Fläche B", "Fläche B"])
        guard finger.count == 4 else { return }
        // Zuerst, ob der Zeitplan stimmte. Sonst zeigt der Rest nichts.
        let ruhtAb = finger[0].bis ?? 0
        XCTAssertLessThan(finger[2].auf - ruhtAb, 1.4, "Der dritte Finger sollte in der Ruhe aufsetzen")
        XCTAssertGreaterThan(finger[3].auf - ruhtAb, 1.6, "Der vierte Finger sollte nach der Ruhe aufsetzen")
        print(String(format: "FP-WERKZEUG Hänger: Die späteste Meldung war %.2f s alt", finger.map(\.spaet).max() ?? 0))
        XCTAssertGreaterThan(finger[2].spaet, 0.5, "Der dritte Finger kam nicht verspätet an, dann ist hier nichts geprüft")
        XCTAssertEqual(runde.gezaehlt["Fläche A"], 1, "Nachsichtig zählt immer")
        XCTAssertEqual(runde.gezaehlt["Fläche B"], 1, "Der Finger aus der Ruhe zählt nicht, der danach schon")
    }

    func test51Vorlesen() throws {
        starte(.vorlesen)
        let stand = try bis("Ende der Runde", 40) { !$0.davor.isEmpty }
        drucke(stand.davor[0], stand)
        XCTAssertEqual(stand.davor[0].gezaehlt, ["Fläche A": 1, "Fläche B": 1])
    }

    /// Ganz unten wartet iOS auf eigene Wischbewegungen. Wie spät erfährt die Fläche dort vom Finger?
    func test52UntererRand() throws {
        starte(.rand, [.nachsichtig, .streng])
        for nummer in 0..<2 {
            let ort = try mitte("Fläche A", bereit(nummer), unten: nummer == 0 ? 20 : 0)
            punkt(ort).tap()
            let stand = try bis("Ende der Runde \(nummer)", 40) { $0.davor.count > nummer }, runde = stand.davor[nummer]
            drucke(runde, stand)
            print(String(format: "FP-WERKZEUG Unterer Rand: Meldung nach %.0f ms", (runde.beruehrungen.first?.spaet ?? -1) * 1000))
            XCTAssertEqual(runde.gezaehlt["Fläche A"], 1)
        }
    }

    // MARK: Mehrere Finger

    /// Ein Finger liegt woanders, auf einer Fläche, im Leeren oder auf derselben. Der andere zählt trotzdem.
    func test60ZweiterFingerWoanders() throws {
        let weg = try gefundenerWeg()
        starte(.zweiFinger)
        var stand = try bereit()
        let a = try mitte("Fläche A", stand), b = try mitte("Fläche B", stand), neben = try mitte("Fläche A", stand, rechts: 30, unten: 8)
        let leer = CGPoint(x: a.x, y: (a.y + b.y) / 2)
        for (was, ruht, tippt) in [("B liegt, A tippt", b, a), ("A liegt, B tippt", a, b), ("im Leeren liegt einer, A tippt", leer, a), ("A liegt, A tippt", neben, a)] {
            let davor = stand.jetzt.beruehrungen.count
            try spiele([Finger(ruht, 0.1, 1.6), Finger(tippt, 0.6, 0.8)], jederFuerSich: weg)
            stand = try ruhe(mehrAls: davor)
            let neue = stand.jetzt.beruehrungen[davor...]
            XCTAssertGreaterThanOrEqual(neue.count, 2, "\(was): Der zweite Finger kam nicht an")
            XCTAssertTrue(neue.allSatisfy { $0.ende == "los" }, "\(was): iOS nahm einen Finger weg")
            pruefeZaehlung(stand, was)
        }
        drucke(stand.jetzt, stand)
    }

    /// 52 Zahlen, vier Geschwindigkeiten, die Finger überlappen sich, auch zwei auf derselben Taste.
    func test61Zeichen() throws {
        let weg = try gefundenerWeg()
        starte(.zeichen)
        let da = try bereit()
        let zahlen = ["12", "105", "47", "258", "90", "36", "4,5", "0,55", "12", "3,25", "10,5", "0,05", "7,5"]
        var fertig = 0, wieGeplant = 0
        for (abstand, liegt) in [(0.08, 0.12), (0.05, 0.11), (0.12, 0.16), (0.06, 0.04)] {
            for geplant in zahlen {
                // Der nächste Daumen trifft nie genau dieselbe Stelle.
                let finger = try geplant.enumerated().map { stelle, zeichen in
                    let ab = 0.1 + abstand * Double(stelle)
                    return Finger(try mitte(String(zeichen), da, rechts: stelle % 2 == 0 ? -14 : 14), ab, ab + liegt)
                }
                try spiele(finger, jederFuerSich: weg)
                let bisher = fertig, stand = try bis("Zahl Nummer \(bisher + 1)", 20) { $0.zahlen.count > bisher }
                // Bleibt mitten in der Zahl eine Pause, werden zwei daraus. Beide müssen trotzdem stimmen.
                let neue = stand.zahlen[bisher...], text = neue.map(\.text).joined(), soll = neue.map(\.soll).joined()
                XCTAssertEqual(text, soll, "\(geplant), alle \(abstand) s, je \(liegt) s: Die Flächen machten etwas anderes daraus, als die Finger trafen")
                if text == geplant {
                    wieGeplant += 1
                } else {
                    print("FP-WERKZEUG Zeichen, alle \(abstand) s: geplant \(geplant), Finger laut iOS \(soll), Flächen \(text)")
                }
                fertig = stand.zahlen.count
            }
        }
        XCTAssertGreaterThanOrEqual(fertig, 52)
        print("FP-WERKZEUG Zeichen: \(fertig) Zahlen, \(wieGeplant) davon kamen so an wie geplant")
    }
}
