import ActivityKit
import LoopKit
import SwiftUI
import WidgetKit

// Zucker auf dem Sperrbildschirm und neben der Kamera (Bauplan T24). Was dasteht, rechnet `Liveanzeige`, hier wird nur gezeichnet.
// Keine Vorhersage, kein Insulin, kein Essen. Dieselbe Ansicht nimmt spaeter die fertige App (F19).

@available(iOS 16.2, *)
extension GlucoseActivityAttributes.ContentState {
    /// Eine Anzeige ohne einen einzigen Wert legt Loop mit Zucker 0 an. Die 0 darf nie zu sehen sein.
    fileprivate func anzeige(istAbgelaufen: Bool, jetzt: Date = Date()) -> Liveanzeige {
        var lage = Liveanzeige.Lage()
        if !ended, currentGlucose > 0, currentGlucose.isFinite {
            let art: Liveanzeige.Messung.Art = tief ? .tief : hoch ? .hoch : .zahl(Int(min(currentGlucose, 1000).rounded()))
            lage.messung = Liveanzeige.Messung(art: art, zeit: date, pfeil: trendType.flatMap { Zuckerpfeil(rawValue: $0.rawValue) })
        }
        lage.bluetoothAus = bluetoothAus
        lage.waermtAufBis = waermtAufBis
        lage.sucheBis = sucheBis
        lage.istAbgelaufen = istAbgelaufen
        return Liveanzeige(lage, jetzt: jetzt)
    }

    fileprivate var werte: [(zeit: Date, mgdl: Double)] {
        glucoseSamples.map { (zeit: $0.x, mgdl: $0.y) }
    }
}

extension Color {
    fileprivate init(farbe: UInt32?) {
        let wert = farbe ?? 0x808080
        self.init(
            red: Double(wert >> 16 & 0xFF) / 255, green: Double(wert >> 8 & 0xFF) / 255, blue: Double(wert & 0xFF) / 255
        )
    }
}

/// Sperrbildschirm, und klein auf einer gekoppelten Uhr und im Auto.
@available(iOS 16.2, *)
struct Zuckersperrbild: View {
    let context: ActivityViewContext<GlucoseActivityAttributes>
    @Environment(\.colorScheme) private var farbschema

    var body: some View {
        let anzeige = context.state.anzeige(istAbgelaufen: context.isStale)
        let farben = Farben.tafel(context.state.design, dunkel: context.state.dunkel ?? (farbschema == .dark))
        Zuckerkarte(anzeige: anzeige, werte: context.state.werte, farben: farben)
            .privacySensitive()
            .activityBackgroundTint(Color(farbe: farben["flaeche"]))
            .activitySystemActionForegroundColor(Color(farbe: farben["text"]))
    }
}

@available(iOS 16.2, *)
private struct Zuckerkarte: View {
    let anzeige: Liveanzeige
    let werte: [(zeit: Date, mgdl: Double)]
    let farben: [String: UInt32]

    var body: some View {
        if #available(iOS 18.0, *) {
            JeNachPlatz(klein: AnyView(klein), gross: AnyView(gross))
        } else {
            gross
        }
    }

    private var text: Color {
        Color(farbe: farben["text"])
    }

    private var leise: Color {
        Color(farbe: farben["leise"])
    }

    private var zahl: some View {
        Text(verbatim: anzeige.pfeil.isEmpty ? anzeige.gross : "\(anzeige.gross) \(anzeige.pfeil)")
            .foregroundStyle(anzeige.istFrisch ? text : leise)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    private var satz: some View {
        Text(verbatim: anzeige.zeile + (anzeige.mitRat ? ". " + Liveanzeige.rat : ""))
            .font(.footnote)
            .foregroundStyle(leise)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var gross: some View {
        VStack(alignment: .leading, spacing: 6) {
            #if TESTFASSUNG
            HStack {
                Text(verbatim: TestTexte.name).fontWeight(.semibold)
                Spacer()
                Text(verbatim: TestTexte.gibtNichtsAb)
            }
            .font(.caption)
            .foregroundStyle(leise)
            #endif
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                zahl.font(.system(size: 38, weight: .bold))
                Text(verbatim: anzeige.daneben).font(.subheadline).foregroundStyle(leise)
                Spacer(minLength: 0)
            }
            if anzeige.mitKurve {
                Zuckerkurve(werte: werte, linie: text, band: Color(farbe: farben["band"])).frame(height: 56)
            }
            satz
        }
        .padding(16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: vorlesen))
        .accessibilityIdentifier(marke)
    }

    private var klein: some View {
        VStack(alignment: .leading, spacing: 2) {
            zahl.font(.system(size: 28, weight: .bold))
            Text(verbatim: anzeige.zeile).font(.caption2).foregroundStyle(leise).lineLimit(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: vorlesen))
    }

    private var vorlesen: String {
        #if TESTFASSUNG
        return "\(TestTexte.name), \(TestTexte.gibtNichtsAb). \(anzeige.vorlesen)"
        #else
        return anzeige.vorlesen
        #endif
    }

    /// Daran erkennt Tor 3 die Testfassung (T6).
    private var marke: String {
        #if TESTFASSUNG
        return TestTexte.marke
        #else
        return "zucker"
        #endif
    }
}

