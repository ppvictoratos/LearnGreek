#import <XCTest/XCTest.h>

// End-to-end flows: browse a category, hear-a-word tap, word star toggle,
// the empty Sentences screen, and the theme toggle.
@interface LGLearnGreekUITests : XCTestCase
@property (nonatomic, strong) XCUIApplication *app;
@end

@implementation LGLearnGreekUITests

- (void)setUp {
    [super setUp];
    self.continueAfterFailure = NO;
    self.app = [[XCUIApplication alloc] init];
    self.app.launchArguments = @[ @"--uitest-reset" ];
    [self.app launch];
}

- (void)testHomeShowsTwentyTiles {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    // Sentences, theme, help, then the 17 word categories.
    XCTAssertEqual(grid.cells.count, 20u);
    XCTAssertTrue(grid.cells[@"home.tile.theme"].exists);
    XCTAssertTrue(grid.cells[@"home.tile.mythology"].exists);
    XCTAssertTrue(grid.cells[@"home.tile.astrology"].exists);
    XCTAssertTrue(grid.cells[@"home.tile.help"].exists);
    XCTAssertTrue(grid.cells[@"home.tile.sentences"].exists);
}

- (void)testHelpTileOpensInfoPageWithBlurbAndCredits {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    [grid.cells[@"home.tile.help"] tap];

    XCTAssertTrue([self.app.staticTexts[@"info.blurb"] waitForExistenceWithTimeout:5]);
    XCTAssertTrue(self.app.staticTexts[@"credits.name"].exists);
    XCTAssertTrue(self.app.staticTexts[@"credits.quote"].exists);
    XCTAssertTrue(self.app.staticTexts[@"credits.quoteTranslation"].exists);
}

- (void)testSentencesScreenShowsEmptyStateWhenNoSentences {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    [grid.cells[@"home.tile.sentences"] tap];

    XCUIElement *table = self.app.tables[@"sentence.table"];
    XCTAssertTrue([table waitForExistenceWithTimeout:5]);
    XCTAssertTrue(self.app.staticTexts[@"sentence.emptyState"].waitForExistenceWithTimeout:5);
}

- (void)testWordStarTogglesFavorite {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    [grid.cells[@"home.tile.mythology"] tap];

    XCUIElement *table = self.app.tables[@"wordList.table"];
    XCTAssertTrue([table waitForExistenceWithTimeout:5]);
    XCUIElement *zeus = table.cells[@"word.Ο Δίας"];
    XCUIElement *star = zeus.buttons[@"word.favoriteButton"];
    XCTAssertEqualObjects(star.value, @"not favorited");
    [star tap];
    XCTAssertEqualObjects(star.value, @"favorited");
}

- (void)testCategoryOpensWordListAndSpeaksOnTap {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    [grid.cells[@"home.tile.mythology"] tap];

    XCUIElement *table = self.app.tables[@"wordList.table"];
    XCTAssertTrue([table waitForExistenceWithTimeout:5]);
    XCUIElement *zeus = table.cells[@"word.Ο Δίας"];
    XCTAssertTrue(zeus.exists);
    // Tapping a row triggers speech; the assertable effect is that nothing
    // navigates away and the row stays present.
    [zeus tap];
    XCTAssertTrue(table.exists);
    XCTAssertTrue(zeus.exists);
}

- (void)testLanguageSwitchUpdatesTileSubtitles {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    XCUIElement *mythologyTile = grid.cells[@"home.tile.mythology"];
    XCTAssertTrue(mythologyTile.staticTexts[@"Mythology"].exists);

    [self.app.navigationBars.buttons[@"home.languageButton"] tap];
    [self.app.sheets.buttons[@"Español"] tap];
    XCTAssertTrue([mythologyTile.staticTexts[@"Mitología"] waitForExistenceWithTimeout:5]);

    // Word translations follow the base language too.
    [mythologyTile tap];
    XCUIElement *table = self.app.tables[@"wordList.table"];
    XCTAssertTrue([table waitForExistenceWithTimeout:5]);
    XCUIElement *god = table.cells[@"word.Ο θεός"];
    NSPredicate *containsDios = [NSPredicate predicateWithFormat:@"label CONTAINS 'Dios'"];
    NSUInteger matches = [god.staticTexts matchingPredicate:containsDios].count;
    XCTAssertGreaterThan(matches, 0u);
}

- (void)testThemeToggleFlipsTileLabel {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);

    // The tile names the mode you are currently in, not the one you'd switch to.
    XCUIElement *themeTile = grid.cells[@"home.tile.theme"];
    XCTAssertTrue(themeTile.staticTexts[@"Light mode"].exists);

    [themeTile tap];
    XCTAssertTrue([themeTile.staticTexts[@"Dark mode"] waitForExistenceWithTimeout:5]);

    [themeTile tap];
    XCTAssertTrue([themeTile.staticTexts[@"Light mode"] waitForExistenceWithTimeout:5]);
}

@end
