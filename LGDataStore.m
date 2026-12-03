#import "LGDataStore.h"
#import "LGCategory.h"
#import "LGWord.h"
#import "LGSentence.h"
#import "LGPhrase.h"
#import "LGTranslationEntry.h"

NSNotificationName const LGFavoritesDidChangeNotification = @"LGFavoritesDidChangeNotification";
NSNotificationName const LGSentencesDidChangeNotification = @"LGSentencesDidChangeNotification";
NSNotificationName const LGPhrasesDidChangeNotification = @"LGPhrasesDidChangeNotification";
NSNotificationName const LGTranslationsDidChangeNotification = @"LGTranslationsDidChangeNotification";

static NSString *const LGFavoritesDefaultsKey = @"LGFavoriteWordIDs";
static NSString *const LGSentencesDefaultsKey = @"LGSavedSentences";
static NSString *const LGHomeScreenSentencesDefaultsKey = @"LGHomeScreenSentences";
static NSString *const LGPhrasesDefaultsKey = @"LGPhrases";
static NSString *const LGTranslationsDefaultsKey = @"LGTranslationEntries";

NSUInteger const LGHomeScreenSlotCount = 4;

@interface LGDataStore ()
@property (nonatomic, strong) NSUserDefaults *defaults;
@property (nonatomic, strong) NSMutableOrderedSet<NSString *> *favoriteIDs;
@property (nonatomic, strong) NSMutableOrderedSet<NSString *> *sentences;
@property (nonatomic, strong) NSMutableArray<LGSentence *> *savedSentencesWithIconsMutable;
@property (nonatomic, strong) NSMutableArray<NSString *> *pinnedIDsMutable;
@property (nonatomic, strong) NSMutableArray<LGPhrase *> *phrasesMutable;
@property (nonatomic, strong) NSMutableArray<LGTranslationEntry *> *translationsMutable;
@property (nonatomic, copy) NSArray<LGCategory *> *categories;
@end

@implementation LGDataStore

+ (LGDataStore *)sharedStore {
    NSLog(@"[LGDataStore] sharedStore accessed");
    static LGDataStore *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSLog(@"[LGDataStore] Initializing sharedStore...");
        shared = [[LGDataStore alloc] initWithBundle:[NSBundle mainBundle]
                                        userDefaults:[NSUserDefaults standardUserDefaults]];
        NSLog(@"[LGDataStore] sharedStore initialized");
    });
    return shared;
}

- (instancetype)initWithBundle:(NSBundle *)bundle userDefaults:(NSUserDefaults *)defaults {
    NSLog(@"[LGDataStore] initWithBundle:userDefaults: called");
    self = [super init];
    if (self) {
        NSLog(@"[LGDataStore] Loading favorites and sentences from defaults...");
        _defaults = defaults;
        NSArray<NSString *> *saved = [defaults stringArrayForKey:LGFavoritesDefaultsKey] ?: @[];
        _favoriteIDs = [NSMutableOrderedSet orderedSetWithArray:saved];
        NSArray<NSString *> *sentences = [defaults stringArrayForKey:LGSentencesDefaultsKey] ?: @[];
        _sentences = [NSMutableOrderedSet orderedSetWithArray:sentences];
        NSLog(@"[LGDataStore] Loading categories from bundle...");
        _categories = [self loadCategoriesFromBundle:bundle];
        NSLog(@"[LGDataStore] Categories loaded, count: %lu", (unsigned long)_categories.count);
        NSLog(@"[LGDataStore] Loading saved sentences with icons...");
        [self loadSavedSentencesWithIcons];
        NSLog(@"[LGDataStore] Loaded %lu saved sentences", (unsigned long)_savedSentencesWithIconsMutable.count);
        NSLog(@"[LGDataStore] Loading home screen sentences...");
        [self loadHomeScreenSentences];
        NSLog(@"[LGDataStore] Loaded %lu home screen sentences", (unsigned long)_pinnedIDsMutable.count);
        NSLog(@"[LGDataStore] Loading phrases...");
        [self loadPhrases];
        NSLog(@"[LGDataStore] Loaded %lu phrases", (unsigned long)_phrasesMutable.count);
        [self loadTranslations];
    }
    return self;
}

