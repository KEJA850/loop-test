// Ersatz fuer Apples Protokoll. Schreibt nichts.
@_exported import Foundation
public struct OSLogType: Sendable { public static let debug = Self(), info = Self(), `default` = Self(), error = Self(), fault = Self() }
public final class OSLog: @unchecked Sendable { public init(subsystem: String, category: String) {} }
public func os_log(_ m: StaticString, log: OSLog, type: OSLogType, _ a: Any...) {}
public func os_log(_ type: OSLogType, _ m: StaticString, _ a: Any...) {}
