import UIKit
import XCTest
@testable import Fingerprobe

/// Spielt jede Lage einmal ganz durch, mit einem nachgemachten iOS. So steht fest, dass die App von selbst weiterkommt, bevor ein Mac sie sieht.
@MainActor
final class BuehneTests: XCTestCase {
    /// Eine Bühne, und einer, der sie bedient wie später XCTest.
    @MainActor
    private final class Spieler {
        let szene = UIWindowScene()
        let buehne: Buehne
        let datei: String
        /// Bricht iOS einen Finger ab, dessen Fläche verschwindet, oder sagt es einfach nichts mehr?
        let brichtAb: Bool

        init(_ lage: Lage, _ arten: [Strenge], brichtAb: Bool = true) {
            datei = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json").path
            self.brichtAb = brichtAb
            buehne = Buehne(szene, ["FP_LAGE": lage.rawValue, "FP_ARTEN": arten.map(\.rawValue).joined(separator: ","), "FP_DATEI": datei])
            buehne.beginne()
        }

        var stand: Stand? { FileManager.default.contents(atPath: datei).flatMap { try? JSONDecoder().decode(Stand.self, from: $0) } }

        func bis(_ was: String, _ stimmt: (Stand) -> Bool) async throws -> Stand {
            for _ in 0..<400 {
                if let stand, stimmt(stand) { return stand }
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            throw XCTestError(.timeoutWhileWaiting, userInfo: ["was": "\(was): \(String(describing: stand))"])
        }

        func finger(_ stand: Stand, _ flaeche: String) -> UITouch {
            let ort = stand.orte[flaeche] ?? [0, 0, 0, 0], finger = UITouch()
            finger.imFenster = CGPoint(x: ort[0] + ort[2] / 2, y: ort[1] + ort[3] / 2)
            return finger
        }

        func melde(_ finger: UITouch, _ phase: UITouch.Phase, stempel: Double? = nil) {
            finger.phase = phase
            finger.timestamp = stempel ?? ProcessInfo.processInfo.systemUptime
            if phase == .began {
                let oberstes = szene.windows.filter { !$0.isHidden }.max { $0.windowLevel.rawValue < $1.windowLevel.rawValue }
                finger.window = oberstes
                finger.view = oberstes?.hitTest(finger.imFenster, with: nil)
            }
            let ereignis = UIEvent()
            ereignis.allTouches = [finger]
            finger.window?.sendEvent(ereignis)
            switch phase {
            case .began: finger.view?.touchesBegan([finger], with: ereignis)
            case .moved: finger.view?.touchesMoved([finger], with: ereignis)
            case .ended: finger.view?.touchesEnded([finger], with: ereignis)
            default: finger.view?.touchesCancelled([finger], with: ereignis)
            }
        }

        func liege(_ finger: UITouch, _ sekunden: Double) async throws {
            melde(finger, .began)
            try await Task.sleep(nanoseconds: UInt64(sekunden * 1e9))
            guard finger.view?.window == nil else { return melde(finger, .ended) }
            if brichtAb { melde(finger, .cancelled) }
        }

        func tippe(_ finger: UITouch) async throws { try await liege(finger, 0.05) }
    }

    /// Alle Lagen mit liegendem Finger zugleich, in beiden Arten, und beide Annahmen über iOS.
    func testLiegend() async throws {
        let lagen = Lage.allCases.prefix { $0 != .rollfeld }
        XCTAssertEqual(lagen.count, 12)
        try await withThrowingTaskGroup(of: Void.self) { gruppe in
            for lage in lagen {
                for brichtAb in [true, false] {
                    gruppe.addTask { @MainActor in
                        let spieler = Spieler(lage, [.nachsichtig, .streng], brichtAb: brichtAb)
                        for runde in 0..<2 {
                            let da = try await spieler.bis("bereit") { $0.runde == runde && $0.bereit }
                            try await spieler.liege(spieler.finger(da, "Fläche A"), 1.2)
                            let danach = try await spieler.bis("Runde zu Ende") { $0.davor.count > runde }.davor[runde], was = "\(lage) \(danach.art) \(brichtAb)"
                            XCTAssertEqual(danach.gezaehlt["Fläche A"] ?? 0, runde == 0 || lage == .ruhig ? 1 : 0, was)
                            XCTAssertEqual(danach.beruehrungen.map(\.flaeche), ["Fläche A"], was)
                            XCTAssertEqual(danach.haengend, [], was)
                            XCTAssertTrue(danach.lagDabei, was)
                            XCTAssertTrue(danach.zeilen.contains { $0.contains("jetzt: \(lage.rawValue)") }, was)
                        }
                        let ende = try await spieler.bis("fertig") { $0.fertig }
                        XCTAssertEqual(ende.runde, 2)
                    }
                }
            }
            try await gruppe.waitForAll()
        }
    }

