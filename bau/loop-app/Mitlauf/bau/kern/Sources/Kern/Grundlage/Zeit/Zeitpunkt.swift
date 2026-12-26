import Foundation

/// Ein Moment mit dem Abstand zur Weltzeit, der dort galt.
///
/// - Dauer und Reihenfolge kommen aus dem Moment.
/// - Uhrzeit und Tag kommen aus dem Abstand. Er wird einmal beim Eintragen festgelegt und nie neu gerechnet.
/// - Es gibt absichtlich kein `<`, kein `+` und keine Zahl nach aussen. So kann niemand mit
///   „Minuten seit heute“ rechnen, das geht bei Zeitumstellung, Mitternacht und auf Reisen schief.
public struct Zeitpunkt: Hashable, Sendable {
    /// Ganze Tausendstelsekunden seit dem 1.1.1970, Weltzeit. Genauer steht es auch in der Datei nicht.
    public let tausendstel: Int
    public let abstand: Abstand

    private static let tausendstelJeTag = 86_400_000

    /// Apples Null liegt am 1.1.2001. Von dort gerechnet sind die Bruchteile genauer.
    private static let tausendstelBis2001 = 978_307_200_000

    /// Der einzige Weg zu einem Zeitpunkt. Er muss am Ort zwischen 1970 und 2099 liegen.
    public init?(tausendstel: Int, abstand: Abstand) {
        let amOrt = tausendstel + abstand.sekunden * 1000
        guard (0..<(Tag.letzteNummer + 1) * Self.tausendstelJeTag).contains(amOrt) else {
            return nil
        }
        self.tausendstel = tausendstel
        self.abstand = abstand
    }

    public init?(datum: Date, abstand: Abstand) {
        // Abschneiden, nie aufrunden: Sonst rutscht ein Sensorwert ueber die vollen 5 Minuten.
        // Das Tausendstel eines Tausendstels gleicht aus, dass ein Date Bruchteile nur fast genau kennt.
        let roh = (datum.timeIntervalSinceReferenceDate * 1000 + 0.001).rounded(.down)
        guard abs(roh) < 1e13 else {
            return nil
        }
        self.init(tausendstel: Int(roh) + Self.tausendstelBis2001, abstand: abstand)
    }

    /// Beim Eintragen: die Zeitzone, die das iPhone jetzt hat, mit dem Abstand, der dort zu `datum` galt.
    public init?(datum: Date, zone: TimeZone) {
        guard let abstand = Abstand(sekunden: zone.secondsFromGMT(for: datum)) else {
            return nil
        }
        self.init(datum: datum, abstand: abstand)
    }

    public var datum: Date {
        Date(timeIntervalSinceReferenceDate: Double(tausendstel - Self.tausendstelBis2001) / 1000)
    }

    // MARK: Dauer und Reihenfolge, aus dem Moment

    public func dauer(bis spaeter: Zeitpunkt) -> Dauer {
        .tausendstel(spaeter.tausendstel - tausendstel)
    }

    public func istVor(_ anderer: Zeitpunkt) -> Bool {
        tausendstel < anderer.tausendstel
    }

    public func istNach(_ anderer: Zeitpunkt) -> Bool {
        anderer.istVor(self)
    }

    /// Derselbe Moment, auch wenn die Uhr daneben eine andere Zeit zeigt.
    public func istGleichzeitig(_ anderer: Zeitpunkt) -> Bool {
        tausendstel == anderer.tausendstel
    }

    /// Grenzen zaehlen in ganzen Minuten, Sekunden vorher bei beiden abgeschnitten, genau wie auf dem Bildschirm.
    public func ganzeMinuten(bis spaeter: Zeitpunkt) -> Int {
        spaeter.minute - minute
    }

    /// Volle Minuten seit 1970, Weltzeit.
    private var minute: Int {
        amOrt / 60_000 - abstand.sekunden / 60
    }

    public func istInDerselbenMinute(wie anderer: Zeitpunkt) -> Bool {
        ganzeMinuten(bis: anderer) == 0
    }

    /// Eine gewaehlte Uhrzeit ist die volle Minute. Bezieht sie sich auf `anderer` in derselben Minute und laege davor,
    /// ist genau die gemeint. Sonst laege ein Ende manchmal 33 Sekunden vor dem Beginn (bruecke.md 2.1, Angleichen).
    public func nichtVorInDerselbenMinute(_ anderer: Zeitpunkt) -> Zeitpunkt {
        istInDerselbenMinute(wie: anderer) && istVor(anderer) ? anderer : self
    }

    /// Der neue Zeitpunkt bekommt den Abstand, der in dieser Zone dann gilt.
    public func verschoben(um dauer: Dauer, zone: TimeZone) -> Zeitpunkt? {
        guard let roh = Zeitpunkt(tausendstel: tausendstel + dauer.tausendstel, abstand: abstand) else {
            return nil
        }
        return Zeitpunkt(datum: roh.datum, zone: zone)
    }

    /// Mit demselben Abstand. Nur fuer Loop und fuer Grenzen, dort zaehlt allein der Moment.
    public func spaeter(um dauer: Dauer) -> Zeitpunkt? {
        Zeitpunkt(tausendstel: tausendstel + dauer.tausendstel, abstand: abstand)
    }

    // MARK: Uhrzeit und Tag, aus dem Abstand

    private var amOrt: Int {
        tausendstel + abstand.sekunden * 1000
    }

    public var uhrzeit: Uhrzeit {
        Uhrzeit(seitMitternacht: amOrt % Self.tausendstelJeTag)
    }

