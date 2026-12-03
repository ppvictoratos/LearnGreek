#import "LGTranslationEntry.h"

static NSString *const kID = @"id";
static NSString *const kGreek = @"greek";
static NSString *const kEnglish = @"english";
static NSString *const kCreated = @"created";
static NSString *const kFavorite = @"favorite";

@interface LGTranslationEntry ()
@property (nonatomic, copy) NSString *entryID;
@property (nonatomic, copy) NSString *greek;
@property (nonatomic, copy) NSString *english;
@property (nonatomic, strong) NSDate *createdAt;
@end

@implementation LGTranslationEntry

- (instancetype)initWithGreek:(NSString *)greek english:(NSString *)english {
    self = [super init];
    if (self) {
        _entryID = [NSUUID UUID].UUIDString;
        _greek = [greek copy];
        _english = [english copy];
        _createdAt = [NSDate date];
    }
    return self;
}

- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    NSString *greek = dictionary[kGreek];
    NSString *english = dictionary[kEnglish];
    if (![greek isKindOfClass:NSString.class] || ![english isKindOfClass:NSString.class] ||
        greek.length == 0 || english.length == 0) {
        return nil;
    }
    self = [super init];
    if (self) {
        NSString *identifier = dictionary[kID];
        _entryID = [identifier isKindOfClass:NSString.class] && identifier.length > 0
            ? [identifier copy] : [NSUUID UUID].UUIDString;
        _greek = [greek copy];
        _english = [english copy];
        NSDate *created = dictionary[kCreated];
        _createdAt = [created isKindOfClass:NSDate.class] ? created : [NSDate date];
        _favorite = [dictionary[kFavorite] boolValue];
    }
    return self;
}

- (NSDictionary *)dictionaryRepresentation {
    return @{
        kID : self.entryID,
        kGreek : self.greek,
        kEnglish : self.english,
        kCreated : self.createdAt,
        kFavorite : @(self.favorite),
    };
}

#pragma mark - LGChainable

- (NSString *)chainText { return self.greek; }
- (NSString *)chainPhonetic { return @""; }
- (NSString *)chainTranslation { return self.english; }

@end
