import UIKit

/// A polished marble slab: marble texture, a diagonal sheen, an inlaid accent
/// border with a soft glow, and a glowing ring around the icon (Umbreon-style).
@objc(LGMarbleCardCell)
public final class MarbleCardCell: UICollectionViewCell {
    @objc public static let reuseID = "LGMarbleCardCell"

    private let marble = CALayer()
    private let scrim = CALayer()   // calms the veins behind text
    private let sheen = CAGradientLayer()
    private let ring = UIView()
    private let symbol = UIImageView()
    private let greek = UILabel()
    private let subtitle = UILabel()
    private let labels = UIStackView()
    private var seed = 0
    private var hero = false
    /// Called when the card is held; the home screen uses it to speak the card's Greek name.
    @objc public var onHold: (() -> Void)?
    /// Called when the finger lifts after a hold, so the screen can ignore the tap that lift would become.
    @objc public var onHoldEnded: (() -> Void)?
    private var heroConstraints: [NSLayoutConstraint] = []
    private var compactConstraints: [NSLayoutConstraint] = []

    public override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 18
        contentView.layer.masksToBounds = true
        contentView.layer.borderWidth = 1
        layer.shadowOffset = CGSize(width: 0, height: 3)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
        hold.minimumPressDuration = 0.4
        addGestureRecognizer(hold)

        marble.contentsGravity = .resize
        contentView.layer.addSublayer(marble)
        contentView.layer.addSublayer(scrim)
        sheen.startPoint = CGPoint(x: 0, y: 0)
        sheen.endPoint = CGPoint(x: 1, y: 1)
        sheen.locations = [0.0, 0.38, 0.75]
        contentView.layer.addSublayer(sheen)

        ring.translatesAutoresizingMaskIntoConstraints = false
        ring.layer.cornerRadius = 23
        ring.layer.borderWidth = 1.5
        ring.layer.shadowOffset = .zero
        ring.layer.shadowRadius = 9
        symbol.translatesAutoresizingMaskIntoConstraints = false
        symbol.contentMode = .scaleAspectFit
        symbol.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        ring.addSubview(symbol)

        greek.numberOfLines = 1
        greek.adjustsFontSizeToFitWidth = true
        greek.minimumScaleFactor = 0.8
        subtitle.numberOfLines = 1
        labels.axis = .vertical
        labels.spacing = 2
        labels.translatesAutoresizingMaskIntoConstraints = false
        labels.addArrangedSubview(greek)
        labels.addArrangedSubview(subtitle)

        contentView.addSubview(ring)
        contentView.addSubview(labels)

