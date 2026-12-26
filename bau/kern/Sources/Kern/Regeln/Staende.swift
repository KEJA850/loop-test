import Foundation

/// Ein Stand von Werten, Insulin oder Pumpenuhr. Jede Aenderung haengt einen neuen an.
protocol Stand: Equatable {
    associatedtype Wert: Equatable

    var wert: Wert { get }
    var ab: Zeitpunkt { get }
    /// Zurueckgenommen oder nur durch Berichtigen entstanden (T12).
    var nur: Bool { get set }

    /// Dasselbe Ding mit einem anderen Wert.
    func mit(_ wert: Wert, ab: Zeitpunkt, eingabe: Zeitpunkt, nur: Bool) -> Self
}

extension Wertstand: Stand {
    var wert: [Wertzeile] {
        zeilen
    }

    func mit(_ wert: [Wertzeile], ab: Zeitpunkt, eingabe: Zeitpunkt, nur: Bool) -> Wertstand {
        Wertstand(name: name, ab: ab, eingabe: eingabe, zeilen: wert, nur: nur)
    }
}

extension Insulinstand: Stand {
    var wert: Insulinname {
        name
    }

    func mit(_ wert: Insulinname, ab: Zeitpunkt, eingabe: Zeitpunkt, nur: Bool) -> Insulinstand {
        Insulinstand(name: wert, ab: ab, eingabe: eingabe, nur: nur)
    }
}

extension Pumpenuhrstand: Stand {
    var wert: Int {
        abstand
    }

    func mit(_ wert: Int, ab: Zeitpunkt, eingabe: Zeitpunkt, nur: Bool) -> Pumpenuhrstand {
        Pumpenuhrstand(abstand: wert, ab: ab, eingabe: eingabe, nur: nur)
    }
}

enum Staende {
    /// Es zaehlt der zuletzt eingetragene, der zu dieser Zeit schon galt. Vor dem ersten gilt der erste (T13).
    static func gilt<S: Stand>(_ staende: [S], um zeit: Zeitpunkt) -> S? {
        staende.last { !$0.ab.istNach(zeit) } ?? staende.first
    }

    /// `neuerStand` aus T12: alle Staende danach. Aendert sich nichts, kommen dieselben zurueck.
    ///
    /// - Neuer Wert: ein neuer Stand ab dieser Zeit.
    /// - Derselbe Wert, aber frueher: ebenso.
    /// - Derselbe Wert, aber erst spaeter: Dann war er bis dahin falsch. Fuer die Zeit davor kommen alle Staende
    ///   wieder, die vorher wirklich galten, jeder ab seiner Zeit und mit Merker, danach der jetzige.
    static func neu<S: Stand>(_ alte: [S], wert: S.Wert, ab gewaehlt: Zeitpunkt, eingabe: Zeitpunkt) -> [S] {
        guard let letzter = alte.last else {
            return alte
        }
        // Dieselbe Minute wie bisher heisst: dieselbe Zeit, mit ihren Sekunden.
        let ab = letzter.ab.istInDerselbenMinute(wie: gewaehlt) ? letzter.ab : gewaehlt
        guard letzter.wert == wert else {
            return alte + [letzter.mit(wert, ab: ab, eingabe: eingabe, nur: false)]
        }
        guard !ab.istGleichzeitig(letzter.ab) else {
            return alte
        }
        var staende = alte
        if ab.istNach(letzter.ab) {
            let echte = nimmZurueck(&staende, wert)
            staende += davor(echte, falsch: letzter.ab, richtig: ab, beginn: alte.first?.ab).map { wann, stand in
                letzter.mit(stand.wert, ab: wann, eingabe: eingabe, nur: true)
            }
        }
        return staende + [letzter.mit(wert, ab: ab, eingabe: eingabe, nur: false)]
    }

    /// Die letzten echten Staende mit diesem Wert bekommen den Merker. Zurueck kommt, was davor echt galt.
    /// Der allererste behaelt ihn nie, denn ab Testbeginn muss immer etwas gelten.
    private static func nimmZurueck<S: Stand>(_ staende: inout [S], _ wert: S.Wert) -> [S] {
        var echte = staende.enumerated().filter { !$0.element.nur }
        var zurueckgenommen: Set<Int> = []
        while let letzter = echte.last, letzter.element.wert == wert {
            echte = echte.dropLast()
            zurueckgenommen.insert(letzter.offset)
        }
        staende = staende.enumerated().map { stelle, stand in
            var stand = stand
            stand.nur = stand.nur || (stelle > 0 && zurueckgenommen.contains(stelle))
            return stand
        }
        return echte.map(\.element)
    }

    /// Was zwischen der falschen und der richtigen Zeit vorher galt, jeder Stand ab seiner Zeit.
    private static func davor<S: Stand>(
        _ echte: [S], falsch: Zeitpunkt, richtig: Zeitpunkt, beginn: Zeitpunkt?
    ) -> [(Zeitpunkt, S)] {
        var zeiten = [falsch]
        for stand in echte where stand.ab.istNach(falsch) && stand.ab.istVor(richtig) {
            // Beginnen zwei zur selben Zeit, zaehlt der spaeter eingetragene.
            zeiten = zeiten.filter { !$0.istGleichzeitig(stand.ab) } + [stand.ab]
        }
        return zeiten.sorted { $0.istVor($1) }.compactMap { wann in
            let galt = echte.last { stand in
                guard !stand.ab.istNach(wann) else {
                    return false
                }
                // Ein Stand genau ab der falschen Zeit ist der falsche selbst, ausser er gilt seit Testbeginn.
                return !stand.ab.istGleichzeitig(falsch) || beginn.map { stand.ab.istGleichzeitig($0) } ?? false
            }
            return galt.map { (wann, $0) }
        }
    }
}
