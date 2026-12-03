import UIKit

// The home screen as data: three hero slabs, then themed chapters. All the
// grouping is a pure function of the category ids, so tests can guarantee that
// every category appears exactly once no matter how the word data changes.

/// Picks a string for a language code, falling back to English.
enum Localized {
    static func pick(_ table: [String: String], _ language: String) -> String {
        table[language] ?? table["en"] ?? ""
    }
}

struct Chapter {
    let id: String
    let greek: String
    let subtitles: [String: String]
    let categoryIDs: [String]
}

enum HomePlan {
    static let chapters: [Chapter] = [
        Chapter(id: "everyday", greek: "Καθημερινά",
                subtitles: ["en": "Everyday", "es": "Cotidiano", "it": "Quotidiano", "fr": "Quotidien", "yue": "日常"],
                categoryIDs: ["greetings", "conversation", "family", "numbers", "time"]),
        Chapter(id: "travel", greek: "Ταξίδι",
                subtitles: ["en": "Travel", "es": "Viajes", "it": "Viaggio", "fr": "Voyage", "yue": "旅行"],
                categoryIDs: ["transportation", "food", "emergency"]),
        Chapter(id: "nature", greek: "Φύση & Χρώματα",
                subtitles: ["en": "Nature & Color", "es": "Naturaleza y color", "it": "Natura e colori",
                            "fr": "Nature et couleurs", "yue": "自然與顏色"],
                categoryIDs: ["nature", "animals", "colors"]),
        Chapter(id: "culture", greek: "Πολιτισμός",
                subtitles: ["en": "Culture", "es": "Cultura", "it": "Cultura", "fr": "Culture", "yue": "文化"],
                categoryIDs: ["mythology", "astrology", "sports"]),
        Chapter(id: "language", greek: "Γλώσσα",
                subtitles: ["en": "Language", "es": "Idioma", "it": "Lingua", "fr": "Langue", "yue": "語言"],
                categoryIDs: ["verbs", "prepositions", "adverbs_connectors"]),
    ]

    static let catchAll = Chapter(
        id: "more", greek: "Ακόμα",
        subtitles: ["en": "More", "es": "Más", "it": "Altro", "fr": "Plus", "yue": "更多"],
        categoryIDs: [])

    /// The chapters restricted to categories that exist, in chapter order, with
    /// any category no chapter claims gathered into a final "More" chapter.
    /// Empty chapters are dropped.
    static func plan(categoryIDs available: [String]) -> [(chapter: Chapter, ids: [String])] {
        let known = Set(available)
        var placed = Set<String>()
        var result: [(chapter: Chapter, ids: [String])] = chapters.map { chapter in
            let ids = chapter.categoryIDs.filter { known.contains($0) && !placed.contains($0) }
            placed.formUnion(ids)
            return (chapter, ids)
        }
        let leftovers = available.filter { !placed.contains($0) }
        result.append((catchAll, leftovers))
        return result.filter { !$0.ids.isEmpty }
    }
}

// MARK: - Objective-C facing model

@objc(LGHomeItem)
public final class HomeItem: NSObject {
    @objc(LGHomeItemKind) public enum Kind: Int { case sentences, translate, alphabet, category }

    @objc public let kind: Kind
    @objc public let categoryID: String?
    @objc public let symbolName: String
    @objc public let titleGreek: String
    private let subtitles: [String: String]

    init(kind: Kind, categoryID: String? = nil, symbolName: String, titleGreek: String,
         subtitles: [String: String] = [:]) {
        self.kind = kind
        self.categoryID = categoryID
        self.symbolName = symbolName
        self.titleGreek = titleGreek
        self.subtitles = subtitles
    }

    /// Hero slabs carry their own translated subtitle; category items get theirs from the category data.
    @objc public func subtitle(forLanguage code: String) -> String { Localized.pick(subtitles, code) }

