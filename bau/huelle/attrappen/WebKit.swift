@_exported import UIKit

// Attrappe, nur zum Uebersetzen am PC. Nach der Beschreibung von Apple, gelesen am 26.12.2026.

@MainActor open class WKWebsiteDataStore: NSObject { open class func nonPersistent() -> WKWebsiteDataStore { WKWebsiteDataStore() } }
public struct WKDataDetectorTypes: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
}
@MainActor @preconcurrency public protocol WKScriptMessageHandler: NSObjectProtocol {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage)
}
@MainActor open class WKFrameInfo: NSObject {
    open var isMainFrame: Bool { true }
}
@MainActor open class WKScriptMessage: NSObject {
    open var body: Any { "" }
    open var name: String { "" }
    open var frameInfo: WKFrameInfo { WKFrameInfo() }
}
@MainActor open class WKUserContentController: NSObject {
    open func add(_ scriptMessageHandler: any WKScriptMessageHandler, name: String) {}
    open func removeScriptMessageHandler(forName name: String) {}
}
@MainActor @preconcurrency public protocol WKURLSchemeTask: NSObjectProtocol {
    var request: URLRequest { get }
    func didReceive(_ response: URLResponse)
    func didReceive(_ data: Data)
    func didFinish()
    func didFailWithError(_ error: any Error)
}
@MainActor @preconcurrency public protocol WKURLSchemeHandler: NSObjectProtocol {
    func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask)
    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask)
}
@MainActor open class WKWebViewConfiguration: NSObject {
    open var websiteDataStore = WKWebsiteDataStore()
    open var userContentController = WKUserContentController()
    open var dataDetectorTypes: WKDataDetectorTypes = []
    open var allowsInlineMediaPlayback = false
    open func setURLSchemeHandler(_ urlSchemeHandler: (any WKURLSchemeHandler)?, forURLScheme urlScheme: String) {}
}
@MainActor open class WKContentWorld: NSObject { open class var page: WKContentWorld { WKContentWorld() } }
@MainActor open class WKNavigation: NSObject {}
@MainActor open class WKNavigationAction: NSObject {
    open var targetFrame: WKFrameInfo? { nil }
    open var request: URLRequest { URLRequest(url: URL(fileURLWithPath: "/")) }
}
public enum WKNavigationActionPolicy: Int, Sendable { case cancel, allow }
@MainActor open class WKWindowFeatures: NSObject {}
@MainActor @preconcurrency public protocol WKNavigationDelegate: NSObjectProtocol {
    func webView(
        _ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void)
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView)
}
@MainActor @preconcurrency public protocol WKUIDelegate: NSObjectProtocol {
    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures) -> WKWebView?
}
@MainActor open class WKWebView: UIView {
    public init(frame: CGRect, configuration: WKWebViewConfiguration) { super.init(frame: frame) }
    public required init?(coder: NSCoder) { nil }
    open var configuration: WKWebViewConfiguration { WKWebViewConfiguration() }
    open weak var navigationDelegate: (any WKNavigationDelegate)?
    open weak var uiDelegate: (any WKUIDelegate)?
    open var scrollView: UIScrollView { UIScrollView() }
    open var url: URL? { nil }
    open var allowsBackForwardNavigationGestures = false
    open var allowsLinkPreview = true
    open var isInspectable = false
    @discardableResult open func load(_ request: URLRequest) -> WKNavigation? { nil }
    open func stopLoading() {}
    open func callAsyncJavaScript(
        _ functionBody: String, arguments: [String: Any] = [:], in frame: WKFrameInfo? = nil, in contentWorld: WKContentWorld,
        completionHandler: (@MainActor @Sendable (Result<Any, any Error>) -> Void)? = nil) {}
}
public struct WKError: Error {
    public enum Code: Int, Sendable {
        case unknown = 1, webContentProcessTerminated, webViewInvalidated, javaScriptExceptionOccurred
    }
    public static var errorDomain: String { "WKErrorDomain" }
}
