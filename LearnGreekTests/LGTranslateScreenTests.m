#import <XCTest/XCTest.h>
#import "LGDataStore.h"
#import "LGPhraseCell.h"
#import "LGTranslateViewController.h"
#import "LGTranslationEntry.h"
#import "LGTranslationService.h"

/// The Translate screen: type, translate, and the result drops into a list
/// where it can be starred or deleted.
@interface LGTranslateScreenTests : XCTestCase
@property (nonatomic, strong) UINavigationController *nav;
@property (nonatomic, strong) LGTranslateViewController *screen;
@end

@implementation LGTranslateScreenTests

- (void)setUp {
    [super setUp];
    [LGDataStore.sharedStore deleteAllSentences];   // also clears translations
    self.screen = [[LGTranslateViewController alloc] init];
    UIViewController *root = [[UIViewController alloc] init];
    self.nav = [[UINavigationController alloc] initWithRootViewController:root];
    [self.nav pushViewController:self.screen animated:NO];
    self.nav.view.frame = CGRectMake(0, 0, 375, 812);
    [self.nav.view layoutIfNeeded];
}

- (void)tearDown {
    [LGDataStore.sharedStore deleteAllSentences];
    [super tearDown];
}

- (UITableView *)table { return [self.screen valueForKey:@"tableView"]; }
- (UITextField *)field { return [self.screen valueForKey:@"inputField"]; }

/// A real on-screen cell (the delegate looks cells up by index path, which only works for visible ones).
- (LGPhraseCell *)cellAtRow:(NSInteger)row {
    [self.nav.view layoutIfNeeded];
    [[self table] layoutIfNeeded];
    return (LGPhraseCell *)[[self table] cellForRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0]];
}

- (void)testScreenIsCalledMetafrasiAndHasAnInputAndAList {
    XCTAssertEqualObjects(self.screen.title, @"Μετάφραση");
    XCTAssertEqualObjects([self field].accessibilityIdentifier, @"translate.input");
    XCTAssertEqualObjects([self table].accessibilityIdentifier, @"translate.table");
}

- (void)testEmptyListShowsAGuideThatDisappearsOnceThereIsATranslation {
    XCTAssertEqualObjects([self table].backgroundView.subviews.firstObject.accessibilityIdentifier, @"translate.empty");
    [LGDataStore.sharedStore addTranslationWithGreek:@"καλημέρα" english:@"good morning"];
    XCTAssertNil([self table].backgroundView);
    XCTAssertEqual([[self table] numberOfRowsInSection:0], 1);
}

- (void)testNewestTranslationIsAtTheTopOfTheList {
    [LGDataStore.sharedStore addTranslationWithGreek:@"καλημέρα" english:@"good morning"];
    [LGDataStore.sharedStore addTranslationWithGreek:@"ευχαριστώ" english:@"thank you"];
    XCTAssertEqual([[self table] numberOfRowsInSection:0], 2);
    UILabel *greek = [[self cellAtRow:0] valueForKey:@"greekLabel"];
    XCTAssertEqualObjects(greek.text, @"ευχαριστώ");
}

- (void)testEachRowShowsTheGreekAndTheEnglishItCameFrom {
    [LGDataStore.sharedStore addTranslationWithGreek:@"αγάπη" english:@"love"];
    LGPhraseCell *cell = [self cellAtRow:0];
    XCTAssertEqualObjects(((UILabel *)[cell valueForKey:@"greekLabel"]).text, @"αγάπη");
    XCTAssertEqualObjects(((UILabel *)[cell valueForKey:@"englishLabel"]).text, @"love");
    XCTAssertFalse(((UIButton *)[cell valueForKey:@"playButton"]).hidden, @"the list has a play button");
}

- (void)testTappingTheStarFavoritesItAndTappingAgainUnfavorites {
    LGTranslationEntry *entry = [LGDataStore.sharedStore addTranslationWithGreek:@"αγάπη" english:@"love"];
    UIButton *star = [[self cellAtRow:0] valueForKey:@"starButton"];
    [star sendActionsForControlEvents:UIControlEventTouchUpInside];
    XCTAssertTrue(entry.favorite);
    XCTAssertEqualObjects(LGDataStore.sharedStore.favoriteTranslations, @[ entry ]);

    star = [[self cellAtRow:0] valueForKey:@"starButton"];
    XCTAssertEqualObjects(star.accessibilityValue, @"favorited");
    [star sendActionsForControlEvents:UIControlEventTouchUpInside];
    XCTAssertFalse(entry.favorite);
}

- (void)testSwipeToDeleteRemovesTheTranslation {
    [LGDataStore.sharedStore addTranslationWithGreek:@"αγάπη" english:@"love"];
    UISwipeActionsConfiguration *config = [self.screen tableView:[self table]
        trailingSwipeActionsConfigurationForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
    UIContextualAction *delete = config.actions.firstObject;
    XCTAssertEqual(delete.style, UIContextualActionStyleDestructive);
    delete.handler(delete, [[UIView alloc] init], ^(BOOL done) {});
    XCTAssertEqual(LGDataStore.sharedStore.translations.count, 0u);
    XCTAssertEqual([[self table] numberOfRowsInSection:0], 0);
}

- (void)testTranslatingNothingDoesNothing {
    [self field].text = @"   ";
    [self.screen performSelector:NSSelectorFromString(@"runTranslation")];
    XCTAssertEqual(LGDataStore.sharedStore.translations.count, 0u);
    UIActivityIndicatorView *spinner = [self.screen valueForKey:@"spinner"];
    XCTAssertFalse(spinner.isAnimating);
}

- (void)testListBackgroundIsClearSoTheMarbleShowsThrough {
    XCTAssertEqualObjects([self table].backgroundColor, [UIColor clearColor]);
}

- (NSString *)pick:(NSString *)query headline:(NSString *)headline matches:(NSArray *)matches {
    return [LGTranslationService bestGreekTranslationFromResponse:@{
        @"responseData" : @{ @"translatedText" : headline }, @"matches" : matches } query:query];
}

- (void)testMachineTranslationBeatsTheBadCrowdSourcedHeadline {
    NSArray *matches = @[
        @{ @"created-by" : @"MateCat", @"segment" : @"Hello my love", @"translation" : @"Καλά Χριστούγεννα!" },
        @{ @"created-by" : @"MT!", @"segment" : @"hello my love", @"translation" : @"Γεια σου, αγάπη μου" },
    ];
    XCTAssertEqualObjects(([self pick:@"hello my love" headline:@"Καλά Χριστούγεννα!" matches:matches]),
                          @"Γεια σου, αγάπη μου");
}

- (void)testLatinLetterAnswersAreRejected {
    NSArray *matches = @[
        @{ @"created-by" : @"Public Web", @"segment" : @"i love you", @"translation" : @"s'apago" },
        @{ @"created-by" : @"Public_Corpora", @"segment" : @"i love you.", @"translation" : @"Σ' αγαπώ." },
    ];
    XCTAssertEqualObjects(([self pick:@"i love you" headline:@"s'apago" matches:matches]), @"Σ' αγαπώ.");
    XCTAssertNil(([self pick:@"i love you" headline:@"s'apago" matches:@[]]));
}

- (void)testBackButtonIsNotReplaced {
    XCTAssertNil(self.screen.navigationItem.leftBarButtonItem);
    XCTAssertFalse(self.screen.navigationItem.hidesBackButton);
}

@end
