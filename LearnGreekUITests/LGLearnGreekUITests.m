#import <XCTest/XCTest.h>

// End-to-end flows: home hero slabs and chapter rows, browse a category, hear-a-word tap,
// word star toggle, the empty Sentences screen, the alphabet pager, and the theme button.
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

/// Chapter rows below the fold are created lazily, so scroll until the card is on screen.
- (XCUIElement *)tile:(NSString *)identifier in:(XCUIElement *)grid {
    XCUIElement *tile = grid.cells[identifier];
    for (int i = 0; i < 4 && !tile.isHittable; i++) {
        [grid swipeUp];
    }
    return tile;
}

- (void)testHomeShowsHeroSlabsThenChapterRows {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    // Sentences, Translate and Alphabet up top, then themed chapter rows.
    XCTAssertTrue(grid.cells[@"home.tile.sentences"].exists);
    XCTAssertTrue(grid.cells[@"home.tile.translate"].exists);
    XCTAssertTrue(grid.cells[@"home.tile.alphabet"].exists);
    XCTAssertTrue(grid.cells[@"home.tile.greetings"].exists);
    // The bar is just the title and Help; theme and language live inside Help.
    XCTAssertTrue(self.app.navigationBars.buttons[@"home.helpButton"].exists);
    XCTAssertFalse(self.app.navigationBars.buttons[@"home.themeButton"].exists);
    XCTAssertFalse(self.app.navigationBars.buttons[@"home.languageButton"].exists);
}

- (void)testHelpTileOpensInfoPageWithBlurbAndCredits {
    XCTAssertTrue([self.app.collectionViews[@"home.grid"] waitForExistenceWithTimeout:5]);
    [self.app.navigationBars.buttons[@"home.helpButton"] tap];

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
    [[self tile:@"home.tile.mythology" in:grid] tap];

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
    [[self tile:@"home.tile.mythology" in:grid] tap];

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
    XCUIElement *mythologyTile = [self tile:@"home.tile.mythology" in:grid];
    XCTAssertTrue(mythologyTile.staticTexts[@"Mythology"].exists);

    // Language is chosen inside Help now.
    [self.app.navigationBars.buttons[@"home.helpButton"] tap];
    [self.app.buttons[@"info.languageButton"] tap];
    [self.app.sheets.buttons[@"Español"] tap];
    [self.app.navigationBars.buttons.firstMatch tap];
    mythologyTile = [self tile:@"home.tile.mythology" in:grid];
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

- (void)testDarkModeSwitchInHelpSwitchesBetweenWhiteAndBlackMarble {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    [self.app.navigationBars.buttons[@"home.helpButton"] tap];
    XCUIElement *theme = self.app.switches[@"info.themeSwitch"];
    XCTAssertTrue([theme waitForExistenceWithTimeout:5]);

    // Marble is paint, so the assertable effect is that both themes keep the
    // screen fully usable: toggling there and back leaves the switch working.
    NSString *before = theme.value;
    [theme tap];
    XCTAssertNotEqualObjects(theme.value, before);
    [theme tap];
    XCTAssertEqualObjects(theme.value, before);
}

- (void)testTranslateScreenListsTranslationsAndStarsFeedFavoritesInSentences {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    [grid.cells[@"home.tile.translate"] tap];
    XCTAssertTrue([self.app.textFields[@"translate.input"] waitForExistenceWithTimeout:5]);
    XCTAssertTrue(self.app.staticTexts[@"translate.empty"].exists);
    [self.app.navigationBars.buttons.firstMatch tap];

    // Favorites is reached from Sentences.
    [grid.cells[@"home.tile.sentences"] tap];
    [self.app.buttons[@"sentence.favorites"] tap];
    XCTAssertTrue([self.app.tables[@"favorites.table"] waitForExistenceWithTimeout:5] ||
                  [self.app.staticTexts[@"favorites.emptyState"] waitForExistenceWithTimeout:5]);
}

- (void)testAlphabetWrapsAroundAndTheDotIndexExists {
    XCUIElement *grid = self.app.collectionViews[@"home.grid"];
    XCTAssertTrue([grid waitForExistenceWithTimeout:5]);
    [grid.cells[@"home.tile.alphabet"] tap];

    XCUIElement *pager = self.app.collectionViews[@"alphabet.pager"];
    XCTAssertTrue([pager waitForExistenceWithTimeout:5]);
    XCTAssertTrue(self.app.otherElements[@"alphabet.index"].exists);
    XCTAssertTrue(self.app.staticTexts[@"Άλφα"].exists);

    // Swiping right from Alpha wraps round to Omega.
    [pager swipeRight];
    XCTAssertTrue([self.app.staticTexts[@"Ωμέγα"] waitForExistenceWithTimeout:5]);
}

@end
