#import <XCTest/XCTest.h>
#import "LGCategory.h"
#import "LGDataStore.h"
#import "LGHomeViewController.h"

static NSString *const LGTestTitle = @"Ελληνικά";

/// Home is three hero slabs, then five themed chapter rows of categories.
@interface LGHomeScreenTests : XCTestCase
@property (nonatomic, strong) LGHomeViewController *home;
@property (nonatomic, strong) UINavigationController *nav;
@end

@implementation LGHomeScreenTests

- (void)setUp {
    [super setUp];
    self.home = [[LGHomeViewController alloc] init];
    self.nav = [[UINavigationController alloc] initWithRootViewController:self.home];
    self.nav.view.frame = CGRectMake(0, 0, 375, 812);
    [self.home loadViewIfNeeded];
    [self.nav.view layoutIfNeeded];
}

- (UICollectionView *)grid {
    return [self.home valueForKey:@"collectionView"];
}

/// The Swift LGHomeSection objects, read through the runtime (the test target cannot see the Swift header).
- (NSArray *)sections {
    return [self.home valueForKey:@"sections"];
}

- (UICollectionViewCell *)cellAtSection:(NSInteger)section item:(NSInteger)item {
    NSIndexPath *path = [NSIndexPath indexPathForItem:item inSection:section];
    return [self.home performSelector:@selector(collectionView:cellForItemAtIndexPath:)
                           withObject:[self grid]
                           withObject:path];
}

- (NSString *)spokenName:(NSIndexPath *)path {
    SEL sel = NSSelectorFromString(@"spokenNameForItemAtIndexPath:");
    XCTAssertTrue([self.home respondsToSelector:sel]);
    return [self.home performSelector:sel withObject:path];
}

#pragma mark - Structure

- (void)testHomeIsHeroSlabsThenFiveChapters {
    XCTAssertEqual([[self grid] numberOfSections], 6);
    XCTAssertEqual([[self grid] numberOfItemsInSection:0], 3);
    XCTAssertTrue([[self.sections.firstObject valueForKey:@"isHero"] boolValue]);
}

- (void)testEverySeventeenCategoriesIsInExactlyOneChapter {
    NSInteger total = 0;
    for (NSInteger s = 1; s < [[self grid] numberOfSections]; s++) {
        NSInteger n = [[self grid] numberOfItemsInSection:s];
        XCTAssertGreaterThan(n, 0);
        XCTAssertLessThanOrEqual(n, 5, @"short rows, not a wall of buttons");
        total += n;
    }
    XCTAssertEqual(total, (NSInteger)LGDataStore.sharedStore.categories.count);
}

- (void)testHeroSlabsAreSentencesTranslateAlphabetInThatOrder {
    NSArray<NSString *> *ids = @[ @"home.tile.sentences", @"home.tile.translate", @"home.tile.alphabet" ];
    for (NSInteger i = 0; i < 3; i++) {
        XCTAssertEqualObjects([self cellAtSection:0 item:i].accessibilityIdentifier, ids[(NSUInteger)i]);
    }
}

- (void)testEveryCategoryHasAnIdentifiedCard {
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (NSInteger s = 1; s < [[self grid] numberOfSections]; s++) {
        for (NSInteger i = 0; i < [[self grid] numberOfItemsInSection:s]; i++) {
            [seen addObject:[self cellAtSection:s item:i].accessibilityIdentifier];
        }
    }
    NSMutableSet<NSString *> *expected = [NSMutableSet set];
    for (LGCategory *c in LGDataStore.sharedStore.categories) {
        [expected addObject:[NSString stringWithFormat:@"home.tile.%@", c.categoryID]];
    }
    XCTAssertEqualObjects(seen, expected);
}

- (void)testHomeBarIsJustTheTitleAndTheHelpButton {
    XCTAssertNil(self.home.navigationItem.leftBarButtonItem);
    XCTAssertEqual(self.home.navigationItem.rightBarButtonItems.count, 1u, @"theme and language moved into Help");
    XCTAssertEqualObjects(self.home.navigationItem.rightBarButtonItem.accessibilityIdentifier, @"home.helpButton");
}

