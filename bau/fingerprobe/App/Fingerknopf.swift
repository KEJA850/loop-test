import UIKit

/// Was ein Finger auf einer Fläche tat. Jede Fläche meldet alles an denselben Empfänger.
@MainActor
protocol Fingerempfaenger: AnyObject {
    /// Eine Nummer je Finger, solange er liegt, für alle Flächen dieselbe Zählung.
    func nummer(_ finger: UITouch) -> Int
    func aufgesetzt(_ knopf: Fingerknopf, _ finger: Int, um: Double?)
    func weggezogen(_ knopf: Fingerknopf, _ finger: Int)
    func geendet(_ knopf: Fingerknopf, _ finger: Int?, _ urteil: Urteil)
    /// Alles, was iOS der Fläche sagt, nur zum Aufschreiben.
    func notiere(_ knopf: Fingerknopf, _ text: String)
}

/// Eine Fläche, die ihre Finger selbst bekommt: aufsetzen, wegziehen, loslassen, abbrechen, vorlesen.
///
/// Liegt etwas darüber, trifft iOS sie gar nicht erst. Zählt ein Finger, ruft sie `tue` selbst, und zwar bevor der Empfänger es erfährt.
final class Fingerknopf: UIView {
    let name: String
    var regel: Fingerregel
    var istFrei = true {
        didSet { zeichne() }
    }

    private struct Lieger {
        var nummer: Int
        var spur: Fingerspur
        /// Alles in Punkten des Fensters
        var beginn: CGPoint
        var ort: CGPoint
        /// Wo die Fläche beim Aufsetzen lag
        var flaeche: CGRect
    }

    private let uhr: Fingeruhr
    private let tue: () -> Void
    private weak var empfaenger: (any Fingerempfaenger)?
    private var liegend: [ObjectIdentifier: Lieger] = [:]
    private let schrift = UILabel(frame: .zero)

    init(_ name: String, _ regel: Fingerregel, uhr: Fingeruhr, empfaenger: any Fingerempfaenger, tue: @escaping () -> Void) {
        self.name = name
        self.regel = regel
        self.uhr = uhr
        self.empfaenger = empfaenger
        self.tue = tue
        super.init(frame: .zero)
        // Zwei Finger auf derselben Fläche zählen beide.
        isMultipleTouchEnabled = true
        isAccessibilityElement = true
        accessibilityLabel = name
        accessibilityIdentifier = name
        schrift.text = name
        schrift.textAlignment = .center
        addSubview(schrift)
        zeichne()
    }

    required init?(coder: NSCoder) { return nil }

    var liegtEiner: Bool { !liegend.isEmpty }

    override func layoutSubviews() {
        super.layoutSubviews()
        schrift.frame = bounds
    }

    private func zeichne() {
        backgroundColor = istFrei ? (regel.strenge == .streng ? .systemBlue : .systemOrange) : .systemGray
        accessibilityTraits = istFrei ? .button : [.button, .notEnabled]
    }

    // MARK: Finger

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for finger in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            let ort = finger.location(in: nil), nummer = empfaenger?.nummer(finger) ?? 0
            let um = uhr.moment(finger.timestamp)
            liegend[ObjectIdentifier(finger)] = Lieger(
                nummer: nummer, spur: Fingerspur(aufgesetzt: um), beginn: ort, ort: ort, flaeche: convert(bounds, to: nil)
            )
            empfaenger?.notiere(self, "touchesBegan Finger \(nummer)")
            empfaenger?.aufgesetzt(self, nummer, um: um)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for finger in touches {
            merke(finger, ObjectIdentifier(finger))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        beende(touches, .losgelassen, "touchesEnded")
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        beende(touches, .weggenommen, "touchesCancelled")
    }

    private func merke(_ finger: UITouch, _ kennung: ObjectIdentifier) {
        guard var lieger = liegend[kennung] else { return }
        lieger.ort = finger.location(in: nil)
        let x = Double(lieger.ort.x - lieger.beginn.x), y = Double(lieger.ort.y - lieger.beginn.y)
        lieger.spur.gewandert = max(lieger.spur.gewandert, (x * x + y * y).squareRoot())
        let neuDaneben = !lieger.spur.warDaneben && !bounds.contains(finger.location(in: self))
        lieger.spur.warDaneben = lieger.spur.warDaneben || neuDaneben
        liegend[kennung] = lieger
        if neuDaneben { empfaenger?.weggezogen(self, lieger.nummer) }
    }

