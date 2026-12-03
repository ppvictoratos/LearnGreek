import AVFoundation
import UIKit

// MARK: - Index control

/// 24 dots that show where you are in the alphabet. Tap one to jump. Hold and
/// the dots grow into a scrubber: drag to fly through the letters, with a
/// bubble showing the letter under your finger; let go to land.
final class AlphabetIndexControl: UIControl {
    private(set) var position: CGFloat = 0
    private(set) var isScrubbing = false
    var onSelect: ((Int) -> Void)?

    private let count = Alphabet.count
    private var dots: [CALayer] = []
    private let bubble = UILabel()
    private let hint = UILabel()
    private let feedback = UISelectionFeedbackGenerator()
    private var lastScrubIndex = -1
    private let inset: CGFloat = 22

    override init(frame: CGRect) {
        super.init(frame: frame)
        dots = (0..<count).map { _ in
            let dot = CALayer()
            layer.addSublayer(dot)
            return dot
        }
        bubble.textAlignment = .center
        bubble.alpha = 0
        bubble.layer.cornerRadius = 16
        bubble.layer.masksToBounds = true
        addSubview(bubble)
        hint.textAlignment = .center
        hint.text = "hold the dots to scrub"
        addSubview(hint)

        let hold = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
        hold.minimumPressDuration = 0.18
        hold.allowableMovement = .greatestFiniteMagnitude
        addGestureRecognizer(hold)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
        isAccessibilityElement = true
        accessibilityIdentifier = "alphabet.index"
        accessibilityLabel = "Alphabet index"
        restyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private var geometry: IndexGeometry { IndexGeometry(count: count, width: bounds.width, inset: inset) }
    private var baselineY: CGFloat { bounds.height - 34 }

    // MARK: State

    /// Continuous position in letter units; the dots swell around it.
    func setPosition(_ value: CGFloat, animated: Bool = false) {
        position = Wrap.position(value, count: count)
        layoutDots(animated: animated)
    }

    func restyle() {
        let theme = LGThemeManager.shared
        bubble.font = theme.font(ofSize: 20, weight: .bold)
        bubble.textColor = theme.primaryTextColor
        bubble.backgroundColor = theme.cellColor.withAlphaComponent(0.95)
        bubble.layer.borderWidth = 1
        bubble.layer.borderColor = theme.accentColor.withAlphaComponent(0.8).cgColor
        hint.font = theme.font(ofSize: 11, weight: .medium)
        hint.textColor = theme.secondaryTextColor.withAlphaComponent(0.8)
        layoutDots(animated: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        hint.frame = CGRect(x: 0, y: bounds.height - 22, width: bounds.width, height: 16)
        layoutDots(animated: false)
    }

    // MARK: Drawing

    private func layoutDots(animated: Bool) {
        guard bounds.width > 0 else { return }
        let theme = LGThemeManager.shared
        let geo = geometry
        let nearest = Int(position.rounded()) % count
        let peak: CGFloat = isScrubbing ? 3.6 : 2.3

        CATransaction.begin()
        CATransaction.setDisableActions(!animated)
        if animated { CATransaction.setAnimationDuration(0.22) }
        for (i, dot) in dots.enumerated() {
            let d = Wrap.circularDistance(i, position, count: count)
            let s = Fisheye.scale(distance: d, peak: peak)
            let width: CGFloat = 5
            // Scrubbing stretches the dots upward into bars.
            let height: CGFloat = isScrubbing ? 5 + (s - 1) * 13 : 5 * s
            let w = isScrubbing ? width : 5 * s
            dot.bounds = CGRect(x: 0, y: 0, width: w, height: height)
            dot.position = CGPoint(x: geo.x(of: i), y: baselineY - height / 2)
            dot.cornerRadius = min(w, height) / 2
            let isCurrent = i == nearest
            dot.backgroundColor = (isCurrent ? theme.accentColor
                                             : theme.secondaryTextColor.withAlphaComponent(0.35 + 0.5 * min(1, (s - 1) / (peak - 1)))).cgColor
            dot.shadowColor = theme.accentColor.cgColor
            dot.shadowOpacity = isCurrent ? 0.95 : 0
            dot.shadowRadius = 6
            dot.shadowOffset = .zero
        }
        CATransaction.commit()

        let letter = Alphabet.letters[nearest]
        bubble.text = "  \(letter.pair)  ·  \(letter.nameGreek)  "
        bubble.sizeToFit()
        let bw = max(bubble.bounds.width + 8, 120)
        let x = min(max(geo.x(of: nearest) - bw / 2, 8), bounds.width - bw - 8)
        bubble.frame = CGRect(x: x, y: 4, width: bw, height: 34)
        accessibilityValue = "\(letter.pair), \(nearest + 1) of \(count)"
    }

    // MARK: Gestures

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        select(geometry.index(at: g.location(in: self).x))
    }

    @objc private func held(_ g: UILongPressGestureRecognizer) {
        switch g.state {
        case .began:
            isScrubbing = true
            lastScrubIndex = -1
            feedback.prepare()
            UIView.animate(withDuration: 0.2) { self.bubble.alpha = 1; self.hint.alpha = 0 }
            scrub(to: g.location(in: self).x)
        case .changed:
            scrub(to: g.location(in: self).x)
        default:
            isScrubbing = false
            UIView.animate(withDuration: 0.25) { self.bubble.alpha = 0; self.hint.alpha = 1 }
            layoutDots(animated: true)
        }
    }

    private func scrub(to x: CGFloat) {
        let index = geometry.index(at: x)
        if index != lastScrubIndex {
            lastScrubIndex = index
            feedback.selectionChanged()
            select(index, animatedDots: true)
        }
    }

    private func select(_ index: Int, animatedDots: Bool = true) {
        position = CGFloat(index)
        layoutDots(animated: animatedDots)
        onSelect?(index)
        sendActions(for: .valueChanged)
    }
}

// MARK: - Letter page

private final class LetterCell: UICollectionViewCell {
    static let reuseID = "LetterCell"
    var onSpeak: ((String) -> Void)?

