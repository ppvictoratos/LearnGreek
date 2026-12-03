#import <XCTest/XCTest.h>
#import "LGDataStore.h"
#import "LGSentence.h"
#import "LGSentenceBuilderViewController.h"

@interface LGSentenceBuilderViewController (LGTesting)
+ (NSString *)string:(NSString *)key;
+ (NSDictionary *)localizedStrings;
@end

/// The Sentences screen is a full-height saved list with a visible Translate
/// bar; favorites and the word chain no longer live here.
@interface LGSentencesScreenTests : XCTestCase
@property (nonatomic, strong) UINavigationController *nav;
@property (nonatomic, strong) LGSentenceBuilderViewController *screen;
@end

@implementation LGSentencesScreenTests

- (void)setUp {
    [super setUp];
    [LGDataStore.sharedStore deleteAllSentences];
    self.screen = [[LGSentenceBuilderViewController alloc] init];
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

- (UITableView *)table {
    return [self.screen valueForKey:@"tableView"];
}

- (UIButton *)translateButton {
    return [self.screen valueForKey:@"translateButton"];
}

- (UIButton *)favoritesButton {
    return [self.screen valueForKey:@"favoritesButton"];
}

/// Button frame in the screen's coordinate space (the buttons sit inside a stack).
- (CGRect)frameInScreen:(UIView *)view {
    return [view.superview convertRect:view.frame toView:self.screen.view];
}

- (void)testTranslateDoesNotReplaceTheBackButton {
    XCTAssertNil(self.screen.navigationItem.leftBarButtonItem);
    XCTAssertFalse(self.screen.navigationItem.hidesBackButton);
}

- (void)testTranslateIsAVisibleLabeledBarBelowTheList {
    UIButton *button = [self translateButton];
    XCTAssertNotNil(button);
    XCTAssertEqualObjects(button.accessibilityIdentifier, @"sentence.translate");
    XCTAssertGreaterThan([button titleForState:UIControlStateNormal].length, 0u);
    XCTAssertTrue([button isDescendantOfView:self.screen.view]);
    XCTAssertGreaterThanOrEqual([self frameInScreen:button].origin.y,
                                ([self table].frame.origin.y + [self table].frame.size.height) - 1);
}

- (void)testFavoritesIsAVisibleLabeledButtonNextToTranslate {
    UIButton *favorites = [self favoritesButton];
    XCTAssertNotNil(favorites);
    XCTAssertEqualObjects(favorites.accessibilityIdentifier, @"sentence.favorites");
    XCTAssertEqualObjects([favorites titleForState:UIControlStateNormal], @"Favorites");
    CGRect fav = [self frameInScreen:favorites];
    CGRect tr = [self frameInScreen:[self translateButton]];
    XCTAssertLessThan(fav.origin.x, tr.origin.x);
    XCTAssertEqualWithAccuracy(fav.origin.y, tr.origin.y, 1.0);
}

- (void)testFavoritesButtonOpensTheFavoritesScreen {
    [[self favoritesButton] sendActionsForControlEvents:UIControlEventTouchUpInside];
    XCTAssertTrue([self.nav.topViewController isKindOfClass:NSClassFromString(@"LGFavoritesViewController")]);
}

- (void)testListIsASingleSectionOfSavedSentences {
    XCTAssertEqual([[self table] numberOfSections], 1);
    XCTAssertEqual([[self table] numberOfRowsInSection:0], 0);

    [LGDataStore.sharedStore addSentence:[[LGSentence alloc] initWithText:@"Καλημέρα"
                                                           iconSymbolName:@"ellipsis.bubble"]];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGSentencesDidChangeNotification object:nil];
    XCTAssertEqual([[self table] numberOfRowsInSection:0], 1);
}

- (void)testEmptyStateShowsWhenThereAreNoSentencesAndHidesWhenThereAre {
    XCTAssertNotNil([self table].backgroundView);
    XCTAssertEqualObjects([self table].backgroundView.accessibilityIdentifier, @"sentence.emptyState");

    [LGDataStore.sharedStore addSentence:[[LGSentence alloc] initWithText:@"Καλημέρα"
                                                           iconSymbolName:@"ellipsis.bubble"]];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGSentencesDidChangeNotification object:nil];
    XCTAssertNil([self table].backgroundView);
}

- (void)testListFillsTheScreenToTheBottomForEndlessScroll {
    [self.nav.view layoutIfNeeded];
    UITableView *table = [self table];
    UIButton *button = [self translateButton];
    XCTAssertEqualWithAccuracy((table.frame.origin.y + table.frame.size.height),
                               [self frameInScreen:button].origin.y, 12.0);
    XCTAssertGreaterThan(table.frame.size.height, 400);
}

- (void)testEveryLanguageHasShortEmptyStateCopy {
    for (NSString *code in @[ @"en", @"es", @"it", @"fr", @"yue" ]) {
        NSDictionary *strings = [LGSentenceBuilderViewController localizedStrings];
        NSString *copy = strings[@"emptyState"][code];
        XCTAssertGreaterThan(copy.length, 0u, @"missing %@", code);
        XCTAssertLessThanOrEqual(copy.length, 42u, @"%@ too long for an iPhone mini", code);
    }
}

- (void)testSentencesScreenHasNoFavoritesCopyLeft {
    NSDictionary *strings = [LGSentenceBuilderViewController localizedStrings];
    XCTAssertNil(strings[@"favoritesHeader"]);
    XCTAssertNil(strings[@"noFavorites"]);
    XCTAssertNil(strings[@"hint"]);
}

@end
