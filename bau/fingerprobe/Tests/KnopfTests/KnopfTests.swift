import UIKit
import XCTest
@testable import Fingerprobe

@MainActor
final class KnopfTests: XCTestCase {
    // MARK: Die Regel

    /// Alles mal alles. Die Erwartung steht hier noch einmal in eigenen Worten.
    func testRegelGanz() {
        for strenge in Strenge.allCases {
            for ende in [Fingerende.losgelassen, .weggenommen] {
                for weite in [0, 5, 10, 10.01, 300, .nan] {
                    for drauf in [true, false] {
                        for sichtbar in [true, false] {
                            for daneben in [true, false] {
                                for (auf, ruhtBis) in [(5.0, nil), (5, 5), (4.99, 5), (nil, 5), (nil, nil), (.nan, 5), (9, .nan)] as [(Double?, Double?)] {
                                    let spur = Fingerspur(aufgesetzt: auf, gewandert: weite, warDaneben: daneben)
                                    let ist = Fingerregel(strenge, ruhtBis: ruhtBis).urteil(spur, ende, drauf: drauf, sichtbar: sichtbar).ja
                                    let nah = weite <= 10 || weite.isNaN, wach = ruhtBis == nil || (auf ?? -1) >= ruhtBis!
                                    let soll = strenge == .streng ? ende == .losgelassen && drauf && sichtbar && !daneben && wach
                                        : ende == .losgelassen ? drauf || nah : drauf && nah
                                    XCTAssertEqual(ist, soll, "\(strenge) \(ende) \(weite) \(drauf) \(sichtbar) \(daneben) \(String(describing: auf)) \(String(describing: ruhtBis))")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Einfach tippen

    func testTippen() {
        for strenge in Strenge.allCases {
            let w = Spielwelt()
            _ = w.flaeche("A", strenge)
            let f = w.finger(200, 230)
            w.auf(f)
            XCTAssertEqual(w.mal(), 0, "Aufsetzen allein zählt nicht")
            w.los(f)
            XCTAssertEqual(w.mal(), 1)
            w.los(f)
            XCTAssertEqual(w.mal(), 1, "Eine zweite Meldung zählt nicht noch einmal")
            w.auf(w.finger(20, 20))
            XCTAssertEqual(w.mal(), 1)
        }
    }

    /// Vom Rand aus 5 Punkte hinaus, weit hinaus, und weit hinaus und zurück.
    func testWandern() {
        for (strenge, wege, soll) in [
            (Strenge.nachsichtig, [(200.0, 263.0)], 1), (.streng, [(200, 263)], 0), (.nachsichtig, [(200, 400)], 0), (.streng, [(200, 400)], 0),
            (.nachsichtig, [(200, 400), (200, 230)], 1), (.streng, [(200, 400), (200, 230)], 0), (.streng, [(280, 230)], 1), (.nachsichtig, [(280, 230)], 1),
        ] {
            let w = Spielwelt()
            _ = w.flaeche("A", strenge)
            let f = w.finger(200, 258)
            w.auf(f)
            for (x, y) in wege { w.nach(f, x, y) }
            w.los(f)
            XCTAssertEqual(w.mal(), soll, "\(strenge) \(wege)")
        }
    }

    /// Der letzte Ort kann erst mit dem Loslassen kommen, ohne dass iOS vorher ein Wandern meldet.
    func testSprungBeimLoslassen() {
        for strenge in Strenge.allCases {
            let w = Spielwelt(), f = w.finger(200, 230)
            _ = w.flaeche("A", strenge)
            w.auf(f)
            f.imFenster = CGPoint(x: 200, y: 600)
            w.los(f)
            XCTAssertEqual(w.mal(), 0, "\(strenge)")
        }
    }

    /// Weit gewandert und zurück, dann nimmt iOS den Finger: Es gilt der weiteste Punkt, nicht der letzte.
    func testWeitUndZurueckDannWeg() {
        for (weite, soll) in [(8.0, 1), (100, 0)] {
            let w = Spielwelt(), f = w.finger(200, 230)
            _ = w.flaeche("A", .nachsichtig)
            w.auf(f)
            w.nach(f, 200 - weite, 230)
            w.nach(f, 200, 230)
            w.los(f, phase: .cancelled)
            XCTAssertEqual(w.mal(), soll, "\(weite)")
        }
    }

    // MARK: Etwas geschieht, während der Finger liegt

    /// Was iOS dem Finger dann meldet, weiß hier niemand. Darum jede Möglichkeit. Nachsichtig zählt immer genau einmal, streng nie.
    func testJedesVerdeckenMitJederMeldung() {
        enum Meldung: CaseIterable { case abbruchDavor, abbruchDanach, endeDanach, abbruchUndEnde, nichts }
        enum Ereignis: CaseIterable { case weg, seiteWeg, darueber, anderesFenster, versteckt, taub, grau, verrutscht }
        for strenge in Strenge.allCases {
            for ereignis in Ereignis.allCases {
                for meldung in Meldung.allCases {
                    // Bleibt die Fläche im Fenster und sagt iOS nichts, liegt der Finger wirklich noch.
                    if meldung == .nichts, ![.weg, .seiteWeg].contains(ereignis) { continue }
                    let w = Spielwelt(), was = "\(strenge) \(ereignis) \(meldung)"
                    let knopf = w.flaeche("A", strenge), f = w.finger(200, 230)
                    w.auf(f)
                    w.zeit.wach += 0.5
                    if meldung == .abbruchDavor { w.los(f, phase: .cancelled) }
                    var decke: UIWindow?
                    switch ereignis {
                    case .weg: knopf.removeFromSuperview()
                    case .seiteWeg: w.seite.removeFromSuperview()
                    case .darueber: w.fenster.addSubview(UIView(frame: w.fenster.bounds))
                    case .anderesFenster:
                        decke = UIWindow(windowScene: w.szene)
                        decke?.windowLevel = .alert
                    case .versteckt: knopf.isHidden = true
                    case .taub: knopf.isUserInteractionEnabled = false
                    case .grau: knopf.istFrei = false
                    case .verrutscht: w.seite.frame.origin.y = 700
                    }
                    switch meldung {
                    case .abbruchDanach: w.los(f, phase: .cancelled)
                    case .endeDanach: w.los(f)
                    case .abbruchUndEnde:
                        w.los(f, phase: .cancelled)
                        w.los(f)
                    case .abbruchDavor, .nichts: break
                    }
                    XCTAssertEqual(w.mal(), strenge == .nachsichtig ? 1 : 0, was)
                    XCTAssertFalse(knopf.liegtEiner, was)
                    _ = decke
                }
            }
        }
    }

    /// Rutscht das Blatt weg und der Finger zittert dabei, ist das kein Wegziehen.
    func testZitternAufEinemRutschendenBlatt() {
        for phase in [UITouch.Phase.ended, .cancelled] {
            let w = Spielwelt(), f = w.finger(200, 230)
            _ = w.flaeche("A", .nachsichtig)
            w.auf(f)
            w.seite.frame.origin.y = 300
            w.nach(f, 201, 231)
            w.los(f, phase: phase)
            XCTAssertEqual(w.mal(), 1, "\(phase)")
        }
    }

    /// Rollt die Fläche mit dem Finger mit, war er nie daneben. Er ist trotzdem weit gewandert, und das zählt bei keiner.
    func testFlaecheWandertMit() {
        for strenge in Strenge.allCases {
            let w = Spielwelt(), f = w.finger(200, 230)
            _ = w.flaeche("A", strenge)
            w.auf(f)
            w.seite.frame.origin.y = 200
            w.nach(f, 200, 430)
            w.los(f)
            XCTAssertEqual(w.mal(), 0, "\(strenge)")
        }
    }

    /// Ein leeres oder durchlässiges Fenster darüber verdeckt nichts, ein Fenster darunter auch nicht.
    func testNurEchteDeckenVerdecken() {
        for (hoehe, versteckt, durchlaessig, soll) in [(2000.0, false, false, 0), (2000, true, false, 1), (2000, false, true, 1), (-1, false, false, 1), (0, false, false, 0)] {
            let w = Spielwelt(), f = w.finger(200, 230)
            _ = w.flaeche("A", .streng)
            w.auf(f)
            let decke = UIWindow(windowScene: w.szene)
            decke.windowLevel = UIWindow.Level(rawValue: hoehe)
            decke.isHidden = versteckt
            decke.isUserInteractionEnabled = !durchlaessig
            w.los(f)
            XCTAssertEqual(w.mal(), soll, "\(hoehe) \(versteckt) \(durchlaessig)")
        }
    }

    /// Die Fläche ruft zuerst selbst, dann erst erfährt es der Empfänger. Und was sie ruft, darf sie selbst wegräumen.
    func testRuftZuerstSelbst() {
        final class Zeuge: Fingerempfaenger {
            var folge: [String] = []
            func nummer(_ finger: UITouch) -> Int { 1 }
            func aufgesetzt(_ knopf: Fingerknopf, _ finger: Int, um: Double?) { folge.append("auf") }
            func weggezogen(_ knopf: Fingerknopf, _ finger: Int) { folge.append("weg") }
            func geendet(_ knopf: Fingerknopf, _ finger: Int?, _ urteil: Urteil) { folge.append("ende " + (urteil.ja ? "ja" : "nein")) }
            func notiere(_ knopf: Fingerknopf, _ text: String) {}
        }
        let w = Spielwelt(), zeuge = Zeuge()
        var ich: Fingerknopf?
        let knopf = Fingerknopf("A", Fingerregel(.nachsichtig), uhr: w.uhr, empfaenger: zeuge) {
            zeuge.folge.append("tue")
            ich?.removeFromSuperview()
        }
        ich = knopf
        knopf.frame = CGRect(x: 100, y: 200, width: 200, height: 60)
        w.seite.addSubview(knopf)
        let f = w.finger(200, 230)
        w.auf(f)
        w.los(f)
        XCTAssertEqual(zeuge.folge, ["auf", "tue", "ende ja"])
    }

    // MARK: Mehrere Finger

    func testZweiFinger() {
        for strenge in Strenge.allCases {
            let w = Spielwelt()
            _ = w.flaeche("A", strenge)
            _ = w.flaeche("B", .streng, CGRect(x: 100, y: 400, width: 200, height: 60))
            let ruht = w.finger(200, 430), f = w.finger(200, 230), g = w.finger(210, 235)
            w.auf(ruht)
            w.auf(f)
            w.auf(g)
            w.los(f)
            XCTAssertEqual(w.mal(), 1)
            w.los(g)
            XCTAssertEqual(w.mal(), 2, "Zwei Finger auf derselben Fläche zählen beide")
            XCTAssertEqual(w.mal("B"), 0)
            w.los(ruht)
            XCTAssertEqual(w.mal("B"), 1)
        }
    }

    /// Zufällige Zahlen mit überlappenden Fingern, auch zwei auf derselben Taste und mehrere in einer Meldung.
    func testZeichenMitUeberlappendenFingern() {
        for saat in UInt64(1)...300 {
            var wuerfel = Wuerfel(saat)
            let w = Spielwelt(), namen = ["1", "2", "3", "4"]
            for (stelle, name) in namen.enumerated() { _ = w.flaeche(name, .streng, CGRect(x: 90 * stelle, y: 300, width: 80, height: 60)) }
            var liegend: [UITouch] = [], getippt = ""
            for _ in 0..<Int.random(in: 1...6, using: &wuerfel) {
                w.zeit.wach += 0.05
                while liegend.count > 1 || Bool.random(using: &wuerfel), !liegend.isEmpty {
                    w.los(liegend.remove(at: Int.random(in: 0..<liegend.count, using: &wuerfel)))
                    w.zeit.wach += 0.01
                }
                let stelle = Int.random(in: 0..<4, using: &wuerfel)
                let f = w.finger(Double(90 * stelle) + Double.random(in: 10...70, using: &wuerfel), 330)
                w.auf(f)
                liegend.append(f)
                getippt += namen[stelle]
            }
            for f in liegend.shuffled(using: &wuerfel) { w.los(f) }
            w.zeit.wach += 1
            w.buch.schliesseZahl()
            XCTAssertEqual(w.buch.zahlen, [Zahl(text: getippt, soll: getippt)], "\(saat)")
        }
    }

    /// Der erste rutscht weg oder wird weggenommen, bevor oder nachdem der zweite aufsetzt. Nur danach zählt er noch.
    func testZeichenDasNichtBleibt() {
        for phase in [UITouch.Phase.ended, .cancelled] {
            for zuerstWeg in [true, false] {
                let w = Spielwelt(), f = w.finger(40, 330), g = w.finger(130, 330)
                for (stelle, name) in ["1", "2"].enumerated() { _ = w.flaeche(name, .streng, CGRect(x: 90 * stelle, y: 300, width: 80, height: 60)) }
                func geheWeg() {
                    f.imFenster.y = 700
                    w.los(f, phase: phase)
                    w.zeit.wach += 0.05
                }
                w.auf(f)
                w.zeit.wach += 0.05
                if zuerstWeg { geheWeg() }
                w.auf(g)
                w.zeit.wach += 0.05
                if !zuerstWeg { geheWeg() }
                w.los(g)
                w.zeit.wach += 1
                w.buch.schliesseZahl()
                let soll = zuerstWeg ? "2" : "12"
                XCTAssertEqual(w.buch.zahlen, [Zahl(text: soll, soll: soll)], "\(phase) \(zuerstWeg)")
            }
        }
    }

    /// Zu Ende ist eine Zahl erst nach einer Pause, und nie, solange ein Finger liegt.
    func testZahlEndetErstNachEinerPause() {
        let w = Spielwelt(), f = w.finger(40, 330)
        _ = w.flaeche("1", .streng, CGRect(x: 0, y: 300, width: 80, height: 60))
        w.auf(f)
        w.zeit.wach += 5
        w.buch.schliesseZahl()
        XCTAssertEqual(w.buch.zahlen, [])
        w.los(f)
        w.zeit.wach += 0.3
        w.buch.schliesseZahl()
        XCTAssertEqual(w.buch.zahlen, [])
        w.zeit.wach += 0.2
        w.buch.schliesseZahl()
        w.buch.schliesseZahl()
        XCTAssertEqual(w.buch.zahlen, [Zahl(text: "1", soll: "1")])
    }

    /// Nimmt iOS den Finger mitten auf der Taste weg, steht das Zeichen nirgends, auch nicht im Maßstab.
    func testWeggenommenesZeichen() {
        let w = Spielwelt(), f = w.finger(40, 330)
        _ = w.flaeche("1", .streng, CGRect(x: 0, y: 300, width: 80, height: 60))
        w.auf(f)
        w.los(f, phase: .cancelled)
        w.zeit.wach += 1
        w.buch.schliesseZahl()
        XCTAssertEqual(w.buch.zahlen, [Zahl(text: "", soll: "")])
    }

    // MARK: Zeit

    /// Der Stempel steht im Schlaf still, die Laufzeit nicht. Eine Zeit aus der Zukunft oder keine Zahl gilt nicht.
    func testFingeruhr() {
        let uhr = Fingeruhr(laufzeit: { 9000 }, wachzeit: { 1000 })
        XCTAssertEqual(uhr.moment(1000), 9000)
        XCTAssertEqual(uhr.moment(998), 8998)
        XCTAssertEqual(uhr.moment(1000.05), 9000, "Ein Hauch in der Zukunft ist jetzt")
        for kaputt in [1001, -1, .nan, .infinity, -Double.infinity] { XCTAssertNil(uhr.moment(kaputt)) }
        XCTAssertNil(Fingeruhr(laufzeit: { .nan }, wachzeit: { 1000 }).moment(1000))
    }

    /// Die App hing. Es zählt, wann der Finger aufsetzte, nicht, wann die Meldung kam.
    func testEchteZeitNachHaenger() {
        for (vor, streng) in [(2.0, 0), (0.4, 1)] {
            let w = Spielwelt(), a = w.flaeche("A", .nachsichtig), b = w.flaeche("B", .streng, CGRect(x: 100, y: 400, width: 200, height: 60))
            let jetzt = w.uhr.laufzeit()
            a.regel.ruhtBis = jetzt + 1.5
            b.regel.ruhtBis = jetzt + 1.5
            w.zeit.wach += 2.5
            let f = w.finger(200, 230), g = w.finger(200, 430)
            w.auf(f, vor: vor)
            w.los(f)
            w.auf(g, vor: vor)
            w.los(g)
            XCTAssertEqual(w.mal(), 1, "Nachsichtig zählt immer")
            XCTAssertEqual(w.mal("B"), streng, "\(vor)")
        }
    }

    // MARK: Vorlesen

    func testVorlesen() {
        for strenge in Strenge.allCases {
            let w = Spielwelt(), a = w.flaeche("A", strenge)
            XCTAssertTrue(a.accessibilityActivate())
            XCTAssertEqual(w.mal(), 1)
            a.regel.ruhtBis = w.uhr.laufzeit() + 1
            _ = a.accessibilityActivate()
            XCTAssertEqual(w.mal(), strenge == .streng ? 1 : 2)
            w.zeit.wach += 1
            _ = a.accessibilityActivate()
            let davor = w.mal()
            XCTAssertEqual(davor, strenge == .streng ? 2 : 3)
            a.istFrei = false
            _ = a.accessibilityActivate()
            a.istFrei = true
            let decke = UIView(frame: w.fenster.bounds)
            w.fenster.addSubview(decke)
            _ = a.accessibilityActivate()
            decke.removeFromSuperview()
            w.seite.removeFromSuperview()
            _ = a.accessibilityActivate()
            XCTAssertEqual(w.mal(), davor, "grau, verdeckt und weg nehmen nichts an")
        }
    }

    // MARK: Rollen

    func testRollfeldNimmtDenFingerNicht() {
        let w = Spielwelt(), feld = Rollfeld(frame: w.seite.frame), geste = UIGestureRecognizer()
        w.seite.addSubview(feld)
        geste.view = feld
        let a = w.flaeche("A", .nachsichtig, auf: feld), b = w.flaeche("B", .streng, CGRect(x: 100, y: 400, width: 200, height: 60), auf: feld)
        XCTAssertFalse(feld.delaysContentTouches)
        XCTAssertFalse(feld.touchesShouldCancel(in: a))
        XCTAssertTrue(feld.touchesShouldCancel(in: b))
        XCTAssertTrue(a.gestureRecognizerShouldBegin(geste), "Ohne Finger darf alles rollen")
        let f = w.finger(200, 230), g = w.finger(200, 430)
        w.auf(f)
        w.auf(g)
        XCTAssertFalse(a.gestureRecognizerShouldBegin(geste))
        XCTAssertTrue(b.gestureRecognizerShouldBegin(geste))
        // Das Feld rollt unter dem Finger weg, der Finger selbst bleibt.
        feld.contentOffset.y = 200
        w.los(f)
        w.los(g)
        XCTAssertEqual(w.mal(), 1)
        XCTAssertEqual(w.mal("B"), 0)
    }

    // MARK: Das Meldebuch selbst

    /// Der Maßstab kommt nur aus dem Fenster. Er stimmt auch, wenn die Fläche nichts täte.
    func testMassstab() {
        let w = Spielwelt()
        _ = w.flaeche("A", .streng)
        let f = w.finger(200, 230), g = w.finger(200, 230), h = w.finger(10, 10)
        w.auf(f, vor: 0.25)
        w.nach(f, 203, 234)
        w.los(f)
        w.auf(g)
        w.los(g, phase: .cancelled)
        w.auf(h)
        let da = w.buch.runde.beruehrungen
        XCTAssertEqual(da.map(\.flaeche), ["A", "A", ""])
        XCTAssertEqual(da.map(\.ende), ["los", "weg", ""])
        XCTAssertEqual(da.map(\.finger), [1, 2, 3])
        XCTAssertEqual(da[0].gewandert, 5, accuracy: 0.001)
        XCTAssertEqual(da[0].spaet, 0.25, accuracy: 0.001)
        XCTAssertEqual(w.buch.runde.losgelassen("A"), 1)
        XCTAssertTrue(w.buch.liegt)
        // Derselbe Finger steht noch einmal als neu in der Meldung.
        w.auf(h)
        XCTAssertEqual(w.buch.runde.beruehrungen.count, 3)
        w.buch.vergissLiegende()
        XCTAssertFalse(w.buch.liegt)
        XCTAssertTrue(w.buch.runde.zeilen.contains { $0.contains("Finger 3: iOS meldete kein Ende") })
    }
}

struct Wuerfel: RandomNumberGenerator {
    private var stand: UInt64
    init(_ saat: UInt64) { stand = saat &* 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        stand &+= 0x9E37_79B9_7F4A_7C15
        var z = stand
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