- (NSArray<LGCategory *> *)loadCategoriesFromBundle:(NSBundle *)bundle {
    NSLog(@"[LGDataStore] loadCategoriesFromBundle: looking for words.json...");
    NSURL *url = [bundle URLForResource:@"words" withExtension:@"json"];
    if (!url) {
        NSLog(@"[LGDataStore] ERROR: words.json not found in bundle!");
        NSAssert(url != nil, @"words.json missing from bundle");
    }
    NSLog(@"[LGDataStore] Found words.json at: %@", url);

    NSLog(@"[LGDataStore] Loading JSON data...");
    NSData *data = [NSData dataWithContentsOfURL:url];
    if (!data) {
        NSLog(@"[LGDataStore] ERROR: Failed to load data from URL");
    }

    NSLog(@"[LGDataStore] Parsing JSON...");
    NSError *error;
    NSDictionary *root = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
    if (!root) {
        NSLog(@"[LGDataStore] ERROR: Failed to parse JSON: %@", error);
        NSAssert(root != nil, @"words.json failed to parse: %@", error);
    }

    NSLog(@"[LGDataStore] JSON parsed successfully. Root type: %@", NSStringFromClass([root class]));
    NSLog(@"[LGDataStore] Creating category objects...");
    NSMutableArray<LGCategory *> *categories = [NSMutableArray array];
    id categoriesObj = root[@"categories"];
    NSLog(@"[LGDataStore] categories object type: %@, value: %@", NSStringFromClass([categoriesObj class]), categoriesObj);

    for (NSDictionary *entry in categoriesObj) {
        [categories addObject:[[LGCategory alloc] initWithDictionary:entry]];
    }
    NSLog(@"[LGDataStore] Created %lu category objects", (unsigned long)categories.count);
    return categories;
}

#pragma mark - Favorites

- (NSArray<LGWord *> *)favoriteWords {
    NSMutableArray<LGWord *> *favorites = [NSMutableArray array];
    for (LGCategory *category in self.categories) {
        for (LGWord *word in category.words) {
            if ([self.favoriteIDs containsObject:word.wordID]) {
                [favorites addObject:word];
            }
        }
    }
    return favorites;
}

- (BOOL)isFavorite:(LGWord *)word {
    return [self.favoriteIDs containsObject:word.wordID];
}

- (void)toggleFavorite:(LGWord *)word {
    if ([self.favoriteIDs containsObject:word.wordID]) {
        [self.favoriteIDs removeObject:word.wordID];
    } else {
        [self.favoriteIDs addObject:word.wordID];
    }
    [self.defaults setObject:self.favoriteIDs.array forKey:LGFavoritesDefaultsKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGFavoritesDidChangeNotification
                                                        object:self];
}

#pragma mark - Saved sentences

- (NSArray<NSString *> *)savedSentences {
    return self.sentences.array;
}

- (void)saveSentence:(NSString *)sentence {
    NSString *trimmed = [sentence
        stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0 || [self.sentences containsObject:trimmed]) {
        return;
    }
    [self.sentences addObject:trimmed];
    [self persistSentences];
}

- (void)deleteSentence:(NSString *)sentence {
    if (![self.sentences containsObject:sentence]) {
        return;
    }
    [self.sentences removeObject:sentence];
    [self persistSentences];
}

- (void)persistSentences {
    [self.defaults setObject:self.sentences.array forKey:LGSentencesDefaultsKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGSentencesDidChangeNotification
                                                        object:self];
}

#pragma mark - Saved sentences with icons

- (NSArray<LGSentence *> *)savedSentencesWithIcons {
    if (!self.savedSentencesWithIconsMutable || ![self.savedSentencesWithIconsMutable isKindOfClass:[NSMutableArray class]]) {
        _savedSentencesWithIconsMutable = [NSMutableArray array];
    }
    NSSet<NSString *> *pinned = [NSSet setWithArray:self.pinnedIDsMutable];
    return [self.savedSentencesWithIconsMutable filteredArrayUsingPredicate:
        [NSPredicate predicateWithBlock:^BOOL(LGSentence *sentence, NSDictionary *bindings) {
            return ![pinned containsObject:sentence.sentenceID];
        }]];
}

