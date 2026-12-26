// Ersatz fuer UIKit, nur was LoopDataManager braucht.
@_exported import Foundation
public struct UIBackgroundTaskIdentifier: Equatable, Sendable { public static let invalid = Self() }
public protocol UIApplicationDelegate: AnyObject {}
public final class UIApplication: @unchecked Sendable {
    public static let shared = UIApplication()
    public weak var delegate: (any UIApplicationDelegate)?
    public func beginBackgroundTask(withName n: String?, expirationHandler: (() -> Void)?) -> UIBackgroundTaskIdentifier { .invalid }
    public func endBackgroundTask(_ i: UIBackgroundTaskIdentifier) {}
}
public final class UIDevice: @unchecked Sendable { public static let current = UIDevice(); public var isBatteryMonitoringEnabled = false }
public final class NSKeyValueObservation {}
open class UIViewController { public init() {} }
public final class UIAlertController: UIViewController {}
public protocol UIUserActivityRestoring {}
public final class NSUserActivity { public class func forNewCarbEntry() -> NSUserActivity { NSUserActivity() } } // = LoopKit/LoopKit/Extensions/NSUserActivity+CarbKit.swift
