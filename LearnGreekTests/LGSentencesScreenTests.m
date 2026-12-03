#import <XCTest/XCTest.h>
#import "LGDataStore.h"
#import "LGSentence.h"
#import "LGSentenceBuilderViewController.h"

@interface LGSentenceBuilderViewController (LGTesting)
+ (NSString *)string:(NSString *)key;
+ (NSDictionary *)localizedStrings;
@end

/// The Sentences screen is a full-height saved list with one Favorites button
/// below it. Translating lives on its own screen; favorites and the word chain
/// are reached from here.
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

- (UIButton *)favoritesButton {
    return [self.screen valueForKey:@"favoritesButton"];
}

/// Button frame in the screen's coordinate space (the button sits inside a stack).
- (CGRect)frameInScreen:(UIView *)view {
    return [view.superview convertRect:view.frame toView:self.screen.view];
}

- (UIView *)descendantWithIdentifier:(NSString *)identifier in:(UIView *)view {
    if ([view.accessibilityIdentifier isEqualToString:identifier]) return view;
    for (UIView *sub in view.subviews) {
        UIView *found = [self descendantWithIdentifier:identifier in:sub];
        if (found) return found;
    }
    return nil;
}

- (void)testTheBackButtonIsNotReplaced {
    XCTAssertNil(self.screen.navigationItem.leftBarButtonItem);
    XCTAssertFalse(self.screen.navigationItem.hidesBackButton);
}

- (void)testFavoritesIsAVisibleLabeledButtonBelowTheList {
    UIButton *button = [self favoritesButton];
    XCTAssertEqualObjects(button.accessibilityIdentifier, @"sentence.favorites");
    XCTAssertEqualObjects([button titleForState:UIControlStateNormal], @"Favorites");
    XCTAssertTrue([button isDescendantOfView:self.screen.view]);
    XCTAssertGreaterThanOrEqual([self frameInScreen:button].origin.y,
                                ([self table].frame.origin.y + [self table].frame.size.height) - 1);
}

- (void)testFavoritesIsTheOnlyButtonBelowTheListAndSpansTheWidth {
    CGRect frame = [self frameInScreen:[self favoritesButton]];
    XCTAssertGreaterThan(frame.size.width, 300, @"a single full-width button, not half a bar");
    XCTAssertNil([self descendantWithIdentifier:@"sentence.translate" in:self.screen.view],
                 @"Translate has its own screen now");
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

- (void)testListFillsTheScreenDownToTheFavoritesButton {
    [self.nav.view layoutIfNeeded];
    UITableView *table = [self table];
    XCTAssertEqualWithAccuracy((table.frame.origin.y + table.frame.size.height),
                               [self frameInScreen:[self favoritesButton]].origin.y, 12.0);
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

- (void)testFlushWarningNamesEverythingItDeletesInEveryLanguage {
    NSDictionary *strings = [LGSentenceBuilderViewController localizedStrings];
    for (NSString *code in @[ @"en", @"es", @"it", @"fr" ]) {
        XCTAssertGreaterThan([strings[@"flushMessage"][code] length], 0u);
    }
    XCTAssertTrue([strings[@"flushMessage"][@"en"] containsString:@"translations"]);
}

- (void)testSentencesScreenHasNoOldChainOrFavoritesCopyLeft {
    NSDictionary *strings = [LGSentenceBuilderViewController localizedStrings];
    XCTAssertNil(strings[@"favoritesHeader"]);
    XCTAssertNil(strings[@"noFavorites"]);
    XCTAssertNil(strings[@"hint"]);
}

@end
