import Foundation
import LoopKit
import UserNotifications

/// Was Loop melden will. Es landet hier statt auf dem Bildschirm (Bauplan T23). Von ueberall, auch aus Loops Warteschlangen.
///
/// Zwei Dinge erfaehrt die App nur so: ob die Uhr am iPhone stimmt und ob Loop eine vergessene Mahlzeit vermutet.
/// Bluetooth beobachtet sie selbst (Sensorverbindung.swift).
enum Loopmeldung {
    /// TrustedTimeChecker.swift:82-84
    private static let uhr = Alert.Identifier(managerIdentifier: "Loop", alertIdentifier: "significantTimeChange")

    /// PFLICHT-05-1
    static func kommt(_ kennung: Alert.Identifier) {
        if kennung == uhr {
            sage { $0.uhrIstFalsch(true) }
        }
    }

    /// PFLICHT-05-11
    static func geht(_ kennung: Alert.Identifier) {
        if kennung == uhr {
            sage { $0.uhrIstFalsch(false) }
        }
    }

    /// PFLICHT-05-9. Ohne Mitteilung, nur als Hinweis auf „Heute“. Wie viel Essen Loop vermutet, bleibt drin.
    static func zuckerSteigt() {
        sage { $0.zuckerSteigt() }
    }

    /// PFLICHT-05-14
    static func sensorZustandNeu() {
        sage { $0.sensorZustandNeu() }
    }

    private static func sage(_ was: @escaping @MainActor (Testbetrieb) -> Void) {
        DispatchQueue.main.async {
            if let betrieb = Testbetrieb.aktueller {
                was(betrieb)
            }
        }
    }
}

/// Unsere vier Mitteilungen bei iOS.
@MainActor
final class Testmeldungen: Meldungsdienst {
    private let zentrale = UNUserNotificationCenter.current()

    func melde(_ meldung: Meldung, _ text: Meldungstext, um: Date?, fertig: @escaping @MainActor (Bool) -> Void) {
        let inhalt = UNMutableNotificationContent()
        inhalt.title = text.titel
        inhalt.body = text.text
        inhalt.sound = .default
        inhalt.interruptionLevel = meldung == .ablauf ? .active : .timeSensitive
        inhalt.threadIdentifier = meldung.kennung
        let anfrage = UNNotificationRequest(identifier: meldung.kennung, content: inhalt, trigger: um.map(Self.ausloeser))
        zentrale.add(anfrage) { fehler in
            DispatchQueue.main.async {
                fertig(fehler == nil)
            }
        }
    }

    /// Minuten zaehlt iOS ab, dann stoert eine verstellte Uhr nicht. Ein Tag in zwei Monaten haengt am Kalender.
    private static func ausloeser(_ um: Date) -> UNNotificationTrigger {
        let abstand = um.timeIntervalSinceNow
        guard abstand > 86_400 else {
            return UNTimeIntervalNotificationTrigger(timeInterval: max(1, abstand), repeats: false)
        }
        let teile = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute], from: um)
        return UNCalendarNotificationTrigger(dateMatching: teile, repeats: false)
    }

    func nimmGeplanteZurueck(_ meldung: Meldung) {
        zentrale.removePendingNotificationRequests(withIdentifiers: [meldung.kennung])
    }

    /// Eine geplante bleibt stehen: iOS nimmt im Hintergrund weg, und eine eben neu geplante mit derselben Kennung ginge mit.
    func nimmGezeigteZurueck(_ meldung: Meldung) {
        zentrale.removeDeliveredNotifications(withIdentifiers: [meldung.kennung])
    }

    func stand(_ fertig: @escaping @MainActor (Lagenquelle.Mitteilungen) -> Void) {
        zentrale.getNotificationSettings { einstellung in
            let stand: Lagenquelle.Mitteilungen
            switch einstellung.authorizationStatus {
            case .notDetermined:
                stand = .unbekannt
            case .denied:
                stand = .aus
            default:
                // Erlaubt, aber ohne Banner: Dann sieht sie auch nichts.
                stand = einstellung.alertSetting == .disabled ? .aus : .erlaubt
            }
            DispatchQueue.main.async {
                fertig(stand)
            }
        }
    }

    /// Nicht ueber `NotificationManager.authorize`: Das meldet bei iOS auch den Knopf „Wiederholen“ fuer einen Bolus an.
    func frage(_ fertig: @escaping @MainActor () -> Void) {
        zentrale.requestAuthorization(options: [.alert, .sound]) { _, _ in
            DispatchQueue.main.async {
                fertig()
            }
        }
    }
}
