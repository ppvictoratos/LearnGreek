import XCTest
@testable import LearnGreek

/// The home screen's grouping is a pure function of the category ids.
final class LGHomeModelTests: XCTestCase {

    /// The real category ids, straight from the bundled word data.
    private var realIDs: [String] {
        let url = Bundle.main.url(forResource: "words", withExtension: "json")!
        let json = try! JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        return (json["categories"] as! [[String: Any]]).map { $0["id"] as! String }
    }

    func testEveryRealCategoryAppearsExactlyOnce() {
        let ids = realIDs
        let placed = HomePlan.plan(categoryIDs: ids).flatMap(\.ids)
        XCTAssertEqual(placed.sorted(), ids.sorted())
        XCTAssertEqual(Set(placed).count, placed.count, "no category in two chapters")
    }

    func testRealDataNeedsNoCatchAllChapter() {
        XCTAssertFalse(HomePlan.plan(categoryIDs: realIDs).contains { $0.chapter.id == "more" })
    }

    func testChaptersKeepTheirOrderAndFiveRowsReplaceSeventeenButtons() {
        let plan = HomePlan.plan(categoryIDs: realIDs)
        XCTAssertEqual(plan.map(\.chapter.id), ["everyday", "travel", "nature", "culture", "language"])
        XCTAssertEqual(plan.map(\.ids.count).reduce(0, +), 17)
        XCTAssertTrue(plan.allSatisfy { (1...5).contains($0.ids.count) }, "short rows, not walls of buttons")
    }

    func testUnknownCategoriesLandInMoreAndMissingOnesAreDropped() {
        let plan = HomePlan.plan(categoryIDs: ["greetings", "brandnew", "mythology"])
        XCTAssertEqual(plan.map(\.chapter.id), ["everyday", "culture", "more"])
        XCTAssertEqual(plan.last?.ids, ["brandnew"])
        XCTAssertEqual(plan.first?.ids, ["greetings"], "ids that are not available are dropped")
    }

    func testNoChapterIsEmptyAndEmptyInputGivesNoChapters() {
        XCTAssertTrue(HomePlan.plan(categoryIDs: []).isEmpty)
        XCTAssertTrue(HomePlan.plan(categoryIDs: realIDs).allSatisfy { !$0.ids.isEmpty })
    }

    func testSectionsStartWithTheThreeHeroSlabs() {
        let sections = HomeModel.sections(forCategoryIDs: realIDs, symbolForCategoryID: { _ in "circle" },
                                          titleGreekForCategoryID: { $0 })
        XCTAssertEqual(sections.count, 6)
        XCTAssertTrue(sections[0].isHero)
        XCTAssertEqual(sections[0].items.map(\.kind), [.sentences, .translate, .alphabet])
        XCTAssertTrue(sections.dropFirst().allSatisfy { !$0.isHero && $0.titleGreek != nil })
        XCTAssertTrue(sections.dropFirst().flatMap(\.items).allSatisfy { $0.kind == .category && $0.categoryID != nil })
    }

    func testHeroSubtitlesAreLocalisedWithEnglishFallback() {
        let sentences = HomeItem.heroes[0]
        XCTAssertEqual(sentences.subtitle(forLanguage: "es"), "Frases")
        XCTAssertEqual(sentences.subtitle(forLanguage: "xx"), "Sentences")
        XCTAssertEqual(HomeItem.heroes[2].titleGreek, "Αλφάβητο")
    }

    func testEveryChapterHasATitleInEveryLanguage() {
        for chapter in HomePlan.chapters + [HomePlan.catchAll] {
            for code in ["en", "es", "it", "fr", "yue"] {
                XCTAssertFalse((chapter.subtitles[code] ?? "").isEmpty, "\(chapter.id) missing \(code)")
            }
        }
    }

    func testLayoutIsCompositionalSoRowsCanScrollSideways() {
        XCTAssertTrue(HomeLayout.make() is UICollectionViewCompositionalLayout)
    }
}
