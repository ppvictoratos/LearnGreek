#import "LGHomeViewController.h"
#import "LGCategoryCell.h"
#import "LGCategory.h"
#import "LGDataStore.h"
#import "LGLanguageManager.h"
#import "LGThemeManager.h"
#import "LGWordListViewController.h"
#import "LGInfoViewController.h"
#import "LGSentenceBuilderViewController.h"
#import "LGSentence.h"
#import "LGSentenceDetailViewController.h"
#import "LGSpeechService.h"
#import <objc/runtime.h>

// Grid layout: 2 columns. Sentences, theme toggle, and Help lead the grid,
// followed by the word categories.
static const NSInteger LGTileSentences = 0;
static const NSInteger LGTileThemeToggle = 1;
static const NSInteger LGTileHelp = 2;
static const NSInteger LGFixedTileCount = 3;
static const NSInteger LGGridColumns = 2;
static const CGFloat LGGridSpacing = 10;

@interface LGHomeViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UIView *homeScreenSentencesContainer;
@property (nonatomic, strong) NSLayoutConstraint *homeScreenSentencesHeightConstraint;
@end

@implementation LGHomeViewController

- (void)viewDidLoad {
    NSLog(@"[LGHomeViewController] viewDidLoad called");
    [super viewDidLoad];
    self.title = @"Ελληνικά";
    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = @"Ελληνικά";
    titleLabel.accessibilityIdentifier = @"home.title";
    titleLabel.userInteractionEnabled = YES;
    [titleLabel addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self
                                                                              action:@selector(titleTapped)]];
    [titleLabel sizeToFit];
    self.navigationItem.titleView = titleLabel;
    NSLog(@"[LGHomeViewController] Accessing LGDataStore.sharedStore.categories.count...");

    // Home screen sentences container
    self.homeScreenSentencesContainer = [[UIView alloc] init];
    self.homeScreenSentencesContainer.translatesAutoresizingMaskIntoConstraints = NO;
    self.homeScreenSentencesContainer.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.homeScreenSentencesContainer];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    // Starts collapsed; populateHomeScreenSentences expands it only when there's real content.
    self.homeScreenSentencesHeightConstraint =
        [self.homeScreenSentencesContainer.heightAnchor constraintEqualToConstant:0];
    [NSLayoutConstraint activateConstraints:@[
        [self.homeScreenSentencesContainer.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.homeScreenSentencesContainer.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.homeScreenSentencesContainer.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        self.homeScreenSentencesHeightConstraint,
    ]];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = LGGridSpacing;
    layout.minimumLineSpacing = LGGridSpacing;
    layout.sectionInset = UIEdgeInsetsMake(LGGridSpacing, LGGridSpacing, LGGridSpacing, LGGridSpacing);

    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero
                                             collectionViewLayout:layout];
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    self.collectionView.alwaysBounceVertical = YES;
    self.collectionView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.collectionView.accessibilityIdentifier = @"home.grid";
    [self.collectionView registerClass:[LGCategoryCell class]
            forCellWithReuseIdentifier:[LGCategoryCell reuseIdentifier]];

    // Hold a tile to hear its Greek name.
    UILongPressGestureRecognizer *nameHold =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(tileHeld:)];
    nameHold.minimumPressDuration = 0.4;
    [self.collectionView addGestureRecognizer:nameHold];

    self.collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.collectionView];
    [NSLayoutConstraint activateConstraints:@[
        [self.collectionView.topAnchor constraintEqualToAnchor:self.homeScreenSentencesContainer.bottomAnchor],
        [self.collectionView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.collectionView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.collectionView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    UIBarButtonItem *languageButton =
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"globe"]
                                         style:UIBarButtonItemStylePlain
                                        target:self
                                        action:@selector(languageButtonTapped)];
    languageButton.accessibilityIdentifier = @"home.languageButton";
    self.navigationItem.rightBarButtonItem = languageButton;

    [self applyTheme];
    [self populateHomeScreenSentences];

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self
               selector:@selector(applyTheme)
                   name:LGThemeDidChangeNotification
                 object:nil];
    [center addObserver:self
               selector:@selector(languageDidChange)
                   name:LGLanguageDidChangeNotification
                 object:nil];
    [center addObserver:self
               selector:@selector(populateHomeScreenSentences)
                   name:LGSentencesDidChangeNotification
                 object:nil];
}

- (void)viewSafeAreaInsetsDidChange {
    [super viewSafeAreaInsetsDidChange];
    self.collectionView.contentInset = UIEdgeInsetsMake(0, 0, self.view.safeAreaInsets.bottom, 0);
}

