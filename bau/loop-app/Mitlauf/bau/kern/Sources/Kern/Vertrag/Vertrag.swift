import Foundation

/// Der ganze Vertrag aus `bau/bruecke.md`, lesbar fuer den Kern. Er prueft damit jeden Auftrag und jede Datei.
struct Vertrag: Sendable {
    let regeln: [String: Regel]
    /// Welche Auftraege es gibt, und ob sie buchen.
    let auftraege: [String: Bool]

    /// `nil` kann nur bei einem Fehler im Bau herauskommen. Ein Test vergleicht ihn mit der Datei.
    static let eingebaut = Vertrag(regeln: Vertragstext.regeln, auftraege: Vertragstext.auftraege)

    init?(regeln: String, auftraege: String = "{}") {
        guard case .felder(let texte)? = JSONLeser.lies(Data(regeln.utf8)),
              case .felder(let buchen)? = JSONLeser.lies(Data(auftraege.utf8)) else {
            return nil
        }
        var gelesen: [String: Regel] = [:]
        for (name, text) in texte {
            guard let regel = Regel(text) else {
                return nil
            }
            gelesen.updateValue(regel, forKey: name)
        }
        let verweise = gelesen.values.reduce(into: Set<String>()) { $0.formUnion($1.verweise) }
        guard verweise.isSubset(of: gelesen.keys) else {
            return nil
        }
        self.regeln = gelesen
        self.auftraege = buchen.compactMapValues { wert in
            guard case .wahrheit(let bucht) = wert else {
                return nil
            }
            return bucht
        }
    }

    /// Die erste Stelle, die nicht passt. `nil`: alles in Ordnung.
    func verstoss(gegen name: String, _ wert: JSONWert) -> Verstoss? {
        guard let regel = regeln[name] else {
            return Verstoss(grund: .unbekannt, stelle: "")
        }
        return pruefe(regel, wert, "").map { Verstoss(grund: $0.grund, stelle: String($0.stelle.drop { $0 == "." })) }
    }

    /// Dasselbe fuer einen Inhalt aus der Datei oder aus der Bruecke.
    static func verstoss(gegen name: String, _ wert: JSONWert) -> Verstoss? {
        guard let eingebaut else {
            return Verstoss(grund: .unbekannt, stelle: "")
        }
        return eingebaut.verstoss(gegen: name, wert)
    }

    /// Der ganze Auftrag samt Umschlag. Einen Auftrag, den der Vertrag nicht kennt, gibt es nur in Tests.
    static func verstoss(gegenAuftrag name: String, _ wert: JSONWert) -> Verstoss? {
        let regel = "auftrag." + name
        guard eingebaut?.regeln.keys.contains(regel) ?? true else {
            return nil
        }
        return verstoss(gegen: regel, wert)
    }

    private func pruefe(_ regel: Regel, _ wert: JSONWert, _ ort: String) -> Verstoss? {
        let falscheForm = Verstoss(grund: .feld, stelle: ort)
        switch regel {
        case .verweis(let name):
            guard let gemeint = regeln[name] else {
                return falscheForm
            }
            return pruefe(gemeint, wert, ort)
        case .nach(let feld, let formen):
            return pruefeNach(feld, formen, wert, ort)
        case .einesVon(let regeln):
            return pruefeEinesVon(regeln, wert, ort)
        case .genau(let erwartet):
            return wert == erwartet ? nil : falscheForm
        case .worte(let worte):
            return worte.contains(wert) ? nil : falscheForm
        case .nichts:
            return wert == .null ? nil : falscheForm
        case .wahrheit:
            guard case .wahrheit = wert else {
                return falscheForm
            }
            return nil
        case .text(let von, let bis, let muster):
            guard case .text(let text) = wert else {
                return falscheForm
            }
            return Self.pruefeText(text, von, bis, muster, ort)
        case .zahl(let ganz, let von, let bis, let schritt):
            guard case .zahl(let zahl) = wert, !ganz || zahl.rounded() == zahl else {
                return falscheForm
            }
            return Self.passtZahl(zahl, von, bis, schritt) ? nil : Verstoss(grund: .grenze, stelle: ort)
        case .liste(let stellen, let jede, let von, let bis):
            guard case .liste(let liste) = wert, liste.count >= von, liste.count <= bis ?? .max else {
                return falscheForm
            }
            return pruefeListe(liste, stellen, jede, ort)
        case .felder(let felder, let pflicht, let offen, let von, let bis):
            guard case .felder(let werte) = wert else {
                return falscheForm
            }
            return pruefeFelder(werte, felder, pflicht, offen, von...max(von, bis ?? .max), ort)
        }
    }

