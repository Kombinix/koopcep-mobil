import QuickLook
import SafariServices
import UIKit
import WebKit

/// Kooperatifin sitesini uygulama içinde açan ana ekran.
///
/// - Sitenin kendi sayfaları ve banka ödeme sayfaları (3D Secure) burada açılır; ödeme dönüşü oturumu kaybetmez.
/// - Başka bir siteye giden bağlantılar uygulama içi Safari penceresinde açılır.
/// - tel:, mailto:, sms: gibi adresler telefonun kendi uygulamasına gider.
/// - İndirilen belgeler (PDF, Excel) önizleme ekranında açılır; oradan paylaşılır, kaydedilir, yazdırılır.
final class WebViewController: UIViewController {
    private let adres: URL
    private var webView: WKWebView!
    private let ustBant = UIView()
    private let ilerleme = UIProgressView(progressViewStyle: .bar)
    private let hataEkrani = HataGorunumu()
    private var gozlemler: [NSKeyValueObservation] = []
    private var cubukStili: UIStatusBarStyle = .lightContent
    private var sonHataliAdres: URL?
    private var indirmeYollari: [ObjectIdentifier: URL] = [:]
    private var onizlenen: URL?

    init(adres: URL) {
        self.adres = adres
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) kullanılmıyor")
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { cubukStili }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ayarlar.zeminRengi

        let ayar = WKWebViewConfiguration()
        ayar.websiteDataStore = .default()
        ayar.allowsInlineMediaPlayback = true
        // Site, uygulamanın içinde açıldığını bu ekten anlayabilir (ör. "Ana ekrana ekle" yönergesini gizlemek için).
        ayar.applicationNameForUserAgent = "Mobile/15E148 Safari/604.1 KoopCepiOS/\(Ayarlar.surum)"
        // Sitedeki "Bildirimleri aç" düğmesi buradan uygulamaya ulaşır (bkz. Bildirim.swift).
        ayar.userContentController.add(ZayifIleti(self), name: "koopcepBildirim")

        let web = WKWebView(frame: .zero, configuration: ayar)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        // Site alttaki güvenli alanı kendisi bırakıyor (viewport-fit=cover); kaydırma alanı ayrıca boşluk eklemesin.
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.isOpaque = false
        web.backgroundColor = Ayarlar.zeminRengi
        web.scrollView.backgroundColor = Ayarlar.zeminRengi
        webView = web

