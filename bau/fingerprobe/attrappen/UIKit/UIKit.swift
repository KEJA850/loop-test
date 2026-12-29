@_exported import Foundation

// Attrappe, nur zum Prüfen unter Linux. Namen und Typen wie in Apples UIKit, aber nur, was die Probe benutzt.
// Was mit Flächen, Fenstern und Fingern zu tun hat, tut wirklich etwas, damit sich der Fingerknopf ohne Mac prüfen lässt.
// Wie sich iOS verhält, wenn ein Blatt unter dem Finger zugeht, weiß sie nicht. Das spielt jeder Test selbst vor.

@MainActor open class UIResponder: NSObject {
    public nonisolated override init() {}
    open func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {}
    open func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {}
    open func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {}
    open func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {}
}

open class UIColor: NSObject, @unchecked Sendable {
    public static let systemBackground = UIColor(), systemBlue = UIColor(), systemOrange = UIColor(), systemGray = UIColor()
}
public enum NSTextAlignment: Int, Sendable { case left, center, right }
public struct UIAccessibilityTraits: OptionSet, Sendable {
    public let rawValue: UInt64
    public init(rawValue: UInt64) { self.rawValue = rawValue }
    public static let button = UIAccessibilityTraits(rawValue: 1), notEnabled = UIAccessibilityTraits(rawValue: 2)
}

// MARK: Finger

@MainActor open class UITouch: NSObject {
    public enum Phase: Int, Sendable { case began, moved, stationary, ended, cancelled }
    open var phase = Phase.began
    open var timestamp: TimeInterval = 0
    open weak var view: UIView?
    open weak var window: UIWindow?
    /// Nur hier: in Punkten des Fensters
    public var imFenster = CGPoint.zero
    open func location(in view: UIView?) -> CGPoint {
        guard let view else { return imFenster }
        return view.convert(imFenster, from: nil)
    }
}
@MainActor open class UIEvent: NSObject {
    public enum EventType: Int, Sendable { case touches, motion }
    open var type: EventType { .touches }
    open var allTouches: Set<UITouch>?
}
@MainActor open class UIGestureRecognizer: NSObject { open weak var view: UIView? }

// MARK: Ansichten

@MainActor open class UIView: UIResponder {
    public init(frame: CGRect) {
        self.frame = frame
        super.init()
    }
    public required init?(coder: NSCoder) { return nil }
    open var frame: CGRect { didSet { if frame.size != oldValue.size { layoutSubviews() } } }
    /// Nur hier: wie weit der Inhalt verschoben ist
    public var verschiebung = CGPoint.zero
    open var bounds: CGRect { CGRect(origin: verschiebung, size: frame.size) }
    open var backgroundColor: UIColor?
    open var isHidden = false
    open var alpha: CGFloat = 1
    open var isUserInteractionEnabled = true
    open var isMultipleTouchEnabled = false
    open var isAccessibilityElement = false
    open var accessibilityLabel: String?
    open var accessibilityIdentifier: String?
    open var accessibilityTraits: UIAccessibilityTraits = []
    open func accessibilityActivate() -> Bool { false }
    open private(set) weak var superview: UIView?
    open private(set) var subviews: [UIView] = []
    open var window: UIWindow? { superview?.window }

    open func addSubview(_ view: UIView) {
        if view.superview != nil { view.removeFromSuperview() }
        subviews.append(view)
        view.superview = self
        if window != nil { view.meldeFenster() }
    }
    open func removeFromSuperview() {
        guard let superview else { return }
        let hatte = window != nil
        superview.subviews.removeAll { $0 === self }
        self.superview = nil
        if hatte { meldeFenster() }
    }
    fileprivate func meldeFenster() {
        didMoveToWindow()
        subviews.forEach { $0.meldeFenster() }
    }
    open func didMoveToWindow() {}
    open func layoutSubviews() {}
    open func isDescendant(of view: UIView) -> Bool { self === view || superview?.isDescendant(of: view) ?? false }
    open func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool { true }

    fileprivate var ecke: CGPoint {
        guard let superview else { return CGPoint(x: -verschiebung.x, y: -verschiebung.y) }
        let oben = superview.ecke
        return CGPoint(x: oben.x + frame.origin.x - verschiebung.x, y: oben.y + frame.origin.y - verschiebung.y)
    }
    open func convert(_ point: CGPoint, to view: UIView?) -> CGPoint {
        let ziel = view?.ecke ?? .zero
        return CGPoint(x: point.x + ecke.x - ziel.x, y: point.y + ecke.y - ziel.y)
    }
    open func convert(_ point: CGPoint, from view: UIView?) -> CGPoint {
        let quelle = view?.ecke ?? .zero
        return CGPoint(x: point.x + quelle.x - ecke.x, y: point.y + quelle.y - ecke.y)
    }
    open func convert(_ rect: CGRect, to view: UIView?) -> CGRect { CGRect(origin: convert(rect.origin, to: view), size: rect.size) }
    open func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.01, isUserInteractionEnabled, bounds.contains(point) else { return nil }
        for kind in subviews.reversed() {
            if let getroffen = kind.hitTest(kind.convert(point, from: self), with: event) { return getroffen }
        }
        return self
    }
}
@MainActor open class UILabel: UIView {
    public override init(frame: CGRect) {
        super.init(frame: frame)
        // Wie bei Apple: Ein Text nimmt keine Tipps an.
        isUserInteractionEnabled = false
    }
    public required init?(coder: NSCoder) { return nil }
    open var text: String?
    open var textAlignment = NSTextAlignment.left
}
@MainActor open class UIScrollView: UIView {
    public override init(frame: CGRect) { super.init(frame: frame) }
    public required init?(coder: NSCoder) { return nil }
    open var delaysContentTouches = true
    open var contentSize = CGSize.zero
    open var contentOffset: CGPoint { get { verschiebung } set { verschiebung = newValue } }
    open func touchesShouldCancel(in view: UIView) -> Bool { true }
}