    private func beende(_ touches: Set<UITouch>, _ ende: Fingerende, _ meldung: String) {
        for finger in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            let kennung = ObjectIdentifier(finger)
            guard let davor = liegend[kennung] else {
                empfaenger?.notiere(self, meldung + ", der Finger war schon zu Ende")
                continue
            }
            empfaenger?.notiere(self, meldung + " Finger \(davor.nummer)")
            // Bei einem Abbruch gilt der letzte Ort davor. Was iOS dann noch nennt, kann schon zu einer verschobenen Fläche gehören.
            if ende == .losgelassen { merke(finger, kennung) }
            entscheide(kennung, ende)
        }
    }

    private func entscheide(_ kennung: ObjectIdentifier, _ ende: Fingerende) {
        guard let lieger = liegend.removeValue(forKey: kennung) else { return }
        let sichtbar = istFrei && liegtObenauf(lieger.ort)
        schliesse(lieger.nummer, regel.urteil(lieger.spur, ende, drauf: lieger.flaeche.contains(lieger.ort), sichtbar: sichtbar))
    }

    private func schliesse(_ finger: Int?, _ urteil: Urteil) {
        if urteil.ja { tue() }
        empfaenger?.geendet(self, finger, urteil)
    }

    // MARK: Verdeckt oder weg

    /// Ob der Finger gerade diese Fläche träfe. Fragt auch die Fenster darüber.
    private func liegtObenauf(_ ort: CGPoint) -> Bool {
        guard let window, let getroffen = window.hitTest(ort, with: nil), getroffen === self || getroffen.isDescendant(of: self) else { return false }
        let alle = window.windowScene?.windows ?? [], eigenes = alle.firstIndex { $0 === window } ?? alle.count
        return !alle.enumerated().contains { stelle, anderes in
            let hoeher = anderes.windowLevel.rawValue - window.windowLevel.rawValue
            guard hoeher > 0 || (hoeher == 0 && stelle > eigenes) else { return false }
            // Versteckte und durchlässige Fenster trifft hitTest nicht.
            return anderes.hitTest(anderes.convert(ort, from: window), with: nil) != nil
        }
    }

    /// Schließt jemand das Blatt, während ein Finger liegt, weiß niemand, ob iOS ihn noch zu Ende meldet. Darum ist er hier zu Ende.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window == nil else { return }
        if liegtEiner { empfaenger?.notiere(self, "didMoveToWindow, kein Fenster mehr") }
        for kennung in liegend.sorted(by: { $0.value.nummer < $1.value.nummer }).map(\.key) {
            entscheide(kennung, .weggenommen)
        }
    }

    /// Rollen und Wegwischen dürfen einer nachsichtigen Fläche den Finger nicht nehmen, solange er liegt.
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard regel.strenge == .nachsichtig, liegtEiner, gestureRecognizer.view !== self else {
            return super.gestureRecognizerShouldBegin(gestureRecognizer)
        }
        empfaenger?.notiere(self, "gestureRecognizerShouldBegin, abgelehnt")
        return false
    }

    // MARK: Vorlesen

    override func accessibilityActivate() -> Bool {
        let mitte = convert(CGPoint(x: bounds.midX, y: bounds.midY), to: nil)
        empfaenger?.notiere(self, "accessibilityActivate")
        schliesse(nil, regel.urteilVorlesen(um: uhr.moment(uhr.wachzeit()), sichtbar: istFrei && liegtObenauf(mitte)))
        return true
    }
}

/// Rollt wie jedes andere Feld, nimmt aber einer nachsichtigen Fläche den Finger nicht weg.
final class Rollfeld: UIScrollView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        // Sonst erfährt die Fläche erst nach einer Weile vom Finger.
        delaysContentTouches = false
    }

    required init?(coder: NSCoder) { return nil }

    override func touchesShouldCancel(in view: UIView) -> Bool {
        if let knopf = view as? Fingerknopf, knopf.regel.strenge == .nachsichtig { return false }
        return super.touchesShouldCancel(in: view)
    }
}
