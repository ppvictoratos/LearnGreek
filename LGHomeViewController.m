#import "LGHomeViewController.h"
#import "LGTranslateViewController.h"
#import "LearnGreek-Swift.h"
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


@interface LGHomeViewController () <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, copy) NSArray<LGHomeSection *> *sections;
@property (nonatomic, copy) NSDictionary<NSString *, LGCategory *> *categoriesByID;
/// Selection is ignored until this time: holding a card speaks its name and must not also open it.
@property (nonatomic, assign) CFTimeInterval selectionSuppressedUntil;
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

    [self rebuildSections];
    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero
                                             collectionViewLayout:[LGHomeLayout make]];
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    self.collectionView.alwaysBounceVertical = YES;
    self.collectionView.backgroundColor = [UIColor clearColor];
    self.collectionView.showsVerticalScrollIndicator = NO;
    self.collectionView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.collectionView.accessibilityIdentifier = @"home.grid";
    [self.collectionView registerClass:[LGMarbleCardCell class]
            forCellWithReuseIdentifier:[LGMarbleCardCell reuseID]];
    [self.collectionView registerClass:[LGChapterHeaderView class]
            forSupplementaryViewOfKind:[LGHomeLayout headerKind]
                   withReuseIdentifier:@"LGChapterHeader"];


    self.collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.collectionView];
    [NSLayoutConstraint activateConstraints:@[
        [self.collectionView.topAnchor constraintEqualToAnchor:self.homeScreenSentencesContainer.bottomAnchor],
        [self.collectionView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.collectionView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.collectionView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    // Theme and language live inside Help, so the bar is just the title and ?.
    UIBarButtonItem *helpButton =
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"questionmark.circle"]
                                         style:UIBarButtonItemStylePlain
                                        target:self
                                        action:@selector(helpButtonTapped)];
    helpButton.accessibilityIdentifier = @"home.helpButton";
    self.navigationItem.rightBarButtonItem = helpButton;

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

- (void)helpButtonTapped {
    [self.navigationController pushViewController:[[LGInfoViewController alloc] init] animated:YES];
}

- (void)applyTheme {
    LGThemeManager *theme = LGThemeManager.sharedManager;
    self.view.backgroundColor = theme.backgroundColor;
    self.collectionView.backgroundColor = [UIColor clearColor];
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
    iconView.tintColor = theme.accentColor;
    if (sentence.iconSymbolName && sentence.iconSymbolName.length > 0) {
        iconView.image = [UIImage systemImageNamed:sentence.iconSymbolName];
    }
    [contentStack addArrangedSubview:iconView];
    [iconView.widthAnchor constraintEqualToConstant:28].active = YES;
    [iconView.heightAnchor constraintEqualToConstant:28].active = YES;

    UILabel *nameLabel = [[UILabel alloc] init];
    nameLabel.text = sentence.text;
    nameLabel.font = [theme fontOfSize:12 weight:UIFontWeightSemibold];
    nameLabel.textColor = theme.primaryTextColor;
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

#pragma mark - Model

- (void)rebuildSections {
    NSMutableDictionary<NSString *, LGCategory *> *byID = [NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *ids = [NSMutableArray array];
    for (LGCategory *category in LGDataStore.sharedStore.categories) {
        byID[category.categoryID] = category;
        [ids addObject:category.categoryID];
    }
    self.categoriesByID = byID;
    self.sections = [LGHomeModel sectionsForCategoryIDs:ids
                                    symbolForCategoryID:^NSString *(NSString *categoryID) {
                                        return byID[categoryID].symbolName;
                                    }
                                titleGreekForCategoryID:^NSString *(NSString *categoryID) {
                                    return byID[categoryID].nameGreek;
                                }];
}

- (LGHomeItem *)itemAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section < 0 || indexPath.section >= (NSInteger)self.sections.count) return nil;
    NSArray<LGHomeItem *> *items = self.sections[(NSUInteger)indexPath.section].items;
    if (indexPath.item < 0 || indexPath.item >= (NSInteger)items.count) return nil;
    return items[(NSUInteger)indexPath.item];
}

#pragma mark - Speaking tile names

/// The Greek name shown on a card, which is also what is spoken when it is held.
- (NSString *)spokenNameForItemAtIndexPath:(NSIndexPath *)indexPath {
    return [self itemAtIndexPath:indexPath].titleGreek;
}

#pragma mark - UICollectionViewDataSource

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView {
    return (NSInteger)self.sections.count;
}

- (NSInteger)collectionView:(UICollectionView *)collectionView
     numberOfItemsInSection:(NSInteger)section {
    return (NSInteger)self.sections[(NSUInteger)section].items.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView
                  cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    LGMarbleCardCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:[LGMarbleCardCell reuseID]
                                                                       forIndexPath:indexPath];
    LGHomeItem *item = [self itemAtIndexPath:indexPath];
    LGHomeSection *section = self.sections[(NSUInteger)indexPath.section];
    NSString *language = LGLanguageManager.sharedManager.languageCode;

    NSString *subtitle = section.isHero
        ? [item subtitleForLanguage:language]
        : [self.categoriesByID[item.categoryID] nameForLanguage:language];
    [cell configureWithSymbolName:item.symbolName
                       titleGreek:item.titleGreek
                         subtitle:subtitle
                             hero:section.isHero
                             seed:indexPath.section * 10 + indexPath.item];

    switch (item.kind) {
        case LGHomeItemKindSentences: cell.accessibilityIdentifier = @"home.tile.sentences"; break;
        case LGHomeItemKindTranslate: cell.accessibilityIdentifier = @"home.tile.translate"; break;
        case LGHomeItemKindAlphabet: cell.accessibilityIdentifier = @"home.tile.alphabet"; break;
        case LGHomeItemKindCategory:
            cell.accessibilityIdentifier = [NSString stringWithFormat:@"home.tile.%@", item.categoryID];
            break;
    }

    // Hold a card to hear its Greek name.
    NSString *spoken = item.titleGreek;
    __weak typeof(self) weakSelf = self;
    cell.onHold = ^{
        weakSelf.selectionSuppressedUntil = CFAbsoluteTimeGetCurrent() + 3600; // until the finger lifts
        [LGSpeechService.sharedService speakText:spoken];
    };
    cell.onHoldEnded = ^{
        // The lift that ends a hold would register as a tap; swallow it.
        weakSelf.selectionSuppressedUntil = CFAbsoluteTimeGetCurrent() + 0.4;
    };
    return cell;
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView
           viewForSupplementaryElementOfKind:(NSString *)kind
                                 atIndexPath:(NSIndexPath *)indexPath {
    LGChapterHeaderView *header =
        [collectionView dequeueReusableSupplementaryViewOfKind:kind
                                           withReuseIdentifier:@"LGChapterHeader"
                                                  forIndexPath:indexPath];
    LGHomeSection *section = self.sections[(NSUInteger)indexPath.section];
    NSString *language = LGLanguageManager.sharedManager.languageCode;
    [header configureWithTitleGreek:section.titleGreek ?: @""
                           subtitle:[section subtitleForLanguage:language]];
    header.accessibilityIdentifier = [NSString stringWithFormat:@"home.chapter.%ld", (long)indexPath.section];
    return header;
}

#pragma mark - UICollectionViewDelegate

- (BOOL)collectionView:(UICollectionView *)collectionView
    shouldSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    return CFAbsoluteTimeGetCurrent() >= self.selectionSuppressedUntil;
}

- (void)collectionView:(UICollectionView *)collectionView
    didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    LGHomeItem *item = [self itemAtIndexPath:indexPath];
    UIViewController *destination = nil;
    switch (item.kind) {
        case LGHomeItemKindSentences:
            destination = [[LGSentenceBuilderViewController alloc] init];
            break;
        case LGHomeItemKindTranslate:
            destination = [[LGTranslateViewController alloc] init];
            break;
        case LGHomeItemKindAlphabet:
            destination = [[LGAlphabetViewController alloc] init];
            break;
        case LGHomeItemKindCategory: {
            LGCategory *category = self.categoriesByID[item.categoryID];
            if (category) destination = [[LGWordListViewController alloc] initWithCategory:category];
            break;
        }
    }
    if (destination) {
        [self.navigationController pushViewController:destination animated:YES];
    }
}

@end