    static let heroes: [HomeItem] = [
        HomeItem(kind: .sentences, symbolName: "wand.and.stars", titleGreek: "Προτάσεις",
                 subtitles: ["en": "Sentences", "es": "Frases", "it": "Frasi", "fr": "Phrases", "yue": "句子"]),
        HomeItem(kind: .translate, symbolName: "translate", titleGreek: "Μετάφραση",
                 subtitles: ["en": "Translate", "es": "Traducir", "it": "Traduci", "fr": "Traduire", "yue": "翻譯"]),
        HomeItem(kind: .alphabet, symbolName: "textformat.abc", titleGreek: "Αλφάβητο",
                 subtitles: ["en": "Alphabet", "es": "Alfabeto", "it": "Alfabeto", "fr": "Alphabet", "yue": "字母"]),
    ]
}

@objc(LGHomeSection)
public final class HomeSection: NSObject {
    @objc public let titleGreek: String?
    @objc public let items: [HomeItem]
    @objc public var isHero: Bool { titleGreek == nil }
    private let subtitles: [String: String]

    init(titleGreek: String?, subtitles: [String: String], items: [HomeItem]) {
        self.titleGreek = titleGreek
        self.subtitles = subtitles
        self.items = items
    }

    @objc public func subtitle(forLanguage code: String) -> String { Localized.pick(subtitles, code) }
}

@objc(LGHomeModel)
public final class HomeModel: NSObject {
    /// Hero section first, then one section per chapter.
    @objc public class func sections(forCategoryIDs ids: [String],
                                     symbolForCategoryID: (String) -> String,
                                     titleGreekForCategoryID: (String) -> String) -> [HomeSection] {
        let chapterSections = HomePlan.plan(categoryIDs: ids).map { entry in
            HomeSection(titleGreek: entry.chapter.greek, subtitles: entry.chapter.subtitles,
                        items: entry.ids.map { id in
                            HomeItem(kind: .category, categoryID: id,
                                     symbolName: symbolForCategoryID(id),
                                     titleGreek: titleGreekForCategoryID(id))
                        })
        }
        return [HomeSection(titleGreek: nil, subtitles: [:], items: HomeItem.heroes)] + chapterSections
    }
}

// MARK: - Layout

@objc(LGHomeLayout)
public final class HomeLayout: NSObject {
    static let heroHeight: CGFloat = 132
    static let cardWidth: CGFloat = 156   // narrower than half the screen so the next card peeks in
    static let cardHeight: CGFloat = 112
    static let spacing: CGFloat = 12
    static let inset: CGFloat = 16

    @objc public static let headerKind = "chapterHeader"

    @objc public class func make() -> UICollectionViewLayout {
        UICollectionViewCompositionalLayout { index, _ in
            index == 0 ? heroSection() : chapterSection()
        }
    }

    private class func heroSection() -> NSCollectionLayoutSection {
        let item = NSCollectionLayoutItem(layoutSize: .init(widthDimension: .fractionalWidth(1.0 / 3.0),
                                                            heightDimension: .absolute(heroHeight)))
        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(heroHeight)),
            subitem: item, count: 3)
        group.interItemSpacing = .fixed(spacing)
        let section = NSCollectionLayoutSection(group: group)
        section.contentInsets = .init(top: 8, leading: inset, bottom: 6, trailing: inset)
        return section
    }

    private class func chapterSection() -> NSCollectionLayoutSection {
        let size = NSCollectionLayoutSize(widthDimension: .absolute(cardWidth), heightDimension: .absolute(cardHeight))
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: size, subitems: [NSCollectionLayoutItem(layoutSize: size)])
        let section = NSCollectionLayoutSection(group: group)
        section.orthogonalScrollingBehavior = .continuous
        section.interGroupSpacing = spacing
        section.contentInsets = .init(top: 2, leading: inset, bottom: 14, trailing: inset)
        let header = NSCollectionLayoutBoundarySupplementaryItem(
            layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .estimated(44)),
            elementKind: headerKind, alignment: .top)
        section.boundarySupplementaryItems = [header]
        return section
    }
}
