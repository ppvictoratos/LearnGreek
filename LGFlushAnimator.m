#import "LGFlushAnimator.h"
#import "LGThemeManager.h"
#import <QuartzCore/QuartzCore.h>

static const NSInteger LGArmCount = 5;
static const CGFloat LGSpiralTurns = 3.0;
static const NSTimeInterval LGBloomDuration = 1.3;     // paint spirals in
static const NSTimeInterval LGSwirlDuration = 1.7;     // old screen goes down the drain
static const NSTimeInterval LGDissolveDelay = 1.9;     // when the paint starts to clear
static const NSTimeInterval LGDissolveDuration = 1.2;  // paint drains away
static const NSTimeInterval LGTotalDuration = 3.2;

@implementation LGFlushAnimator

+ (NSTimeInterval)totalDuration {
    return LGTotalDuration;
}

#pragma mark - Geometry

+ (UIBezierPath *)spiralPathWithCenter:(CGPoint)center
                             maxRadius:(CGFloat)maxRadius
                                 turns:(CGFloat)turns
                           angleOffset:(CGFloat)offset {
    UIBezierPath *path = [UIBezierPath bezierPath];
    CGFloat maxTheta = turns * 2.0 * (CGFloat)M_PI;
    CGFloat k = maxRadius / maxTheta; // Archimedean spiral: r = k * theta
    NSInteger steps = (NSInteger)(turns * 72);
    for (NSInteger i = 0; i <= steps; i++) {
        // Start at the outer edge and wind inward.
        CGFloat theta = maxTheta * (1.0 - (CGFloat)i / (CGFloat)steps);
        CGFloat r = k * theta;
        CGPoint p = CGPointMake(center.x + r * cos(-theta + offset),
                                center.y + r * sin(-theta + offset));
        if (i == 0) [path moveToPoint:p]; else [path addLineToPoint:p];
    }
    return path;
}

#pragma mark - Palette

+ (NSArray<UIColor *> *)paletteForDarkMode:(BOOL)dark {
    CGFloat a = dark ? 0.50 : 0.34;
    return @[
        [UIColor colorWithRed:0.42 green:0.55 blue:0.92 alpha:a], // cobalt wash
        [UIColor colorWithRed:0.30 green:0.80 blue:0.80 alpha:a], // teal
        [UIColor colorWithRed:0.96 green:0.55 blue:0.70 alpha:a], // rose madder
        [UIColor colorWithRed:0.99 green:0.80 blue:0.45 alpha:a], // ochre
        [UIColor colorWithRed:0.68 green:0.52 blue:0.92 alpha:a], // lilac
    ];
}

#pragma mark - Animation

