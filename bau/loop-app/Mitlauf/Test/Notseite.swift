import UIKit

/// Steht da, wenn die Seite nicht zeichnen kann (bruecke.md 7, Satz S6). Ganz ohne Webansicht.
final class Notseite: UIView {
    private let huelle: Apphuelle
    private let meldung = UILabel()
    private let senden = UIButton(type: .system)

    /// Satz S6. Der Teil ueber die Pumpe steht in Swift nur in `TestTexte` (T19).
    static let satz = "Die Anzeige geht gerade nicht. Deine Einträge sind gespeichert. Lösch die App nicht, schreib Kevin. "
        + TestTexte.nichtBetroffen + "."

    init(huelle: Apphuelle) {
        self.huelle = huelle
        super.init(frame: .zero)
        backgroundColor = .systemBackground
        let text = UILabel()
        text.text = Self.satz
        let nochmal = UIButton(type: .system)
        richte(text, .preferredFont(forTextStyle: .title3))
        richte(meldung, .preferredFont(forTextStyle: .body))
        meldung.textColor = .secondaryLabel
        richte(nochmal, "Nochmal versuchen", .filled()) { [weak self] in
            self?.huelle.versucheNochmal()
        }
        richte(senden, "Dateien an Kevin senden", .gray()) { [weak self] in
            self?.huelle.sendeDateien()
        }
        stelleAuf([text, nochmal, senden, meldung])
        huelle.notseite.beginne()
        huelle.notseite.beiAenderung = { [weak self] in
            self?.zeigeMeldung()
        }
        zeigeMeldung()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("gibt es nicht")
    }

    /// Auch bei der groessten Schrift muss alles erreichbar sein, darum laesst es sich rollen.
    private func stelleAuf(_ teile: [UIView]) {
        let stapel = UIStackView(arrangedSubviews: teile)
        stapel.axis = .vertical
        stapel.spacing = 16
        let rolle = UIScrollView()
        for ansicht in [stapel, rolle] {
            ansicht.translatesAutoresizingMaskIntoConstraints = false
        }
        rolle.addSubview(stapel)
        addSubview(rolle)
        NSLayoutConstraint.activate([
            rolle.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor),
            rolle.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
            rolle.leadingAnchor.constraint(equalTo: leadingAnchor),
            rolle.trailingAnchor.constraint(equalTo: trailingAnchor),
            stapel.topAnchor.constraint(equalTo: rolle.contentLayoutGuide.topAnchor, constant: 48),
            stapel.bottomAnchor.constraint(equalTo: rolle.contentLayoutGuide.bottomAnchor, constant: -24),
            stapel.leadingAnchor.constraint(equalTo: rolle.frameLayoutGuide.leadingAnchor, constant: 24),
            stapel.trailingAnchor.constraint(equalTo: rolle.frameLayoutGuide.trailingAnchor, constant: -24),
        ])
    }

    private func richte(_ schild: UILabel, _ schrift: UIFont) {
        schild.font = schrift
        schild.adjustsFontForContentSizeCategory = true
        schild.numberOfLines = 0
    }

    private func richte(_ knopf: UIButton, _ titel: String, _ form: UIButton.Configuration, _ tu: @escaping @MainActor () -> Void) {
        var form = form
        form.title = titel
        form.buttonSize = .large
        knopf.configuration = form
        knopf.addAction(UIAction { _ in tu() }, for: .touchUpInside)
    }

    private func zeigeMeldung() {
        let neu = huelle.notseite.meldung.text
        senden.isEnabled = huelle.notseite.darfSenden
        guard meldung.text != neu else {
            return
        }
        meldung.text = neu
        if !neu.isEmpty {
            UIAccessibility.post(notification: .announcement, argument: neu)
        }
    }
}
