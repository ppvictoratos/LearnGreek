#import "LGThemeManager.h"
#import "LearnGreek-Swift.h"

NSNotificationName const LGThemeDidChangeNotification = @"LGThemeDidChangeNotification";

static NSString *const LGThemeDefaultsKey = @"LGSelectedTheme";
static NSString *const LGShowPronunciationDefaultsKey = @"LGShowPronunciation";
static NSString *const LGShowTranslationDefaultsKey = @"LGShowTranslation";

static UIColor *LGColorFromHex(NSUInteger hex) {
    return [UIColor colorWithRed:((hex >> 16) & 0xFF) / 255.0
                           green:((hex >> 8) & 0xFF) / 255.0
                            blue:(hex & 0xFF) / 255.0
                           alpha:1.0];
}

@interface LGThemeManager ()
@property (nonatomic, strong) NSUserDefaults *defaults;
@property (nonatomic, assign) LGThemeStyle style;
@property (nonatomic, assign) BOOL showPronunciation;
@property (nonatomic, assign) BOOL showTranslation;
@end

@implementation LGThemeManager

+ (LGThemeManager *)sharedManager {
    static LGThemeManager *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[LGThemeManager alloc] initWithUserDefaults:[NSUserDefaults standardUserDefaults]];
    });
    return shared;
}

- (instancetype)initWithUserDefaults:(NSUserDefaults *)defaults {
    self = [super init];
    if (self) {
        _defaults = defaults;
        _style = (LGThemeStyle)[defaults integerForKey:LGThemeDefaultsKey];
        _showPronunciation = [defaults boolForKey:LGShowPronunciationDefaultsKey] || ![defaults objectForKey:LGShowPronunciationDefaultsKey];
        _showTranslation = [defaults boolForKey:LGShowTranslationDefaultsKey] || ![defaults objectForKey:LGShowTranslationDefaultsKey];
    }
    return self;
}

- (void)toggleTheme {
    self.style = (self.style == LGThemeStyleLight) ? LGThemeStyleDark : LGThemeStyleLight;
    [self.defaults setInteger:self.style forKey:LGThemeDefaultsKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGThemeDidChangeNotification object:self];
}

- (void)togglePronunciation {
    self.showPronunciation = !self.showPronunciation;
    [self.defaults setBool:self.showPronunciation forKey:LGShowPronunciationDefaultsKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGThemeDidChangeNotification object:self];
}

- (void)toggleTranslation {
    self.showTranslation = !self.showTranslation;
    [self.defaults setBool:self.showTranslation forKey:LGShowTranslationDefaultsKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:LGThemeDidChangeNotification object:self];
}

#pragma mark - Palette

// Light mode: Grecian white marble, Aegean azure accents.
// Dark mode: Greek black marble, glowing Umbreon-blue accents.
// Both marbles are generated procedurally (see LGMarble.swift).

- (BOOL)isDark {
    return self.style == LGThemeStyleDark;
}

- (UIColor *)backgroundColor {
    return [LGMarble backgroundColorForDark:self.isDark];
}

- (UIColor *)cellColor {
    return self.isDark ? LGColorFromHex(0x0E141C) : LGColorFromHex(0xFBFAF8);
}

- (UIColor *)accentColor {
    return self.isDark ? LGColorFromHex(0x4DA8FF) : LGColorFromHex(0x1F6FEB);
}

- (UIColor *)primaryTextColor {
    return self.isDark ? LGColorFromHex(0xEAF3FF) : LGColorFromHex(0x141B2B);
}

- (UIColor *)secondaryTextColor {
    return self.isDark ? LGColorFromHex(0x8CA6C6) : LGColorFromHex(0x5F6C80);
}

- (UIColor *)separatorColor {
    return self.isDark ? LGColorFromHex(0x1E2937) : LGColorFromHex(0xD9DCE2);
}

- (UIFont *)fontOfSize:(CGFloat)size weight:(UIFontWeight)weight {
    return [UIFont systemFontOfSize:size weight:weight];
}

- (void)applyToNavigationController:(UINavigationController *)nav {
    UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
    [appearance configureWithOpaqueBackground];
    // Bars cannot tile, so they take the marble's average tone and an inlaid accent hairline.
    appearance.backgroundColor = [LGMarble averageColorForDark:self.isDark];
    appearance.shadowColor = [self.accentColor colorWithAlphaComponent:0.35];
    appearance.titleTextAttributes = @{
        NSForegroundColorAttributeName : self.primaryTextColor,
        NSFontAttributeName : [self fontOfSize:17 weight:UIFontWeightSemibold],
    };
    appearance.largeTitleTextAttributes = @{
        NSForegroundColorAttributeName : self.primaryTextColor,
        NSFontAttributeName : [self fontOfSize:32 weight:UIFontWeightBold],
    };
    nav.navigationBar.standardAppearance = appearance;
    nav.navigationBar.scrollEdgeAppearance = appearance;
    nav.navigationBar.tintColor = self.accentColor;
    nav.overrideUserInterfaceStyle =
        self.style == LGThemeStyleDark ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
}

@end