/// Uhr und Auto bekommen dieselbe Anzeige in klein. Welche gemeint ist, sagt iOS erst ab 18.
@available(iOS 18.0, *)
private struct JeNachPlatz: View {
    let klein: AnyView
    let gross: AnyView
    @Environment(\.activityFamily) private var familie

    var body: some View {
        if familie == .small {
            klein
        } else {
            gross
        }
    }
}

/// Neben der Kamera. Der Grund ist dort immer schwarz, darum feste Farben statt der Muster.
@available(iOS 16.2, *)
enum Zuckerinsel {
    private static let grau = Color(white: 0.72)
    private static let band = Color(farbe: 0x17402D)

    static func baue(_ context: ActivityViewContext<GlucoseActivityAttributes>) -> DynamicIsland {
        let anzeige = context.state.anzeige(istAbgelaufen: context.isStale)
        let zahl = anzeige.pfeil.isEmpty ? anzeige.gross : "\(anzeige.gross) \(anzeige.pfeil)"
        let farbe = anzeige.istFrisch ? Color.white : grau
        return DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                Text(verbatim: zahl).font(.title2).fontWeight(.bold).foregroundStyle(farbe).lineLimit(1)
            }
            DynamicIslandExpandedRegion(.trailing) {
                Text(verbatim: anzeige.daneben).font(.subheadline).foregroundStyle(grau)
            }
            DynamicIslandExpandedRegion(.bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    if anzeige.mitKurve {
                        Zuckerkurve(werte: context.state.werte, linie: .white, band: band).frame(height: 48)
                    }
                    Text(verbatim: anzeige.zeile).font(.footnote).foregroundStyle(grau)
                    if anzeige.mitRat {
                        Text(verbatim: Liveanzeige.rat).font(.footnote).foregroundStyle(grau)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: anzeige.vorlesen))
            }
        } compactLeading: {
            Text(verbatim: zahl).foregroundStyle(farbe).minimumScaleFactor(0.5).lineLimit(1)
        } compactTrailing: {
            Text(verbatim: anzeige.kurz).foregroundStyle(grau).minimumScaleFactor(0.5).lineLimit(1)
        } minimal: {
            Text(verbatim: anzeige.gross).foregroundStyle(farbe).minimumScaleFactor(0.4).lineLimit(1)
        }
    }
}

@available(iOS 16.2, *)
private struct Zuckerkurve: View {
    let werte: [(zeit: Date, mgdl: Double)]
    let linie: Color
    let band: Color

    var body: some View {
        GeometryReader { platz in
            let breite = Double(platz.size.width), hoehe = Double(platz.size.height)
            let stuecke = Livekurve.stuecke(werte, breite: breite, hoehe: hoehe)
            let ziel = Livekurve.band(werte, hoehe: hoehe)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(band)
                    .frame(width: breite, height: ziel.hoehe)
                    .offset(y: ziel.oben)
                Path { pfad in
                    for stueck in stuecke {
                        for (i, punkt) in stueck.enumerated() {
                            let ort = CGPoint(x: punkt.x, y: punkt.y)
                            if i == 0 {
                                pfad.move(to: ort)
                            }
                            pfad.addLine(to: ort)
                        }
                    }
                }
                .stroke(linie, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                if let letzter = stuecke.last?.last {
                    Circle().fill(linie).frame(width: 8, height: 8).offset(x: letzter.x - 4, y: letzter.y - 4)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
