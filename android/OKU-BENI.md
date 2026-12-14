# KoopCep Android – deneme sürümü

**Uygulama:** KoopCep · paket adı `com.koopcep.demo` · sürüm 1.0.0 (kod 1) · Android 7.0 ve üstü · hedef Android 16 (API 36)

**Açtığı adres:** https://sizable-darkviolet-gnat-36.hostingersite.com

Uygulama siteyi Chrome üzerinden tam ekran açar (Trusted Web Activity): adres çubuğu yoktur, telefona gelen bildirimler KoopCep adına düşer. Siteyle uygulamayı eşleyen doğrulama dosyası demoda `/.well-known/assetlinks.json` adresinde durur.

İmza anahtarı, APK ve AAB depoda yoktur; `koopcep-android-deneme.zip` içindedir. Anahtar kaybolursa bu uygulamanın güncellemesi kurulamaz.

İmza parmak izi (SHA-256):
`EF:D5:16:95:EC:F3:21:FF:56:1D:D4:CC:53:D3:46:37:5A:24:22:8D:7B:05:29:C4:BA:90:94:AD:57:01:3D:27`

## Yeniden derleme

1. JDK 17 veya üstü, Android SDK (platform 36, build-tools 36.0.0).
2. `proje/local.properties` içine `sdk.dir=<SDK klasörü>` yazılır.
3. `cd proje && ./gradlew assembleRelease bundleRelease`
4. APK `zipalign` ve `apksigner` ile, AAB `jarsigner` ile imzalanır.

Başka bir adres için: `npm install @bubblewrap/core@1.28.1` (klasör: `gen/`), simgeler `http://127.0.0.1:8765` adresinden verilir, sonra
`node olustur.js <hedef-klasör> <alan-adı> <paket-adı> <sürüm-kodu> <sürüm-adı>`.

## Gerçek kooperatif için

- Yeni paket adı ve yeni bir imza anahtarı kullanılır; adres kooperatifin adresi olur.
- O adreste de `/.well-known/assetlinks.json` yayınlanır. Google Play'in uygulama imzalama özelliği açıksa, Play Console'daki "uygulama imzalama anahtarı" SHA-256 değeri de bu dosyaya eklenir.
