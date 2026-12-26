@_exported import Foundation
@_exported import FoundationNetworking

// Attrappe, nur zum Uebersetzen am PC. Namen, Typen und `@MainActor` wie in Apples UIKit, ohne jede Wirkung.
// Nur was die Huelle und das kleine Mac-Projekt benutzen.

@MainActor open class UIResponder: NSObject {
    public nonisolated override init() {}
    public nonisolated static let keyboardWillChangeFrameNotification = Notification.Name("UIKeyboardWillChangeFrameNotification")
    public nonisolated static let keyboardFrameEndUserInfoKey = "UIKeyboardFrameEndUserInfoKey"
    public nonisolated static let keyboardAnimationDurationUserInfoKey = "UIKeyboardAnimationDurationUserInfoKey"
}

public enum UIUserInterfaceStyle: Int, Sendable { case unspecified, light, dark }

@MainActor open class UITraitCollection: NSObject {
    open var userInterfaceStyle: UIUserInterfaceStyle { .light }
}

open class UIColor: NSObject, @unchecked Sendable {
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {}
    public init(dynamicProvider: @escaping @MainActor (UITraitCollection) -> UIColor) {}
    open class var systemBackground: UIColor { UIColor(red: 0, green: 0, blue: 0, alpha: 1) }
    open class var secondaryLabel: UIColor { systemBackground }
    open class var systemOrange: UIColor { systemBackground }
    open class var black: UIColor { systemBackground }
    open class var clear: UIColor { systemBackground }
}

open class UIFont: NSObject {
    public struct TextStyle: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let title3 = TextStyle(rawValue: "title3")
        public static let body = TextStyle(rawValue: "body")
    }
    open class func preferredFont(forTextStyle style: TextStyle) -> UIFont { UIFont() }
}

public class CGImage: @unchecked Sendable {}
open class UIImage: NSObject {
    public init(cgImage: CGImage) {}
    open func jpegData(compressionQuality: CGFloat) -> Data? { nil }
}

// MARK: Lage

@MainActor open class NSLayoutConstraint: NSObject {
    open var constant: CGFloat = 0
    open class func activate(_ constraints: [NSLayoutConstraint]) {}
}
@MainActor open class NSLayoutAnchor<AnchorType: AnyObject>: NSObject {
    open func constraint(equalTo anchor: NSLayoutAnchor<AnchorType>) -> NSLayoutConstraint { NSLayoutConstraint() }
    open func constraint(equalTo anchor: NSLayoutAnchor<AnchorType>, constant c: CGFloat) -> NSLayoutConstraint { NSLayoutConstraint() }
}
@MainActor open class NSLayoutXAxisAnchor: NSLayoutAnchor<NSLayoutXAxisAnchor> {}
@MainActor open class NSLayoutYAxisAnchor: NSLayoutAnchor<NSLayoutYAxisAnchor> {}
@MainActor open class UILayoutGuide: NSObject {
    public let topAnchor = NSLayoutYAxisAnchor(), bottomAnchor = NSLayoutYAxisAnchor()
    public let leadingAnchor = NSLayoutXAxisAnchor(), trailingAnchor = NSLayoutXAxisAnchor()
}
public struct NSDirectionalEdgeInsets: Sendable {
    public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) {}
}

// MARK: Ansichten

@MainActor public protocol UICoordinateSpace: NSObjectProtocol {}

