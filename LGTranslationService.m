#import "LGTranslationService.h"

// V2: the old cache holds answers picked from bad crowd-sourced entries.
static NSString *const LGTranslationCacheKey = @"LGTranslationCacheV2";
static NSString *const LGMyMemoryBase = @"https://api.mymemory.translated.net/get";

@implementation LGTranslationService

+ (LGTranslationService *)sharedService {
    static LGTranslationService *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ shared = [[LGTranslationService alloc] init]; });
    return shared;
}

- (void)translatePhrase:(NSString *)phrase
             completion:(void (^)(NSString *_Nullable, NSError *_Nullable))completion {
    NSString *trimmed = [phrase stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!trimmed.length) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(nil, nil); });
        return;
    }

    NSString *cached = [self cachedTranslationForKey:trimmed];
    if (cached) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(cached, nil); });
        return;
    }

    NSURLComponents *components = [NSURLComponents componentsWithString:LGMyMemoryBase];
    components.queryItems = @[ [NSURLQueryItem queryItemWithName:@"q" value:trimmed],
                               [NSURLQueryItem queryItemWithName:@"langpair" value:@"en|el"] ];
    NSURL *url = components.URL;

    NSURLSessionDataTask *task =
        [[NSURLSession sharedSession] dataTaskWithURL:url
                                    completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error) {
            dispatch_async(dispatch_get_main_queue(), ^{ completion(nil, error); });
            return;
        }

        NSError *jsonError;
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
        NSString *translated = [LGTranslationService bestGreekTranslationFromResponse:json query:trimmed];

        if (!translated || jsonError) {
            NSError *parseError = jsonError ?: [NSError errorWithDomain:@"LGTranslation"
                                                                   code:0
                                                               userInfo:@{NSLocalizedDescriptionKey: @"Unexpected response"}];
            dispatch_async(dispatch_get_main_queue(), ^{ completion(nil, parseError); });
            return;
        }

        [self cacheTranslation:translated forKey:trimmed];
        dispatch_async(dispatch_get_main_queue(), ^{ completion(translated, nil); });
    }];
    [task resume];
}

#pragma mark - Choosing an answer

static BOOL LGContainsGreek(NSString *text) {
    static NSCharacterSet *greek;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableCharacterSet *set = [NSMutableCharacterSet characterSetWithRange:NSMakeRange(0x0370, 0x90)];
        [set addCharactersInRange:NSMakeRange(0x1F00, 0x100)];
        greek = [set copy];
    });
    return [text rangeOfCharacterFromSet:greek].location != NSNotFound;
}

static NSString *LGNormalized(NSString *text) {
    NSMutableCharacterSet *trim = [NSCharacterSet.whitespaceAndNewlineCharacterSet mutableCopy];
    [trim formUnionWithCharacterSet:NSCharacterSet.punctuationCharacterSet];
    return [[text stringByTrimmingCharactersInSet:trim] lowercaseString];
}

/// MyMemory's headline answer is whatever crowd-sourced entry scores highest,
/// which is how "hello my love" came back as "Merry Christmas". So: only accept
/// Greek script, and prefer an entry for exactly this phrase, machine
/// translation first.
+ (NSString *)bestGreekTranslationFromResponse:(NSDictionary *)json query:(NSString *)query {
    if (![json isKindOfClass:NSDictionary.class]) return nil;
    NSString *wanted = LGNormalized(query);
    NSString *exactMachine = nil, *exactOther = nil, *anyMachine = nil;
    NSArray *matches = [json[@"matches"] isKindOfClass:NSArray.class] ? json[@"matches"] : @[];
    for (NSDictionary *match in matches) {
        if (![match isKindOfClass:NSDictionary.class]) continue;
        NSString *translation = match[@"translation"];
        NSString *segment = match[@"segment"];
        if (![translation isKindOfClass:NSString.class] || !LGContainsGreek(translation)) continue;
        BOOL machine = [match[@"created-by"] isEqual:@"MT!"];
        BOOL exact = [segment isKindOfClass:NSString.class] && [LGNormalized(segment) isEqualToString:wanted];
        if (exact && machine && !exactMachine) exactMachine = translation;
        if (exact && !exactOther) exactOther = translation;
        if (machine && !anyMachine) anyMachine = translation;
    }
    NSString *headline = nil;
    NSDictionary *data = json[@"responseData"];
    if ([data isKindOfClass:NSDictionary.class] && [data[@"translatedText"] isKindOfClass:NSString.class] &&
        LGContainsGreek(data[@"translatedText"])) {
        headline = data[@"translatedText"];
    }
    return exactMachine ?: exactOther ?: anyMachine ?: headline;
}

#pragma mark - Cache

- (nullable NSString *)cachedTranslationForKey:(NSString *)key {
    NSDictionary *cache = [[NSUserDefaults standardUserDefaults] dictionaryForKey:LGTranslationCacheKey];
    return cache[key];
}

- (void)cacheTranslation:(NSString *)translation forKey:(NSString *)key {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSMutableDictionary *cache = [([defaults dictionaryForKey:LGTranslationCacheKey] ?: @{}) mutableCopy];
    cache[key] = translation;
    [defaults setObject:cache forKey:LGTranslationCacheKey];
}

@end
