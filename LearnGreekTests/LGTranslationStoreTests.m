#import <XCTest/XCTest.h>
#import "LGCategory.h"
#import "LGChainable.h"
#import "LGDataStore.h"
#import "LGTranslationEntry.h"
#import "LGWord.h"

/// The translator's list: newest first, starred ones feed Favorites.
@interface LGTranslationStoreTests : XCTestCase
@property (nonatomic, strong) NSUserDefaults *defaults;
@property (nonatomic, strong) LGDataStore *store;
@end

@implementation LGTranslationStoreTests

- (LGDataStore *)freshStore {
    return [[LGDataStore alloc] initWithBundle:[NSBundle bundleForClass:[LGDataStore class]]
                                  userDefaults:self.defaults];
}

- (void)setUp {
    [super setUp];
    self.defaults = [[NSUserDefaults alloc] initWithSuiteName:@"LGTranslationStoreTests"];
    [self.defaults removePersistentDomainForName:@"LGTranslationStoreTests"];
    self.store = [self freshStore];
}

- (void)tearDown {
    [self.defaults removePersistentDomainForName:@"LGTranslationStoreTests"];
    [super tearDown];
}

- (void)testStartsEmpty {
    XCTAssertEqual(self.store.translations.count, 0u);
    XCTAssertEqual(self.store.favoriteTranslations.count, 0u);
}

- (void)testNewTranslationsGoToTheTopAndAreTrimmed {
    [self.store addTranslationWithGreek:@"καλημέρα" english:@"good morning"];
    LGTranslationEntry *second = [self.store addTranslationWithGreek:@"  ευχαριστώ \n" english:@" thank you "];
    XCTAssertEqual(self.store.translations.count, 2u);
    XCTAssertEqual(self.store.translations.firstObject, second);
    XCTAssertEqualObjects(second.greek, @"ευχαριστώ");
    XCTAssertEqualObjects(second.english, @"thank you");
    XCTAssertFalse(second.favorite);
}

- (void)testBlankInputIsIgnored {
    XCTAssertNil([self.store addTranslationWithGreek:@"   " english:@"hello"]);
    XCTAssertNil([self.store addTranslationWithGreek:@"γειά" english:@""]);
    XCTAssertEqual(self.store.translations.count, 0u);
}

- (void)testTranslatingTheSameThingAgainMovesItToTheTopAndKeepsItsStar {
    LGTranslationEntry *first = [self.store addTranslationWithGreek:@"γειά σου" english:@"Hello"];
    [self.store toggleFavoriteTranslation:first];
    [self.store addTranslationWithGreek:@"ναι" english:@"yes"];
    LGTranslationEntry *again = [self.store addTranslationWithGreek:@"γειά σου" english:@"hello"];

    XCTAssertEqual(again, first, @"the same entry, not a duplicate");
    XCTAssertEqual(self.store.translations.count, 2u);
    XCTAssertEqual(self.store.translations.firstObject, first);
    XCTAssertTrue(first.favorite);
}

- (void)testStarringFlipsAndFeedsFavoritesNewestFirst {
    LGTranslationEntry *a = [self.store addTranslationWithGreek:@"α" english:@"a"];
    LGTranslationEntry *b = [self.store addTranslationWithGreek:@"β" english:@"b"];
    LGTranslationEntry *c = [self.store addTranslationWithGreek:@"γ" english:@"c"];
    [self.store toggleFavoriteTranslation:a];
    [self.store toggleFavoriteTranslation:c];
    XCTAssertEqualObjects(self.store.favoriteTranslations, (@[ c, a ]));
    XCTAssertFalse(b.favorite);

    [self.store toggleFavoriteTranslation:c];
    XCTAssertEqualObjects(self.store.favoriteTranslations, (@[ a ]));
}

- (void)testStarringAnUnknownEntryDoesNothing {
    LGTranslationEntry *stranger = [[LGTranslationEntry alloc] initWithGreek:@"ξένος" english:@"stranger"];
    [self.store toggleFavoriteTranslation:stranger];
    XCTAssertFalse(stranger.favorite);
}

- (void)testStarringPostsBothNotificationsSoFavoritesRefreshes {
    LGTranslationEntry *entry = [self.store addTranslationWithGreek:@"α" english:@"a"];
    XCTestExpectation *translations = [self expectationForNotification:LGTranslationsDidChangeNotification object:nil handler:nil];
    XCTestExpectation *favorites = [self expectationForNotification:LGFavoritesDidChangeNotification object:nil handler:nil];
    [self.store toggleFavoriteTranslation:entry];
    [self waitForExpectations:@[ translations, favorites ] timeout:1];
}