- (void)loadSavedSentencesWithIcons {
    NSLog(@"[LGDataStore] loadSavedSentencesWithIcons called");
    _savedSentencesWithIconsMutable = [NSMutableArray array];
    NSData *data = [self.defaults dataForKey:@"LGSavedSentencesWithIcons"];
    NSLog(@"[LGDataStore] Retrieved data from defaults: %@", data ? @"YES" : @"NO");

    if (data) {
        @try {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Wdeprecated-declarations"
            NSArray *decoded = [NSKeyedUnarchiver unarchiveObjectWithData:data];
            #pragma clang diagnostic pop
            NSLog(@"[LGDataStore] Decoded array: %@", decoded);
            if ([decoded isKindOfClass:[NSArray class]]) {
                _savedSentencesWithIconsMutable = [decoded mutableCopy];
                NSLog(@"[LGDataStore] Loaded %lu sentences", (unsigned long)_savedSentencesWithIconsMutable.count);
            }
        } @catch (NSException *e) {
            NSLog(@"[LGDataStore] Exception during decode: %@", e);
            [self.defaults removeObjectForKey:@"LGSavedSentencesWithIcons"];
        }
    } else {
        NSLog(@"[LGDataStore] No data in defaults for LGSavedSentencesWithIcons");
    }
}

- (void)addSentence:(LGSentence *)sentence {
    NSLog(@"[LGDataStore] addSentence called with text: %@, icon: %@", sentence.text, sentence.iconSymbolName);
    NSLog(@"[LGDataStore] savedSentencesWithIconsMutable before: %@", self.savedSentencesWithIconsMutable);
    [self.savedSentencesWithIconsMutable addObject:sentence];
    NSLog(@"[LGDataStore] savedSentencesWithIconsMutable after: %@", self.savedSentencesWithIconsMutable);
    [self persistSentencesWithIcons];
}

- (void)updateSentence:(LGSentence *)sentence {
    NSUInteger idx = [self.savedSentencesWithIconsMutable indexOfObjectPassingTest:^BOOL(LGSentence *s, NSUInteger i, BOOL *stop) {
        return [s.sentenceID isEqualToString:sentence.sentenceID];
    }];
    if (idx != NSNotFound) {
        [self.savedSentencesWithIconsMutable replaceObjectAtIndex:idx withObject:sentence];
        [self persistSentencesWithIcons];
    }
}

- (void)deleteSentenceWithID:(LGSentence *)sentence {
    [self removeSentenceWithID:sentence.sentenceID];
    [self.pinnedIDsMutable removeObject:sentence.sentenceID];
    [self persistHomeScreenSentences];
}

- (void)removeSentenceWithID:(NSString *)sentenceID {
    NSUInteger idx = [self.savedSentencesWithIconsMutable indexOfObjectPassingTest:^BOOL(LGSentence *s, NSUInteger i, BOOL *stop) {
        return [s.sentenceID isEqualToString:sentenceID];
    }];
    if (idx != NSNotFound) {
        [self.savedSentencesWithIconsMutable removeObjectAtIndex:idx];
    }
}

- (void)deleteAllSentences {
    NSLog(@"[LGDataStore] deleteAllSentences called");
    [self.savedSentencesWithIconsMutable removeAllObjects];
    [self.pinnedIDsMutable removeAllObjects];
    [self.sentences removeAllObjects];
    [self.favoriteIDs removeAllObjects];
    [self persistSentencesWithIcons];
    [self.defaults setObject:[self.favoriteIDs array] forKey:LGFavoritesDefaultsKey];
    [self.defaults setObject:[self.sentences array] forKey:LGSentencesDefaultsKey];
    [self.defaults synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGSentencesDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGFavoritesDidChangeNotification object:nil];
    // Flush means everything: the translator's list and its stars go too.
    [self deleteAllTranslations];
}

