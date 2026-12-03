#import <UIKit/UIKit.h>

@class LGPhraseCell, LGTranslationEntry;

NS_ASSUME_NONNULL_BEGIN

@protocol LGPhraseCellDelegate <NSObject>
- (void)phraseCellDidTapFavorite:(LGPhraseCell *)cell;
@optional
- (void)phraseCellDidTapPlay:(LGPhraseCell *)cell;
@end

/// A translated word or phrase: Greek large, English underneath, a star to
/// keep it, and optionally a play button.
@interface LGPhraseCell : UITableViewCell

+ (NSString *)reuseIdentifier;

@property (nonatomic, weak, nullable) id<LGPhraseCellDelegate> delegate;

- (void)configureWithEntry:(LGTranslationEntry *)entry showsPlay:(BOOL)showsPlay;

@end

NS_ASSUME_NONNULL_END
