@_exported import LoopKit
public protocol PumpManagerUI: PumpManager {}
public struct PumpManagerSetupSettings {
    public init(maxBasalRateUnitsPerHour: Double, maxBolusUnits: Double, basalSchedule: BasalRateSchedule) {} // = LoopKit/LoopKitUI/PumpManagerUI.swift
}
public enum SetupUIResult<UserInteractionRequired, CreatedAndOnboarded> { case userInteractionRequired(UserInteractionRequired), createdAndOnboarded(CreatedAndOnboarded) }
public final class PumpManagerViewController {}
public struct PumpManagerDescriptor { public let identifier, localizedTitle: String }