- (void)persistSentencesWithIcons {
    NSLog(@"[LGDataStore] persistSentencesWithIcons called, count: %lu", (unsigned long)self.savedSentencesWithIconsMutable.count);
    NSError *error = nil;
    NSData *encoded = [NSKeyedArchiver archivedDataWithRootObject:self.savedSentencesWithIconsMutable
                                            requiringSecureCoding:NO error:&error];
    if (!encoded) {
        NSLog(@"[LGDataStore] ERROR: Failed to archive sentences: %@", error);
        return;
    }
    NSLog(@"[LGDataStore] Archived data size: %lu bytes", (unsigned long)encoded.length);
    [self.defaults setObject:encoded forKey:@"LGSavedSentencesWithIcons"];
    [self.defaults synchronize];
    NSLog(@"[LGDataStore] Saved to defaults and synced");
    [[NSNotificationCenter defaultCenter] postNotificationName:LGSentencesDidChangeNotification
                                                        object:self];
    NSLog(@"[LGDataStore] Posted LGSentencesDidChangeNotification");
}

#pragma mark - Home screen sentences

- (void)loadHomeScreenSentences {
    NSArray<NSString *> *saved = [self.defaults arrayForKey:LGHomeScreenSentencesDefaultsKey] ?: @[];
    _pinnedIDsMutable = [saved mutableCopy];
}

- (NSArray<LGSentence *> *)homeScreenSentences {
    NSMutableArray<LGSentence *> *pinned = [NSMutableArray array];
    for (NSString *pinnedID in self.pinnedIDsMutable) {
        for (LGSentence *sentence in self.savedSentencesWithIconsMutable) {
            if ([sentence.sentenceID isEqualToString:pinnedID]) {
                [pinned addObject:sentence];
                break;
            }
        }
    }
    return [pinned copy];
}

- (void)persistHomeScreenSentences {
    [self.defaults setObject:[self.pinnedIDsMutable copy] forKey:LGHomeScreenSentencesDefaultsKey];
    [self persistSentencesWithIcons];
}

- (void)addSentenceToHomeScreen:(LGSentence *)sentence {
    if ([self.pinnedIDsMutable containsObject:sentence.sentenceID]) {
        return;
    }
    [self.pinnedIDsMutable addObject:sentence.sentenceID];
    while (self.pinnedIDsMutable.count > LGHomeScreenSlotCount) {
        [self.pinnedIDsMutable removeObjectAtIndex:0];
    }
    [self persistHomeScreenSentences];
}

- (void)removeSentenceFromHomeScreen:(NSString *)sentenceID {
    if (![self.pinnedIDsMutable containsObject:sentenceID]) {
        return;
    }
    [self.pinnedIDsMutable removeObject:sentenceID];
    [self persistHomeScreenSentences];
}

#pragma mark - Phrases

- (void)loadPhrases {
    NSLog(@"[LGDataStore] loadPhrases called");
    _phrasesMutable = [NSMutableArray array];
    NSArray *saved = [self.defaults arrayForKey:LGPhrasesDefaultsKey];
    if (saved) {
        for (NSData *phraseData in saved) {
            @try {
                LGPhrase *phrase = [NSKeyedUnarchiver unarchivedObjectOfClass:LGPhrase.class fromData:phraseData error:nil];
                if (phrase) {
                    [_phrasesMutable addObject:phrase];
                }
            } @catch (NSException *e) {
                NSLog(@"[LGDataStore] Failed to decode phrase: %@", e);
            }
        }
        NSLog(@"[LGDataStore] Loaded %lu phrases", (unsigned long)_phrasesMutable.count);
    }
}

- (NSArray<LGPhrase *> *)phrases {
    if (!self.phrasesMutable) {
        _phrasesMutable = [NSMutableArray array];
    }
    return [self.phrasesMutable copy];
}

- (void)persistPhrases {
    NSMutableArray *encoded = [NSMutableArray array];
    for (LGPhrase *phrase in self.phrasesMutable) {
        NSData *data = [NSKeyedArchiver archivedDataWithRootObject:phrase requiringSecureCoding:NO error:nil];
        if (data) {
            [encoded addObject:data];
        }
    }
    [self.defaults setObject:encoded forKey:LGPhrasesDefaultsKey];
    [self.defaults synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGPhrasesDidChangeNotification object:self];
}

- (void)addPhrase:(LGPhrase *)phrase {
    [self.phrasesMutable addObject:phrase];
    [self persistPhrases];
}

