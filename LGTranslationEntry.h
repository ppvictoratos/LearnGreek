#import <Foundation/Foundation.h>
#import "LGChainable.h"

NS_ASSUME_NONNULL_BEGIN

/// One translated word or phrase in the translator's list. Starring it makes
/// it show up in Favorites, where it can be chained into a sentence.
@interface LGTranslationEntry : NSObject <LGChainable>

@property (nonatomic, copy, readonly) NSString *entryID;
@property (nonatomic, copy, readonly) NSString *greek;
@property (nonatomic, copy, readonly) NSString *english;
@property (nonatomic, strong, readonly) NSDate *createdAt;
@property (nonatomic, assign) BOOL favorite;

- (instancetype)initWithGreek:(NSString *)greek english:(NSString *)english;

/// Returns nil when the dictionary is missing its Greek or English text.
- (nullable instancetype)initWithDictionary:(NSDictionary *)dictionary;

/// Property-list safe, for NSUserDefaults.
- (NSDictionary *)dictionaryRepresentation;

@end

NS_ASSUME_NONNULL_END
