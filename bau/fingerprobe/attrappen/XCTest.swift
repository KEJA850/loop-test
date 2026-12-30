@_exported import Foundation

// Attrappe, nur zum Übersetzen der Simulator-Tests unter Linux. Namen und Typen wie in Apples XCTest, ohne jede Wirkung.

open class XCTestCase: NSObject {
    open var name: String { "" }
    open func setUp() async throws {}
    open func tearDown() async throws {}
    open func expectation(description: String) -> XCTestExpectation { XCTestExpectation() }
    @MainActor open func wait(for expectations: [XCTestExpectation], timeout seconds: TimeInterval) {}
}
open class XCTestExpectation: NSObject, @unchecked Sendable { open func fulfill() {} }
/// Kommt am Mac aus CoreGraphics.
public struct CGVector: Sendable {
    public var dx: CGFloat, dy: CGFloat
    public init(dx: CGFloat, dy: CGFloat) { (self.dx, self.dy) = (dx, dy) }
    public static let zero = CGVector(dx: 0, dy: 0)
}
public struct XCUIGestureVelocity: Sendable { public static let slow = XCUIGestureVelocity() }
@MainActor open class XCUICoordinate: NSObject {
    open func withOffset(_ offsetVector: CGVector) -> XCUICoordinate { self }
    open func tap() {}
    open func press(forDuration duration: TimeInterval) {}
    open func press(forDuration duration: TimeInterval, thenDragTo otherCoordinate: XCUICoordinate, withVelocity velocity: XCUIGestureVelocity, thenHoldForDuration holdDuration: TimeInterval) {}
}
extension XCUIElement { public enum ElementType: UInt, Sendable { case any = 0 } }
@MainActor open class XCUIElement: NSObject {
    open var exists: Bool { false }
    open var label: String { "" }
    open var firstMatch: XCUIElement { self }
    open func coordinate(withNormalizedOffset normalizedOffset: CGVector) -> XCUICoordinate { XCUICoordinate() }
    open func descendants(matching type: ElementType) -> XCUIElementQuery { XCUIElementQuery() }
}
@MainActor open class XCUIElementQuery: NSObject {
    open var firstMatch: XCUIElement { XCUIElement() }
    open func matching(identifier: String) -> XCUIElementQuery { self }
}
@MainActor open class XCUIApplication: XCUIElement {
    open var launchEnvironment: [String: String] = [:]
    open func launch() {}
    open func terminate() {}
}
public func XCTAssertTrue(_ e: @autoclosure () throws -> Bool, _ m: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ m: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertLessThan<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ m: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertGreaterThan<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ m: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertGreaterThanOrEqual<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ m: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
