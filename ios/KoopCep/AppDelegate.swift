import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Bildirime dokunarak açılışta da yönlendirme yapılabilsin diye temsilci en başta atanır.
        Bildirim.shared.baslat()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Bildirim.shared.kodGeldi(deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Bildirim.shared.kodAlinamadi()
    }
}

/// Tek pencere: kooperatifin sitesini gösteren ana ekran.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let sahne = scene as? UIWindowScene else { return }
        let pencere = UIWindow(windowScene: sahne)
        pencere.rootViewController = WebViewController(adres: Ayarlar.adres)
        pencere.makeKeyAndVisible()
        window = pencere
    }
}