- (void)languageDidChange {
    [self.collectionView reloadData];
}

- (void)languageButtonTapped {
    UIAlertController *sheet =
        [UIAlertController alertControllerWithTitle:@"Base language"
                                            message:nil
                                     preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *code in LGLanguageManager.supportedLanguageCodes) {
        NSString *name = [LGLanguageManager displayNameForLanguageCode:code];
        BOOL current = [LGLanguageManager.sharedManager.languageCode isEqualToString:code];
        NSString *title = current ? [NSString stringWithFormat:@"%@ ✓", name] : name;
        [sheet addAction:[UIAlertAction actionWithTitle:title
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) {
            [LGLanguageManager.sharedManager setLanguageCode:code];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    sheet.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)applyTheme {
    LGThemeManager *theme = LGThemeManager.sharedManager;
    self.view.backgroundColor = theme.backgroundColor;
    self.collectionView.backgroundColor = theme.backgroundColor;
    if (self.navigationController) {
        [theme applyToNavigationController:self.navigationController];
    }
    if ([self.navigationItem.titleView isKindOfClass:[UILabel class]]) {
        UILabel *titleLabel = (UILabel *)self.navigationItem.titleView;
        titleLabel.textColor = theme.primaryTextColor;
        titleLabel.font = [theme fontOfSize:17 weight:UIFontWeightSemibold];
        [titleLabel sizeToFit];
    }
    [self.collectionView reloadData];
    [self populateHomeScreenSentences];
}

#pragma mark - Home Screen Sentences

- (void)titleTapped {
    [LGSpeechService.sharedService speakText:@"Ελληνικά"];
}

- (void)populateHomeScreenSentences {
    [self.homeScreenSentencesContainer.subviews makeObjectsPerformSelector:@selector(removeFromSuperview)];

    NSArray<LGSentence *> *pinned = LGDataStore.sharedStore.homeScreenSentences;
    if (pinned.count == 0) {
        self.homeScreenSentencesHeightConstraint.constant = 0;
        return;
    }
    self.homeScreenSentencesHeightConstraint.constant = 96;

    UIStackView *stackView = [[UIStackView alloc] init];
    stackView.axis = UILayoutConstraintAxisHorizontal;
    stackView.spacing = 10;
    stackView.translatesAutoresizingMaskIntoConstraints = NO;
    stackView.layoutMargins = UIEdgeInsetsMake(8, 16, 8, 16);
    stackView.layoutMarginsRelativeArrangement = YES;
    stackView.distribution = UIStackViewDistributionFillEqually;
    [self.homeScreenSentencesContainer addSubview:stackView];

    [NSLayoutConstraint activateConstraints:@[
        [stackView.topAnchor constraintEqualToAnchor:self.homeScreenSentencesContainer.topAnchor],
        [stackView.leadingAnchor constraintEqualToAnchor:self.homeScreenSentencesContainer.leadingAnchor],
        [stackView.trailingAnchor constraintEqualToAnchor:self.homeScreenSentencesContainer.trailingAnchor],
        [stackView.bottomAnchor constraintEqualToAnchor:self.homeScreenSentencesContainer.bottomAnchor]
    ]];

    for (LGSentence *sentence in pinned) {
        [self createTileButton:sentence inStackView:stackView];
    }
}

- (void)createTileButton:(LGSentence *)sentence inStackView:(UIStackView *)stackView {
    NSLog(@"[LGHomeViewController] Creating tile for sentence: %@", sentence.text);

    LGThemeManager *theme = LGThemeManager.sharedManager;
    UIColor *foreground = theme.style == LGThemeStyleLight ? [UIColor whiteColor] : theme.accentColor;

    // Container button, styled to match the category grid tiles.
    UIView *tileButton = [[UIView alloc] init];
    tileButton.translatesAutoresizingMaskIntoConstraints = NO;
    tileButton.backgroundColor = theme.cellColor;
    tileButton.layer.cornerRadius = 14;
    tileButton.layer.borderWidth = 1;
    tileButton.layer.borderColor = theme.accentColor.CGColor;
    tileButton.clipsToBounds = YES;
    tileButton.userInteractionEnabled = YES;
    objc_setAssociatedObject(tileButton, "sentence", sentence, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(sentenceTileTapped:)];
    [tileButton addGestureRecognizer:tap];
    NSLog(@"[LGHomeViewController] Tile created for: %@ (text: %@)", sentence.sentenceID, sentence.text);

    // Press and hold (no 3D Touch hardware exists anymore to read real
    // pressure from) opens the fullscreen sentence + phonetics view.
    UILongPressGestureRecognizer *press =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self
                                                       action:@selector(sentenceTileLongPressed:)];
    press.minimumPressDuration = 0.5;
    press.cancelsTouchesInView = NO;
    objc_setAssociatedObject(press, "sentence", sentence, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [tileButton addGestureRecognizer:press];

    // Internal layout: icon (left) + sentence text (right)
    UIStackView *contentStack = [[UIStackView alloc] init];
    contentStack.axis = UILayoutConstraintAxisHorizontal;
    contentStack.spacing = 8;
    contentStack.alignment = UIStackViewAlignmentCenter;
    contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    [tileButton addSubview:contentStack];

    UIImageView *iconView = [[UIImageView alloc] init];
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    iconView.contentMode = UIViewContentModeScaleAspectFit;
    iconView.tintColor = foreground;
    if (sentence.iconSymbolName && sentence.iconSymbolName.length > 0) {
        iconView.image = [UIImage systemImageNamed:sentence.iconSymbolName];
    }
    [contentStack addArrangedSubview:iconView];
    [iconView.widthAnchor constraintEqualToConstant:28].active = YES;
    [iconView.heightAnchor constraintEqualToConstant:28].active = YES;

    UILabel *nameLabel = [[UILabel alloc] init];
    nameLabel.text = sentence.text;
    nameLabel.font = [theme fontOfSize:12 weight:UIFontWeightSemibold];
    nameLabel.textColor = foreground;
    nameLabel.numberOfLines = 2;
    [contentStack addArrangedSubview:nameLabel];

    // Layout content in button
    [NSLayoutConstraint activateConstraints:@[
        [contentStack.leadingAnchor constraintEqualToAnchor:tileButton.leadingAnchor constant:8],
        [contentStack.trailingAnchor constraintEqualToAnchor:tileButton.trailingAnchor constant:-8],
        [contentStack.topAnchor constraintEqualToAnchor:tileButton.topAnchor constant:8],
        [contentStack.bottomAnchor constraintEqualToAnchor:tileButton.bottomAnchor constant:-8]
    ]];

    [stackView addArrangedSubview:tileButton];

    // Set minimum height so button isn't collapsed
    [tileButton.heightAnchor constraintGreaterThanOrEqualToConstant:80].active = YES;
}

- (void)sentenceTileTapped:(UITapGestureRecognizer *)recognizer {
    if (self.isPlayingAudio) {
        return;
    }
    LGSentence *sentence = objc_getAssociatedObject(recognizer.view, "sentence");
    if (!sentence || !sentence.text || sentence.text.length == 0) {
        NSLog(@"[LGHomeViewController] No sentence or empty text for tile");
        return;
    }
    self.isPlayingAudio = YES;
    NSLog(@"[LGHomeViewController] Playing audio for: %@", sentence.text);
    [[LGSpeechService sharedService] speakText:sentence.text];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self.isPlayingAudio = NO;
    });
}

- (void)sentenceTileLongPressed:(UILongPressGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateBegan) {
        return;
    }
    LGSentence *sentence = objc_getAssociatedObject(recognizer, "sentence");
    if (!sentence) {
        return;
    }
    UIImpactFeedbackGenerator *feedback =
        [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [feedback impactOccurred];
    LGSentenceDetailViewController *detail =
        [[LGSentenceDetailViewController alloc] initWithSentence:sentence];
    [self presentViewController:detail animated:YES completion:nil];
}

#pragma mark - Speaking tile names

/// The Greek name shown on a tile, which is also what is spoken when it is held.
- (NSString *)spokenNameForTileAtIndex:(NSInteger)index {
    if (index == LGTileThemeToggle) return @"Θέμα";
    if (index == LGTileSentences) return @"Προτάσεις";
    if (index == LGTileHelp) return @"Βοήθεια";
    NSInteger categoryIndex = index - LGFixedTileCount;
    NSArray<LGCategory *> *categories = LGDataStore.sharedStore.categories;
    if (categoryIndex < 0 || categoryIndex >= (NSInteger)categories.count) return nil;
    return categories[(NSUInteger)categoryIndex].nameGreek;
}

- (void)tileHeld:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) return;
    NSIndexPath *indexPath = [self.collectionView indexPathForItemAtPoint:
                              [gesture locationInView:self.collectionView]];
    if (!indexPath) return;
    NSString *name = [self spokenNameForTileAtIndex:indexPath.item];
    if (name.length > 0) {
        [LGSpeechService.sharedService speakText:name];
    }
}

