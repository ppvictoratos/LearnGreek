#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// The "flush data" moment: a watercolor spiral washes over the whole screen
/// while a snapshot of what was there swirls down the drain, then the paint
/// dissolves to reveal the cleared screen.
@interface LGFlushAnimator : NSObject

/// Total running time of the full animation, in seconds.
@property (class, nonatomic, readonly) NSTimeInterval totalDuration;

/// Plays the flush on `container`. `snapshot` (a snapshot view of the old
/// content, already sized to the container) is the thing that gets flushed.
/// `completion` runs after the overlay has been removed.
+ (void)flushInView:(UIView *)container
           snapshot:(nullable UIView *)snapshot
         completion:(nullable void (^)(void))completion;

/// One inward-winding arm of the spiral, drawn from the outer edge to the
/// center so a stroke animation travels down the drain.
+ (UIBezierPath *)spiralPathWithCenter:(CGPoint)center
                             maxRadius:(CGFloat)maxRadius
                                 turns:(CGFloat)turns
                           angleOffset:(CGFloat)offset;

@end

NS_ASSUME_NONNULL_END
