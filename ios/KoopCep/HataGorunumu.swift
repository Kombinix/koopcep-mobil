import UIKit

/// Site açılamadığında gösterilen ekran: kısa açıklama ve "Tekrar dene" düğmesi.
final class HataGorunumu: UIView {
    var tekrarDene: (() -> Void)?

    private let baslikEtiketi = UILabel()
    private let aciklamaEtiketi = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Ayarlar.zeminRengi

        let simge = UIImageView(image: UIImage(systemName: "wifi.exclamationmark"))
        simge.tintColor = Ayarlar.anaRenk
        simge.contentMode = .scaleAspectFit
        simge.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 44, weight: .regular)

        baslikEtiketi.font = .preferredFont(forTextStyle: .title2)
        baslikEtiketi.adjustsFontForContentSizeCategory = true
        baslikEtiketi.textAlignment = .center
        baslikEtiketi.numberOfLines = 0

        aciklamaEtiketi.font = .preferredFont(forTextStyle: .body)
        aciklamaEtiketi.adjustsFontForContentSizeCategory = true
        aciklamaEtiketi.textColor = .secondaryLabel
        aciklamaEtiketi.textAlignment = .center
        aciklamaEtiketi.numberOfLines = 0

        var gorunum = UIButton.Configuration.filled()
        gorunum.title = "Tekrar dene"
        gorunum.baseBackgroundColor = Ayarlar.anaRenk
        gorunum.cornerStyle = .large
        gorunum.buttonSize = .large
        let dugme = UIButton(configuration: gorunum, primaryAction: UIAction { [weak self] _ in
            self?.tekrarDene?()
        })

        let yigin = UIStackView(arrangedSubviews: [simge, baslikEtiketi, aciklamaEtiketi, dugme])
        yigin.axis = .vertical
        yigin.alignment = .center
        yigin.spacing = 12
        yigin.setCustomSpacing(24, after: aciklamaEtiketi)
        yigin.translatesAutoresizingMaskIntoConstraints = false
        addSubview(yigin)
        NSLayoutConstraint.activate([
            yigin.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -20),
            yigin.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 32),
            yigin.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -32),
            dugme.widthAnchor.constraint(greaterThanOrEqualToConstant: 200),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) kullanılmıyor")
    }

    func goster(baslik: String, aciklama: String) {
        baslikEtiketi.text = baslik
        aciklamaEtiketi.text = aciklama
        isHidden = false
    }
}