#pragma mark - UICollectionViewDataSource

- (NSInteger)collectionView:(UICollectionView *)collectionView
     numberOfItemsInSection:(NSInteger)section {
    return LGFixedTileCount + (NSInteger)LGDataStore.sharedStore.categories.count;
}

+ (NSDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *)localizedTileStrings {
    return @{
        @"help" : @{ @"en" : @"Help", @"es" : @"Ayuda", @"it" : @"Aiuto",
                     @"fr" : @"Aide", @"yue" : @"幫助" },
        @"sentences" : @{ @"en" : @"Sentences", @"es" : @"Frases", @"it" : @"Frasi",
                          @"fr" : @"Phrases", @"yue" : @"句子" },
    };
}

+ (NSString *)tileString:(NSString *)key {
    NSString *language = LGLanguageManager.sharedManager.languageCode;
    NSDictionary *entry = [self localizedTileStrings][key];
    return entry[language] ?: entry[@"en"];
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView
                  cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    LGCategoryCell *cell = [collectionView
        dequeueReusableCellWithReuseIdentifier:[LGCategoryCell reuseIdentifier]
                                  forIndexPath:indexPath];

    NSString *language = LGLanguageManager.sharedManager.languageCode;
    if (indexPath.item == LGTileThemeToggle) {
        // The tile names the mode you are in, not the one you'd switch to.
        BOOL isDark = LGThemeManager.sharedManager.style == LGThemeStyleDark;
        [cell configureWithSymbolName:@"circle.lefthalf.filled"
                           titleGreek:@"Θέμα"
                             subtitle:(isDark ? @"Dark mode" : @"Light mode")];
        cell.accessibilityIdentifier = @"home.tile.theme";
    } else if (indexPath.item == LGTileSentences) {
        [cell configureWithSymbolName:@"wand.and.stars"
                           titleGreek:@"Προτάσεις"
                             subtitle:[[self class] tileString:@"sentences"]];
        cell.accessibilityIdentifier = @"home.tile.sentences";
    } else if (indexPath.item == LGTileHelp) {
        [cell configureWithSymbolName:@"questionmark.circle.fill"
                           titleGreek:@"Βοήθεια"
                             subtitle:[[self class] tileString:@"help"]];
        cell.accessibilityIdentifier = @"home.tile.help";
    } else {
        LGCategory *category =
            LGDataStore.sharedStore.categories[(NSUInteger)(indexPath.item - LGFixedTileCount)];
        [cell configureWithSymbolName:category.symbolName
                           titleGreek:category.nameGreek
                             subtitle:[category nameForLanguage:language]];
        cell.accessibilityIdentifier =
            [NSString stringWithFormat:@"home.tile.%@", category.categoryID];
    }
    return cell;
}