        NSLayoutConstraint.activate([
            ring.widthAnchor.constraint(equalToConstant: 46),
            ring.heightAnchor.constraint(equalToConstant: 46),
            symbol.centerXAnchor.constraint(equalTo: ring.centerXAnchor),
            symbol.centerYAnchor.constraint(equalTo: ring.centerYAnchor),
            symbol.widthAnchor.constraint(equalToConstant: 26),
            symbol.heightAnchor.constraint(equalToConstant: 26),
        ])
        heroConstraints = [
            ring.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            ring.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 18),
            labels.topAnchor.constraint(equalTo: ring.bottomAnchor, constant: 10),
            labels.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 6),
            labels.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -6),
            labels.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
        ]
        // Compact cards stack vertically (ring above, name below) so long Greek
        // names such as Χαιρετισμοί get the card's full width.
        compactConstraints = [
            ring.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            ring.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            labels.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            labels.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -8),
            labels.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -11),
        ]
    }

    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc(configureWithSymbolName:titleGreek:subtitle:hero:seed:)
    public func configure(symbolName: String, titleGreek: String, subtitle subtitleText: String,
                          hero: Bool, seed: Int) {
        self.hero = hero
        self.seed = seed
        let theme = LGThemeManager.shared
        let dark = theme.isDark
        let accent = theme.accentColor

        marble.contents = MarbleTextures.textureImage(dark: dark).cgImage
        scrim.backgroundColor = (dark ? UIColor.black.withAlphaComponent(0.46) : UIColor.white.withAlphaComponent(0.12)).cgColor
        sheen.colors = [UIColor.white.withAlphaComponent(0).cgColor,
                        UIColor.white.withAlphaComponent(dark ? 0.10 : 0.45).cgColor,
                        UIColor.white.withAlphaComponent(0).cgColor]
        contentView.layer.borderColor = accent.withAlphaComponent(dark ? 0.65 : 0.45).cgColor
        layer.shadowColor = accent.cgColor
        layer.shadowRadius = dark ? 10 : 8
        layer.shadowOpacity = dark ? 0.38 : 0.16

        ring.layer.borderColor = accent.withAlphaComponent(dark ? 0.95 : 0.7).cgColor
        ring.layer.shadowColor = accent.cgColor
        ring.layer.shadowOpacity = dark ? 0.95 : 0.35
        ring.backgroundColor = accent.withAlphaComponent(dark ? 0.12 : 0.07)
        symbol.image = UIImage(systemName: symbolName)
        symbol.tintColor = accent

        greek.text = titleGreek
        subtitle.text = subtitleText
        greek.font = theme.font(ofSize: 15, weight: .semibold)
        subtitle.font = theme.font(ofSize: hero ? 11 : 12, weight: .regular)
        greek.textColor = theme.primaryTextColor
        subtitle.textColor = theme.secondaryTextColor
        labels.alignment = hero ? .center : .leading
        greek.textAlignment = hero ? .center : .left
        subtitle.textAlignment = hero ? .center : .left

        NSLayoutConstraint.deactivate(hero ? compactConstraints : heroConstraints)
        NSLayoutConstraint.activate(hero ? heroConstraints : compactConstraints)
        setNeedsLayout()
    }

    @objc private func held(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            onHold?()
        case .ended, .cancelled, .failed:
            onHoldEnded?()
        default:
            break
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        marble.frame = contentView.bounds
        scrim.frame = contentView.bounds
        sheen.frame = contentView.bounds
        // Crop a seeded window out of the tile so no two slabs show the same veins.
        let tilePoints = CGFloat(MarbleTextures.tilePixels) / MarbleTextures.tileScale
        let w = min(1, bounds.width / tilePoints), h = min(1, bounds.height / tilePoints)
        let ox = CGFloat(Hash.unit(seed, 1, seed: 11)) * (1 - w)
        let oy = CGFloat(Hash.unit(seed, 2, seed: 11)) * (1 - h)
        marble.contentsRect = CGRect(x: ox, y: oy, width: w, height: h)
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 18).cgPath
        CATransaction.commit()
    }

    public override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12) { self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.97, y: 0.97) : .identity }
        }
    }
}

/// "Καθημερινά · Everyday" with an inlaid accent hairline that fades out.
@objc(LGChapterHeaderView)
public final class ChapterHeaderView: UICollectionReusableView {
    private let title = UILabel()
    private let subtitle = UILabel()
    private let rule = CAGradientLayer()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        let row = UIStackView(arrangedSubviews: [title, subtitle])
        row.axis = .horizontal
        row.alignment = .firstBaseline
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        rule.startPoint = CGPoint(x: 0, y: 0.5)
        rule.endPoint = CGPoint(x: 1, y: 0.5)
        layer.addSublayer(rule)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: HomeLayout.inset),
            row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -HomeLayout.inset),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 14),
        ])
    }

    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc(configureWithTitleGreek:subtitle:)
    public func configure(titleGreek: String, subtitle subtitleText: String) {
        let theme = LGThemeManager.shared
        title.text = titleGreek
        subtitle.text = subtitleText
        title.font = theme.font(ofSize: 21, weight: .bold)
        subtitle.font = theme.font(ofSize: 13, weight: .medium)
        title.textColor = theme.primaryTextColor
        subtitle.textColor = theme.secondaryTextColor
        rule.colors = [theme.accentColor.withAlphaComponent(0.7).cgColor,
                       theme.accentColor.withAlphaComponent(0).cgColor]
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rule.frame = CGRect(x: HomeLayout.inset, y: bounds.height - 4,
                            width: bounds.width - 2 * HomeLayout.inset, height: 1.5)
        CATransaction.commit()
    }
}