    private let marble = CALayer()
    private let scrim = CALayer()
    private let sheen = CAGradientLayer()
    private let slab = UIView()
    private let pair = UILabel()
    private let name = UILabel()
    private let latin = UILabel()
    private let sound = UILabel()
    private let rule = CAGradientLayer()
    private let word = UILabel()
    private let wordInfo = UILabel()
    private let play = UIButton(type: .system)
    private var letter: GreekLetter?
    private var seed = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        slab.layer.cornerRadius = 28
        slab.layer.masksToBounds = false
        slab.layer.shadowOffset = CGSize(width: 0, height: 6)
        slab.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(slab)

        marble.contentsGravity = .resize
        marble.cornerRadius = 28
        marble.masksToBounds = true
        slab.layer.addSublayer(marble)
        scrim.cornerRadius = 28
        slab.layer.addSublayer(scrim)
        sheen.startPoint = CGPoint(x: 0, y: 0)
        sheen.endPoint = CGPoint(x: 1, y: 1)
        sheen.locations = [0.0, 0.4, 0.8]
        sheen.cornerRadius = 28
        slab.layer.addSublayer(sheen)
        rule.startPoint = CGPoint(x: 0, y: 0.5)
        rule.endPoint = CGPoint(x: 1, y: 0.5)
        slab.layer.addSublayer(rule)

