/// Was auf der Uhr steht, ohne Tag und ohne Zeitzone.
public struct Uhrzeit: Hashable, Sendable {
    public let stunde: Int
    public let minute: Int
    public let sekunde: Int
    public let tausendstel: Int

    public init?(stunde: Int, minute: Int, sekunde: Int, tausendstel: Int) {
        guard (0...23).contains(stunde),
              (0...59).contains(minute),
              (0...59).contains(sekunde),
              (0...999).contains(tausendstel) else {
            return nil
        }
        self.stunde = stunde
        self.minute = minute
        self.sekunde = sekunde
        self.tausendstel = tausendstel
    }

    /// Eine volle Minute, wie sie sie auf dem iPhone waehlt.
    public init?(stunde: Int, minute: Int) {
        self.init(stunde: stunde, minute: minute, sekunde: 0, tausendstel: 0)
    }

    /// Aus den Tausendsteln seit Mitternacht. Nur mit weniger als einem ganzen Tag aufrufen.
    init(seitMitternacht: Int) {
        tausendstel = seitMitternacht % 1000
        sekunde = seitMitternacht / 1000 % 60
        minute = seitMitternacht / 60_000 % 60
        stunde = seitMitternacht / 3_600_000
    }

    var seitMitternacht: Int {
        ((stunde * 60 + minute) * 60 + sekunde) * 1000 + tausendstel
    }

    /// Wie auf dem iPhone: `07:05`.
    public var text: String {
        mitNullen(stunde, stellen: 2) + ":" + mitNullen(minute, stellen: 2)
    }
}
