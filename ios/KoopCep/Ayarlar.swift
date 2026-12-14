import UIKit

/// Uygulamanın sabitleri. Adres Info.plist'teki "KoopCepAdres" değerinden gelir; her kooperatif için ayrı derlenir.
enum Ayarlar {
    static let adres: URL = {
        if let yazi = Bundle.main.object(forInfoDictionaryKey: "KoopCepAdres") as? String,
           let url = URL(string: yazi) {
            return url
        }
        return URL(string: "https://sizable-darkviolet-gnat-36.hostingersite.com")!
    }()

    static let surum = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0"

    /// Sitenin ana rengi (#1D4ED8) ve sayfa zemini (#EEF3FB).
    static let anaRenk = UIColor(red: 29 / 255, green: 78 / 255, blue: 216 / 255, alpha: 1)
    static let zeminRengi = UIColor(red: 238 / 255, green: 243 / 255, blue: 251 / 255, alpha: 1)
}
