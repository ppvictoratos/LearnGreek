#import <XCTest/XCTest.h>
#import <objc/runtime.h>
#import "LGFlushAnimator.h"

@interface LGFlushAnimatorTests : XCTestCase
@end

@implementation LGFlushAnimatorTests

- (UIView *)stage {
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 375, 812)];
    UIViewController *root = [[UIViewController alloc] init];
    window.rootViewController = root;
    [window makeKeyAndVisible];
    objc_setAssociatedObject(self, "window", window, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return root.view;
}

- (void)testSpiralWindsFromTheOuterEdgeToTheCenter {
    CGPoint center = CGPointMake(187, 406);
    UIBezierPath *path = [LGFlushAnimator spiralPathWithCenter:center maxRadius:600 turns:3 angleOffset:0];
    XCTAssertFalse(path.isEmpty);
    CGPoint start = path.currentPoint; // last point added = innermost
    CGFloat endDistance = hypot(start.x - center.x, start.y - center.y);
    XCTAssertLessThan(endDistance, 1.0, @"spiral must finish at the center");
    // The path reaches out far enough to cover the screen corners.
    CGRect bounds = path.bounds;
    XCTAssertGreaterThan(bounds.size.width, 900);
    XCTAssertGreaterThan(bounds.size.height, 900);
}

- (void)testArmsAreOffsetSoTheyDoNotOverlap {
    CGPoint center = CGPointMake(100, 100);
    UIBezierPath *a = [LGFlushAnimator spiralPathWithCenter:center maxRadius:300 turns:3 angleOffset:0];
    UIBezierPath *b = [LGFlushAnimator spiralPathWithCenter:center maxRadius:300 turns:3 angleOffset:1.2];
    XCTAssertNotEqual(a.bounds.origin.x, b.bounds.origin.x);
}

- (void)testFlushAddsABlockingOverlayAndRemovesItWhenDone {
    UIView *stage = [self stage];
    UIView *snapshot = [[UIView alloc] initWithFrame:stage.bounds];
    XCTestExpectation *done = [self expectationWithDescription:@"flush finished"];

    [LGFlushAnimator flushInView:stage snapshot:snapshot completion:^{ [done fulfill]; }];

    UIView *overlay = nil;
    for (UIView *v in stage.subviews) {
        if ([v.accessibilityIdentifier isEqualToString:@"sentenceBuilder.flushAnimation"]) overlay = v;
    }
    XCTAssertNotNil(overlay);
    XCTAssertTrue(overlay.userInteractionEnabled, @"taps are swallowed while it plays");
    XCTAssertTrue([snapshot isDescendantOfView:overlay]);

    [self waitForExpectations:@[ done ] timeout:LGFlushAnimator.totalDuration + 4];
    XCTAssertNil(overlay.superview, @"overlay removed after the animation");
}

- (void)testFlushWorksWithoutASnapshot {
    UIView *stage = [self stage];
    XCTestExpectation *done = [self expectationWithDescription:@"flush finished"];
    [LGFlushAnimator flushInView:stage snapshot:nil completion:^{ [done fulfill]; }];
    [self waitForExpectations:@[ done ] timeout:LGFlushAnimator.totalDuration + 4];
}

- (void)testTotalDurationIsLongEnoughToFeelLikeAMomentButNotATrap {
    XCTAssertGreaterThanOrEqual(LGFlushAnimator.totalDuration, 2.0);
    XCTAssertLessThanOrEqual(LGFlushAnimator.totalDuration, 4.5);
}

@end