    /// Der Tag, unter dem der Verlauf ihn zeigt.
    public var tag: Tag {
        Tag(gepruefteNummer: amOrt / Self.tausendstelJeTag)
    }

    // MARK: Text

    /// Die einzige Schreibweise: `2027-03-28T14:05:37.412+02:00`.
    public var text: String {
        let uhr = uhrzeit
        let sekunden = mitNullen(uhr.sekunde, stellen: 2) + "." + mitNullen(uhr.tausendstel, stellen: 3)
        return tag.text + "T" + uhr.text + ":" + sekunden + abstand.text
    }

    /// Liest nur, was `text` schreibt. Ohne Nachkommastellen oder mit `Z` gilt es nicht.
    public init?(text: String) {
        var leser = Textleser(text)
        guard let tag = Tag(leser: &leser),
              leser.zeichen(Zeichen.zeitbeginn),
              let stunde = leser.ziffern(2),
              leser.zeichen(Zeichen.doppelpunkt),
              let minute = leser.ziffern(2),
              leser.zeichen(Zeichen.doppelpunkt),
              let sekunde = leser.ziffern(2),
              leser.zeichen(Zeichen.punkt),
              let tausendstel = leser.ziffern(3),
              let uhr = Uhrzeit(stunde: stunde, minute: minute, sekunde: sekunde, tausendstel: tausendstel),
              let abstand = Abstand(leser: &leser),
              leser.istAmEnde else {
            return nil
        }
        self.init(tag: tag, uhrzeit: uhr, abstand: abstand)
    }

    private init?(tag: Tag, uhrzeit: Uhrzeit, abstand: Abstand) {
        let amOrt = tag.nummer * Self.tausendstelJeTag + uhrzeit.seitMitternacht
        self.init(tausendstel: amOrt - abstand.sekunden * 1000, abstand: abstand)
    }

    // MARK: Von der Uhr zum Moment

    /// Was eine gewaehlte Uhrzeit bedeutet. Zweimal im Jahr ist die Antwort nicht eindeutig.
    public enum Suche: Hashable, Sendable {
        case genau(Zeitpunkt)
        /// Ende Oktober gibt es die Stunde von 2 bis 3 zweimal.
        case doppelt(frueher: Zeitpunkt, spaeter: Zeitpunkt)
        /// Ende Maerz gibt es sie gar nicht. `stattdessen` ist die Uhrzeit nach dem Sprung.
        case gibtEsNicht(stattdessen: Zeitpunkt)
    }

    /// Sucht den Moment zu einer Uhrzeit am Ort. Geraten wird nichts, das entscheidet der Aufrufer.
    public static func suche(tag: Tag, uhrzeit: Uhrzeit, zone: TimeZone) -> Suche? {
        // Einen Tag davor und danach nachsehen: Dazwischen liegt hoechstens eine Umstellung.
        guard let inWeltzeit = Zeitpunkt(tag: tag, uhrzeit: uhrzeit, abstand: .weltzeit) else {
            return nil
        }
        let einTag: TimeInterval = 86_400
        guard let davor = Abstand(sekunden: zone.secondsFromGMT(for: inWeltzeit.datum - einTag)),
              let danach = Abstand(sekunden: zone.secondsFromGMT(for: inWeltzeit.datum + einTag)) else {
            return nil
        }
        let mitDavor = Zeitpunkt(tag: tag, uhrzeit: uhrzeit, abstand: davor)
        let mitDanach = Zeitpunkt(tag: tag, uhrzeit: uhrzeit, abstand: danach)
        // Ein Abstand passt nur, wenn die Zone zu diesem Moment wirklich so weit weg war.
        let passtDavor = mitDavor.flatMap { $0.stimmt(in: zone) ? $0 : nil }
        let passtDanach = mitDanach.flatMap { $0.stimmt(in: zone) ? $0 : nil }
        switch (passtDavor, passtDanach) {
        case (let frueher?, let spaeter?):
            return frueher == spaeter ? .genau(frueher) : .doppelt(frueher: frueher, spaeter: spaeter)
        case (let treffer?, nil), (nil, let treffer?):
            return .genau(treffer)
        case (nil, nil):
            return mitDavor.flatMap { Zeitpunkt(datum: $0.datum, zone: zone) }.map { .gibtEsNicht(stattdessen: $0) }
        }
    }

    private func stimmt(in zone: TimeZone) -> Bool {
        zone.secondsFromGMT(for: datum) == abstand.sekunden
    }
}

extension Abstand {
    init?(leser: inout Textleser) {
        guard let vorzeichen = leser.irgendeines(),
              let stunden = leser.ziffern(2),
              leser.zeichen(Zeichen.doppelpunkt),
              let minuten = leser.ziffern(2),
              minuten < 60 else {
            return nil
        }
        let sekunden = (stunden * 60 + minuten) * 60
        switch vorzeichen {
        case Zeichen.plus:
            self.init(sekunden: sekunden)
        case Zeichen.strich where sekunden > 0:
            self.init(sekunden: -sekunden)
        default:
            return nil
        }
    }
}

extension Zeitpunkt: Codable {
    public init(from decoder: Decoder) throws {
        let behaelter = try decoder.singleValueContainer()
        let text = try behaelter.decode(String.self)
        guard let zeitpunkt = Zeitpunkt(text: text) else {
            throw DecodingError.dataCorruptedError(in: behaelter, debugDescription: "keine Zeit: \(text)")
        }
        self = zeitpunkt
    }

    public func encode(to encoder: Encoder) throws {
        var behaelter = encoder.singleValueContainer()
        try behaelter.encode(text)
    }
}
