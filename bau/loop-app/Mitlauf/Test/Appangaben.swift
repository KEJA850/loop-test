import Foundation
import Kern

/// Welche App auf welchem iPhone, fuer die Datendatei (T26). Kein Name, keine Nummer des Geraets.
enum Appangaben {
    static func jetzt(_ paket: Bundle = .main) -> Dateiangaben.App {
        func aus(_ name: String) -> String {
            paket.object(forInfoDictionaryKey: name) as? String ?? "?"
        }
        return Dateiangaben.App(
            fassung: fassung, loopVersion: aus("CFBundleShortVersionString"), bau: aus("CFBundleVersion"), iphone: iphone(), ios: ios()
        )
    }

    /// „Prüfbau“ sagt dem PC, dass die Werte erfunden sind (DATENFORMAT.md).
    static var fassung: String {
        #if PRUEFBAU
        return "Prüfbau"
        #else
        return "Testfassung"
        #endif
    }

    /// Die Bauart, zum Beispiel `iPhone17,3`. Im Simulator die gespielte.
    static func iphone(_ umgebung: [String: String] = ProcessInfo.processInfo.environment) -> String {
        if let gespielt = umgebung["SIMULATOR_MODEL_IDENTIFIER"] {
            return gespielt
        }
        var angaben = utsname()
        guard uname(&angaben) == 0 else {
            return "?"
        }
        return withUnsafeBytes(of: &angaben.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    /// „27.3“ oder „17.6.1“
    static func ios(_ version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> String {
        let anfang = "\(version.majorVersion).\(version.minorVersion)"
        return version.patchVersion == 0 ? anfang : anfang + ".\(version.patchVersion)"
    }
}
