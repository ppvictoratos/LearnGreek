#import <Foundation/Foundation.h>
#import "LGWord.h"

NS_ASSUME_NONNULL_BEGIN

/// Anything that can be chained into a sentence on the Favorites screen: a
/// starred word from a category, or a starred phrase from the translator.
@protocol LGChainable <NSObject>
/// The Greek that gets spoken and saved.
@property (nonatomic, copy, readonly) NSString *chainText;
/// Pronunciation guide, or an empty string when there is none.
@property (nonatomic, copy, readonly) NSString *chainPhonetic;
/// English meaning, or an empty string when there is none.
@property (nonatomic, copy, readonly) NSString *chainTranslation;
@end

@interface LGWord (LGChainable) <LGChainable>
@end

NS_ASSUME_NONNULL_END
