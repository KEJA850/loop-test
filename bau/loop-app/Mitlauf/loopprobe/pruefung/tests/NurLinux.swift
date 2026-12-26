import Foundation
import LoopKit
@testable import Loop

// Auf dem Mac stehen diese zwei in LoopTests/Mock Stores.
final class MockLatestStoredSettingsProvider: LatestStoredSettingsProvider { var latestSettings: StoredSettings { StoredSettings() } }
final class MockDosingDecisionStore: DosingDecisionStoreProtocol {
    var delegate: DosingDecisionStoreDelegate?
    func storeDosingDecision(_ d: StoredDosingDecision, completion: @escaping () -> Void) { completion() }
}