        pair.textAlignment = .center
        pair.adjustsFontSizeToFitWidth = true
        pair.minimumScaleFactor = 0.5
        for label in [name, latin, sound, word, wordInfo] { label.textAlignment = .center }
        sound.numberOfLines = 2
        play.setImage(UIImage(systemName: "speaker.wave.2.fill"), for: .normal)
        play.accessibilityIdentifier = "alphabet.playWord"
        play.addTarget(self, action: #selector(playWord), for: .touchUpInside)

        let top = UIStackView(arrangedSubviews: [pair, name, latin, sound])
        top.axis = .vertical
        top.alignment = .center
        top.spacing = 4
        top.setCustomSpacing(10, after: pair)
        let bottom = UIStackView(arrangedSubviews: [word, wordInfo, play])
        bottom.axis = .vertical
        bottom.alignment = .center
        bottom.spacing = 4
        let all = UIStackView(arrangedSubviews: [top, bottom])
        all.axis = .vertical
        all.alignment = .center
        all.distribution = .equalSpacing
        all.translatesAutoresizingMaskIntoConstraints = false
        slab.addSubview(all)

        NSLayoutConstraint.activate([
            slab.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 22),
            slab.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -22),
            slab.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
            slab.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
            all.leadingAnchor.constraint(equalTo: slab.leadingAnchor, constant: 18),
            all.trailingAnchor.constraint(equalTo: slab.trailingAnchor, constant: -18),
            all.topAnchor.constraint(equalTo: slab.topAnchor, constant: 22),
            all.bottomAnchor.constraint(equalTo: slab.bottomAnchor, constant: -22),
            play.widthAnchor.constraint(equalToConstant: 48),
            play.heightAnchor.constraint(equalToConstant: 44),
        ])
        slab.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(speakName)))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(_ letter: GreekLetter, index: Int) {
        self.letter = letter
        seed = index
        let theme = LGThemeManager.shared
        let dark = theme.isDark
        let accent = theme.accentColor

        marble.contents = MarbleTextures.textureImage(dark: dark).cgImage
        scrim.backgroundColor = (dark ? UIColor.black.withAlphaComponent(0.5) : UIColor.white.withAlphaComponent(0.15)).cgColor
        sheen.colors = [UIColor.white.withAlphaComponent(0).cgColor,
                        UIColor.white.withAlphaComponent(dark ? 0.08 : 0.5).cgColor,
                        UIColor.white.withAlphaComponent(0).cgColor]
        slab.layer.borderWidth = 1.2
        slab.layer.borderColor = accent.withAlphaComponent(dark ? 0.7 : 0.5).cgColor
        slab.layer.shadowColor = accent.cgColor
        slab.layer.shadowOpacity = dark ? 0.45 : 0.18
        slab.layer.shadowRadius = dark ? 18 : 14
        rule.colors = [accent.withAlphaComponent(0).cgColor, accent.withAlphaComponent(0.8).cgColor,
                       accent.withAlphaComponent(0).cgColor]

        pair.text = letter.pair
        pair.font = theme.font(ofSize: 132, weight: .ultraLight)
        pair.textColor = theme.primaryTextColor
        pair.layer.shadowColor = accent.cgColor
        pair.layer.shadowOpacity = dark ? 0.9 : 0.25
        pair.layer.shadowRadius = dark ? 16 : 8
        pair.layer.shadowOffset = .zero
        name.text = letter.nameGreek
        name.font = theme.font(ofSize: 32, weight: .bold)
        name.textColor = theme.primaryTextColor
        latin.text = letter.nameLatin
        latin.font = theme.font(ofSize: 18, weight: .medium)
        latin.textColor = accent
        sound.text = letter.sound
        sound.font = theme.font(ofSize: 14, weight: .regular)
        sound.textColor = theme.secondaryTextColor
        word.text = letter.word
        word.font = theme.font(ofSize: 30, weight: .semibold)
        word.textColor = theme.primaryTextColor
        wordInfo.text = "\(letter.wordLatin)  ·  \(letter.wordEnglish)"
        wordInfo.font = theme.font(ofSize: 15, weight: .regular)
        wordInfo.textColor = theme.secondaryTextColor
        play.tintColor = accent
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        marble.frame = slab.bounds
        scrim.frame = slab.bounds
        sheen.frame = slab.bounds
        let tile = CGFloat(MarbleTextures.tilePixels) / MarbleTextures.tileScale
        let w = min(1, slab.bounds.width / tile), h = min(1, slab.bounds.height / tile)
        marble.contentsRect = CGRect(x: CGFloat(Hash.unit(seed, 3, seed: 5)) * (1 - w),
                                     y: CGFloat(Hash.unit(seed, 4, seed: 5)) * (1 - h), width: w, height: h)
        slab.layer.shadowPath = UIBezierPath(roundedRect: slab.bounds, cornerRadius: 28).cgPath
        rule.frame = CGRect(x: 36, y: slab.bounds.height * 0.55, width: slab.bounds.width - 72, height: 1.5)
        CATransaction.commit()
    }

    @objc private func speakName() { letter.map { onSpeak?($0.nameGreek) } }
    @objc private func playWord() { letter.map { onSpeak?($0.word) } }
}

