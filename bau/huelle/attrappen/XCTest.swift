@_exported import Foundation

// Attrappe, nur zum Uebersetzen der Simulator-Tests am PC. Nach Apples XCTest.

open class XCTestCase: NSObject {
    open var name: String { "" }
    open var continueAfterFailure = true
    open func setUp() async throws {}
    open func tearDown() async throws {}
    open func add(_ attachment: XCTAttachment) {}
}
open class XCTAttachment: NSObject {
    public enum Lifetime: Int, Sendable { case keepAlways, deleteOnSuccess }
    public init(screenshot: XCUIScreenshot) {}
    public init(string: String) {}
    open var name: String?
    open var lifetime = Lifetime.deleteOnSuccess
}
@MainActor open class XCUIScreen: NSObject {
    open class var main: XCUIScreen { XCUIScreen() }
    open func screenshot() -> XCUIScreenshot { XCUIScreenshot() }
}
open class XCUIScreenshot: NSObject, @unchecked Sendable {}
@MainActor open class XCUIDevice: NSObject {
    public enum Button: Int, Sendable { case home = 1 }
    open class var shared: XCUIDevice { XCUIDevice() }
    open func press(_ button: Button) {}
}
@MainActor @preconcurrency public protocol XCUIElementTypeQueryProvider {
    var buttons: XCUIElementQuery { get }
    var staticTexts: XCUIElementQuery { get }
    var webViews: XCUIElementQuery { get }
}
extension XCUIElement { public enum ElementType: UInt, Sendable { case any = 0 } }
@MainActor open class XCUIElement: NSObject, XCUIElementTypeQueryProvider {
    open var exists: Bool { false }
    open var label: String { "" }
    open var frame: CGRect { .zero }
    open func coordinate(withNormalizedOffset normalizedOffset: CGVector) -> XCUICoordinate { XCUICoordinate() }
    open var firstMatch: XCUIElement { self }
    open func tap() {}
    open func doubleTap() {}
    open func tap(withNumberOfTaps numberOfTaps: Int, numberOfTouches: Int) {}
    open func waitForExistence(timeout: TimeInterval) -> Bool { false }
    open func descendants(matching type: ElementType) -> XCUIElementQuery { XCUIElementQuery() }
    open var buttons: XCUIElementQuery { XCUIElementQuery() }
    open var staticTexts: XCUIElementQuery { XCUIElementQuery() }
    open var webViews: XCUIElementQuery { XCUIElementQuery() }
}
/// Kommt am Mac aus CoreGraphics.
public struct CGVector: Sendable {
    public var dx: CGFloat, dy: CGFloat
    public init(dx: CGFloat, dy: CGFloat) { (self.dx, self.dy) = (dx, dy) }
    public static let zero = CGVector(dx: 0, dy: 0)
}
@MainActor open class XCUICoordinate: NSObject {
    open func withOffset(_ offsetVector: CGVector) -> XCUICoordinate { self }
    open func tap() {}
    open func doubleTap() {}
}
@MainActor open class XCUIElementQuery: NSObject, XCUIElementTypeQueryProvider {
    open var firstMatch: XCUIElement { XCUIElement() }
    open subscript(key: String) -> XCUIElement { XCUIElement() }
    open func matching(identifier: String) -> XCUIElementQuery { self }
    open func matching(_ predicate: NSPredicate) -> XCUIElementQuery { self }
    open func containing(_ predicate: NSPredicate) -> XCUIElementQuery { self }
    open var buttons: XCUIElementQuery { self }
    open var staticTexts: XCUIElementQuery { self }
    open var webViews: XCUIElementQuery { self }
}
@MainActor open class XCUIApplication: XCUIElement {
    public enum State: UInt, Sendable { case unknown, notRunning, runningBackgroundSuspended, runningBackground, runningForeground }
    open var launchEnvironment: [String: String] = [:]
    open func launch() {}
    open func activate() {}
    open func terminate() {}
    open func wait(for state: State, timeout: TimeInterval) -> Bool { false }
}
extension NSPredicate {
    public convenience init(format: String, _ args: any CVarArg...) { self.init(value: true) }
}
public struct XCTSkip: Error {
    public init(_ message: @autoclosure () -> String? = nil, file: StaticString = #filePath, line: UInt = #line) {}
}
public func XCTFail(_ m: String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertTrue(_ e: @autoclosure () throws -> Bool, _ m: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ m: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertLessThan<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ m: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