@MainActor open class UIView: UIResponder, UICoordinateSpace {
    public init(frame: CGRect) { super.init() }
    /// Statt `init()`: Das ist auf Linux nicht an den Hauptthread gebunden.
    public convenience init(attrappe: Int = 0) { self.init(frame: .zero) }
    public required init?(coder: NSCoder) { super.init() }
    open var backgroundColor: UIColor?
    open var isOpaque = true
    open var bounds = CGRect.zero
    open var translatesAutoresizingMaskIntoConstraints = true
    public let topAnchor = NSLayoutYAxisAnchor(), bottomAnchor = NSLayoutYAxisAnchor()
    public let leadingAnchor = NSLayoutXAxisAnchor(), trailingAnchor = NSLayoutXAxisAnchor()
    public let safeAreaLayoutGuide = UILayoutGuide()
    open weak var window: UIWindow?
    open var accessibilityIdentifier: String?
    open var accessibilityValue: String?
    open var restorationIdentifier: String?
    open var accessibilityLabel: String?
    open var isAccessibilityElement = false
    open var frame = CGRect.zero
    open func addSubview(_ view: UIView) {}
    open func removeFromSuperview() {}
    open func layoutIfNeeded() {}
    open func convert(_ rect: CGRect, from view: UIView?) -> CGRect { rect }
    open func convert(_ rect: CGRect, from coordinateSpace: any UICoordinateSpace) -> CGRect { rect }
    open class func animate(withDuration duration: TimeInterval, animations: @escaping () -> Void) {}
}
@MainActor open class UIScreen: NSObject {
    public let coordinateSpace: any UICoordinateSpace = UIView()
}
@MainActor open class UIWindow: UIView {
    public init(windowScene: UIWindowScene) { super.init(frame: .zero) }
    public required init?(coder: NSCoder) { nil }
    open weak var windowScene: UIWindowScene?
    open var rootViewController: UIViewController?
    open func makeKeyAndVisible() {}
}
@MainActor open class UILabel: UIView {
    open var text: String?
    open var font: UIFont!
    open var textColor: UIColor!
    open var numberOfLines = 1
    open var adjustsFontForContentSizeCategory = false
}
@MainActor open class UIStackView: UIView {
    public init(arrangedSubviews views: [UIView]) { super.init(frame: .zero) }
    public required init(coder: NSCoder) { super.init(frame: .zero) }
    open var axis = NSLayoutConstraint.Axis.horizontal
    open var spacing: CGFloat = 0
}
extension NSLayoutConstraint {
    public enum Axis: Int, Sendable { case horizontal, vertical }
}
@MainActor @preconcurrency public protocol UIScrollViewDelegate: NSObjectProtocol {
    func scrollViewDidScroll(_ scrollView: UIScrollView)
    func viewForZooming(in scrollView: UIScrollView) -> UIView?
}
extension UIScrollViewDelegate {
    public func scrollViewDidScroll(_ scrollView: UIScrollView) {}
    public func viewForZooming(in scrollView: UIScrollView) -> UIView? { nil }
}
@MainActor open class UIScrollView: UIView {
    public enum ContentInsetAdjustmentBehavior: Int, Sendable { case automatic, scrollableAxes, never, always }
    public let contentLayoutGuide = UILayoutGuide(), frameLayoutGuide = UILayoutGuide()
    open var isScrollEnabled = true
    open var bounces = true
    open var contentOffset = CGPoint.zero
    open var contentInsetAdjustmentBehavior = ContentInsetAdjustmentBehavior.automatic
    open weak var delegate: (any UIScrollViewDelegate)?
}

@MainActor open class UIMenuElement: NSObject {}
@MainActor open class UIMenu: UIMenuElement {}
@MainActor open class UIAction: UIMenuElement {
    public convenience init(title: String = "", handler: @escaping @MainActor (UIAction) -> Void) { self.init() }
}
@MainActor open class UIControl: UIView {
    public struct Event: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let touchUpInside = Event(rawValue: 64)
    }
    open var isEnabled = true
    open func addAction(_ action: UIAction, for controlEvents: Event) {}
}
public struct UIBackgroundConfiguration: Sendable { public var cornerRadius: CGFloat = 0 }
@MainActor open class UIButton: UIControl {
    public enum ButtonType: Int, Sendable { case custom, system }
    @MainActor public struct Configuration {
        public enum Size: Int, Sendable { case mini, small, medium, large }
        public enum CornerStyle: Int, Sendable { case fixed, dynamic, capsule }
        public static func filled() -> Configuration { Configuration() }
        public static func gray() -> Configuration { Configuration() }
        public var title: String?
        public var buttonSize = Size.medium
        public var cornerStyle = CornerStyle.dynamic
        public var baseBackgroundColor: UIColor?
        public var baseForegroundColor: UIColor?
        public var background = UIBackgroundConfiguration()
        public var contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)
    }
    public override init(frame: CGRect) { super.init(frame: frame) }
    public required init?(coder: NSCoder) { super.init(coder: coder) }
    public convenience init(type buttonType: ButtonType) { self.init(frame: .zero) }
    open var configuration: Configuration?
}