// MARK: Fenster und Seiten

@MainActor open class UIWindow: UIView {
    public struct Level: RawRepresentable, Hashable, Sendable {
        public let rawValue: CGFloat
        public init(rawValue: CGFloat) { self.rawValue = rawValue }
        public static let normal = Level(rawValue: 0), alert = Level(rawValue: 2000)
    }
    public init(windowScene: UIWindowScene) {
        self.windowScene = windowScene
        super.init(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        windowScene.windows.append(self)
    }
    public required init?(coder: NSCoder) { return nil }
    open weak var windowScene: UIWindowScene?
    open var windowLevel = Level.normal
    open override var window: UIWindow? { self }
    open var rootViewController: UIViewController? {
        didSet {
            oldValue?.view.removeFromSuperview()
            if let neu = rootViewController?.view {
                neu.frame = bounds
                addSubview(neu)
            }
        }
    }
    open func makeKeyAndVisible() {}
    open func sendEvent(_ event: UIEvent) {}
}
public enum UIModalPresentationStyle: Int, Sendable { case fullScreen, pageSheet }
@MainActor open class UIViewController: UIResponder {
    public init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) { super.init() }
    public required init?(coder: NSCoder) { return nil }
    private final class Seitenansicht: UIView {
        weak var seite: UIViewController?
        override func layoutSubviews() { seite?.viewDidLayoutSubviews() }
    }
    private var geladen: UIView?
    open var view: UIView! {
        if geladen == nil {
            let neu = Seitenansicht(frame: .zero)
            geladen = neu
            neu.seite = self
            viewDidLoad()
        }
        return geladen
    }
    private var darueber: UIViewController?
    private weak var fenster: UIWindow?
    open var modalPresentationStyle = UIModalPresentationStyle.pageSheet
    open func viewDidLoad() {}
    open func viewDidLayoutSubviews() {}
    open func viewDidAppear(_ animated: Bool) {}
    open func viewWillDisappear(_ animated: Bool) {}
    open func viewDidDisappear(_ animated: Bool) {}
    private func spaeter(_ animiert: Bool, _ tun: @escaping @MainActor () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + (animiert ? 0.4 : 0.02)) { MainActor.assumeIsolated { tun() } }
    }
    open func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        guard let fenster = view.window, darueber == nil, let neu = viewControllerToPresent.view else { return }
        self.fenster = fenster
        darueber = viewControllerToPresent
        let voll = viewControllerToPresent.modalPresentationStyle == .fullScreen, oben: CGFloat = voll ? 0 : 60
        neu.frame = CGRect(x: 0, y: oben, width: fenster.bounds.width, height: fenster.bounds.height - oben)
        fenster.addSubview(neu)
        spaeter(flag) { [self] in
            if voll, darueber != nil { view.removeFromSuperview() }
            viewControllerToPresent.viewDidAppear(flag)
            completion?()
        }
    }
    open func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        guard let weg = darueber else { return }
        darueber = nil
        if view.window == nil, let fenster, fenster.rootViewController === self { fenster.addSubview(view) }
        weg.viewWillDisappear(flag)
        if !flag { weg.view.removeFromSuperview() }
        spaeter(flag) {
            weg.view.removeFromSuperview()
            weg.viewDidDisappear(flag)
            completion?()
        }
    }
}
@MainActor open class UIAlertAction: NSObject {
    public enum Style: Int, Sendable { case `default`, cancel, destructive }
    public convenience init(title: String?, style: Style, handler: ((UIAlertAction) -> Void)? = nil) { self.init() }
}
@MainActor open class UIAlertController: UIViewController {
    public enum Style: Int, Sendable { case actionSheet, alert }
    public init(title: String?, message: String?, preferredStyle: Style) { super.init(nibName: nil, bundle: nil) }
    public required init?(coder: NSCoder) { return nil }
    open func addAction(_ action: UIAlertAction) {}
}

// MARK: Szene und Programm

@MainActor open class UIDevice: NSObject {
    public static let current = UIDevice()
    open var systemVersion: String { "" }
}
@MainActor open class UISceneSession: NSObject {
    public struct Role: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
    }
    open var role: Role { Role(rawValue: "") }
}
@MainActor open class UISceneConfiguration: NSObject {
    public init(name: String?, sessionRole: UISceneSession.Role) {}
    open var delegateClass: AnyClass?
}
@MainActor open class UIScene: UIResponder {
    @MainActor open class ConnectionOptions: NSObject {}
}
@MainActor open class UIWindowScene: UIScene { open var windows: [UIWindow] = [] }
@MainActor @preconcurrency public protocol UISceneDelegate: NSObjectProtocol {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions)
}
@MainActor @preconcurrency public protocol UIWindowSceneDelegate: UISceneDelegate { var window: UIWindow? { get set } }
@MainActor open class UIApplication: UIResponder {}
@MainActor @preconcurrency public protocol UIApplicationDelegate: NSObjectProtocol {
    init()
    func application(
        _ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration
}
extension UIApplicationDelegate { public static func main() {} }