        let yenile = UIRefreshControl()
        yenile.addTarget(self, action: #selector(asagiCekipYenile), for: .valueChanged)
        web.scrollView.refreshControl = yenile

        ustBant.backgroundColor = Ayarlar.anaRenk
        ilerleme.trackTintColor = .clear
        ilerleme.progressTintColor = UIColor.white.withAlphaComponent(0.85)
        hataEkrani.isHidden = true
        hataEkrani.tekrarDene = { [weak self] in self?.tekrarDene() }

        for parca in [web, ustBant, ilerleme, hataEkrani] as [UIView] {
            parca.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(parca)
        }
        let guvenli = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            // Saat ve pil göstergesinin arkası sitenin tema rengiyle boyanır.
            ustBant.topAnchor.constraint(equalTo: view.topAnchor),
            ustBant.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            ustBant.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ustBant.bottomAnchor.constraint(equalTo: guvenli.topAnchor),

            web.topAnchor.constraint(equalTo: guvenli.topAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            ilerleme.topAnchor.constraint(equalTo: guvenli.topAnchor),
            ilerleme.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            ilerleme.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ilerleme.heightAnchor.constraint(equalToConstant: 2),

            hataEkrani.topAnchor.constraint(equalTo: guvenli.topAnchor),
            hataEkrani.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hataEkrani.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hataEkrani.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        gozlemler.append(web.observe(\.estimatedProgress, options: [.new]) { [weak self] web, _ in
            self?.ilerlemeyiGoster(web.estimatedProgress)
        })
        gozlemler.append(web.observe(\.themeColor, options: [.initial, .new]) { [weak self] web, _ in
            self?.temaRenginiUygula(web.themeColor)
        })

        NotificationCenter.default.addObserver(self, selector: #selector(bildirimSayfasiniAc),
                                               name: Bildirim.sayfaAc, object: nil)
        web.load(URLRequest(url: bildirimAdresi() ?? adres))
    }

    // MARK: - Bildirim

    /// Bildirime dokunularak gelindiyse açılacak sayfa (yalnızca kendi sitemizin bir sayfası).
    private func bildirimAdresi() -> URL? {
        guard let yol = Bildirim.shared.bekleyenSayfaAl(),
              let url = URL(string: yol, relativeTo: adres)?.absoluteURL,
              ayniSite(url) else { return nil }
        return url
    }

    @objc private func bildirimSayfasiniAc() {
        guard let url = bildirimAdresi() else { return }
        hataEkrani.isHidden = true
        webView.load(URLRequest(url: url))
    }

    /// Sitenin isteğine yanıt: window.__koopcepBildirim({ id, izin, token, ortam })
    private func bildirimYaniti(_ id: Int, izin: String, kod: String?) {
        var yanit: [String: Any] = ["id": id, "izin": izin, "ortam": Bildirim.ortam]
        yanit["token"] = kod ?? NSNull()
        guard let veri = try? JSONSerialization.data(withJSONObject: yanit),
              let metin = String(data: veri, encoding: .utf8) else { return }
        webView.evaluateJavaScript("window.__koopcepBildirim && window.__koopcepBildirim(\(metin))", completionHandler: nil)
    }

    // MARK: - Görünüm

    private func ilerlemeyiGoster(_ deger: Double) {
        ilerleme.setProgress(Float(deger), animated: Float(deger) > ilerleme.progress)
        ilerleme.isHidden = deger >= 1
    }

    /// Sitenin tema rengini (meta theme-color) üst banda uygular, saat yazısının rengini zemine göre seçer.
    private func temaRenginiUygula(_ renk: UIColor?) {
        let zemin = renk ?? Ayarlar.anaRenk
        ustBant.backgroundColor = zemin
        let koyu = Self.koyuMu(zemin)
        ilerleme.progressTintColor = koyu ? UIColor.white.withAlphaComponent(0.85) : Ayarlar.anaRenk
        let yeniStil: UIStatusBarStyle = koyu ? .lightContent : .darkContent
        if yeniStil != cubukStili {
            cubukStili = yeniStil
            setNeedsStatusBarAppearanceUpdate()
        }
    }

    private static func koyuMu(_ renk: UIColor) -> Bool {
        var kirmizi: CGFloat = 0, yesil: CGFloat = 0, mavi: CGFloat = 0, saydamlik: CGFloat = 0
        guard renk.getRed(&kirmizi, green: &yesil, blue: &mavi, alpha: &saydamlik) else { return true }
        return (0.299 * kirmizi + 0.587 * yesil + 0.114 * mavi) < 0.6
    }

    @objc private func asagiCekipYenile() {
        if hataEkrani.isHidden {
            webView.reload()
        } else {
            tekrarDene()
        }
    }

    private func tekrarDene() {
        hataEkrani.isHidden = true
        webView.load(URLRequest(url: sonHataliAdres ?? webView.url ?? adres))
    }

    private func yuklemeBitti() {
        webView.scrollView.refreshControl?.endRefreshing()
    }

    // MARK: - Yardımcılar

    private func ayniSite(_ url: URL) -> Bool {
        guard let gelen = url.host?.lowercased(), let ana = adres.host?.lowercased() else { return false }
        return gelen == ana || gelen.hasSuffix("." + ana)
    }

    /// Başka sitelere giden bağlantılar uygulama içi Safari penceresinde açılır.
    private func disaridaAc(_ url: URL) {
        let sema = url.scheme?.lowercased() ?? ""
        guard sema == "http" || sema == "https" else {
            UIApplication.shared.open(url)
            return
        }
        let tarayici = SFSafariViewController(url: url)
        tarayici.preferredControlTintColor = Ayarlar.anaRenk
        enUsttenGoster(tarayici)
    }

    /// Açık bir pencere (önizleme, tarayıcı) varsa yenisini onun üstünde gösterir.
    @discardableResult
    private func enUsttenGoster(_ ekran: UIViewController) -> Bool {
        var ust: UIViewController = self
        while let acik = ust.presentedViewController, !acik.isBeingDismissed {
            ust = acik
        }
        guard ust.viewIfLoaded?.window != nil, !ust.isBeingDismissed else { return false }
        ust.present(ekran, animated: true)
        return true
    }

    private func uyariGoster(baslik: String, mesaj: String) {
        let uyari = UIAlertController(title: baslik, message: mesaj, preferredStyle: .alert)
        uyari.addAction(UIAlertAction(title: "Tamam", style: .default))
        enUsttenGoster(uyari)
    }

    private func onizle(_ dosya: URL) {
        onizlenen = dosya
        let onizleme = QLPreviewController()
        onizleme.dataSource = self
        enUsttenGoster(onizleme)
    }

    private static let baglantiHatalari: Set<Int> = [
        NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorTimedOut,
        NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost, NSURLErrorDNSLookupFailed,
        NSURLErrorInternationalRoamingOff, NSURLErrorDataNotAllowed,
    ]

    /// İptal edilen ya da indirmeye dönüşen yüklemeler hata sayılmaz.
    private static func onemsiz(_ hata: NSError) -> Bool {
        if hata.domain == NSURLErrorDomain && hata.code == NSURLErrorCancelled { return true }
        // 102: yükleme indirmeye dönüştü, 204: içerik başka yolla gösterildi.
        if hata.domain == "WebKitErrorDomain" && (hata.code == 102 || hata.code == 204) { return true }
        return false
    }
}

// MARK: - Sayfa geçişleri

extension WebViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        let sema = url.scheme?.lowercased() ?? ""
        let webSemalari: Set<String> = ["http", "https", "about", "blob", "data"]
        guard webSemalari.contains(sema) else {
            // tel:, mailto:, sms:, maps: gibi adresler telefonun kendi uygulamasında açılır.
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        // Bankanın ödeme sayfasına giden form ve yönlendirmeler burada kalır;
        // yalnızca kullanıcının dokunduğu dış bağlantılar Safari penceresinde açılır.
        let anaCerceve = navigationAction.targetFrame?.isMainFrame ?? false
        if anaCerceve, navigationAction.navigationType == .linkActivated, !ayniSite(url) {
            disaridaAc(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if let yanit = navigationResponse.response as? HTTPURLResponse,
           let ek = yanit.value(forHTTPHeaderField: "Content-Disposition")?.lowercased(),
           ek.hasPrefix("attachment") {
            decisionHandler(.download)
            return
        }
        if !navigationResponse.canShowMIMEType {
            decisionHandler(.download)
            return
        }
        // PDF'ler sayfanın yerine açılmaz; önizleme ekranında paylaşma ve yazdırma düğmeleriyle gösterilir.
        if navigationResponse.isForMainFrame, navigationResponse.response.mimeType == "application/pdf" {
            decisionHandler(.download)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        yuklemeBitti()
        hataEkrani.isHidden = true
        sonHataliAdres = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        yuklemeBitti()
        let hata = error as NSError
        if Self.onemsiz(hata) { return }
        if let hataliAdres = hata.userInfo[NSURLErrorFailingURLErrorKey] as? URL {
            sonHataliAdres = hataliAdres
        }
        if hata.domain == NSURLErrorDomain, Self.baglantiHatalari.contains(hata.code) {
            hataEkrani.goster(baslik: "İnternet bağlantısı yok",
                              aciklama: "Bağlantınızı kontrol edip tekrar deneyin.")
        } else {
            hataEkrani.goster(baslik: "Sayfa açılamadı",
                              aciklama: "Biraz sonra tekrar deneyin. Sorun sürerse kooperatifinizi arayın.")
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        yuklemeBitti()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

// MARK: - Yeni pencere ve sayfa uyarıları

extension WebViewController: WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // target="_blank" ve window.open: sitenin kendi sayfaları aynı ekranda, diğerleri Safari penceresinde açılır.
        if let url = navigationAction.request.url {
            if ayniSite(url) {
                webView.load(navigationAction.request)
            } else {
                disaridaAc(url)
            }
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let uyari = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        uyari.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in completionHandler() })
        if !enUsttenGoster(uyari) { completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let uyari = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        uyari.addAction(UIAlertAction(title: "Vazgeç", style: .cancel) { _ in completionHandler(false) })
        uyari.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in completionHandler(true) })
        if !enUsttenGoster(uyari) { completionHandler(false) }
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let uyari = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        uyari.addTextField { $0.text = defaultText }
        uyari.addAction(UIAlertAction(title: "Vazgeç", style: .cancel) { _ in completionHandler(nil) })
        uyari.addAction(UIAlertAction(title: "Tamam", style: .default) { [weak uyari] _ in
            completionHandler(uyari?.textFields?.first?.text)
        })
        if !enUsttenGoster(uyari) { completionHandler(nil) }
    }
}

// MARK: - Belge indirme

extension WebViewController: WKDownloadDelegate {
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let klasor = FileManager.default.temporaryDirectory.appendingPathComponent("Indirilenler", isDirectory: true)
        try? FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        let ad = suggestedFilename.isEmpty ? "belge" : suggestedFilename
        let hedef = klasor.appendingPathComponent(ad)
        try? FileManager.default.removeItem(at: hedef)
        indirmeYollari[ObjectIdentifier(download)] = hedef
        completionHandler(hedef)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let dosya = indirmeYollari.removeValue(forKey: ObjectIdentifier(download)) else { return }
        onizle(dosya)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        indirmeYollari.removeValue(forKey: ObjectIdentifier(download))
        uyariGoster(baslik: "Belge indirilemedi", mesaj: "Bağlantınızı kontrol edip tekrar deneyin.")
    }
}

// MARK: - Belge önizleme

extension WebViewController: QLPreviewControllerDataSource {
    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        onizlenen == nil ? 0 : 1
    }

    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
        (onizlenen ?? adres) as NSURL
    }
}

