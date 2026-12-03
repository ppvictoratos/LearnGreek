#import <XCTest/XCTest.h>

/// The on-device translator needs a SwiftUI host and a downloaded language, so
/// the unit-testable surface is: the Swift class is exposed to Objective-C, it
/// attaches only once, and its host is an invisible view that cannot block touches.
@interface LGAppleTranslatorTests : XCTestCase
@end

@implementation LGAppleTranslatorTests

- (void)testAttachAddsASingleInvisibleHostAndIsIdempotent {
    if (@available(iOS 18.0, *)) {
        Class translatorClass = NSClassFromString(@"LGAppleTranslator");
        XCTAssertNotNil(translatorClass, @"Swift bridge missing from the app target");

        UIViewController *parent = [[UIViewController alloc] init];
        parent.view.frame = CGRectMake(0, 0, 375, 812);
        NSUInteger before = parent.view.subviews.count;

        id translator = [[translatorClass alloc] init];
        SEL attach = NSSelectorFromString(@"attachToViewController:");
        XCTAssertTrue([translator respondsToSelector:attach]);
        [translator performSelector:attach withObject:parent];
        [translator performSelector:attach withObject:parent];

        XCTAssertEqual(parent.view.subviews.count, before + 1);
        XCTAssertEqual(parent.childViewControllers.count, 1u);
        XCTAssertFalse(parent.view.subviews.lastObject.isUserInteractionEnabled);
    } else {
        XCTSkip(@"Apple Translation needs iOS 18");
    }
}

- (void)testTranslateModalStillBuildsWithTheTranslatorAttached {
    Class modalClass = NSClassFromString(@"LGTranslateModalViewController");
    UIViewController *modal = [[modalClass alloc] init];
    XCTAssertNoThrow([modal loadViewIfNeeded]);
    if (@available(iOS 18.0, *)) {
        XCTAssertEqual(modal.childViewControllers.count, 1u);
    }
}

@end
