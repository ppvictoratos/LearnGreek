#import "LGTranslateViewController.h"
#import "LGDataStore.h"
#import "LGLanguageManager.h"
#import "LGPhraseCell.h"
#import "LGSpeechService.h"
#import "LGThemeManager.h"
#import "LGTranslationEntry.h"
#import "LGTranslationService.h"
#import "LearnGreek-Swift.h"

@interface LGTranslateViewController () <UITextFieldDelegate, UITableViewDataSource, UITableViewDelegate,
                                         LGPhraseCellDelegate>
@property (nonatomic, strong) UITextField *inputField;
@property (nonatomic, strong) UIButton *goButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, copy) NSArray<LGTranslationEntry *> *entries;
@property (nonatomic, strong) id appleTranslator; // LGAppleTranslator on iOS 18+
@end

@implementation LGTranslateViewController

+ (NSDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *)localizedStrings {
    return @{
        @"empty" : @{
            @"en" : @"Translate a word or phrase, then star the ones to keep.",
            @"es" : @"Traduce una palabra o frase y marca con estrella las que quieras guardar.",
            @"it" : @"Traduci una parola o frase e segna con la stella quelle da tenere.",
            @"fr" : @"Traduis un mot ou une phrase, puis étoile ceux à garder.",
            @"yue" : @"翻譯一個字或一句，再撳星儲起心愛嘅。",
        },
        @"failed" : @{
            @"en" : @"Couldn't translate. If Greek is still downloading, try again in a moment.",
            @"es" : @"No se pudo traducir. Si el griego aún se descarga, inténtalo de nuevo en un momento.",
            @"it" : @"Impossibile tradurre. Se il greco si sta ancora scaricando, riprova tra poco.",
            @"fr" : @"Traduction impossible. Si le grec se télécharge encore, réessaie dans un instant.",
            @"yue" : @"翻譯唔到。如果希臘文仲喺度下載，請稍後再試。",
        },
    };
}

+ (NSString *)string:(NSString *)key {
    NSDictionary *entry = [self localizedStrings][key];
    return entry[LGLanguageManager.sharedManager.languageCode] ?: entry[@"en"];
}