- (void)updatePhrase:(LGPhrase *)phrase {
    NSUInteger index = [self.phrasesMutable indexOfObjectPassingTest:^BOOL(LGPhrase *p, NSUInteger idx, BOOL *stop) {
        return [p.phraseID isEqualToString:phrase.phraseID];
    }];
    if (index != NSNotFound) {
        [self.phrasesMutable replaceObjectAtIndex:index withObject:phrase];
        [self persistPhrases];
    }
}

- (void)deletePhrase:(LGPhrase *)phrase {
    [self.phrasesMutable removeObject:phrase];
    [self persistPhrases];
}

- (void)deleteAllPhrases {
    [self.phrasesMutable removeAllObjects];
    [self persistPhrases];
}

#pragma mark - Translations

- (void)loadTranslations {
    _translationsMutable = [NSMutableArray array];
    for (id item in [self.defaults arrayForKey:LGTranslationsDefaultsKey] ?: @[]) {
        if (![item isKindOfClass:NSDictionary.class]) continue;
        LGTranslationEntry *entry = [[LGTranslationEntry alloc] initWithDictionary:item];
        if (entry) [_translationsMutable addObject:entry];
    }
    NSLog(@"[LGDataStore] Loaded %lu translations", (unsigned long)_translationsMutable.count);
}

- (NSArray<LGTranslationEntry *> *)translations {
    return [self.translationsMutable copy] ?: @[];
}

- (NSArray<LGTranslationEntry *> *)favoriteTranslations {
    NSPredicate *starred = [NSPredicate predicateWithFormat:@"favorite == YES"];
    return [self.translationsMutable filteredArrayUsingPredicate:starred] ?: @[];
}

- (void)persistTranslationsPostingFavorites:(BOOL)favoritesChanged {
    NSMutableArray *encoded = [NSMutableArray arrayWithCapacity:self.translationsMutable.count];
    for (LGTranslationEntry *entry in self.translationsMutable) {
        [encoded addObject:[entry dictionaryRepresentation]];
    }
    [self.defaults setObject:encoded forKey:LGTranslationsDefaultsKey];
    [self.defaults synchronize];
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center postNotificationName:LGTranslationsDidChangeNotification object:nil];
    if (favoritesChanged) {
        [center postNotificationName:LGFavoritesDidChangeNotification object:nil];
    }
}

- (LGTranslationEntry *)addTranslationWithGreek:(NSString *)greek english:(NSString *)english {
    NSCharacterSet *blanks = NSCharacterSet.whitespaceAndNewlineCharacterSet;
    NSString *g = [greek stringByTrimmingCharactersInSet:blanks];
    NSString *e = [english stringByTrimmingCharactersInSet:blanks];
    if (g.length == 0 || e.length == 0) return nil;

    NSUInteger existing = [self.translationsMutable indexOfObjectPassingTest:^BOOL(LGTranslationEntry *entry, NSUInteger i, BOOL *stop) {
        return [entry.greek isEqualToString:g] && [entry.english caseInsensitiveCompare:e] == NSOrderedSame;
    }];
    LGTranslationEntry *entry;
    if (existing != NSNotFound) {
        entry = self.translationsMutable[existing];
        [self.translationsMutable removeObjectAtIndex:existing];
    } else {
        entry = [[LGTranslationEntry alloc] initWithGreek:g english:e];
    }
    [self.translationsMutable insertObject:entry atIndex:0];
    [self persistTranslationsPostingFavorites:NO];
    return entry;
}

- (void)toggleFavoriteTranslation:(LGTranslationEntry *)entry {
    if (![self.translationsMutable containsObject:entry]) return;
    entry.favorite = !entry.favorite;
    [self persistTranslationsPostingFavorites:YES];
}

- (void)deleteTranslation:(LGTranslationEntry *)entry {
    BOOL wasFavorite = entry.favorite;
    [self.translationsMutable removeObject:entry];
    [self persistTranslationsPostingFavorites:wasFavorite];
}

- (void)deleteAllTranslations {
    [self.translationsMutable removeAllObjects];
    [self persistTranslationsPostingFavorites:YES];
}

@end