+ (void)flushInView:(UIView *)container
           snapshot:(UIView *)snapshot
         completion:(void (^)(void))completion {
    if (UIAccessibilityIsReduceMotionEnabled()) {
        [self quietFlushInView:container snapshot:snapshot completion:completion];
        return;
    }

    BOOL dark = LGThemeManager.sharedManager.style == LGThemeStyleDark;
    NSArray<UIColor *> *palette = [self paletteForDarkMode:dark];
    NSString *blend = dark ? @"screenBlendMode" : @"multiplyBlendMode";

    UIView *overlay = [[UIView alloc] initWithFrame:container.bounds];
    overlay.accessibilityIdentifier = @"sentenceBuilder.flushAnimation";
    overlay.userInteractionEnabled = YES; // swallow taps while it plays
    overlay.clipsToBounds = YES;
    overlay.backgroundColor = UIColor.clearColor;
    [container addSubview:overlay];

    CGPoint center = CGPointMake(CGRectGetMidX(overlay.bounds), CGRectGetMidY(overlay.bounds));
    CGFloat maxRadius = hypot(CGRectGetWidth(overlay.bounds), CGRectGetHeight(overlay.bounds)) * 0.62;

    // The old screen, flushed down the drain beneath the paint.
    if (snapshot) {
        snapshot.frame = overlay.bounds;
        [overlay addSubview:snapshot];
        [self swirl:snapshot];
    }

    // Paint layer sits above the snapshot.
    CALayer *paint = [CALayer layer];
    paint.frame = overlay.bounds;
    [overlay.layer addSublayer:paint];

    // Soft pigment wash that floods the screen.
    CAGradientLayer *wash = [CAGradientLayer layer];
    wash.frame = overlay.bounds;
    wash.type = kCAGradientLayerRadial;
    wash.startPoint = CGPointMake(0.5, 0.5);
    wash.endPoint = CGPointMake(1.0, 1.0);
    wash.colors = @[ (id)[palette[1] colorWithAlphaComponent:0.30].CGColor,
                     (id)[palette[0] colorWithAlphaComponent:0.24].CGColor,
                     (id)[palette[4] colorWithAlphaComponent:0.20].CGColor ];
    wash.opacity = 0;
    [paint addSublayer:wash];
    CABasicAnimation *washIn = [CABasicAnimation animationWithKeyPath:@"opacity"];
    washIn.fromValue = @0; washIn.toValue = @0.95;
    washIn.duration = LGBloomDuration; washIn.beginTime = CACurrentMediaTime();
    washIn.fillMode = kCAFillModeForwards; washIn.removedOnCompletion = NO;
    washIn.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn];
    [wash addAnimation:washIn forKey:@"washIn"];

    // Blooms: wet blotches that spread where pigment lands.
    for (NSInteger i = 0; i < 9; i++) {
        CGFloat size = 110 + arc4random_uniform(150);
        CGFloat x = arc4random_uniform((uint32_t)MAX(CGRectGetWidth(overlay.bounds), 1));
        CGFloat y = arc4random_uniform((uint32_t)MAX(CGRectGetHeight(overlay.bounds), 1));
        CALayer *bloom = [CALayer layer];
        bloom.bounds = CGRectMake(0, 0, size, size);
        bloom.position = CGPointMake(x, y);
        bloom.cornerRadius = size / 2;
        bloom.backgroundColor = palette[(NSUInteger)i % palette.count].CGColor;
        bloom.opacity = 0;
        bloom.compositingFilter = blend;
        bloom.shadowColor = palette[(NSUInteger)i % palette.count].CGColor;
        bloom.shadowRadius = 34; bloom.shadowOpacity = 0.55; bloom.shadowOffset = CGSizeZero;
        [paint addSublayer:bloom];

        CFTimeInterval begin = CACurrentMediaTime() + 0.06 * (CFTimeInterval)i;
        CABasicAnimation *grow = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
        grow.fromValue = @0.1; grow.toValue = @(1.6);
        CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
        fade.fromValue = @0; fade.toValue = @0.38;
        CAAnimationGroup *group = [CAAnimationGroup animation];
        group.animations = @[ grow, fade ];
        group.duration = 0.9; group.beginTime = begin;
        group.fillMode = kCAFillModeForwards; group.removedOnCompletion = NO;
        group.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [bloom addAnimation:group forKey:@"bloom"];
    }

    // The spiral itself: five pigment arms winding down the drain.
    for (NSInteger arm = 0; arm < LGArmCount; arm++) {
        CGFloat offset = (CGFloat)arm * 2.0 * (CGFloat)M_PI / (CGFloat)LGArmCount;
        UIBezierPath *path = [self spiralPathWithCenter:center maxRadius:maxRadius
                                                  turns:LGSpiralTurns angleOffset:offset];
        UIColor *color = palette[(NSUInteger)arm % palette.count];

        // Wide, soft body of the brush stroke.
        CAShapeLayer *body = [CAShapeLayer layer];
        body.frame = overlay.bounds;
        body.path = path.CGPath;
        body.fillColor = nil;
        body.strokeColor = color.CGColor;
        body.lineWidth = 62 + 9 * (CGFloat)arm; // each pass a slightly different brush
        body.lineCap = kCALineCapRound;
        body.lineJoin = kCALineJoinRound;
        body.compositingFilter = blend;
        body.shadowColor = color.CGColor;
        body.shadowRadius = 30; body.shadowOpacity = 0.55; body.shadowOffset = CGSizeZero;
        body.strokeEnd = 0;
        [paint addSublayer:body];

        // Darker thin rim: pigment pooling at the edge of a wet stroke.
        CAShapeLayer *rim = [CAShapeLayer layer];
        rim.frame = overlay.bounds;
        rim.path = path.CGPath;
        rim.fillColor = nil;
        rim.strokeColor = [color colorWithAlphaComponent:1.0].CGColor;
        rim.lineWidth = 4;
        rim.lineCap = kCALineCapRound;
        rim.opacity = 0.16;
        rim.compositingFilter = blend;
        rim.strokeEnd = 0;
        [paint addSublayer:rim];

        CFTimeInterval begin = CACurrentMediaTime() + 0.09 * (CFTimeInterval)arm;
        for (CAShapeLayer *layer in @[ body, rim ]) {
            CABasicAnimation *draw = [CABasicAnimation animationWithKeyPath:@"strokeEnd"];
            draw.fromValue = @0; draw.toValue = @1;
            draw.duration = LGBloomDuration; draw.beginTime = begin;
            draw.fillMode = kCAFillModeForwards; draw.removedOnCompletion = NO;
            draw.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            [layer addAnimation:draw forKey:@"draw"];
        }
    }

    // The whole paint layer keeps turning as it drains, then dissolves.
    CABasicAnimation *spin = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    spin.fromValue = @0; spin.toValue = @(-(CGFloat)M_PI * 1.2);
    spin.duration = LGTotalDuration; spin.beginTime = CACurrentMediaTime();
    spin.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [paint addAnimation:spin forKey:@"spin"];

    [UIView animateWithDuration:LGDissolveDuration
                          delay:LGDissolveDelay
                        options:UIViewAnimationOptionCurveEaseInOut
                     animations:^{ overlay.alpha = 0; }
                     completion:^(BOOL finished) {
        [overlay removeFromSuperview];
        if (completion) completion();
    }];
    // Rotation scales the paint a little as it drains.
    CABasicAnimation *shrink = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
    shrink.fromValue = @1.0; shrink.toValue = @1.25;
    shrink.duration = LGTotalDuration; shrink.beginTime = CACurrentMediaTime();
    [paint addAnimation:shrink forKey:@"scale"];
}