// MARK: - Screen

@objc(LGAlphabetViewController)
public final class AlphabetViewController: UIViewController {
    /// Items in the virtual strip; item k shows letter k mod 24.
    private static let cycles = 600

    private var collection: UICollectionView!
    private let control = AlphabetIndexControl()
    private var didStart = false

    public override func viewDidLoad() {
        super.viewDidLoad()
        title = "Αλφάβητο"
        accessibilityViewIsModal = false

        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collection.isPagingEnabled = true
        collection.showsHorizontalScrollIndicator = false
        collection.dataSource = self
        collection.delegate = self
        collection.backgroundColor = .clear
        collection.accessibilityIdentifier = "alphabet.pager"
        collection.register(LetterCell.self, forCellWithReuseIdentifier: LetterCell.reuseID)
        collection.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collection)

        control.translatesAutoresizingMaskIntoConstraints = false
        control.onSelect = { [weak self] index in self?.jump(to: index) }
        view.addSubview(control)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            collection.topAnchor.constraint(equalTo: safe.topAnchor),
            collection.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collection.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collection.bottomAnchor.constraint(equalTo: control.topAnchor),
            control.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            control.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            control.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            control.heightAnchor.constraint(equalToConstant: 92),
        ])

        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme),
                                               name: NSNotification.Name("LGThemeDidChangeNotification"), object: nil)
        applyTheme()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func applyTheme() {
        let theme = LGThemeManager.shared
        view.backgroundColor = theme.backgroundColor
        control.restyle()
        collection?.reloadData()
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let size = collection.bounds.size
        if let layout = collection.collectionViewLayout as? UICollectionViewFlowLayout, layout.itemSize != size, size.width > 0 {
            layout.itemSize = size
            layout.invalidateLayout()
        }
        // Start in the middle of the strip so both directions wrap forever.
        if !didStart, size.width > 0 {
            didStart = true
            collection.scrollToItem(at: IndexPath(item: Alphabet.count * Self.cycles / 2, section: 0),
                                    at: .left, animated: false)
            syncControl()
        }
    }

    private var currentItem: Int {
        let width = max(collection.bounds.width, 1)
        return Int((collection.contentOffset.x / width).rounded())
    }

    private func syncControl() {
        let width = max(collection.bounds.width, 1)
        control.setPosition(Wrap.position(collection.contentOffset.x / width, count: Alphabet.count))
    }

    private func jump(to letter: Int) {
        let item = Wrap.nearestItem(letter: letter, to: currentItem, count: Alphabet.count)
        collection.scrollToItem(at: IndexPath(item: item, section: 0), at: .left, animated: !control.isScrubbing)
    }
}

extension AlphabetViewController: UICollectionViewDataSource, UICollectionViewDelegate {
    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        Alphabet.count * Self.cycles
    }

    public func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: LetterCell.reuseID, for: indexPath) as! LetterCell
        let index = Wrap.index(indexPath.item, count: Alphabet.count)
        cell.configure(Alphabet.letters[index], index: index)
        cell.onSpeak = { LGSpeechService.shared.speakText($0) }
        return cell
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        // While scrubbing the control drives the pager; otherwise the pager drives the dots.
        if !control.isScrubbing { syncControl() }
    }
}
