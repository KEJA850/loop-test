import Foundation

extension Rest {
    /// Ein Teil des offenen Blatts, zum Beispiel die Mahlzeit oder die Umstellung an der Pumpe.
    struct Teil {
        let teil: String
        let nummer: String
        let id: String?
    }

    var teile: [Teil] {
        guard case .liste(let liste)? = inhalt?["teile"] else {
            return []
        }
        return liste.compactMap { zeile in
            guard case .felder(let felder) = zeile,
                  case .text(let teil)? = felder["teil"],
                  case .text(let nummer)? = felder["nummer"] else {
                return nil
            }
            guard case .text(let id)? = felder["id"] else {
                return Teil(teil: teil, nummer: nummer, id: nil)
            }
            return Teil(teil: teil, nummer: nummer, id: id)
        }
    }
}

/// `sicherung.json`: was gerade angefangen, aber noch nicht gebucht ist (bruecke.md 6).
///
/// Der Inhalt gehoert der Seite. Der Kern prueft nur, ob es die Fassung ist, die er durchreichen darf.
struct Sicherung: Speicherbar {
    static let format = 1

    static let umrechnungen: [Int: Umrechnung] = [:]

    private struct Form1: Codable {
        let format: Int
        let folge: Int
        @OderNull var inhalt: [String: JSONWert]?
    }

    let eingabe: Rest

    init(_ eingabe: Rest) {
        self.eingabe = eingabe
    }

    init(daten: Data, felder alte: [String: JSONWert], format: Int) throws {
        let felder = try Umrechnungen.rechne(alte, von: format, bis: Self.format, Self.umrechnungen)
        let gelesen = try Form.lies(Form1.self, aus: Data(JSONWert.felder(felder).festerText.utf8))
        guard Rest.erlaubteFolge.contains(gelesen.folge) else {
            throw Formfehler(stelle: "folge")
        }
        if let verstoss = Self.verstoss(gelesen.inhalt) {
            throw Formfehler(stelle: "inhalt." + verstoss.stelle)
        }
        eingabe = Rest(folge: gelesen.folge, inhalt: gelesen.inhalt)
    }

    /// Ist das eine Eingabe, die diese Seite versteht? Gilt fuer die Datei, fuer `rest` und fuer `danach`.
    /// Geprueft wird Feld fuer Feld nach dem Vertrag (bruecke.md 6.1), auch die Fassung.
    static func verstoss(_ inhalt: [String: JSONWert]?) -> Verstoss? {
        inhalt.flatMap { Vertrag.verstoss(gegen: "sicherung.inhalt", .felder($0)) }
    }

    /// Die Folge aus einer Datei, die sonst nicht zu gebrauchen ist. `nil`, wenn nicht einmal sie lesbar ist.
    static func folge(_ lesung: Lesung) -> Int? {
        guard case .inhalt(let daten) = lesung,
              case .felder(let felder)? = JSONLeser.lies(daten),
              case .zahl(let folge)? = felder["folge"] else {
            return nil
        }
        return Int(exactly: folge).flatMap { $0 <= Rest.erlaubteFolge.upperBound ? $0 : nil }
    }

    func daten() throws -> Data {
        try Form.schreibe(Form1(format: Self.format, folge: eingabe.folge, inhalt: eingabe.inhalt))
    }
}
