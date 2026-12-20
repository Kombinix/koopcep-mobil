import UIKit
import UserNotifications

/// Telefona bildirim (Apple Push Notification service).
///
/// Uygulamanın içindeki tarayıcı Web Push desteklemez. Bu yüzden sitedeki "Bildirimleri aç" düğmesi uygulamaya
/// sorar: uygulama izni ister, Apple'dan cihaz kodunu alır ve siteye verir; site kodu oturum açmış ortak adına
/// sunucuya kaydeder. Bildirime dokunulunca ilgili sayfa (ör. /borclar) uygulamanın içinde açılır.
final class Bildirim: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Bildirim()
    /// Bildirime dokunulunca gönderilir; WebViewController ilgili sayfayı açar.
    static let sayfaAc = Notification.Name("KoopCepBildirimSayfasi")

    private static let kodAnahtari = "apnsCihazKodu"
    private(set) var token: String? = UserDefaults.standard.string(forKey: Bildirim.kodAnahtari)
    private var bekleyenler: [(String?) -> Void] = []
    private var bekleyenSayfa: String?

    /// Geliştirme derlemeleri Apple'ın deneme sunucusunu, TestFlight ve App Store sürümleri asıl sunucuyu kullanır.
    static var ortam: String {
        #if DEBUG
        return "sandbox"
        #else
        return "production"
        #endif
    }

    func baslat() {
        UNUserNotificationCenter.current().delegate = self
    }

    /// İzin durumu: "verildi", "reddedildi" ya da "sorulmadi".
    func izinDurumu(_ tamam: @escaping (String) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { ayarlar in
            let durum: String
            switch ayarlar.authorizationStatus {
            case .authorized, .provisional, .ephemeral: durum = "verildi"
            case .denied: durum = "reddedildi"
            default: durum = "sorulmadi"
            }
            DispatchQueue.main.async { tamam(durum) }
        }
    }

    func izinIste(_ tamam: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { verildi, _ in
            DispatchQueue.main.async { tamam(verildi) }
        }
    }

    /// Apple'dan cihaz kodunu ister. 15 saniyede gelmezse elde kayıtlı kod (yoksa nil) verilir.
    func kodAl(_ tamam: @escaping (String?) -> Void) {
        bekleyenler.append(tamam)
        UIApplication.shared.registerForRemoteNotifications()
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in
            self?.bitir(self?.token)
        }
    }

    /// AppDelegate'ten: Apple cihaz kodunu verdi.
    func kodGeldi(_ veri: Data) {
        let kod = veri.map { String(format: "%02x", $0) }.joined()
        token = kod
        UserDefaults.standard.set(kod, forKey: Bildirim.kodAnahtari)
        bitir(kod)
    }

    /// AppDelegate'ten: kod alınamadı (ör. internet yok).
    func kodAlinamadi() {
        bitir(token)
    }

    /// Bildirime dokunularak açılmayı bekleyen sayfa (uygulama kapalıyken dokunulduysa).
    func bekleyenSayfaAl() -> String? {
        let sayfa = bekleyenSayfa
        bekleyenSayfa = nil
        return sayfa
    }

    private func bitir(_ kod: String?) {
        guard !bekleyenler.isEmpty else { return }
        let liste = bekleyenler
        bekleyenler.removeAll()
        liste.forEach { $0(kod) }
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// Uygulama açıkken gelen bildirim de ekranın üstünde gösterilir.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    /// Bildirime dokunulunca ilgili sayfa açılır.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if let link = response.notification.request.content.userInfo["link"] as? String, link.hasPrefix("/") {
            DispatchQueue.main.async {
                self.bekleyenSayfa = link
                NotificationCenter.default.post(name: Bildirim.sayfaAc, object: nil)
            }
        }
        completionHandler()
    }
}
