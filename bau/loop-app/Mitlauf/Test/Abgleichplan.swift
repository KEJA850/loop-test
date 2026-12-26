import Foundation
import Kern

// Was in Loops Speicher zu aendern ist, damit dort genau die Soll-Liste des Kerns steht (Bauplan T13).
// Nur Zahlen und Vergleiche. Lesen und Schreiben macht `TestAbgleichLoop`.

/// Alles, was uns gehoert, faengt so an. Anderes fasst der Abgleich nie an.
let eigeneKennung = "test-"

/// Eine Dosis, so wie sie in Loops Speicher steht oder stehen soll.
struct Dosisbild: Equatable {
    enum Art: Equatable {
        case bolus
        case pause
        case rate
        /// Schreiben wir nie. Steht so etwas unter unserer Kennung, wird es ersetzt.
        case andere
    }

    var kennung: String
    var art: Art
    var beginn: Date
    /// Bei allem, was sofort abgegeben wurde, gleich dem Beginn.
    var ende: Date
    /// Wirklich abgegeben, in IE.
    var menge: Double
    /// IE/h, nur bei `.rate`, sonst 0.
    var rate: Double
    /// IE/h laut Basalplan, `nil` beim Bolus.
    var planrate: Double?
    var insulin: Insulinname?
    /// Von Hand eingetragen, nicht automatisch und nicht mehr veraenderlich. So schreiben wir jede.
    var istVonHand = true

    func istGleich(_ andere: Dosisbild) -> Bool {
        kennung == andere.kennung && art == andere.art && insulin == andere.insulin && istVonHand == andere.istVonHand
            && Nahe.zeit(beginn, andere.beginn) && Nahe.zeit(ende, andere.ende)
            && Nahe.menge(menge, andere.menge) && Nahe.menge(rate, andere.rate) && Nahe.menge(planrate, andere.planrate)
    }
}

struct Essensbild: Equatable {
    var kennung: String
    var zeit: Date
    var gramm: Double
    /// Sekunden. `nil` schreiben wir nie.
    var dauer: TimeInterval?

    func istGleich(_ anderes: Essensbild) -> Bool {
        kennung == anderes.kennung && Nahe.zeit(zeit, anderes.zeit) && Nahe.menge(gramm, anderes.gramm) && Nahe.menge(dauer, anderes.dauer)
    }
}

/// Beides geht als Kommazahl durch eine Datenbank. Kleiner als das ist es kein Unterschied.
private enum Nahe {
    static func zeit(_ a: Date, _ b: Date) -> Bool {
        abs(a.timeIntervalSince(b)) < 0.0005
    }

    static func menge(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) < 1e-9
    }

    static func menge(_ a: Double?, _ b: Double?) -> Bool {
        guard let a, let b else {
            return a == nil && b == nil
        }
        return menge(a, b)
    }
}

struct Abgleichplan: Equatable {
    /// Kennungen, die es nicht mehr gibt. Und solche, die doppelt dastehen: Sie werden danach neu geschrieben.
    private(set) var dosenWeg: [String] = []
    private(set) var dosenHin: [Dosisbild] = []
    private(set) var essenWeg: [Essensbild] = []
    private(set) var essenHin: [Essensbild] = []
    /// Nur eine laufende Pause ist ein Stueck laenger geworden. Dann bleibt gueltig, was Loop sich gemerkt hat (T15).
    private(set) var nurPauseLaenger = false

    /// So viel laenger darf sie dafuer hoechstens geworden sein. War die App laenger weg, rechnet Loop alles neu.
    private static let hoechstensLaenger: TimeInterval = 600

    var istLeer: Bool {
        dosenWeg.isEmpty && dosenHin.isEmpty && essenWeg.isEmpty && essenHin.isEmpty
    }