// MARK: - Siteden gelen istekler

extension WebViewController: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "koopcepBildirim",
              let govde = message.body as? [String: Any],
              let islem = govde["islem"] as? String,
              let kaynak = message.frameInfo.request.url, ayniSite(kaynak) else { return }
        let id = (govde["id"] as? NSNumber)?.intValue ?? 0
        switch islem {
        case "durum":
            Bildirim.shared.izinDurumu { [weak self] izin in
                if izin == "verildi" && Bildirim.shared.token == nil {
                    Bildirim.shared.kodAl { kod in self?.bildirimYaniti(id, izin: izin, kod: kod) }
                } else {
                    self?.bildirimYaniti(id, izin: izin, kod: Bildirim.shared.token)
                }
            }
        case "ac":
            Bildirim.shared.izinIste { [weak self] verildi in
                guard verildi else {
                    self?.bildirimYaniti(id, izin: "reddedildi", kod: nil)
                    return
                }
                Bildirim.shared.kodAl { kod in self?.bildirimYaniti(id, izin: "verildi", kod: kod) }
            }
        default:
            break
        }
    }
}

/// WKUserContentController ileti alıcısını güçlü tutar; ekran bellekten çıkabilsin diye araya zayıf bir aracı konur.
private final class ZayifIleti: NSObject, WKScriptMessageHandler {
    private weak var hedef: WKScriptMessageHandler?

    init(_ hedef: WKScriptMessageHandler) {
        self.hedef = hedef
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        hedef?.userContentController(userContentController, didReceive: message)
    }
}
