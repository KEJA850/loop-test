import UIKit
@testable import Fingerprobe

/// Ein Fenster mit einer Seite, auf der Flächen liegen. Der Test spielt iOS und verteilt die Finger selbst.
@MainActor
final class Spielwelt {
    final class Zeit: @unchecked Sendable {
        var wach = 1000.0
        /// Um so viel ist die Laufzeit voraus, weil das iPhone einmal schlief.
        var geschlafen = 5000.0
    }

    let zeit = Zeit()
    let szene = UIWindowScene()
    let uhr: Fingeruhr
    let buch: Meldebuch
    let fenster: Meldefenster
    let seite = UIView(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
    private var liegend: [UITouch] = []

    init() {
        let zeit = zeit
        uhr = Fingeruhr(laufzeit: { zeit.wach + zeit.geschlafen }, wachzeit: { zeit.wach })
        buch = Meldebuch(uhr)
        fenster = Meldefenster(szene, "Haupt", buch)
        fenster.addSubview(seite)
    }

    func flaeche(_ name: String, _ strenge: Strenge, _ rahmen: CGRect = CGRect(x: 100, y: 200, width: 200, height: 60), auf: UIView? = nil) -> Fingerknopf {
        let knopf = Fingerknopf(name, Fingerregel(strenge), uhr: uhr, empfaenger: buch) { [buch] in buch.zaehle(name) }
        knopf.frame = rahmen
        (auf ?? seite).addSubview(knopf)
        return knopf
    }

    func mal(_ name: String = "A") -> Int { buch.runde.gezaehlt[name] ?? 0 }

    // MARK: iOS spielen

    func finger(_ x: Double, _ y: Double) -> UITouch {
        let finger = UITouch()
        finger.imFenster = CGPoint(x: x, y: y)
        return finger
    }

    func auf(_ alle: UITouch..., vor: Double = 0) {
        for finger in alle {
            finger.phase = .began
            finger.timestamp = zeit.wach - vor
            finger.window = fenster
            finger.view = fenster.hitTest(finger.imFenster, with: nil)
        }
        // Wie iOS: Ohne isMultipleTouchEnabled erfährt eine Ansicht nichts von einem zweiten Finger.
        for finger in alle {
            guard let ansicht = finger.view else { continue }
            if !ansicht.isMultipleTouchEnabled, liegend.contains(where: { $0.view === ansicht }) { finger.view = nil }
            liegend.append(finger)
        }
        verteile(alle)
    }

    func nach(_ finger: UITouch, _ x: Double, _ y: Double) {
        finger.phase = .moved
        finger.imFenster = CGPoint(x: x, y: y)
        verteile([finger])
    }

    func los(_ alle: UITouch..., phase: UITouch.Phase = .ended) {
        for finger in alle {
            finger.phase = phase
            finger.timestamp = zeit.wach
            liegend.removeAll { $0 === finger }
        }
        verteile(alle)
    }

    private func verteile(_ alle: [UITouch]) {
        let ereignis = UIEvent()
        ereignis.allTouches = Set(alle)
        fenster.sendEvent(ereignis)
        for finger in alle {
            switch finger.phase {
            case .began: finger.view?.touchesBegan([finger], with: ereignis)
            case .moved: finger.view?.touchesMoved([finger], with: ereignis)
            case .ended: finger.view?.touchesEnded([finger], with: ereignis)
            case .cancelled: finger.view?.touchesCancelled([finger], with: ereignis)
            case .stationary: break
            }
        }
    }
}
