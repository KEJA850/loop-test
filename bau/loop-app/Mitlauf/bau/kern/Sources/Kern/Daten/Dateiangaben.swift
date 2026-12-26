import Foundation

/// Was fuer die zwei Dateien an Kevin nur die Huelle weiss (T26). Alles Uebrige steht im Protokoll.
public struct Dateiangaben: Sendable {
    /// Keine Geraetenummer, kein Geraetename, keine Sensornummer.
    public struct App: Equatable, Sendable {
        /// Im Pruefbau `Prüfbau`.
        public var fassung: String
        public var loopVersion: String
        /// Baunummer.
        public var bau: String
        /// Zum Beispiel `iPhone17,3`.
        public var iphone: String
        public var ios: String

        public init(fassung: String, loopVersion: String, bau: String, iphone: String, ios: String) {
            self.fassung = fassung
            self.loopVersion = loopVersion
            self.bau = bau
            self.iphone = iphone
            self.ios = ios
        }
    }

    public var app: App
    /// Alles aus Loops Zuckerspeicher ab Testbeginn, in jeder Reihenfolge.
    public var sensorwerte: [Sensorwert]
    /// Alle Zeilen aus den Tagesdateien mit Loops Durchgaengen (T10), wie sie dort stehen. Unlesbare duerfen dabei sein.
    public var durchgaenge: [String]
    /// Alle Zeilen aus dem Startprotokoll (T25).
    public var startprotokoll: [String]

    public init(app: App, sensorwerte: [Sensorwert], durchgaenge: [String], startprotokoll: [String]) {
        self.app = app
        self.sensorwerte = sensorwerte
        self.durchgaenge = durchgaenge
        self.startprotokoll = startprotokoll
    }
}

/// Ein Wert aus Loops Zuckerspeicher.
public struct Sensorwert: Equatable, Sendable {
    public enum Art: Equatable, Sendable {
        /// mg/dL
        case zahl(Int)
        /// Nach einer Kalibrierung, bei Loop `isDisplayOnly`. Geht vor `tief` und `hoch`.
        case kalibriert(Int)
        case tief
        case hoch
    }

    /// Wann der Sensor gemessen hat.
    public var zeit: Date
    public var art: Art

    public init(zeit: Date, art: Art) {
        self.zeit = zeit
        self.art = art
    }
}

/// Eine fertige Datei zum Teilen.
public struct Teildatei: Equatable, Sendable {
    /// Zum Beispiel `loop-test-2027-02-03.json`.
    public var name: String
    public var inhalt: Data
}
