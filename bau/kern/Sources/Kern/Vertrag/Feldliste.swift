extension Regel {
    /// Jedes Feld mit dem, was darin stehen darf, je eine Zeile. Daran sieht ein Test, ob sich eine Datei geaendert hat.
    /// Ein `?` hinter dem Namen heisst: darf fehlen.
    func feldliste(_ vertrag: Vertrag) -> [String] {
        zeilen(vertrag, ort: "").sorted()
    }

    private func zeilen(_ vertrag: Vertrag, ort: String) -> [String] {
        switch self {
        case .verweis(let name):
            return vertrag.regeln[name]?.zeilen(vertrag, ort: ort) ?? ["\(ort): ?"]
        case .felder(let felder, let pflicht, _, _, _) where !felder.isEmpty:
            return felder.flatMap { name, regel in
                regel.zeilen(vertrag, ort: (ort.isEmpty ? "" : ort + ".") + name + (pflicht.contains(name) ? "" : "?"))
            }
        case .liste(let stellen, let jede, _, _):
            let einzelne = stellen.enumerated().flatMap { nummer, regel in
                regel.zeilen(vertrag, ort: "\(ort)[\(nummer)]")
            }
            return einzelne + (jede?.zeilen(vertrag, ort: ort + "[]") ?? [])
        case .nach(let feld, let formen):
            return formen.flatMap { form in
                form.zeilen(vertrag, ort: "\(ort){\(form.erkennung(feld))}")
            }
        case .einesVon(let regeln):
            let kurze = regeln.compactMap { $0.kurz(vertrag) }
            let lange = regeln.filter { $0.kurz(vertrag) == nil }
            return lange.flatMap { $0.zeilen(vertrag, ort: ort) }
                + ["\(ort): " + ((lange.isEmpty ? [] : ["…"]) + kurze).joined(separator: " | ")]
        case .felder, .genau, .worte, .nichts, .wahrheit, .text, .zahl:
            return ["\(ort): \(kurz(vertrag) ?? "?")"]
        }
    }

    /// Woran man die Form erkennt, zum Beispiel `"pausiert"`.
    private func erkennung(_ feld: String) -> String {
        guard case .felder(let felder, _, _, _, _) = self, case .genau(let wert)? = felder[feld] else {
            return "sonst"
        }
        return wert.festerText
    }

    /// Ein Feld ohne weitere darin. `nil`, wenn es aus mehreren besteht.
    private func kurz(_ vertrag: Vertrag) -> String? {
        switch self {
        case .verweis(let name):
            return vertrag.regeln[name]?.kurz(vertrag)
        case .genau(let wert):
            return "genau " + wert.festerText
        case .worte(let worte):
            return worte.map(\.festerText).joined(separator: ", ")
        case .nichts:
            return "null"
        case .wahrheit:
            return "ja oder nein"
        case .text(let von, let bis, let muster):
            return muster.map { "text wie \($0)" } ?? "text " + Self.spanne(Double(von), bis.map { Double($0) })
        case .zahl(let ganz, let von, let bis, let schritt):
            let schritte = schritt.map { ", Schritt " + JSONWert.zahl($0).festerText } ?? ""
            return (ganz ? "ganze Zahl " : "Zahl ") + Self.spanne(von, bis) + schritte
        case .felder(let felder, _, _, _, _):
            return felder.isEmpty ? "irgendwelche Felder" : nil
        case .liste, .nach, .einesVon:
            return nil
        }
    }

    private static func spanne(_ von: Double?, _ bis: Double?) -> String {
        let anfang = von.map { JSONWert.zahl($0).festerText } ?? "…"
        let ende = bis.map { JSONWert.zahl($0).festerText } ?? "…"
        return anfang + " bis " + ende
    }
}
