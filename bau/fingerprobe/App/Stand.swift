import Foundation

// Was die App dem Test sagt. Diese Datei gehört zu beiden Zielen.

/// Wie genau es eine Fläche mit einem Finger nimmt.
enum Strenge: String, Codable, CaseIterable, Sendable {
    /// Es zählt nur, wer auf der sichtbaren Fläche aufsetzt, darauf bleibt und dort loslässt. Nimmt iOS den Finger weg, zählt er nie.
    case streng
    /// Im Zweifel ja. Es zählt auch ein Finger, der höchstens 10 Punkte gewandert ist, ein verdeckter und einer, den iOS wegnimmt.
    case nachsichtig
}

/// Ein Finger, so wie iOS ihn dem Fenster meldete. Das ist der Maßstab, nicht das, was der Test vorhatte.
struct Beruehrung: Codable, Equatable {
    var finger: Int
    /// Name der Fläche unter dem Finger, sonst leer
    var flaeche: String
    var x: Double
    var y: Double
    /// Sekunden seit dem Start der App, nach dem Zeitstempel von iOS
    var auf: Double
    /// So viel später kam die Meldung in der App an, in Sekunden.
    var spaet: Double
    /// „los“, „weg“, oder leer, solange er liegt oder iOS nichts mehr meldete
    var ende = ""
    var bis: Double?
    var gewandert = 0.0
    /// Losgelassen, wo die Fläche beim Aufsetzen lag
    var dort = false
    /// Beim Aufsetzen lag etwas über allem.
    var bedeckt = false
}

struct Runde: Codable, Equatable {
    var art = ""
    /// Wie oft jede Fläche zählte
    var gezaehlt: [String: Int] = [:]
    var beruehrungen: [Beruehrung] = []
    /// Alles, was gemeldet wurde, in der Reihenfolge
    var zeilen: [String] = []
    /// Flächen, die am Ende noch einen Finger zu halten glauben
    var haengend: [String] = []
    /// So weit rollte das Feld, in Punkten.
    var gerollt = 0.0
    /// Als es geschah, lag der Finger noch. Sonst ist mit dieser Runde nichts gezeigt.
    var lagDabei = false
    /// Was darüberkommen sollte, ist ganz da.
    var steht = false

    /// So oft hob ein Finger dort ab, wo die Fläche lag.
    func losgelassen(_ flaeche: String) -> Int {
        beruehrungen.filter { $0.flaeche == flaeche && $0.ende == "los" && $0.dort }.count
    }
}

/// Eine getippte Zahl: was die Flächen daraus machten, und was die Finger laut Fenster trafen.
struct Zahl: Codable, Equatable {
    var text: String
    var soll: String
}

struct Stand: Codable, Equatable {
    var lage = ""
    var runde = 0
    var bereit = false
    var fertig = false
    /// Je Fläche x, y, Breite, Höhe auf dem Bildschirm
    var orte: [String: [Double]] = [:]
    var jetzt = Runde()
    var davor: [Runde] = []
    var zahlen: [Zahl] = []
    var geraet = ""
}

/// Was die App nachspielt. Der Test nennt es beim Start.
enum Lage: String, CaseIterable, Codable {
    // Der Finger liegt eine halbe Sekunde auf Fläche A, dann geschieht das.
    case ruhig, blattZu, blattSofortZu, blattZuUndNeues, seiteDarueber, blattDarueber, frageDarueber, fensterDarueber
    case flaecheWeg, flaecheVersteckt, flaecheTaub, andereWurzel
    // Der Finger wandert.
    case rollfeld, fremdesRollfeld, blattSchieben
    // Alles liegt schon unter etwas anderem.
    case unterSeite, unterBlatt, unterFrage, unterFenster
    case haengt, vorlesen, rand, zeichen, zweiFinger

    var istBlatt: Bool { [.blattZu, .blattSofortZu, .blattZuUndNeues, .blattSchieben].contains(self) }
    var istDarunter: Bool { [.unterSeite, .unterBlatt, .unterFrage, .unterFenster].contains(self) }
}
