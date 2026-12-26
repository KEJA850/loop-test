import Foundation

/// Die Uhr der Huelle in der App.
@MainActor
final class Echtuhr: Huellenuhr {
    var sekunden: Double {
        ProcessInfo.processInfo.systemUptime
    }

    var wanduhr: Date {
        Date()
    }

    func wecke(in sekunden: Double, _ tu: @escaping @MainActor () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + sekunden) {
            MainActor.assumeIsolated {
                tu()
            }
        }
    }
}
