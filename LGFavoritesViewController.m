#import "LGFavoritesViewController.h"
#import "LGDataStore.h"
#import "LGLanguageManager.h"
#import "LGSentence.h"
#import "LGSentenceBuilderViewController.h"
#import "LGChainable.h"
#import "LGPhraseCell.h"
#import "LGTranslationEntry.h"
#import "LGSpeechService.h"
#import "LGThemeManager.h"
#import "LGWord.h"
#import "LGWordCell.h"

typedef NS_ENUM(NSInteger, LGFavoritesSectionKind) {
    LGFavoritesSectionPhrases = 0,
    LGFavoritesSectionWords = 1,
};

@interface LGFavoritesViewController () <UITableViewDataSource, UITableViewDelegate, LGWordCellDelegate,
                                         LGPhraseCellDelegate>
/// Starred words from the category lists.
@property (nonatomic, copy) NSArray<LGWord *> *favorites;
/// Starred translations from the translator.
@property (nonatomic, copy) NSArray<LGTranslationEntry *> *phrases;
/// Which groups are showing, in order. A group with nothing in it gets no section.
@property (nonatomic, copy) NSArray<NSNumber *> *sectionKinds;
@property (nonatomic, strong) NSMutableArray<id<LGChainable>> *chain;
@property (nonatomic, strong) UILabel *sentenceLabel;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIButton *saveButton;
@property (nonatomic, strong) UIButton *undoButton;
@property (nonatomic, strong) UIButton *clearButton;
@property (nonatomic, strong) UITableView *tableView;
@end

@implementation LGFavoritesViewController

+ (NSDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *)localizedStrings {
    return @{
        @"empty" : @{
            @"en" : @"Star words and translated phrases to find them here.",
            @"es" : @"Marca palabras y frases traducidas para verlas aquí.",
            @"it" : @"Segna parole e frasi tradotte per trovarle qui.",
            @"fr" : @"Étoile des mots et des phrases traduites pour les retrouver ici.",
            @"yue" : @"喺字表同翻譯度撳星，就會喺呢度見到。",
        },
        @"hint" : @{
            @"en" : @"Tap words or phrases to chain them.",
            @"es" : @"Toca palabras o frases para encadenarlas.",
            @"it" : @"Tocca parole o frasi per concatenarle.",
            @"fr" : @"Touche des mots ou des phrases pour les enchaîner.",
            @"yue" : @"撳字或句串埋一齊。",
        },
        @"phrasesHeader" : @{
            @"en" : @"Phrases", @"es" : @"Frases", @"it" : @"Frasi", @"fr" : @"Phrases", @"yue" : @"句子",
        },
        @"wordsHeader" : @{
            @"en" : @"Words", @"es" : @"Palabras", @"it" : @"Parole", @"fr" : @"Mots", @"yue" : @"字詞",
        },
    };
}

