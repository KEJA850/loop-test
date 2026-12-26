#if PRUEFBAU
import UIKit

/// Der schmale Streifen ganz oben (T21a). Er liegt nicht in der Webansicht und bleibt auch ueber der Notseite stehen.
final class Pruefstreifen: UIButton {
    init(_ tu: @escaping @MainActor () -> Void) {
        super.init(frame: .zero)
        var form = UIButton.Configuration.filled()
        form.title = "Prüfbau"
        form.baseBackgroundColor = .systemOrange
        form.baseForegroundColor = .black
        form.cornerStyle = .fixed
        form.background.cornerRadius = 0
        form.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
        configuration = form
        accessibilityIdentifier = "pruefstreifen"
        // Nur damit das Wort in der App steckt. Tor 3 sucht danach (T2, T6).
        restorationIdentifier = TestTexte.pruefbau
        addAction(UIAction { _ in tu() }, for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("gibt es nicht")
    }
}

/// Die Seite „Pruefbau“: eine einfache Liste. Was darauf steht, sagt `Pruefseite`.
final class Pruefbau: UITableViewController {
    private let seite: Pruefseite
    private var abschnitte: [Pruefseite.Abschnitt] = []

    init(_ seite: Pruefseite) {
        self.seite = seite
        super.init(style: .insetGrouped)
        title = "Prüfbau"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("gibt es nicht")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        abschnitte = seite.abschnitte
        tableView.register(Zelle.self, forCellReuseIdentifier: Zelle.kennung)
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            systemItem: .done,
            primaryAction: UIAction { [weak self] _ in
                self?.dismiss(animated: true, completion: nil)
            }, menu: nil)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        abschnitte.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        abschnitte[section].zeilen.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        abschnitte[section].titel
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let zelle = tableView.dequeueReusableCell(withIdentifier: Zelle.kennung, for: indexPath)
        let zeile = abschnitte[indexPath.section].zeilen[indexPath.row]
        var inhalt = UIListContentConfiguration.valueCell()
        inhalt.text = zeile.titel
        inhalt.secondaryText = zeile.stand()
        zelle.contentConfiguration = inhalt
        zelle.accessibilityIdentifier = zeile.titel
        return zelle
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let zeile = abschnitte[indexPath.section].zeilen[indexPath.row]
        tableView.deselectRow(at: indexPath, animated: true)
        guard zeile.schliesst else {
            zeile.tu()
            tableView.reloadData()
            return
        }
        dismiss(animated: true) {
            zeile.tu()
        }
    }

    private final class Zelle: UITableViewCell {
        static let kennung = "zeile"
    }
}
#endif