- (void)testChapterHeadersCarryTheGreekChapterNames {
    NSArray<NSString *> *titles = [[self.sections subarrayWithRange:NSMakeRange(1, 5)]
        valueForKey:@"titleGreek"];
    XCTAssertEqualObjects(titles, (@[ @"Καθημερινά", @"Ταξίδι", @"Φύση & Χρώματα", @"Πολιτισμός", @"Γλώσσα" ]));
    Class layoutClass = NSClassFromString(@"LGHomeLayout");
    XCTAssertEqualObjects([layoutClass valueForKey:@"headerKind"], @"chapterHeader");
}

- (void)testTitleIsEllinikaAndTapSpeaksIt {
    UILabel *title = (UILabel *)self.home.navigationItem.titleView;
    XCTAssertTrue([title isKindOfClass:[UILabel class]]);
    XCTAssertEqualObjects(title.text, LGTestTitle);
    XCTAssertEqual(title.gestureRecognizers.count, 1u);
}

#pragma mark - Layout

- (void)testGridUsesACompositionalLayoutSoChapterRowsScrollSideways {
    XCTAssertTrue([[self grid].collectionViewLayout isKindOfClass:[UICollectionViewCompositionalLayout class]]);
}

- (void)testGridBackgroundIsClearSoTheMarbleShowsThrough {
    XCTAssertEqualObjects([self grid].backgroundColor, [UIColor clearColor]);
}

#pragma mark - Hold a card to hear its name

- (void)testHoldingAHeroCardSpeaksItsGreekTitle {
    XCTAssertEqualObjects([self spokenName:[NSIndexPath indexPathForItem:0 inSection:0]], @"Προτάσεις");
    XCTAssertEqualObjects([self spokenName:[NSIndexPath indexPathForItem:1 inSection:0]], @"Μετάφραση");
    XCTAssertEqualObjects([self spokenName:[NSIndexPath indexPathForItem:2 inSection:0]], @"Αλφάβητο");
}

- (void)testHoldingACategoryCardSpeaksItsGreekName {
    for (NSInteger s = 1; s < [[self grid] numberOfSections]; s++) {
        for (NSInteger i = 0; i < [[self grid] numberOfItemsInSection:s]; i++) {
            id item = [self.sections[(NSUInteger)s] valueForKey:@"items"][(NSUInteger)i];
            XCTAssertEqualObjects([self spokenName:[NSIndexPath indexPathForItem:i inSection:s]], [item valueForKey:@"titleGreek"]);
        }
    }
    XCTAssertNil([self spokenName:[NSIndexPath indexPathForItem:99 inSection:1]]);
    XCTAssertNil([self spokenName:[NSIndexPath indexPathForItem:0 inSection:99]]);
}

- (BOOL)canSelectFirstCard {
    return [self.home collectionView:[self grid] shouldSelectItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:1]];
}

- (void)testHoldingACardSpeaksButDoesNotAlsoOpenIt {
    UICollectionViewCell *cell = [self cellAtSection:1 item:0];
    XCTAssertTrue([self canSelectFirstCard], @"a plain tap opens the card");

    void (^hold)(void) = [cell valueForKey:@"onHold"];
    void (^release)(void) = [cell valueForKey:@"onHoldEnded"];
    XCTAssertNotNil(hold);
    XCTAssertNotNil(release);

    hold();
    XCTAssertFalse([self canSelectFirstCard], @"no selection while the finger is held down");
    release();
    XCTAssertFalse([self canSelectFirstCard], @"the lift that ends a hold must not become a tap");

    XCTestExpectation *later = [self expectationWithDescription:@"selection works again"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        XCTAssertTrue([self canSelectFirstCard], @"taps work again right after");
        [later fulfill];
    });
    [self waitForExpectations:@[ later ] timeout:3];
}

- (void)testEveryCardCanBeHeldAndHasAHoldHandler {
    UICollectionViewCell *cell = [self cellAtSection:1 item:0];
    XCTAssertTrue([cell isKindOfClass:NSClassFromString(@"LGMarbleCardCell")]);
    XCTAssertNotNil([cell valueForKey:@"onHold"]);
    BOOL found = NO;
    for (UIGestureRecognizer *g in cell.gestureRecognizers) {
        if ([g isKindOfClass:[UILongPressGestureRecognizer class]]) found = YES;
    }
    XCTAssertTrue(found);
}

@end