- (void)testAddingPostsOnlyTheTranslationsNotification {
    XCTestExpectation *translations = [self expectationForNotification:LGTranslationsDidChangeNotification object:nil handler:nil];
    id observer = [[NSNotificationCenter defaultCenter] addObserverForName:LGFavoritesDidChangeNotification
                                                                    object:nil queue:nil
                                                                usingBlock:^(NSNotification *n) {
        XCTFail(@"adding a translation does not change favorites");
    }];
    [self.store addTranslationWithGreek:@"α" english:@"a"];
    [self waitForExpectations:@[ translations ] timeout:1];
    [[NSNotificationCenter defaultCenter] removeObserver:observer];
}

- (void)testDeletingRemovesItAndAStarredOneLeavesFavorites {
    LGTranslationEntry *entry = [self.store addTranslationWithGreek:@"α" english:@"a"];
    [self.store toggleFavoriteTranslation:entry];
    [self.store deleteTranslation:entry];
    XCTAssertEqual(self.store.translations.count, 0u);
    XCTAssertEqual(self.store.favoriteTranslations.count, 0u);
}

- (void)testEverythingSurvivesARelaunch {
    LGTranslationEntry *a = [self.store addTranslationWithGreek:@"καλημέρα" english:@"good morning"];
    [self.store addTranslationWithGreek:@"ευχαριστώ" english:@"thank you"];
    [self.store toggleFavoriteTranslation:a];

    LGDataStore *reloaded = [self freshStore];
    XCTAssertEqual(reloaded.translations.count, 2u);
    XCTAssertEqualObjects(reloaded.translations.firstObject.greek, @"ευχαριστώ", @"order is kept");
    XCTAssertEqualObjects(reloaded.favoriteTranslations.firstObject.greek, @"καλημέρα");
    XCTAssertEqualObjects(reloaded.favoriteTranslations.firstObject.entryID, a.entryID);
}

- (void)testFlushingEverythingAlsoClearsTranslationsAndStars {
    LGTranslationEntry *entry = [self.store addTranslationWithGreek:@"α" english:@"a"];
    [self.store toggleFavoriteTranslation:entry];
    [self.store deleteAllSentences];
    XCTAssertEqual(self.store.translations.count, 0u);
    XCTAssertEqual(self.store.favoriteTranslations.count, 0u);
    XCTAssertEqual([self freshStore].translations.count, 0u, @"and it stays flushed");
}

- (void)testEntriesRoundTripThroughTheirDictionaryAndRejectJunk {
    LGTranslationEntry *entry = [[LGTranslationEntry alloc] initWithGreek:@"αγάπη" english:@"love"];
    entry.favorite = YES;
    LGTranslationEntry *copy = [[LGTranslationEntry alloc] initWithDictionary:entry.dictionaryRepresentation];
    XCTAssertEqualObjects(copy.entryID, entry.entryID);
    XCTAssertEqualObjects(copy.greek, @"αγάπη");
    XCTAssertEqualObjects(copy.english, @"love");
    XCTAssertTrue(copy.favorite);
    XCTAssertNil(([[LGTranslationEntry alloc] initWithDictionary:@{ @"greek" : @"α" }]));
    XCTAssertNil(([[LGTranslationEntry alloc] initWithDictionary:@{ @"greek" : @"", @"english" : @"a" }]));
    XCTAssertNil(([[LGTranslationEntry alloc] initWithDictionary:@{ @"greek" : @1, @"english" : @"a" }]));
}

- (void)testTranslationsAreChainableWithoutAPhoneticGuide {
    LGTranslationEntry *entry = [[LGTranslationEntry alloc] initWithGreek:@"γειά σου" english:@"hello"];
    XCTAssertEqualObjects(entry.chainText, @"γειά σου");
    XCTAssertEqualObjects(entry.chainTranslation, @"hello");
    XCTAssertEqualObjects(entry.chainPhonetic, @"");
}

- (void)testWordsAreChainableToo {
    LGWord *word = self.store.categories.firstObject.words.firstObject;
    XCTAssertEqualObjects(word.chainText, word.fullPhrase);
    XCTAssertEqualObjects(word.chainPhonetic, word.transliteration);
    XCTAssertGreaterThan(word.chainTranslation.length, 0u);
}

@end
