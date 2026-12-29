import UIKit

// Eine Probe für Finger auf neutralen Flächen. Sie läuft nur im Simulator und tut sonst nichts.

@main
final class Programm: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let einstellung = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        einstellung.delegateClass = Szene.self
        return einstellung
    }
}

final class Szene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var buehne: Buehne?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let szene = scene as? UIWindowScene, buehne == nil else { return }
        let neu = Buehne(szene, ProcessInfo.processInfo.environment)
        buehne = neu
        neu.beginne()
    }
}
