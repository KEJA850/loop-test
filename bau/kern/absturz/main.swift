import Foundation

// Wird nur von absturz.py gebaut und abgeschossen. Gehoert nicht zum Kern.
// Bucht ohne Pause Fingertests auf eine wirkliche Platte und meldet jeden erst, wenn der Kern ihn bestaetigt.
//   Aufruf:  buchen <Ordner> [<alter Auftrag, der noch einmal kommt>]

struct Einrichten: Handlung {
    static let name = "einrichten"
    static let phase = Phase.einrichtung

    func wende(auf p: inout Protokoll, lage: Lage) throws(Ablehnung) -> UUID? {
        p.einrichtung = nil
        p.testBeginn = lage.jetzt
        return nil
    }
}

func sage(_ text: String) {
    FileHandle.standardOutput.write(Data((text + "\n").utf8))
}

func kennung(_ nummer: Int) -> String {
    "00000000-0000-4000-8000-" + String(format: "%012X", nummer)
}

let argumente = Array(CommandLine.arguments.dropFirst())
let platte = EchtePlatte(ordner: URL(fileURLWithPath: argumente.first ?? "."))
try platte.legeOrdnerAn()
let buch = Buchhalter(platte: platte, uhr: .iPhone, melde: { sage("MELDUNG \($0)") })

func stand() -> Protokoll {
    guard case .bereit(let p) = buch.zustand else {
        sage("UNLESBAR")
        exit(3)
    }
    return p
}

if stand().einrichtung != nil {
    _ = buch.bucheAusDerApp(Einrichten())
}
sage("DA " + stand().fingertests.map(\.id.uuidString).joined(separator: " "))

if let alter = argumente.dropFirst().first {
    let basis = "\"basis\":\(stand().stand),"
    let text = alter.replacingOccurrences(of: "\"basis\":[0-9]+,", with: basis, options: .regularExpression)
    let antwort = buch.nimm(Data(text.utf8)).antwort
    sage("NOCHMAL \(antwort.ok) \(antwort.schonGebucht) \(antwort.id?.uuidString ?? "")")
}

while true {
    let p = stand()
    let nummer = kennung(p.fingertests.count + 1)
    let jetzt = Zeitpunkt(datum: Date(), zone: TimeZone.current)?.text ?? ""
    let text = "{\"bruecke\":1,\"auftrag\":\"fingertest_anlegen\",\"nummer\":\"\(nummer)\",\"jetzt\":\"\(jetzt)\",\"basis\":\(p.stand),"
        + "\"danach\":{\"folge\":1,\"inhalt\":null},\"inhalt\":{\"id\":\"\(nummer)\",\"zeit\":\"\(jetzt)\",\"wert\":122}}"
    sage("SENDE " + text)
    let antwort = buch.nimm(Data(text.utf8)).antwort
    sage(antwort.ok ? "OK \(nummer)" : "ABGELEHNT \(antwort)")
}