    init(soll: Loopsoll, dosen: [Dosisbild], essen: [Essensbild]) {
        let sollDosen = soll.dosen.map(Dosisbild.init).filter(\.istErlaubt)
        let istDosen = Dictionary(grouping: dosen.filter { $0.kennung.hasPrefix(eigeneKennung) }, by: \.kennung)
        let gewollt = Set(sollDosen.map(\.kennung))
        dosenWeg = istDosen.filter { !gewollt.contains($0.key) || $0.value.count > 1 }.map(\.key).sorted()
        dosenHin = sollDosen.filter { neue in
            guard let alte = istDosen[neue.kennung], alte.count == 1 else {
                return true
            }
            return !alte[0].istGleich(neue)
        }

        let sollEssen = soll.essen.map(Essensbild.init)
        let istEssen = Dictionary(grouping: essen.filter { $0.kennung.hasPrefix(eigeneKennung) }, by: \.kennung)
        let gewolltesEssen = Set(sollEssen.map(\.kennung))
        essenWeg = istEssen.filter { !gewolltesEssen.contains($0.key) }.compactMap(\.value.first).sorted { $0.kennung < $1.kennung }
        essenHin = sollEssen.filter { neues in
            guard let altes = istEssen[neues.kennung], altes.count == 1 else {
                return true
            }
            return !altes[0].istGleich(neues)
        }

        nurPauseLaenger = dosenWeg.isEmpty && essenWeg.isEmpty && essenHin.isEmpty && !dosenHin.isEmpty
            && dosenHin.allSatisfy { Self.verlaengert($0, dosen) }
    }

    private static func verlaengert(_ neue: Dosisbild, _ dosen: [Dosisbild]) -> Bool {
        guard neue.art == .pause else {
            return false
        }
        if let alte = dosen.first(where: { $0.kennung == neue.kennung }) {
            var gestreckt = alte
            gestreckt.ende = neue.ende
            let mehr = neue.ende.timeIntervalSince(alte.ende)
            return gestreckt.istGleich(neue) && (0...hoechstensLaenger).contains(mehr)
        }
        // Ein neues Stueck derselben Pause, weil sie gerade ueber eine Grenze im Basalplan laeuft.
        return dosen.contains { alte in
            alte.art == .pause && alte.umstellung == neue.umstellung && (0...hoechstensLaenger).contains(neue.ende.timeIntervalSince(alte.ende))
        }
    }
}

extension Dosisbild {
    init(_ dosis: Loopdosis) {
        kennung = dosis.kennung
        beginn = dosis.beginn.datum
        ende = dosis.ende?.datum ?? dosis.beginn.datum
        menge = dosis.menge
        insulin = dosis.insulin
        switch dosis.art {
        case .bolus:
            art = .bolus
            rate = 0
            planrate = nil
        case .pause:
            art = .pause
            rate = 0
            planrate = dosis.planrate
        case .rate:
            art = .rate
            rate = dosis.rate
            planrate = dosis.planrate
        }
    }

    /// Eine Pause ohne Dauer hielte Loop fuer eine laufende und verlaengerte sie bei jedem Lesen bis jetzt. Der Kern
    /// laesst solche Stuecke schon weg. Hier steht es noch einmal, weil Loops Zahl danach lange zu hoch waere.
    fileprivate var istErlaubt: Bool {
        (art == .bolus ? ende >= beginn : ende > beginn) && menge.isFinite && rate.isFinite && (planrate ?? 0).isFinite
    }

    /// `test-<id>-1` und `test-<id>-2` gehoeren zur selben Umstellung.
    fileprivate var umstellung: Substring {
        kennung.lastIndex(of: "-").map { kennung[..<$0] } ?? kennung[...]
    }
}

extension Essensbild {
    init(_ essen: Loopessen) {
        kennung = essen.kennung
        zeit = essen.zeit.datum
        gramm = Double(essen.gramm)
        dauer = essen.tempo.dauer
    }
}

extension Tempo {
    /// Loops eigene drei Zeiten (LoopCoreConstants.swift:19). Ein Test vergleicht sie damit.
    var dauer: TimeInterval {
        switch self {
        case .schnell: return 30 * 60
        case .normal: return 3 * 3600
        case .langsam: return 5 * 3600
        }
    }
}