// MARK: Listen

public protocol UIContentConfiguration {}
public struct UIListContentConfiguration: UIContentConfiguration {
    @MainActor public static func valueCell() -> UIListContentConfiguration { UIListContentConfiguration() }
    public var text: String?
    public var secondaryText: String?
}
extension IndexPath {
    public var section: Int { self[0] }
    public var row: Int { self[1] }
}
@MainActor open class UITableViewCell: UIView {
    public enum CellStyle: Int, Sendable { case `default` }
    public init(style: CellStyle, reuseIdentifier: String?) { super.init(frame: .zero) }
    public required init?(coder: NSCoder) { super.init(coder: coder) }
    open var contentConfiguration: (any UIContentConfiguration)?
}
@MainActor open class UITableView: UIScrollView {
    public enum Style: Int, Sendable { case plain, grouped, insetGrouped }
    open func register(_ cellClass: AnyClass?, forCellReuseIdentifier identifier: String) {}
    open func dequeueReusableCell(withIdentifier identifier: String, for indexPath: IndexPath) -> UITableViewCell {
        UITableViewCell(style: .default, reuseIdentifier: nil)
    }
    open func deselectRow(at indexPath: IndexPath, animated: Bool) {}
    open func reloadData() {}
}

// MARK: Fenster und Bildschirme

public struct UIInterfaceOrientationMask: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let portrait = UIInterfaceOrientationMask(rawValue: 2)
}
@MainActor open class UIBarButtonItem: NSObject {
    public enum SystemItem: Int, Sendable { case done }
    public convenience init(systemItem: SystemItem, primaryAction: UIAction? = nil, menu: UIMenu? = nil) { self.init() }
}
@MainActor open class UINavigationItem: NSObject { open var rightBarButtonItem: UIBarButtonItem? }
@MainActor open class UIPresentationController: NSObject {
    open weak var delegate: (any UIAdaptivePresentationControllerDelegate)?
}
@MainActor open class UIPopoverPresentationController: UIPresentationController { open var sourceView: UIView? }
@MainActor @preconcurrency public protocol UIAdaptivePresentationControllerDelegate: NSObjectProtocol {
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController)
}
@MainActor open class UIViewController: UIResponder {
    public init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) { super.init() }
    public convenience init(attrappe: Int = 0) { self.init(nibName: nil, bundle: nil) }
    public required init?(coder: NSCoder) { super.init() }
    open var view: UIView! = UIView()
    open var title: String?
    open var overrideUserInterfaceStyle = UIUserInterfaceStyle.unspecified
    open var presentedViewController: UIViewController? { nil }
    open var presentingViewController: UIViewController? { nil }
    open var isBeingDismissed: Bool { false }
    open var presentationController: UIPresentationController? { nil }
    open var popoverPresentationController: UIPopoverPresentationController? { nil }
    open var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
    open var shouldAutorotate: Bool { true }
    public let navigationItem = UINavigationItem()
    open func viewDidLoad() {}
    open func viewDidAppear(_ animated: Bool) {}
    open func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {}
    open func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {}
}
@MainActor open class UINavigationController: UIViewController {
    public init(rootViewController: UIViewController) { super.init(nibName: nil, bundle: nil) }
    public required init?(coder: NSCoder) { nil }
}
@MainActor open class UITableViewController: UIViewController {
    public init(style: UITableView.Style) { super.init(nibName: nil, bundle: nil) }
    public required init?(coder: NSCoder) { nil }
    open var tableView: UITableView! = UITableView()
    open func numberOfSections(in tableView: UITableView) -> Int { 1 }
    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 0 }
    open func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { nil }
    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        UITableViewCell(style: .default, reuseIdentifier: nil)
    }
    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {}
}

