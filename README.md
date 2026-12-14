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

### Sonraki işler

- Telefona bildirim: iPhone uygulamasında web bildirimi çalışmaz; Apple'ın bildirim servisi (APNs) için sunucuya ek gerekir.
- App Store'a çıkmadan önce: gizlilik politikası adresi, ekran görüntüleri, inceleme için deneme hesabı.
