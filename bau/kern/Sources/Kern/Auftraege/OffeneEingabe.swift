import Foundation

/// Die angefangene Eingabe, so wie die Seite sie nach dem Laden bekommt.
public struct OffeneEingabe: Equatable, Sendable {
    public let folge: Int
    public let inhalt: [String: JSONWert]?
    /// Diese Teile sind schon gebucht. Die Seite leert nur sie und gibt ihnen eine neue Kennung.
    public let erledigt: [String]
}

enum Eingabepruefung: Equatable {
    case offen(erledigt: [String])
    /// Schon gespeichert, also still weg.
    case gebucht
    /// Zeigt auf etwas, das es nicht mehr gibt.
    case passtNicht
}

extension Protokoll {
    private static let haupt = "haupt"

    /// Nr. 4 bis 6 aus bruecke.md 6.3.
    func pruefe(_ eingabe: Rest, lieblingsessen: Set<UUID>) -> Eingabepruefung {
        let bezug = Bezug(eingabe.inhalt?["bezug"])
        let bekannt = Set(kennungen).union(lieblingsessen).map(\.uuidString)
        let nummern = gebucht.map(\.nummer.uuidString)
        let erledigt = eingabe.teile.filter { teil in
            // Beim Aendern steht die Kennung natuerlich schon da.
            let gibtEs = teil.id.map { bekannt.contains($0) && $0 != bezug?.id } ?? false
            return nummern.contains(teil.nummer) || gibtEs
        }
        .map(\.teil)
        guard !erledigt.contains(Self.haupt) else {
            return .gebucht
        }
        guard let bezug else {
            return .offen(erledigt: erledigt)
        }
        if stehtAndersDa(bezug, in: eingabe.inhalt?["blatt"]) {
            return .gebucht
        }
        if let id = bezug.id, !bekannt.contains(id) {
            return .passtNicht
        }
        return .offen(erledigt: erledigt)
    }

    /// Hat sich seit dem Oeffnen geaendert, worauf sich das Blatt bezieht? Dann war die Aenderung schon gespeichert.
    private func stehtAndersDa(_ bezug: Bezug, in blatt: JSONWert?) -> Bool {
        switch bezug.art {
        case .eintrag:
            guard let eintrag = eintraege.first(where: { $0.jetzt.id.uuidString == bezug.id }) else {
                return false
            }
            let andere = bezug.zahl("alte_staende").map { $0 != eintrag.frueher.count } ?? false
            return eintrag.jetzt.geloescht != nil || andere
        case .pumpe:
            // Beendet wird sie nur in der Uhrzeitwahl. Wer sie bloss ansah, soll sie auch nach dem Neuladen sehen.
            let beendet = blatt == .text("zeit")
            return pumpe.contains { $0.id.uuidString == bezug.id && ($0.geloescht != nil || (beendet && $0.endeEingabe != nil)) }
        case .fingertest:
            return fingertests.contains { $0.id.uuidString == bezug.id && $0.geloescht != nil }
        case .notiz:
            guard let notiz = notizen.first(where: { $0.id.uuidString == bezug.id }) else {
                return false
            }
            return notiz.geloescht != nil || bezug.beimOeffnen != JSONWert(damals(notiz))
        case .wert:
            return bezug.zahl("staende") != werte.filter { $0.name.rawValue == bezug.name }.count
        case .insulin:
            return bezug.zahl("staende") != insulin.count
        case .pumpenuhr:
            return bezug.zahl("staende") != pumpenuhr.count
        }
    }

    /// Wie die Notiz jetzt im Blatt stuende.
    func damals(_ notiz: Notiz) -> NotizAendern.Damals {
        let umstand = umstaende.first { $0.id == notiz.umstand }
        return NotizAendern.Damals(text: notiz.text, art: umstand?.art, beginn: notiz.zeit, ende: umstand?.ende)
    }
}

/// Worauf sich das offene Blatt bezieht, und was beim Oeffnen galt. Die Form ist da schon geprueft.
private struct Bezug {
    enum Art: String {
        case eintrag
        case pumpe
        case fingertest
        case notiz
        case wert
        case insulin
        case pumpenuhr
    }

    let art: Art
    let id: String?
    let name: String?
    let beimOeffnen: JSONWert?

    init?(_ wert: JSONWert?) {
        guard case .felder(let felder)? = wert, case .text(let art)? = felder["art"], let art = Art(rawValue: art) else {
            return nil
        }
        self.art = art
        id = Self.text(felder["id"])
        name = Self.text(felder["name"])
        beimOeffnen = felder["beim_oeffnen"]
    }

    private static func text(_ wert: JSONWert?) -> String? {
        guard case .text(let text)? = wert else {
            return nil
        }
        return text
    }

    func zahl(_ feld: String) -> Int? {
        guard case .felder(let felder)? = beimOeffnen, case .zahl(let zahl)? = felder[feld] else {
            return nil
        }
        return Int(exactly: zahl)
    }
}
