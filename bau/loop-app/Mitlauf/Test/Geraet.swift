import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// Was nur UIKit kann: Zeit im Hintergrund, Einstellungen, Foto, Teilen-Menue.
@MainActor
final class Geraet: NSObject, Iphone {
    /// Darueber geht alles auf. Setzt die Webansicht selbst.
    weak var ansicht: Webansicht?
    private var fotowahl: (@MainActor (Fotowahl) -> Void)?
    private var menue: UIActivityViewController?
    #if PRUEFBAU
    /// Kommen vom Betrieb (T21a) oder aus dem kleinen Mac-Projekt.
    var pruefsensor: (any Pruefsensor)?
    var pruefzeilen: [Pruefzeile] = []
    #endif

    // MARK: Zeit im Hintergrund

    func bitte(ablauf: @escaping @MainActor () -> Void) -> Int? {
        let kennung = UIApplication.shared.beginBackgroundTask(withName: "Buchung") {
            ablauf()
        }
        return kennung == .invalid ? nil : kennung.rawValue
    }

    func beende(_ kennung: Int) {
        UIApplication.shared.endBackgroundTask(UIBackgroundTaskIdentifier(rawValue: kennung))
    }

    // MARK: Einstellungen

    func oeffneEinstellungen() {
        guard let adresse = URL(string: UIApplication.openSettingsURLString) else {
            return
        }
        UIApplication.shared.open(adresse, options: [:], completionHandler: nil)
    }

    // MARK: Foto

    /// Die Auswahl laeuft ausserhalb der App. Sie braucht darum keine Erlaubnis fuer die Fotos.
    func waehleFoto(_ fertig: @escaping @MainActor (Fotowahl) -> Void) {
        guard let ansicht, ansicht.presentedViewController == nil else {
            fertig(.abgebrochen)
            return
        }
        fotowahl = fertig
        var wunsch = PHPickerConfiguration()
        wunsch.filter = .images
        wunsch.selectionLimit = 1
        let wahl = PHPickerViewController(configuration: wunsch)
        wahl.delegate = self
        wahl.presentationController?.delegate = self
        ansicht.present(wahl, animated: true, completion: nil)
    }

    private func istGewaehlt(_ wahl: Fotowahl) {
        let fertig = fotowahl
        fotowahl = nil
        fertig?(wahl)
    }
}

extension Geraet: PHPickerViewControllerDelegate, UIAdaptivePresentationControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true, completion: nil)
        guard let gewaehlt = results.first?.itemProvider else {
            istGewaehlt(.abgebrochen)
            return
        }
        // Liegt das Foto nur in der Cloud, dauert das. Es kommt nicht auf dem Hauptthread zurueck.
        _ = gewaehlt.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] daten, _ in
            let wahl = daten.flatMap(Bildrechner.verkleinert).map(Fotowahl.bild) ?? .gehtNicht
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    self?.istGewaehlt(wahl)
                }
            }
        }
    }

    /// Nach unten weggewischt.
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        istGewaehlt(.abgebrochen)
    }
}

// MARK: Teilen

extension Geraet {
    func zeige(
        _ dateien: [URL], offen: @escaping @MainActor (Bool) -> Void,
        rueckmeldung: @escaping @MainActor (Teilablauf.Rueckmeldung) -> Void
    ) {
        guard let ansicht, ansicht.presentedViewController == nil else {
            offen(false)
            return
        }
        let menue = UIActivityViewController(activityItems: dateien, applicationActivities: nil)
        self.menue = menue
        menue.completionWithItemsHandler = { [weak self, weak menue] ziel, fertig, _, fehler in
            // Bricht sie nur ein Ziel ab, steht das Menue vielleicht noch da. Das weiss iOS erst einen Moment spaeter.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                MainActor.assumeIsolated {
                    let nochDa = menue?.presentingViewController != nil && menue?.isBeingDismissed == false
                    if !nochDa {
                        self?.menue = nil
                    }
                    rueckmeldung(.init(ziel: ziel?.rawValue, fertig: fertig, fehler: fehler != nil, menueNochDa: nochDa))
                }
            }
        }
        // Auf einem iPad braucht es eine Stelle, von der es aufgeht, sonst stuerzt die App ab.
        menue.popoverPresentationController?.sourceView = ansicht.view
        ansicht.present(menue, animated: true) {
            offen(true)
        }
    }

    func schliesse() {
        menue?.dismiss(animated: true, completion: nil)
        menue = nil
    }
}
