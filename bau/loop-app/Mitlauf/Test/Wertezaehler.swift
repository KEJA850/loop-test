import Foundation

/// Wie viele Sensorwerte es seit Testbeginn gibt. Nach 90 Tagen sind es rund 26.000, darum zaehlt er nur einmal je
/// App-Start alle und danach nur die der letzten Tage. Der Sensor liefert bis zu 24 Stunden nach.
struct Wertezaehler: Equatable, Sendable {
    static let nachgeliefert: TimeInterval = 2 * 86_400

    let ab: Date
    /// Bis hier ist fertig gezaehlt.
    private(set) var grenze: Date
    private var davor = 0

    init(ab: Date) {
        self.ab = ab
        grenze = ab
    }

    /// - Parameter zeiten: alle Werte ab `grenze`, in beliebiger Reihenfolge.
    mutating func zaehle(_ zeiten: [Date], jetzt: Date) -> Int {
        let gueltige = zeiten.filter { $0 >= grenze }
        let anzahl = davor + gueltige.count
        let neueGrenze = jetzt.addingTimeInterval(-Self.nachgeliefert)
        if neueGrenze > grenze {
            davor += gueltige.filter { $0 < neueGrenze }.count
            grenze = neueGrenze
        }
        return anzahl
    }
}

/// Die echte Uhr des iPhones.
final class Wanduhr: Betriebsuhr {
    var jetzt: Date {
        Date()
    }

    var zone: TimeZone {
        TimeZone.current
    }

    @MainActor func wecke(um: Date, _ tu: @escaping @MainActor () -> Void) {
        // Nach der Uhr an der Wand, sonst bliebe der Wecker stehen, solange das iPhone schlaeft.
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + max(0, um.timeIntervalSinceNow)) {
            tu()
        }
    }
}
