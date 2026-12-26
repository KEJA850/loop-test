import Foundation
#if canImport(ActivityKit)
import LoopCore
#endif

/// Loops Schalter fuer die Live-Anzeige. Loop hat sie ab Werk an, sonst stuende schon vor „Willkommen“ eine leere Anzeige
/// auf dem Sperrbildschirm (Bauplan T13, T24).
enum Liveschalter {
    /// Bis Schritt 4 fertig ist, bleibt sie aus. Danach gilt die Wahl aus dem Blatt „Aussehen“.
    /// - Parameters:
    ///   - aussehen: `nil`, wenn sich `eigenes.json` nicht lesen laesst.
    ///   - jetzt: wie der Schalter steht. `nil`: Es gibt ihn noch nicht.
    static func soll(einrichtung: Dateiblick.Einrichtung, aussehen: Dateiblick.Aussehen?, jetzt: Bool?) -> Bool {
        switch einrichtung {
        case .neu, .mittendrin:
            return false
        case .fertig:
            // Unlesbar: Sie bleibt, wie sie steht. Sonst waere der Zucker wieder zu sehen, obwohl sie ihn dort nicht wollte.
            return aussehen?.aussen ?? jetzt ?? false
        case .unbekannt:
            return jetzt ?? false
        }
    }

    #if canImport(ActivityKit)
    /// PFLICHT-03-6, ganz am Anfang von `launchManagers`. Weiter unten legt Loop die Anzeige schon an und liest den
    /// Schalter dabei nur einmal.
    static func vorDemStart() {
        let dateien = Dateiblick(ordner: Testordner.mitlauf)
        let aussehen = dateien.aussehen()
        if let aussehen {
            var lage = Livelage.jetzt
            lage.design = aussehen.design
            lage.dunkel = aussehen.dunkel
            Livelage.setze(lage)
        }
        merke(soll(einrichtung: dateien.einrichtung(), aussehen: aussehen, jetzt: UserDefaults.standard.liveActivity?.enabled))
    }

    /// Nach dem Start: danach zeichnet Loop neu.
    static func setze(_ an: Bool) {
        if merke(an) {
            NotificationCenter.default.post(name: .LiveActivitySettingsChanged, object: nil)
        }
    }

    /// Vorhersage und Loops untere Zeile (aktives Insulin, Essen, spaeterer Zucker) sind immer aus. Ohne die Vorhersage
    /// schickt Loop sechs statt zwei Stunden Zucker mit.
    @discardableResult
    private static func merke(_ an: Bool) -> Bool {
        let alt = UserDefaults.standard.liveActivity
        guard alt?.enabled != an || alt?.addPredictiveLine != false || alt?.bottomRowConfiguration.isEmpty != true else {
            return false
        }
        var neu = LiveActivitySettings()
        neu.enabled = an
        neu.addPredictiveLine = false
        neu.bottomRowConfiguration = []
        UserDefaults.standard.liveActivity = neu
        return true
    }
    #endif
}