+ (NSString *)string:(NSString *)key {
    NSDictionary *entry = [self localizedStrings][key];
    return entry[LGLanguageManager.sharedManager.languageCode] ?: entry[@"en"];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Αγαπημένα";
    self.chain = [NSMutableArray array];

    self.sentenceLabel = [[UILabel alloc] init];
    self.sentenceLabel.numberOfLines = 0;
    self.sentenceLabel.accessibilityIdentifier = @"sentence.chain";

    self.playButton = [self buttonWithSymbol:@"play.circle.fill" identifier:@"sentence.play"
                                      action:@selector(playChain)];
    self.saveButton = [self buttonWithSymbol:@"bookmark.circle.fill" identifier:@"sentence.save"
                                      action:@selector(saveChain)];
    self.undoButton = [self buttonWithSymbol:@"delete.left" identifier:@"sentence.undo"
                                      action:@selector(undoLastWord)];
    self.clearButton = [self buttonWithSymbol:@"trash.circle" identifier:@"sentence.clear"
                                       action:@selector(clearChain)];
    UIStackView *buttons = [[UIStackView alloc] initWithArrangedSubviews:
        @[ self.playButton, self.saveButton, self.undoButton, self.clearButton ]];
    buttons.axis = UILayoutConstraintAxisHorizontal;
    buttons.distribution = UIStackViewDistributionFillEqually;

    UIStackView *panel =
        [[UIStackView alloc] initWithArrangedSubviews:@[ self.sentenceLabel, buttons ]];
    panel.axis = UILayoutConstraintAxisVertical;
    panel.spacing = 6;
    panel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:panel];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 64;
    self.tableView.accessibilityIdentifier = @"favorites.table";
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.tableView registerClass:[LGWordCell class]
           forCellReuseIdentifier:[LGWordCell reuseIdentifier]];
    [self.tableView registerClass:[LGPhraseCell class]
           forCellReuseIdentifier:[LGPhraseCell reuseIdentifier]];
    [self.view addSubview:self.tableView];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [panel.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
        [panel.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [panel.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [self.tableView.topAnchor constraintEqualToAnchor:panel.bottomAnchor constant:8],
        [self.tableView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(reloadData)
                   name:LGFavoritesDidChangeNotification object:nil];
    [center addObserver:self selector:@selector(reloadData)
                   name:LGTranslationsDidChangeNotification object:nil];
    [center addObserver:self selector:@selector(applyTheme)
                   name:LGThemeDidChangeNotification object:nil];

    [self reloadData];
    [self renderChain];
    [self applyTheme];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIButton *)buttonWithSymbol:(NSString *)symbol identifier:(NSString *)identifier action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    button.accessibilityIdentifier = identifier;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    return button;
}

- (void)reloadData {
    self.favorites = LGDataStore.sharedStore.favoriteWords;
    self.phrases = LGDataStore.sharedStore.favoriteTranslations;
    NSMutableArray<NSNumber *> *kinds = [NSMutableArray array];
    if (self.phrases.count > 0) [kinds addObject:@(LGFavoritesSectionPhrases)];
    if (self.favorites.count > 0) [kinds addObject:@(LGFavoritesSectionWords)];
    self.sectionKinds = kinds;
    // Unstarring a word after chaining it must not erase the sentence in progress.
    [self.tableView reloadData];
    [self updateEmptyState];
}

- (void)updateEmptyState {
    if (self.sectionKinds.count > 0) {
        self.tableView.backgroundView = nil;
        return;
    }
    UILabel *empty = [[UILabel alloc] init];
    empty.text = [[self class] string:@"empty"];
    empty.numberOfLines = 0;
    empty.textAlignment = NSTextAlignmentCenter;
    empty.font = [LGThemeManager.sharedManager fontOfSize:17 weight:UIFontWeightRegular];
    empty.textColor = LGThemeManager.sharedManager.secondaryTextColor;
    empty.accessibilityIdentifier = @"favorites.emptyState";
    self.tableView.backgroundView = empty;
}

#pragma mark - Chain

/// Joins one facet of every chained item, skipping the ones that have none.
- (NSString *)joinedChain:(NSString *(^)(id<LGChainable> item))facet {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (id<LGChainable> item in self.chain) {
        NSString *part = facet(item);
        if (part.length > 0) [parts addObject:part];
    }
    return [parts componentsJoinedByString:@" "];
}

- (NSString *)chainText {
    return [self joinedChain:^NSString *(id<LGChainable> item) { return item.chainText; }];
}

- (NSString *)chainPhonetic {
    return [self joinedChain:^NSString *(id<LGChainable> item) { return item.chainPhonetic; }];
}

- (NSString *)chainTranslation {
    return [self joinedChain:^NSString *(id<LGChainable> item) { return item.chainTranslation; }];
}

- (void)renderChain {
    BOOL hasWords = self.chain.count > 0;
    self.sentenceLabel.text = hasWords ? [self chainText] : [[self class] string:@"hint"];
    self.sentenceLabel.textColor = hasWords ? LGThemeManager.sharedManager.primaryTextColor
                                            : LGThemeManager.sharedManager.secondaryTextColor;
    self.playButton.enabled = hasWords;
    self.saveButton.enabled = hasWords;
    self.undoButton.enabled = hasWords;
    self.clearButton.enabled = hasWords;
}

- (void)playChain {
    [LGSpeechService.sharedService speakText:[self chainText]];
}

- (void)saveChain {
    if (self.chain.count == 0) return;
    LGSentence *sentence = [[LGSentence alloc] initWithText:[self chainText]
                                             iconSymbolName:@"ellipsis.bubble"
                                                   phonetic:[self chainPhonetic]];
    sentence.translation = [self chainTranslation];
    [LGDataStore.sharedStore addSentence:sentence];
    [self clearChain];
    // Land on the saved list so the new sentence is right there. Favorites can be
    // opened from the Sentences screen (pop back to it) or straight from home
    // (swap in the Sentences screen so Back still returns home).
    UINavigationController *nav = self.navigationController;
    if (nav.topViewController == self) {
        NSMutableArray<UIViewController *> *stack = [nav.viewControllers mutableCopy];
        UIViewController *previous = stack.count > 1 ? stack[stack.count - 2] : nil;
        if ([previous isKindOfClass:[LGSentenceBuilderViewController class]]) {
            [nav popViewControllerAnimated:YES];
        } else {
            stack[stack.count - 1] = [[LGSentenceBuilderViewController alloc] init];
            [nav setViewControllers:stack animated:YES];
        }
    }
}

- (void)undoLastWord {
    [self.chain removeLastObject];
    [self renderChain];
}

- (void)clearChain {
    [self.chain removeAllObjects];
    [self renderChain];
}

- (void)applyTheme {
    LGThemeManager *theme = LGThemeManager.sharedManager;
    self.view.backgroundColor = theme.backgroundColor;
    self.tableView.backgroundColor = [UIColor clearColor]; // one marble for the whole screen, no seams
    self.tableView.separatorColor = theme.separatorColor;
    self.sentenceLabel.font = [theme fontOfSize:20 weight:UIFontWeightSemibold];
    self.playButton.tintColor = theme.accentColor;
    self.saveButton.tintColor = theme.accentColor;
    self.undoButton.tintColor = theme.secondaryTextColor;
    self.clearButton.tintColor = theme.secondaryTextColor;
    [self renderChain];
    [self.tableView reloadData];
}

#pragma mark - UITableViewDataSource / Delegate

- (LGFavoritesSectionKind)kindForSection:(NSInteger)section {
    return (LGFavoritesSectionKind)self.sectionKinds[(NSUInteger)section].integerValue;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (NSInteger)self.sectionKinds.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [self kindForSection:section] == LGFavoritesSectionPhrases ? (NSInteger)self.phrases.count
                                                                      : (NSInteger)self.favorites.count;
}

/// Headers only appear when both groups are showing; a single group needs no label.
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.sectionKinds.count < 2) return nil;
    return [[self class] string:[self kindForSection:section] == LGFavoritesSectionPhrases ? @"phrasesHeader"
                                                                                           : @"wordsHeader"];
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    UITableViewHeaderFooterView *header = (UITableViewHeaderFooterView *)view;
    header.backgroundView = [[UIView alloc] init];   // clear: let the marble through
    header.textLabel.textColor = LGThemeManager.sharedManager.secondaryTextColor;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self kindForSection:indexPath.section] == LGFavoritesSectionPhrases) {
        LGPhraseCell *cell = [tableView dequeueReusableCellWithIdentifier:[LGPhraseCell reuseIdentifier]
                                                             forIndexPath:indexPath];
        cell.delegate = self;
        [cell configureWithEntry:self.phrases[(NSUInteger)indexPath.row] showsPlay:NO];
        return cell;
    }
    LGWordCell *cell = [tableView dequeueReusableCellWithIdentifier:[LGWordCell reuseIdentifier]
                                                       forIndexPath:indexPath];
    LGWord *word = self.favorites[(NSUInteger)indexPath.row];
    cell.delegate = self;
    [cell configureWithWord:word favorite:[LGDataStore.sharedStore isFavorite:word]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    id<LGChainable> item = [self kindForSection:indexPath.section] == LGFavoritesSectionPhrases
        ? self.phrases[(NSUInteger)indexPath.row]
        : self.favorites[(NSUInteger)indexPath.row];
    [self.chain addObject:item];
    [self renderChain];
}

- (void)wordCellDidTapFavorite:(LGWordCell *)cell {
    NSIndexPath *indexPath = [self.tableView indexPathForCell:cell];
    if (!indexPath) return;
    [LGDataStore.sharedStore toggleFavorite:self.favorites[(NSUInteger)indexPath.row]];
}

- (void)phraseCellDidTapFavorite:(LGPhraseCell *)cell {
    NSIndexPath *indexPath = [self.tableView indexPathForCell:cell];
    if (!indexPath) return;
    [LGDataStore.sharedStore toggleFavoriteTranslation:self.phrases[(NSUInteger)indexPath.row]];
}

@end
