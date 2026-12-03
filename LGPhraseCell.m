#import "LGPhraseCell.h"
#import "LGThemeManager.h"
#import "LGTranslationEntry.h"

@interface LGPhraseCell ()
@property (nonatomic, strong) UILabel *greekLabel;
@property (nonatomic, strong) UILabel *englishLabel;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIButton *starButton;
@end

@implementation LGPhraseCell

+ (NSString *)reuseIdentifier {
    return @"LGPhraseCell";
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = [UIColor clearColor];
        self.contentView.backgroundColor = [UIColor clearColor];

        _greekLabel = [[UILabel alloc] init];
        _greekLabel.numberOfLines = 0;
        _englishLabel = [[UILabel alloc] init];
        _englishLabel.numberOfLines = 0;
        UIStackView *text = [[UIStackView alloc] initWithArrangedSubviews:@[ _greekLabel, _englishLabel ]];
        text.axis = UILayoutConstraintAxisVertical;
        text.spacing = 2;

        _playButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [_playButton setImage:[UIImage systemImageNamed:@"speaker.wave.2.fill"] forState:UIControlStateNormal];
        _playButton.accessibilityIdentifier = @"phrase.play";
        [_playButton addTarget:self action:@selector(playTapped) forControlEvents:UIControlEventTouchUpInside];

        _starButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _starButton.accessibilityIdentifier = @"phrase.star";
        [_starButton addTarget:self action:@selector(starTapped) forControlEvents:UIControlEventTouchUpInside];

        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[ text, _playButton, _starButton ]];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 4;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:row];

        [text setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
        for (UIButton *b in @[ _playButton, _starButton ]) {
            [b setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
            [b.widthAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
            [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
        }
        [NSLayoutConstraint activateConstraints:@[
            [row.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
            [row.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
            [row.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:10],
            [row.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-10],
        ]];
    }
    return self;
}

- (void)configureWithEntry:(LGTranslationEntry *)entry showsPlay:(BOOL)showsPlay {
    LGThemeManager *theme = LGThemeManager.sharedManager;
    self.greekLabel.text = entry.greek;
    self.greekLabel.font = [theme fontOfSize:21 weight:UIFontWeightSemibold];
    self.greekLabel.textColor = theme.primaryTextColor;
    self.englishLabel.text = entry.english;
    self.englishLabel.font = [theme fontOfSize:14 weight:UIFontWeightRegular];
    self.englishLabel.textColor = theme.secondaryTextColor;

    self.playButton.hidden = !showsPlay;
    self.playButton.tintColor = theme.accentColor;
    [self.starButton setImage:[UIImage systemImageNamed:(entry.favorite ? @"star.fill" : @"star")]
                     forState:UIControlStateNormal];
    self.starButton.tintColor = theme.accentColor;
    self.starButton.accessibilityValue = entry.favorite ? @"favorited" : @"not favorited";
}

- (void)starTapped {
    [self.delegate phraseCellDidTapFavorite:self];
}

- (void)playTapped {
    if ([self.delegate respondsToSelector:@selector(phraseCellDidTapPlay:)]) {
        [self.delegate phraseCellDidTapPlay:self];
    }
}

@end
