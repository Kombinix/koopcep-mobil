# KoopCep mobil uygulamaları

Kooperatif ortaklarının telefon uygulamaları. İkisi de kooperatifin KoopCep sitesini uygulama olarak açar; site güncellenince uygulamalar da güncellenmiş olur.

| Klasör | Ne var |
|---|---|
| `ios/` | iPhone uygulaması (Swift, WKWebView). GitHub'ın Mac sunucusunda derlenir, TestFlight'a gönderilir. |
| `android/` | Android uygulaması (Trusted Web Activity, Bubblewrap şablonu). Ayrıntılar `android/OKU-BENI.md` içinde. |

## iPhone uygulaması

- Ad: KoopCep · paket kimliği `com.koopcep.app` · iOS 16 ve üstü · yalnızca iPhone, dikey.
- Açtığı adres `ios/project.yml` içindeki `KoopCepAdres` değeridir. Gerçek kooperatif için bu değer değişir.
- Sitenin sayfaları ve banka ödeme sayfaları (3D Secure) uygulamanın içinde açılır. Başka sitelere giden bağlantılar uygulama içi Safari penceresinde, telefon ve e-posta bağlantıları telefonun kendi uygulamasında açılır.
- İndirilen belgeler (PDF, Excel) önizleme ekranında açılır; oradan paylaşılır, kaydedilir, yazdırılır.
- Bağlantı yoksa "Tekrar dene" ekranı çıkar; sayfa aşağı çekilerek yenilenir.
- Uygulama, tarayıcı kimliğine `KoopCepiOS/<sürüm>` ekler. Site bununla uygulamanın içinde açıldığını anlayabilir.

### Derleme ve TestFlight

`ios/` altındaki her değişiklikte `.github/workflows/ios.yml` çalışır:

1. Uygulama Xcode 26 ile simülatör için derlenir.
2. Depoda App Store Connect anahtarı varsa uygulama imzalanır. App Store Connect'te `com.koopcep.app` kaydı açıksa TestFlight'a yüklenir, "Ekip" adlı dahili test grubu kurulur.

Gereken gizli değerler (Settings › Secrets and variables › Actions): `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`. Anahtar App Store Connect › Users and Access › Integrations › Team Keys altında, **Admin** erişimiyle üretilir.

### Bildirimler (Apple Push)

Uygulamanın içindeki tarayıcı Web Push desteklemez; iPhone uygulaması bildirimleri Apple'ın servisiyle (APNs) alır.

- Ortak, sitede **Profilim › Bu telefona bildirim › Bildirimleri aç**'a dokunur. Uygulama izin ister, Apple'dan cihaz kodunu alır ve siteye verir; site kodu ortak adına kaydeder (`/api/bildirim/iphone`). Çıkış yapınca kayıt silinir.
- Duyuru, ödeme onayı, yeni belge, başvuru ve kredi haberleri iPhone'a düşer. Bildirime dokununca ilgili sayfa uygulamada açılır.
- TestFlight derlemesi `aps-environment: production` yetkisiyle imzalanır; `asc_hazirlik.py` paket kimliğinde Push Notifications yeteneğini açar.
- **Sunucuda bir kez yapılır:** Apple Developer › Certificates, Identifiers & Profiles › **Keys** › + › "Apple Push Notifications service (APNs)". İnen `.p8` dosyası ile KoopCep sitesinin ortam değişkenlerine şunlar girilir: `APNS_KEY_ID` (anahtar kimliği), `APNS_TEAM_ID` (takım kimliği), `APNS_KEY_P8` (.p8 dosyasının metni), gerekirse `APNS_BUNDLE_ID` (varsayılan `com.koopcep.app`). Bunlar girilmeden uygulamada bildirim kartı görünmez.

### Sonraki işler

- App Store'a çıkmadan önce: gizlilik politikası adresi, ekran görüntüleri, inceleme için deneme hesabı.
