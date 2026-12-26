import Foundation

/// Alles, was der Kern von der Platte braucht. Nur Namen, keine Pfade.
///
/// Die Schnittstelle ist absichtlich klein: Tests ersetzen sie und loesen an jeder Stelle jeden Fehler aus.
public protocol Platte: Sendable {
    func lies(_ name: String) -> Lesung

    /// Schreibt die Datei ganz neu und kommt erst zurueck, wenn sie wirklich auf der Platte steht.
    /// Kann die halbe Datei hinterlassen. Darum nie unter einem Namen, der zaehlt.
    func schreibe(_ inhalt: Data, in name: String) throws(Plattenfehler)

    /// Setzt `quelle` in einem Zug an die Stelle von `ziel`. Danach gibt es `quelle` nicht mehr.
    func ersetze(_ ziel: String, durch quelle: String) throws(Plattenfehler)

    /// Gibt einer Datei einen neuen Namen. Gibt es den schon, scheitert es mit `gibtEsSchon`.
    func benenneUm(_ alt: String, in neu: String) throws(Plattenfehler)

    /// Nur fuer `start.json`, den Zaehler der Ladeversuche. Alles andere bekommt hoechstens einen neuen Namen.
    /// Gibt es die Datei nicht, ist das kein Fehler.
    func entferne(_ name: String) throws(Plattenfehler)

    /// Haelt neue Namen auch bei einem Stromausfall fest.
    func sichereOrdner() throws(Plattenfehler)

    /// Haengt hinten an. Fehlt die Datei, entsteht sie.
    func haengeAn(_ inhalt: Data, an name: String) throws(Plattenfehler)
}

/// Was beim Lesen herauskam. `fehlt` und `fehler` sind nie dasselbe: Gesperrt heisst nicht weg.
public enum Lesung: Equatable, Sendable {
    case inhalt(Data)
    case fehlt
    case fehler(Plattenfehler)
}

public struct Plattenfehler: Error, Equatable, Sendable {
    public enum Art: String, Equatable, Sendable {
        /// Zum Beispiel vor dem ersten Entsperren.
        case gesperrt
        case voll
        case gibtEsSchon
        case anderer
    }

    public let art: Art
    /// Die Fehlernummer des Systems, fuers Startprotokoll.
    public let nummer: Int32

    public init(art: Art, nummer: Int32) {
        self.art = art
        self.nummer = nummer
    }
}