#pragma mark - Lifecycle

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Μετάφραση";

    self.inputField = [[UITextField alloc] init];
    self.inputField.returnKeyType = UIReturnKeyGo;
    self.inputField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.inputField.delegate = self;
    self.inputField.accessibilityIdentifier = @"translate.input";
    self.inputField.layer.cornerRadius = 12;
    self.inputField.layer.borderWidth = 1;
    self.inputField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 14, 10)];
    self.inputField.leftViewMode = UITextFieldViewModeAlways;

    self.goButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.goButton setTitle:@"Translate →" forState:UIControlStateNormal];
    self.goButton.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    self.goButton.accessibilityIdentifier = @"translate.go";
    [self.goButton addTarget:self action:@selector(runTranslation) forControlEvents:UIControlEventTouchUpInside];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.spinner.hidesWhenStopped = YES;
    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.font = [UIFont systemFontOfSize:14];
    self.statusLabel.textColor = [UIColor systemRedColor];
    self.statusLabel.accessibilityIdentifier = @"translate.status";

    UIStackView *header = [[UIStackView alloc]
        initWithArrangedSubviews:@[ self.inputField, self.goButton, self.spinner, self.statusLabel ]];
    header.axis = UILayoutConstraintAxisVertical;
    header.spacing = 8;
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:header];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 72;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.tableView.accessibilityIdentifier = @"translate.table";
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.tableView registerClass:[LGPhraseCell class] forCellReuseIdentifier:[LGPhraseCell reuseIdentifier]];
    [self.view addSubview:self.tableView];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [header.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
        [header.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [header.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [self.inputField.heightAnchor constraintEqualToConstant:50],
        [self.goButton.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [self.tableView.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:8],
        [self.tableView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(reloadData) name:LGTranslationsDidChangeNotification object:nil];
    [center addObserver:self selector:@selector(applyTheme) name:LGThemeDidChangeNotification object:nil];

    if (@available(iOS 18.0, *)) {
        LGAppleTranslator *translator = [[LGAppleTranslator alloc] init];
        [translator attachToViewController:self];
        self.appleTranslator = translator;
    }

    [self reloadData];
    [self applyTheme];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme {
    LGThemeManager *theme = LGThemeManager.sharedManager;
    self.view.backgroundColor = theme.backgroundColor;
    self.tableView.backgroundColor = [UIColor clearColor]; // one marble for the whole screen
    self.tableView.separatorColor = theme.separatorColor;
    self.inputField.backgroundColor = theme.cellColor;
    self.inputField.textColor = theme.primaryTextColor;
    self.inputField.font = [theme fontOfSize:18 weight:UIFontWeightRegular];
    self.inputField.tintColor = theme.accentColor;
    self.inputField.keyboardAppearance = theme.isDark ? UIKeyboardAppearanceDark : UIKeyboardAppearanceLight;
    self.inputField.layer.borderColor = [theme.accentColor colorWithAlphaComponent:0.6].CGColor;
    self.inputField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"What do you want to say?"
                                        attributes:@{ NSForegroundColorAttributeName : theme.secondaryTextColor }];
    self.goButton.tintColor = theme.accentColor;
    self.spinner.color = theme.secondaryTextColor;
    [self updateEmptyState];
    [self.tableView reloadData];
}

- (void)reloadData {
    self.entries = LGDataStore.sharedStore.translations;
    [self.tableView reloadData];
    [self updateEmptyState];
}

- (void)updateEmptyState {
    if (self.entries.count > 0) {
        self.tableView.backgroundView = nil;
        return;
    }
    UILabel *empty = [[UILabel alloc] init];
    empty.text = [[self class] string:@"empty"];
    empty.numberOfLines = 0;
    empty.textAlignment = NSTextAlignmentCenter;
    empty.font = [LGThemeManager.sharedManager fontOfSize:17 weight:UIFontWeightRegular];
    empty.textColor = LGThemeManager.sharedManager.secondaryTextColor;
    empty.accessibilityIdentifier = @"translate.empty";
    UIView *container = [[UIView alloc] init];
    empty.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:empty];
    [NSLayoutConstraint activateConstraints:@[
        [empty.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:32],
        [empty.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-32],
        [empty.topAnchor constraintEqualToAnchor:container.topAnchor constant:40],
    ]];
    self.tableView.backgroundView = container;
}

#pragma mark - Translating

- (void)runTranslation {
    NSString *phrase = [self.inputField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (phrase.length == 0) return;

    [self.inputField resignFirstResponder];
    self.statusLabel.text = nil;
    [self.spinner startAnimating];
    self.goButton.enabled = NO;

    void (^finish)(NSString *, NSError *) = ^(NSString *translation, NSError *error) {
        [self.spinner stopAnimating];
        self.goButton.enabled = YES;
        if (error || translation.length == 0) {
            self.statusLabel.text = [[self class] string:@"failed"];
            return;
        }
        [LGDataStore.sharedStore addTranslationWithGreek:translation english:phrase];
        self.inputField.text = nil;
        if (self.entries.count > 0) {
            [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]
                                  atScrollPosition:UITableViewScrollPositionTop
                                          animated:YES];
        }
    };

    if (@available(iOS 18.0, *)) {
        [(LGAppleTranslator *)self.appleTranslator translatePhrase:phrase
                                                        completion:^(NSString *translation, NSError *error) {
            finish(translation, error);
        }];
    } else {
        [[LGTranslationService sharedService] translatePhrase:phrase completion:finish];
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self runTranslation];
    return YES;
}

#pragma mark - Table

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.entries.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    LGPhraseCell *cell = [tableView dequeueReusableCellWithIdentifier:[LGPhraseCell reuseIdentifier]
                                                         forIndexPath:indexPath];
    cell.delegate = self;
    cell.accessibilityIdentifier = @"translate.row";
    [cell configureWithEntry:self.entries[(NSUInteger)indexPath.row] showsPlay:YES];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [LGSpeechService.sharedService speakText:self.entries[(NSUInteger)indexPath.row].greek];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
    trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    LGTranslationEntry *entry = self.entries[(NSUInteger)indexPath.row];
    UIContextualAction *delete =
        [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                title:@"Delete"
                                              handler:^(UIContextualAction *action, UIView *view, void (^done)(BOOL)) {
            [LGDataStore.sharedStore deleteTranslation:entry];
            done(YES);
        }];
    UISwipeActionsConfiguration *config = [UISwipeActionsConfiguration configurationWithActions:@[ delete ]];
    config.performsFirstActionWithFullSwipe = NO;
    return config;
}

#pragma mark - LGPhraseCellDelegate

- (LGTranslationEntry *)entryForCell:(LGPhraseCell *)cell {
    NSIndexPath *path = [self.tableView indexPathForCell:cell];
    return path ? self.entries[(NSUInteger)path.row] : nil;
}

- (void)phraseCellDidTapFavorite:(LGPhraseCell *)cell {
    LGTranslationEntry *entry = [self entryForCell:cell];
    if (entry) [LGDataStore.sharedStore toggleFavoriteTranslation:entry];
}

- (void)phraseCellDidTapPlay:(LGPhraseCell *)cell {
    LGTranslationEntry *entry = [self entryForCell:cell];
    if (entry) [LGSpeechService.sharedService speakText:entry.greek];
}

@end