    private func pruefeNach(_ feld: String, _ formen: [Regel], _ wert: JSONWert, _ ort: String) -> Verstoss? {
        guard case .felder(let werte) = wert else {
            return Verstoss(grund: .feld, stelle: ort)
        }
        guard let entscheidet = werte[feld] else {
            return Verstoss(grund: .feld, stelle: ort + "." + feld)
        }
        for form in formen {
            guard case .felder(let felder, _, _, _, _) = form, let regel = felder[feld] else {
                continue
            }
            if pruefe(regel, entscheidet, ort) == nil {
                return pruefe(form, wert, ort)
            }
        }
        return Verstoss(grund: .feld, stelle: ort + "." + feld)
    }

    /// Passt keine, zaehlt der genaueste Fehler: zuerst eine Stelle weiter innen, dann eine verletzte Grenze.
    private func pruefeEinesVon(_ regeln: [Regel], _ wert: JSONWert, _ ort: String) -> Verstoss? {
        var alle: [Verstoss] = []
        for regel in regeln {
            guard let verstoss = pruefe(regel, wert, ort) else {
                return nil
            }
            alle.append(verstoss)
        }
        return alle.first { $0.stelle != ort } ?? alle.first { $0.grund == .grenze } ?? alle.first
    }

    private static func pruefeText(_ text: String, _ von: Int, _ bis: Int?, _ muster: Muster?, _ ort: String) -> Verstoss? {
        // So zaehlt auch das Textfeld der Seite: Ein Bildzeichen sind zwei.
        let laenge = text.utf16.count
        guard laenge >= von, laenge <= bis ?? .max else {
            return Verstoss(grund: .grenze, stelle: ort)
        }
        return muster?.passt(text) ?? true ? nil : Verstoss(grund: .feld, stelle: ort)
    }

    private static func passtZahl(_ zahl: Double, _ von: Double?, _ bis: Double?, _ schritt: Double?) -> Bool {
        guard zahl >= von ?? -.infinity, zahl <= bis ?? .infinity else {
            return false
        }
        guard let schritt else {
            return true
        }
        let schritte = zahl / schritt
        return abs(schritte - schritte.rounded()) <= 1e-6
    }

    private func pruefeListe(_ liste: [JSONWert], _ stellen: [Regel], _ jede: Regel?, _ ort: String) -> Verstoss? {
        var eigene = stellen[...]
        for (nummer, wert) in liste.enumerated() {
            guard let regel = eigene.popFirst() ?? jede else {
                continue
            }
            if let verstoss = pruefe(regel, wert, "\(ort)[\(nummer)]") {
                return verstoss
            }
        }
        return nil
    }

    private func pruefeFelder(
        _ werte: [String: JSONWert], _ felder: [String: Regel], _ pflicht: [String], _ offen: Bool, _ anzahl: ClosedRange<Int>, _ ort: String
    ) -> Verstoss? {
        if let fehlt = pflicht.first(where: { !werte.keys.contains($0) }) {
            return Verstoss(grund: .feld, stelle: ort + "." + fehlt)
        }
        if !offen, let fremd = werte.keys.filter({ !felder.keys.contains($0) }).min() {
            return Verstoss(grund: .feld, stelle: ort + "." + fremd)
        }
        guard anzahl.contains(werte.count) else {
            return Verstoss(grund: .feld, stelle: ort)
        }
        for (name, wert) in werte.sorted(by: { $0.key < $1.key }) {
            if let regel = felder[name], let verstoss = pruefe(regel, wert, ort + "." + name) {
                return verstoss
            }
        }
        return nil
    }
}
