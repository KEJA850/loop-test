import Foundation

/// Die Farben der Muster fuer die Live-Anzeige (Bauplan T18a, T24). Die Webansicht kann Swift nicht lesen, darum gibt es
/// jede zweimal, hier und in `seite.css`, mit denselben Namen. Pruefung 8 der Vorpruefung vergleicht sie.
enum Farben {
    /// Ein unbekanntes Muster sieht aus wie „klar“.
    static func tafel(_ design: String, dunkel: Bool) -> [String: UInt32] {
        switch (design, dunkel) {
        case ("zitrone", false): return zitrone
        case ("zitrone", true): return zitroneDunkel
        case ("tagebuch", false): return tagebuch
        case ("tagebuch", true): return tagebuchDunkel
        case ("kontrast", false): return kontrast
        case ("kontrast", true): return kontrastDunkel
        case (_, false): return klar
        case (_, true): return klarDunkel
        }
    }

    static let klar: [String: UInt32] = [
        "grund": 0xEEF2F4, "flaeche": 0xFFFFFF, "mulde": 0xE3E9EC, "text": 0x14212B, "leise": 0x51606B,
        "linie": 0xD5DDE2, "du": 0x1C5DBD, "auf-du": 0xFFFFFF, "loop": 0x7A3B9E, "auf-loop": 0xFFFFFF,
        "loop-hell": 0xF3E8F9, "band": 0xDCEEE5, "band-text": 0x22624A, "tinte": 0x14212B, "auf-tinte": 0xFFFFFF,
        "deckel1": 0xC9D2D7, "deckel2": 0xD7DEE2, "wahl": 0xFFFFFF, "taste": 0xFFFFFF, "tastengrund": 0xE3E9EC,
        "an": 0x14212B, "hoch": 0x874C00, "tief": 0xB3261E,
    ]
    static let klarDunkel: [String: UInt32] = [
        "grund": 0x0C1419, "flaeche": 0x17222A, "mulde": 0x22303A, "text": 0xEAF0F3, "leise": 0xA3B1BB,
        "linie": 0x2C3A44, "du": 0x7FB2FF, "auf-du": 0x07131F, "loop": 0xD3A3EE, "auf-loop": 0x1C0F25,
        "loop-hell": 0x382347, "band": 0x17352B, "band-text": 0x8FD3B6, "tinte": 0xEAF0F3, "auf-tinte": 0x14212B,
        "deckel1": 0x3D4E5A, "deckel2": 0x2F3E49, "wahl": 0x465A67, "taste": 0x33434E, "tastengrund": 0x0C1419,
        "an": 0x5E7686, "hoch": 0xFFC56B, "tief": 0xFF9A92,
    ]
    static let zitrone: [String: UInt32] = [
        "grund": 0xFFF1A8, "flaeche": 0xFFFBE8, "mulde": 0xF7E48A, "text": 0x332B05, "leise": 0x655A1E,
        "linie": 0xEFE1A0, "du": 0x1A55B4, "auf-du": 0xFFFFFF, "loop": 0x7A3398, "auf-loop": 0xFFFFFF,
        "loop-hell": 0xF6E4F4, "band": 0xE3EDB4, "band-text": 0x3E5A12, "tinte": 0x3A3208, "auf-tinte": 0xFFF6CC,
        "deckel1": 0xE0CE74, "deckel2": 0xEBDB8C, "wahl": 0xFFFBE8, "taste": 0xFFFBE8, "tastengrund": 0xF7E48A,
        "an": 0x3A3208, "hoch": 0x874C00, "tief": 0xB3261E,
    ]
    static let zitroneDunkel: [String: UInt32] = [
        "grund": 0x1C1905, "flaeche": 0x2B270D, "mulde": 0x3B3615, "text": 0xFBF3CF, "leise": 0xC6BB86,
        "linie": 0x413C1C, "du": 0x8DBBFF, "auf-du": 0x07131F, "loop": 0xDDADF3, "auf-loop": 0x1C0F25,
        "loop-hell": 0x40284A, "band": 0x2F3D14, "band-text": 0xC3DC85, "tinte": 0xFFE66B, "auf-tinte": 0x2B2503,
        "deckel1": 0x5B5425, "deckel2": 0x48421B, "wahl": 0x655D2A, "taste": 0x48421B, "tastengrund": 0x1C1905,
        "an": 0x8A7F3B, "hoch": 0xFFC56B, "tief": 0xFF9A92,
    ]
    static let tagebuch: [String: UInt32] = [
        "grund": 0xF2F5F0, "flaeche": 0xFBFCFA, "mulde": 0xE1E8DF, "text": 0x1B2B23, "leise": 0x52635A,
        "linie": 0xC5D1C6, "du": 0x1D56A8, "auf-du": 0xFFFFFF, "loop": 0x74368F, "auf-loop": 0xFFFFFF,
        "loop-hell": 0xF0E6F3, "band": 0xDFEBE0, "band-text": 0x2B5C42, "tinte": 0x1F4232, "auf-tinte": 0xF6FAF5,
        "deckel1": 0xC3CFC4, "deckel2": 0xD2DCD2, "wahl": 0xFFFFFF, "taste": 0xFBFCFA, "tastengrund": 0xE1E8DF,
        "an": 0x1F4232, "hoch": 0x874C00, "tief": 0xB3261E,
    ]
    static let tagebuchDunkel: [String: UInt32] = [
        "grund": 0x101813, "flaeche": 0x18221C, "mulde": 0x25332B, "text": 0xE9F0EA, "leise": 0xA5B5AA,
        "linie": 0x35463B, "du": 0x8AB6F5, "auf-du": 0x07131F, "loop": 0xD5A9E8, "auf-loop": 0x1C0F25,
        "loop-hell": 0x38263F, "band": 0x1D3628, "band-text": 0x9AD1B0, "tinte": 0xCFE6D6, "auf-tinte": 0x14241B,
        "deckel1": 0x425548, "deckel2": 0x334439, "wahl": 0x4A6052, "taste": 0x334439, "tastengrund": 0x101813,
        "an": 0x628070, "hoch": 0xFFC56B, "tief": 0xFF9A92,
    ]
    static let kontrast: [String: UInt32] = [
        "grund": 0xFFFFFF, "flaeche": 0xFFFFFF, "mulde": 0xE9E9E9, "text": 0x000000, "leise": 0x333333,
        "linie": 0x000000, "du": 0x003FB3, "auf-du": 0xFFFFFF, "loop": 0x6A1590, "auf-loop": 0xFFFFFF,
        "loop-hell": 0xF4E6FA, "band": 0xD9F0E2, "band-text": 0x0B4A2C, "tinte": 0x000000, "auf-tinte": 0xFFFFFF,
        "deckel1": 0x9C9C9C, "deckel2": 0xC4C4C4, "glas": 0xFFFFFF, "wahl": 0xFFFFFF, "taste": 0xFFFFFF,
        "tastengrund": 0xE9E9E9, "an": 0x000000, "hoch": 0x874C00, "tief": 0xB3261E,
    ]
    static let kontrastDunkel: [String: UInt32] = [
        "grund": 0x000000, "flaeche": 0x000000, "mulde": 0x262626, "text": 0xFFFFFF, "leise": 0xD6D6D6,
        "linie": 0xFFFFFF, "du": 0x9CC6FF, "auf-du": 0x000000, "loop": 0xE6BDFA, "auf-loop": 0x000000,
        "loop-hell": 0x351A42, "band": 0x0E3B24, "band-text": 0xB0F0CC, "tinte": 0xFFFFFF, "auf-tinte": 0x000000,
        "deckel1": 0x7A7A7A, "deckel2": 0x4D4D4D, "glas": 0x000000, "wahl": 0x5A5A5A, "taste": 0x262626,
        "tastengrund": 0x000000, "an": 0x8C8C8C, "hoch": 0xFFC56B, "tief": 0xFF9A92,
    ]
}