#pragma mark - UICollectionViewDelegateFlowLayout

- (CGSize)collectionView:(UICollectionView *)collectionView
                    layout:(UICollectionViewLayout *)collectionViewLayout
    sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    NSInteger items = [self collectionView:collectionView numberOfItemsInSection:0];
    NSInteger rows = (items + LGGridColumns - 1) / LGGridColumns;
    CGFloat width = (collectionView.bounds.size.width - LGGridSpacing * (LGGridColumns + 1)) / LGGridColumns;
    CGFloat visibleHeight = collectionView.bounds.size.height - self.view.safeAreaInsets.bottom;
    CGFloat height = (visibleHeight - LGGridSpacing * (rows + 1)) / rows;
    return CGSizeMake(floor(width), floor(MAX(height, 52)));
}

- (void)collectionView:(UICollectionView *)collectionView
    didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.item == LGTileThemeToggle) {
        [LGThemeManager.sharedManager toggleTheme];
        return;
    }
    if (indexPath.item == LGTileHelp) {
        [self.navigationController pushViewController:[[LGInfoViewController alloc] init]
                                             animated:YES];
        return;
    }
    if (indexPath.item == LGTileSentences) {
        [self.navigationController
            pushViewController:[[LGSentenceBuilderViewController alloc] init]
                      animated:YES];
        return;
    }

    LGCategory *category =
        LGDataStore.sharedStore.categories[(NSUInteger)(indexPath.item - LGFixedTileCount)];
    LGWordListViewController *list = [[LGWordListViewController alloc] initWithCategory:category];
    [self.navigationController pushViewController:list animated:YES];
}

@end
