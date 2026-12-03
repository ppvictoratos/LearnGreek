#import "LGChainable.h"

@implementation LGWord (LGChainable)

- (NSString *)chainText {
    return self.fullPhrase;
}

- (NSString *)chainPhonetic {
    return self.transliteration ?: @"";
}

- (NSString *)chainTranslation {
    return [self translationForLanguage:@"en"] ?: @"";
}

@end
