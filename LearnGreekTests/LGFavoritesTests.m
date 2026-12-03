#import <XCTest/XCTest.h>
#import "LGCategory.h"
#import "LGDataStore.h"
#import "LGFavoritesViewController.h"
#import "LGSentence.h"
#import "LGTranslationEntry.h"
#import "LGWord.h"

@interface LGFavoritesViewController (LGTesting)
+ (NSDictionary *)localizedStrings;
@end

/// Favorites is where starred words become sentences: list them, chain them,
/// play / undo / clear, and save the chain into your sentences.
@interface LGFavoritesTests : XCTestCase
@property (nonatomic, strong) UINavigationController *nav;
@property (nonatomic, strong) LGFavoritesViewController *screen;
@property (nonatomic, copy) NSArray<LGWord *> *words;
@end

@implementation LGFavoritesTests

- (void)setUp {
    [super setUp];
    [LGDataStore.sharedStore deleteAllSentences]; // also clears favorites
    self.words = [LGDataStore.sharedStore.categories.firstObject.words subarrayWithRange:NSMakeRange(0, 3)];
}

- (void)tearDown {
    [LGDataStore.sharedStore deleteAllSentences];
    [super tearDown];
}

- (void)openScreen {
    UIViewController *root = [[UIViewController alloc] init];
    self.screen = [[LGFavoritesViewController alloc] init];
    self.nav = [[UINavigationController alloc] initWithRootViewController:root];
    [self.nav pushViewController:self.screen animated:NO];
    self.nav.view.frame = CGRectMake(0, 0, 375, 812);
    [self.nav.view layoutIfNeeded];
}

- (UITableView *)table { return [self.screen valueForKey:@"tableView"]; }
- (NSArray *)chain { return [self.screen valueForKey:@"chain"]; }

- (void)tapRow:(NSInteger)row {
    [self.screen tableView:[self table] didSelectRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0]];
}

- (void)press:(NSString *)selectorName {
    [self.screen performSelector:NSSelectorFromString(selectorName)];
}

- (void)favoriteAllWords {
    for (LGWord *word in self.words) [LGDataStore.sharedStore toggleFavorite:word];
}

- (void)testListsEveryFavoriteInOneScrollingSection {
    [self favoriteAllWords];
    [self openScreen];
    XCTAssertEqual([[self table] numberOfSections], 1);
    XCTAssertEqual([[self table] numberOfRowsInSection:0], 3);
    XCTAssertNil([self table].backgroundView);
}

- (void)testEmptyStateShowsWhenNothingIsStarred {
    [self openScreen];
    XCTAssertEqual([[self table] numberOfSections], 0, @"no section for a group with nothing in it");
    XCTAssertEqualObjects([self table].backgroundView.accessibilityIdentifier, @"favorites.emptyState");
}

- (void)testTappingFavoritesChainsThemInOrder {
    [self favoriteAllWords];
    [self openScreen];
    [self tapRow:1];
    [self tapRow:0];
    NSArray<LGWord *> *favorites = LGDataStore.sharedStore.favoriteWords;
    XCTAssertEqualObjects([self chain], (@[ favorites[1], favorites[0] ]));
    NSString *expected = [NSString stringWithFormat:@"%@ %@", favorites[1].fullPhrase, favorites[0].fullPhrase];
    UILabel *label = [self.screen valueForKey:@"sentenceLabel"];
    XCTAssertEqualObjects(label.text, expected);
}

- (void)testUndoRemovesOnlyTheLastWordAndClearEmptiesTheChain {
    [self favoriteAllWords];
    [self openScreen];
    [self tapRow:0];
    [self tapRow:1];
    [self press:@"undoLastWord"];
    XCTAssertEqual([self chain].count, 1u);
    [self tapRow:2];
    [self press:@"clearChain"];
    XCTAssertEqual([self chain].count, 0u);
    UIButton *save = [self.screen valueForKey:@"saveButton"];
    XCTAssertFalse(save.enabled);
}

- (void)testSaveTurnsTheChainIntoASavedSentenceAndReturnsToTheList {
    [self favoriteAllWords];
    [self openScreen];
    [self tapRow:0];
    [self tapRow:1];
    NSArray<LGWord *> *favorites = LGDataStore.sharedStore.favoriteWords;
    NSString *expected = [NSString stringWithFormat:@"%@ %@", favorites[0].fullPhrase, favorites[1].fullPhrase];

    NSUInteger before = LGDataStore.sharedStore.savedSentencesWithIcons.count;
    [self press:@"saveChain"];

    NSArray<LGSentence *> *saved = LGDataStore.sharedStore.savedSentencesWithIcons;
    XCTAssertEqual(saved.count, before + 1);
    XCTAssertTrue([saved.lastObject.text isEqualToString:expected] ||
                  [saved.firstObject.text isEqualToString:expected]);
    XCTAssertEqual([self chain].count, 0u);
}

- (void)testSavingFromHomeLandsOnTheSentencesScreenWithBackStillGoingHome {
    [self favoriteAllWords];
    [self openScreen];   // root -> Favorites, like home -> Favorites
    [self tapRow:0];
    [self press:@"saveChain"];
    XCTAssertTrue([self.nav.topViewController isKindOfClass:NSClassFromString(@"LGSentenceBuilderViewController")]);
    XCTAssertEqual(self.nav.viewControllers.count, 2u, @"Back from Sentences returns to the screen Favorites was opened from");
}