/// The flushed screen: spins down to a point at the center as it fades.
+ (void)swirl:(UIView *)snapshot {
    CABasicAnimation *rotate = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    rotate.fromValue = @0; rotate.toValue = @(-(CGFloat)M_PI * 4.0);
    CABasicAnimation *scale = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
    scale.fromValue = @1.0; scale.toValue = @0.02;
    CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
    fade.fromValue = @1.0; fade.toValue = @0.0;
    fade.beginTime = LGSwirlDuration * 0.6; fade.duration = LGSwirlDuration * 0.4;
    fade.fillMode = kCAFillModeBackwards;

    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = @[ rotate, scale, fade ];
    group.duration = LGSwirlDuration;
    group.beginTime = CACurrentMediaTime() + 0.25;
    group.fillMode = kCAFillModeBoth;
    group.removedOnCompletion = NO;
    group.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.55 :0.0 :0.9 :0.5];
    [snapshot.layer addAnimation:group forKey:@"swirl"];
    // After it has gone down the drain, keep it gone.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.25 + LGSwirlDuration) * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ snapshot.hidden = YES; });
}

/// Reduce Motion: a calm cross-fade instead of the swirl.
+ (void)quietFlushInView:(UIView *)container
                snapshot:(UIView *)snapshot
              completion:(void (^)(void))completion {
    UIView *overlay = [[UIView alloc] initWithFrame:container.bounds];
    overlay.accessibilityIdentifier = @"sentenceBuilder.flushAnimation";
    overlay.userInteractionEnabled = YES;
    [container addSubview:overlay];
    if (snapshot) {
        snapshot.frame = overlay.bounds;
        [overlay addSubview:snapshot];
    }
    [UIView animateWithDuration:0.4 animations:^{ overlay.alpha = 0; }
                     completion:^(BOOL finished) {
        [overlay removeFromSuperview];
        if (completion) completion();
    }];
}

@end