    /// Zwei Runden: In der zweiten darf von der Decke der ersten nichts übrig sein.
    func testDarunter() async throws {
        for lage in Lage.allCases where lage.istDarunter {
            let spieler = Spieler(lage, [.nachsichtig, .nachsichtig])
            for nummer in 0..<2 {
                let da = try await spieler.bis("bereit") { $0.runde == nummer && $0.bereit }
                try await spieler.tippe(spieler.finger(da, "Fläche C"))
                try await Task.sleep(nanoseconds: 700_000_000)
                for name in ["Fläche A", "Fläche B", "Fläche C"] { try await spieler.tippe(spieler.finger(da, name)) }
                let runde = try await spieler.bis("zu Ende") { $0.davor.count > nummer }.davor[nummer]
                XCTAssertEqual(runde.gezaehlt, ["Fläche C": 1], "\(lage)")
                XCTAssertTrue(runde.steht, "\(lage)")
                XCTAssertEqual(runde.beruehrungen.map(\.bedeckt), [false, true, true, true], "\(lage)")
                XCTAssertEqual(runde.beruehrungen.map(\.flaeche), ["Fläche C", "", "", ""], "\(lage)")
            }
        }
    }

    /// Setzt XCTest einen Finger doppelt auf, geschieht es trotzdem nur einmal.
    func testGeschiehtNurEinmal() async throws {
        let spieler = Spieler(.ruhig, [.nachsichtig]), da = try await spieler.bis("bereit") { $0.bereit }
        for _ in 0..<2 { try await spieler.tippe(spieler.finger(da, "Fläche A")) }
        let runde = try await spieler.bis("zu Ende") { !$0.davor.isEmpty }.davor[0]
        XCTAssertEqual(runde.gezaehlt, ["Fläche A": 2])
        XCTAssertEqual(runde.zeilen.filter { $0.contains("jetzt: ruhig") }.count, 1)
    }

    func testWandern() async throws {
        for lage in [Lage.rollfeld, .fremdesRollfeld, .blattSchieben, .rand] {
            let spieler = Spieler(lage, [.nachsichtig, .streng])
            for runde in 0..<2 {
                let da = try await spieler.bis("bereit") { $0.runde == runde && $0.bereit }, finger = spieler.finger(da, "Fläche A")
                spieler.melde(finger, .began)
                finger.imFenster.y += 5
                spieler.melde(finger, .moved)
                spieler.melde(finger, .ended)
                let danach = try await spieler.bis("zu Ende") { $0.davor.count > runde }.davor[runde]
                XCTAssertEqual(danach.gezaehlt, ["Fläche A": 1], "\(lage)")
                XCTAssertEqual(danach.beruehrungen.first?.gewandert ?? 0, 5, accuracy: 0.001)
            }
        }
    }

    func testVorlesenUndHaenger() async throws {
        let vor = try await Spieler(.vorlesen, [.nachsichtig]).bis("zu Ende") { !$0.davor.isEmpty }
        XCTAssertEqual(vor.davor[0].gezaehlt, ["Fläche A": 1, "Fläche B": 1])
        let spieler = Spieler(.haengt, [.nachsichtig]), da = try await spieler.bis("bereit") { $0.bereit }
        try await spieler.tippe(spieler.finger(da, "Fläche C"))
        // Gleich danach hängt die App. Von diesen beiden Fingern aus der Ruhe erfährt sie erst, wenn sie wieder läuft.
        let damals = ProcessInfo.processInfo.systemUptime + 0.3
        try await Task.sleep(nanoseconds: 2_700_000_000)
        for name in ["Fläche A", "Fläche B"] {
            let finger = spieler.finger(da, name)
            spieler.melde(finger, .began, stempel: damals)
            spieler.melde(finger, .ended)
        }
        let mitten = try await spieler.bis("beide da") { $0.jetzt.beruehrungen.count == 3 }
        XCTAssertNil(mitten.jetzt.gezaehlt["Fläche B"])
        try await spieler.tippe(spieler.finger(da, "Fläche B"))
        let ende = try await spieler.bis("zu Ende") { !$0.davor.isEmpty }.davor[0]
        XCTAssertEqual(ende.gezaehlt, ["Fläche A": 1, "Fläche B": 1, "Fläche C": 1])
        XCTAssertGreaterThan(ende.beruehrungen.map(\.spaet).max() ?? 0, 2)
        XCTAssertTrue(ende.zeilen.contains { $0.contains("App läuft wieder") })
    }

    func testZeichenUndZweiFinger() async throws {
        let spieler = Spieler(.zeichen, [.nachsichtig]), da = try await spieler.bis("bereit") { $0.bereit }
        for zahl in ["0,5", "77"] {
            for zeichen in zahl { try await spieler.tippe(spieler.finger(da, String(zeichen))) }
            try await Task.sleep(nanoseconds: 800_000_000)
        }
        let zahlen = try await spieler.bis("zwei Zahlen") { $0.zahlen.count == 2 }.zahlen
        XCTAssertEqual(zahlen, [Zahl(text: "0,5", soll: "0,5"), Zahl(text: "77", soll: "77")])
        let zwei = Spieler(.zweiFinger, [.nachsichtig]), dort = try await zwei.bis("bereit") { $0.bereit }
        let a = zwei.finger(dort, "Fläche A"), b = zwei.finger(dort, "Fläche B")
        zwei.melde(b, .began)
        zwei.melde(a, .began)
        zwei.melde(a, .ended)
        zwei.melde(b, .ended)
        let danach = try await zwei.bis("beide oben") { $0.jetzt.beruehrungen.filter { !$0.ende.isEmpty }.count == 2 }
        XCTAssertEqual(danach.jetzt.gezaehlt, ["Fläche A": 1, "Fläche B": 1])
        XCTAssertFalse(danach.fertig)
    }
}