- (void)testSavingFromSentencesPopsBackToIt {
    [self favoriteAllWords];
    UIViewController *root = [[UIViewController alloc] init];
    UIViewController *sentences = [[NSClassFromString(@"LGSentenceBuilderViewController") alloc] init];
    self.screen = [[LGFavoritesViewController alloc] init];
    self.nav = [[UINavigationController alloc] initWithRootViewController:root];
    [self.nav pushViewController:sentences animated:NO];
    [self.nav pushViewController:self.screen animated:NO];
    self.nav.view.frame = CGRectMake(0, 0, 375, 812);
    [self.nav.view layoutIfNeeded];
    [self tapRow:0];
    [self press:@"saveChain"];
    XCTAssertEqual(self.nav.viewControllers.count, 2u, @"Favorites is popped off; no second Sentences screen is stacked");
    XCTAssertEqual(self.nav.topViewController, sentences, @"we are back on the original Sentences screen");
}

- (void)testSavingAnEmptyChainDoesNothing {
    [self favoriteAllWords];
    [self openScreen];
    NSUInteger before = LGDataStore.sharedStore.savedSentencesWithIcons.count;
    [self press:@"saveChain"];
    XCTAssertEqual(LGDataStore.sharedStore.savedSentencesWithIcons.count, before);
}

- (void)testUnstarringAWordRemovesItsRowButKeepsTheSentenceInProgress {
    [self favoriteAllWords];
    [self openScreen];
    [self tapRow:0];
    LGWord *chained = [self chain].firstObject;
    [LGDataStore.sharedStore toggleFavorite:chained];
    XCTAssertEqual([[self table] numberOfRowsInSection:0], 2);
    XCTAssertEqual([self chain].count, 1u);
}

- (LGTranslationEntry *)starPhrase:(NSString *)greek english:(NSString *)english {
    LGTranslationEntry *entry = [LGDataStore.sharedStore addTranslationWithGreek:greek english:english];
    [LGDataStore.sharedStore toggleFavoriteTranslation:entry];
    return entry;
}

- (void)testStarredPhrasesAppearInFavorites {
    [self starPhrase:@"καλημέρα" english:@"good morning"];
    [self openScreen];
    XCTAssertEqual([[self table] numberOfSections], 1);
    XCTAssertEqual([[self table] numberOfRowsInSection:0], 1);
    XCTAssertNil([self table].backgroundView, @"a phrase alone is enough to hide the empty state");
}

- (void)testPhrasesThatAreNotStarredStayOutOfFavorites {
    [LGDataStore.sharedStore addTranslationWithGreek:@"ναι" english:@"yes"];
    [self openScreen];
    XCTAssertEqual([[self table] numberOfSections], 0);
    XCTAssertNotNil([self table].backgroundView);
}

- (void)testPhrasesAndWordsGetTheirOwnHeadedSections {
    [self favoriteAllWords];
    [self starPhrase:@"καλημέρα" english:@"good morning"];
    [self openScreen];
    XCTAssertEqual([[self table] numberOfSections], 2);
    XCTAssertEqualObjects([self.screen tableView:[self table] titleForHeaderInSection:0], @"Phrases");
    XCTAssertEqualObjects([self.screen tableView:[self table] titleForHeaderInSection:1], @"Words");
    XCTAssertEqual([[self table] numberOfRowsInSection:0], 1);
    XCTAssertEqual([[self table] numberOfRowsInSection:1], 3);
}

- (void)testAChainCanMixAPhraseAndAWordAndSavesBothToASentence {
    [self favoriteAllWords];
    LGTranslationEntry *phrase = [self starPhrase:@"καλημέρα" english:@"good morning"];
    [self openScreen];
    [self.screen tableView:[self table] didSelectRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]]; // the phrase
    [self.screen tableView:[self table] didSelectRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:1]]; // a word
    XCTAssertEqual([self chain].count, 2u);

    LGWord *firstWord = LGDataStore.sharedStore.favoriteWords.firstObject;
    NSString *expected = [NSString stringWithFormat:@"%@ %@", phrase.greek, firstWord.fullPhrase];
    UILabel *label = [self.screen valueForKey:@"sentenceLabel"];
    XCTAssertEqualObjects(label.text, expected);

    [self press:@"saveChain"];
    LGSentence *saved = LGDataStore.sharedStore.savedSentencesWithIcons.lastObject;
    XCTAssertEqualObjects(saved.text, expected);
    XCTAssertTrue([saved.translation hasPrefix:@"good morning"], @"the phrase's English is kept");
}

- (void)testUnstarringAPhraseRemovesItsRowButKeepsTheChain {
    LGTranslationEntry *phrase = [self starPhrase:@"καλημέρα" english:@"good morning"];
    [self openScreen];
    [self.screen tableView:[self table] didSelectRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
    [LGDataStore.sharedStore toggleFavoriteTranslation:phrase];
    XCTAssertEqual([[self table] numberOfSections], 0);
    XCTAssertEqual([self chain].count, 1u);
}

- (void)testStarringFromTheTranslatorWhileFavoritesIsOpenShowsUpLive {
    [self openScreen];
    XCTAssertEqual([[self table] numberOfSections], 0);
    [self starPhrase:@"ευχαριστώ" english:@"thank you"];
    XCTAssertEqual([[self table] numberOfSections], 1);
}

- (void)testEveryLanguageHasEmptyAndHintCopy {
    NSDictionary *strings = [LGFavoritesViewController localizedStrings];
    for (NSString *key in @[ @"empty", @"hint" ]) {
        for (NSString *code in @[ @"en", @"es", @"it", @"fr", @"yue" ]) {
            NSString *copy = strings[key][code];
            XCTAssertGreaterThan(copy.length, 0u, @"%@ missing %@", key, code);
        }
    }
}

@end