// MARK: Szene und App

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
@MainActor open class UIOpenURLContext: NSObject { public let url = URL(fileURLWithPath: "/") }
@MainActor open class UIScene: UIResponder {
    public enum ActivationState: Int, Sendable { case unattached = -1, foregroundActive, foregroundInactive, background }
    @MainActor open class ConnectionOptions: NSObject {}
    open var activationState: ActivationState { .unattached }
    public nonisolated static let willEnterForegroundNotification = Notification.Name("UISceneWillEnterForegroundNotification")
    public nonisolated static let didActivateNotification = Notification.Name("UISceneDidActivateNotification")
    public nonisolated static let willDeactivateNotification = Notification.Name("UISceneWillDeactivateNotification")
    public nonisolated static let didEnterBackgroundNotification = Notification.Name("UISceneDidEnterBackgroundNotification")
}
@MainActor open class UIWindowScene: UIScene { public let screen = UIScreen() }
@MainActor @preconcurrency public protocol UISceneDelegate: NSObjectProtocol {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions)
}
@MainActor @preconcurrency public protocol UIWindowSceneDelegate: UISceneDelegate { var window: UIWindow? { get set } }

public struct UIBackgroundTaskIdentifier: RawRepresentable, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let invalid = UIBackgroundTaskIdentifier(rawValue: 0)
}
@MainActor @preconcurrency public protocol UIApplicationDelegate: NSObjectProtocol {
    init()
    func application(
        _ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration
}
extension UIApplicationDelegate { public static func main() {} }
@MainActor open class UIApplication: UIResponder {
    public struct LaunchOptionsKey: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
    }
    public struct OpenExternalURLOptionsKey: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
    }
    open class var shared: UIApplication { UIApplication() }
    open var delegate: (any UIApplicationDelegate)?
    public nonisolated static let openSettingsURLString = "app-settings:"
    nonisolated open func beginBackgroundTask(
        withName taskName: String?, expirationHandler handler: (@MainActor @Sendable () -> Void)? = nil
    ) -> UIBackgroundTaskIdentifier { .invalid }
    nonisolated open func endBackgroundTask(_ identifier: UIBackgroundTaskIdentifier) {}
    open func open(
        _ url: URL, options: [OpenExternalURLOptionsKey: Any] = [:], completionHandler completion: (@MainActor @Sendable (Bool) -> Void)? = nil
    ) {}
}

public enum UIAccessibility {
    public struct Notification: RawRepresentable, Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        public static let announcement = Notification(rawValue: 1008)
    }
    public static func post(notification: Notification, argument: Any?) {}
}

// MARK: Teilen

@MainActor open class UIActivity: NSObject {
    public struct ActivityType: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
    }
}
@MainActor open class UIActivityViewController: UIViewController {
    public typealias CompletionWithItemsHandler = (UIActivity.ActivityType?, Bool, [Any]?, (any Error)?) -> Void
    public init(activityItems: [Any], applicationActivities: [UIActivity]?) { super.init(nibName: nil, bundle: nil) }
    public required init?(coder: NSCoder) { nil }
    open var completionWithItemsHandler: CompletionWithItemsHandler?
}

// In Apples Foundation, auf Linux nicht.
extension NSNotification.Name {
    public static let NSSystemClockDidChange = NSNotification.Name("NSSystemClockDidChangeNotification")
}
