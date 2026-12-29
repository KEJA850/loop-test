import Foundation

/// Wie ein Finger zu Ende ging.
enum Fingerende: String, Sendable {
    case losgelassen
    /// iOS hat ihn abgebrochen, oder die Fläche war weg, bevor er losließ.
    case weggenommen
}

enum Urteil: Equatable, Sendable {
    case zaehlt(String)
    case zaehltNicht(String)

    var ja: Bool {
        if case .zaehlt = self { return true }
        return false
    }

    var text: String {
        switch self {
        case .zaehlt(let grund): return "zählt: " + grund
        case .zaehltNicht(let grund): return "zählt nicht: " + grund
        }
    }
}

/// Was eine Fläche über einen Finger weiß, der gerade liegt.
struct Fingerspur: Equatable, Sendable {
    /// Wann er wirklich aufsetzte, als Laufzeit. Leer: Das lässt sich nicht sagen.
    var aufgesetzt: Double?
    /// Die größte Entfernung vom Aufsetzen, in Punkten des Fensters.
    var gewandert = 0.0
    var warDaneben = false
}

/// Die ganze Entscheidung an einer Stelle, ohne UIKit.
struct Fingerregel: Equatable, Sendable {
    static let spielraum = 10.0

    var strenge: Strenge
    /// Eine strenge Fläche nimmt vor diesem Moment nichts an. Es zählt, wann der Finger aufsetzte, nicht, wann die App davon erfuhr.
    var ruhtBis: Double?

    init(_ strenge: Strenge, ruhtBis: Double? = nil) {
        self.strenge = strenge
        self.ruhtBis = ruhtBis
    }

    /// - drauf: Der Finger war zuletzt dort, wo die Fläche beim Aufsetzen lag. Ein Blatt, das unter dem Finger wegrutscht, ist kein Finger, der
    ///   weggezogen wurde. Der strengen reicht das nicht, sie sieht auch an `warDaneben`, ob sie selbst noch unter ihm lag.
    /// - sichtbar: Es liegt nichts darüber, und die Fläche nimmt Tipps an.
    func urteil(_ spur: Fingerspur, _ ende: Fingerende, drauf: Bool, sichtbar: Bool) -> Urteil {
        switch strenge {
        case .nachsichtig:
            // Eine kaputte Entfernung ist keine große.
            let nah = !(spur.gewandert > Self.spielraum)
            switch ende {
            case .losgelassen: return drauf || nah ? .zaehlt("losgelassen") : .zaehltNicht("daneben losgelassen")
            case .weggenommen: return drauf && nah ? .zaehlt("weggenommen") : .zaehltNicht("weggezogen, dann weggenommen")
            }
        case .streng:
            guard ende == .losgelassen else { return .zaehltNicht("weggenommen") }
            guard sichtbar else { return .zaehltNicht("verdeckt oder grau") }
            guard drauf, !spur.warDaneben else { return .zaehltNicht("war daneben") }
            return ruht(spur.aufgesetzt) ? .zaehltNicht("ruhte beim Aufsetzen noch") : .zaehlt("losgelassen")
        }
    }

    /// Die Bedienungshilfen lösen aus, ohne dass ein Finger auf der Fläche liegt. Dieselbe Tür, dieselbe Ruhe.
    func urteilVorlesen(um jetzt: Double?, sichtbar: Bool) -> Urteil {
        guard sichtbar else { return .zaehltNicht("verdeckt oder grau") }
        return strenge == .streng && ruht(jetzt) ? .zaehltNicht("ruht noch") : .zaehlt("vorgelesen")
    }

    private func ruht(_ moment: Double?) -> Bool {
        guard let ruhtBis else { return false }
        guard let moment else { return true }
        // So herum: Mit einer kaputten Zahl ruht sie.
        return !(moment >= ruhtBis)
    }
}

/// Die eine Stelle, an der aus dem Zeitstempel eines Fingers eine Laufzeit wird.
///
/// Der Stempel von iOS steht im Schlaf still, die Laufzeit zählt weiter. Umgerechnet wird über das Alter des Stempels.
struct Fingeruhr: Sendable {
    /// Sekunden seit dem Start des iPhones, auch im Schlaf. Am iPhone `CLOCK_MONOTONIC_RAW`.
    let laufzeit: @Sendable () -> Double
    /// Dieselbe Uhr wie `UITouch.timestamp`. Am iPhone `ProcessInfo.systemUptime`.
    let wachzeit: @Sendable () -> Double

    /// Leer, wenn der Stempel nicht stimmen kann.
    func moment(_ stempel: Double) -> Double? {
        let alter = wachzeit() - stempel, jetzt = laufzeit()
        guard alter.isFinite, jetzt.isFinite, alter > -0.1, stempel >= 0 else { return nil }
        return jetzt - max(0, alter)
    }
}

/// Zeichen aus sich überlappenden Fingern. Setzt der nächste auf, zählen alle, die noch liegen, in der Reihenfolge des Aufsetzens.
struct Zeichenfolge: Equatable, Sendable {
    private struct Lieger: Equatable, Sendable {
        var finger: Int
        var zeichen: String
        var gezaehlt = false
    }

    private(set) var text = ""
    private var liegend: [Lieger] = []

    mutating func auf(_ finger: Int, _ zeichen: String) {
        for stelle in liegend.indices { zaehle(stelle) }
        liegend.append(Lieger(finger: finger, zeichen: zeichen))
    }

    mutating func los(_ finger: Int, zaehlt: Bool) {
        guard let stelle = liegend.firstIndex(where: { $0.finger == finger }) else { return }
        if zaehlt { zaehle(stelle) }
        liegend.remove(at: stelle)
    }

    mutating func leere() {
        text = ""
        liegend = []
    }

    private mutating func zaehle(_ stelle: Int) {
        guard !liegend[stelle].gezaehlt else { return }
        liegend[stelle].gezaehlt = true
        text += liegend[stelle].zeichen
    }
}
