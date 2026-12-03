#import "LGFavoritesViewController.h"
#import "LGDataStore.h"
#import "LGLanguageManager.h"
#import "LGSentence.h"
#import "LGSpeechService.h"
#import "LGThemeManager.h"
#import "LGWord.h"
#import "LGWordCell.h"

@interface LGFavoritesViewController () <UITableViewDataSource, UITableViewDelegate, LGWordCellDelegate>
@property (nonatomic, copy) NSArray<LGWord *> *favorites;
@property (nonatomic, strong) NSMutableArray<LGWord *> *chain;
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
            @"en" : @"Star words in the lists to find them here.",
            @"es" : @"Marca palabras con la estrella para verlas aquí.",
            @"it" : @"Segna parole con la stella per trovarle qui.",
            @"fr" : @"Étoile des mots pour les retrouver ici.",
            @"yue" : @"喺字表撳星，就會喺呢度見到。",
        },
        @"hint" : @{
            @"en" : @"Tap words to chain them.",
            @"es" : @"Toca palabras para encadenarlas.",
            @"it" : @"Tocca le parole per concatenarle.",
            @"fr" : @"Touche des mots pour les enchaîner.",
            @"yue" : @"撳字串埋一齊。",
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
    // Unstarring a word after chaining it must not erase the sentence in progress.
    [self.tableView reloadData];
    [self updateEmptyState];
}

- (void)updateEmptyState {
    if (self.favorites.count > 0) {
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

- (NSString *)chainText {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (LGWord *word in self.chain) [parts addObject:word.fullPhrase];
    return [parts componentsJoinedByString:@" "];
}

- (NSString *)chainPhonetic {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (LGWord *word in self.chain) {
        if (word.transliteration.length > 0) [parts addObject:word.transliteration];
    }
    return [parts componentsJoinedByString:@" "];
}

- (NSString *)chainTranslation {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (LGWord *word in self.chain) {
        NSString *english = [word translationForLanguage:@"en"];
        if (english.length > 0) [parts addObject:english];
    }
    return [parts componentsJoinedByString:@" "];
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
    // Back to the saved list so the new sentence is right there.
    if (self.navigationController.topViewController == self) {
        [self.navigationController popViewControllerAnimated:YES];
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
    self.tableView.backgroundColor = theme.backgroundColor;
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

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.favorites.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    LGWordCell *cell = [tableView dequeueReusableCellWithIdentifier:[LGWordCell reuseIdentifier]
                                                       forIndexPath:indexPath];
    LGWord *word = self.favorites[(NSUInteger)indexPath.row];
    cell.delegate = self;
    [cell configureWithWord:word favorite:[LGDataStore.sharedStore isFavorite:word]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [self.chain addObject:self.favorites[(NSUInteger)indexPath.row]];
    [self renderChain];
}

- (void)wordCellDidTapFavorite:(LGWordCell *)cell {
    NSIndexPath *indexPath = [self.tableView indexPathForCell:cell];
    if (!indexPath) return;
    [LGDataStore.sharedStore toggleFavorite:self.favorites[(NSUInteger)indexPath.row]];
}

@end
