// Die Testsaetze stehen nur hier (T19). Die Datei kommt bei test und pruef auch ins Widget (T5).
enum TestTexte {
    static let marke = "MITLAUF_TESTFASSUNG_AKTIV"
    static let name = "Loop Test"
    static let keinInsulin = "Loop Test gibt kein Insulin ab"
    /// Neben dem Namen auf dem Sperrbildschirm, dort steht „Loop Test“ schon.
    static let gibtNichtsAb = "gibt kein Insulin ab"
    static let nichtBetroffen = "Deine Pumpe ist nicht betroffen"
    #if PRUEFBAU
    static let pruefbau = "MITLAUF_PRUEFBAU"
    #endif

    // MARK: Die vier Mitteilungen (T23), Wort fuer Wort wie `MITTEILUNG` in bau/seite/gespielt.js

    static let keineWerte = (
        titel: "Keine Zuckerwerte seit 20 Minuten",
        text: "Bitte die App einmal öffnen. Schau in die Dexcom-App. Hat auch sie keinen Wert, miss am Finger. Kurz nach einem Sensorwechsel ist das normal. \(nichtBetroffen)."
    )
    static let bluetoothAus = (
        titel: "Bluetooth ist aus",
        text: "Auch die Dexcom-App bekommt keine Werte und gibt keinen Alarm. Schalte es ein. \(nichtBetroffen)."
    )
    static let bluetoothVerboten = (
        titel: "Loop Test darf Bluetooth nicht benutzen",
        text: "Darum kommen hier keine Zuckerwerte. Erlaube es in den iPhone-Einstellungen. Die Dexcom-App und deine Pumpe sind nicht betroffen."
    )
    static let uhrFalsch = (
        titel: "Uhr am iPhone stimmt nicht",
        text: "Stell sie auf „Automatisch einstellen“. \(nichtBetroffen)."
    )

    /// - Parameter tag: zum Beispiel „23. März 2027“
    static func ablauf(am tag: String) -> (titel: String, text: String) {
        (titel: "App läuft am \(tag) ab", text: "Bitte Daten senden und bei Kevin melden. \(nichtBetroffen).")
    }
}
