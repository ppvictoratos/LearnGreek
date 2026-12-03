#import "LGSentenceBuilderViewController.h"
#import "LGDataStore.h"
#import "LGLanguageManager.h"
#import "LGSpeechService.h"
#import "LGThemeManager.h"
#import "LGWord.h"
#import "LGWordCell.h"
#import "LGSentence.h"
#import "LGSentenceEditModalViewController.h"
#import "LGFavoritesViewController.h"
#import "LearnGreek-Swift.h"
#import <AVFoundation/AVFoundation.h>


static NSString *const LGSavedSentenceCellID = @"LGSavedSentenceCell";

@interface LGSentenceBuilderViewController () <UITableViewDataSource, UITableViewDelegate,
                                               LGSentenceEditDelegate>
@property (nonatomic, strong) AVAudioPlayer *flushPlayer;
@property (nonatomic, assign) BOOL suppressSentenceReload;
@property (nonatomic, copy) NSArray<NSString *> *saved;
@property (nonatomic, copy) NSArray<LGSentence *> *savedSentences;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIButton *favoritesButton;
@property (nonatomic, strong) UIStackView *actionBar;
@end

@implementation LGSentenceBuilderViewController

+ (NSDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *)localizedStrings {
    return @{
        @"savedHeader" : @{
            @"en" : @"Saved sentences", @"es" : @"Frases guardadas", @"it" : @"Frasi salvate",
            @"fr" : @"Phrases enregistrées", @"yue" : @"已儲句子",
        },
        @"emptyState" : @{
            @"en" : @"Build sentences from your favorites.",
            @"es" : @"Crea frases con tus favoritos.",
            @"it" : @"Crea frasi con i tuoi preferiti.",
            @"fr" : @"Compose des phrases avec tes favoris.",
            @"yue" : @"用你嘅最愛字詞組句子。",
        },
        @"flushTitle" : @{
            @"en" : @"Flush all data?",
            @"es" : @"¿Eliminar todos los datos?",
            @"it" : @"Svuotare tutti i dati?",
            @"fr" : @"Vider toutes les données?",
        },
        @"flushMessage" : @{
            @"en" : @"Deletes all sentences, translations and favorites. Cannot be undone.",
            @"es" : @"Elimina todas las frases, traducciones y favoritos. No se puede deshacer.",
            @"it" : @"Elimina tutte le frasi, le traduzioni e i preferiti. Non è possibile annullare.",
            @"fr" : @"Supprime toutes les phrases, traductions et favoris. Impossible à annuler.",
        },
        @"flushButton" : @{
            @"en" : @"Flush",
            @"es" : @"Eliminar",
            @"it" : @"Svuotare",
            @"fr" : @"Vider",
        },
    };
}

+ (NSString *)string:(NSString *)key {
    NSDictionary *entry = [self localizedStrings][key];
    return entry[LGLanguageManager.sharedManager.languageCode] ?: entry[@"en"];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Προτάσεις";
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 64;
    self.tableView.accessibilityIdentifier = @"sentence.table";
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.tableView registerClass:[UITableViewCell class]
           forCellReuseIdentifier:LGSavedSentenceCellID];
    [self.view addSubview:self.tableView];

    // Favorites is the way in to chaining sentences: a labeled bar at the
    // bottom, so it never replaces the back button. (Translating happens on
    // its own screen from home.)
    self.favoritesButton = [self barButtonWithTitle:@"Favorites"
                                             symbol:@"star.fill"
                                         identifier:@"sentence.favorites"
                                             action:@selector(showFavorites)];
    self.actionBar = [[UIStackView alloc] initWithArrangedSubviews:@[ self.favoritesButton ]];
    self.actionBar.axis = UILayoutConstraintAxisHorizontal;
    self.actionBar.distribution = UIStackViewDistributionFillEqually;
    self.actionBar.spacing = 12;
    self.actionBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.actionBar];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.actionBar.topAnchor],
        [self.actionBar.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [self.actionBar.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [self.actionBar.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-8],
        [self.actionBar.heightAnchor constraintEqualToConstant:48],
    ]];

    UIBarButtonItem *deleteButton =
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"toilet"]
                                        style:UIBarButtonItemStylePlain
                                       target:self
                                       action:@selector(deleteAllSentences)];
    deleteButton.tintColor = [UIColor systemRedColor];
    self.navigationItem.rightBarButtonItem = deleteButton;


    [self reloadData];
    [self applyTheme];

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self
               selector:@selector(sentencesDidChange)
                   name:LGSentencesDidChangeNotification
                 object:nil];
    [center addObserver:self
               selector:@selector(applyTheme)
                   name:LGThemeDidChangeNotification
                 object:nil];
}

- (UIButton *)barButtonWithTitle:(NSString *)title
                         symbol:(NSString *)symbol
                     identifier:(NSString *)identifier
                         action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    button.accessibilityIdentifier = identifier;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)showFavorites {
    [self.navigationController pushViewController:[[LGFavoritesViewController alloc] init]
                                         animated:YES];
}

- (void)sentencesDidChange {
    if (!self.suppressSentenceReload) {
        [self reloadData];
    }
}

- (void)reloadData {
    self.saved = LGDataStore.sharedStore.savedSentences;
    NSArray *retrieved = LGDataStore.sharedStore.savedSentencesWithIcons;
    NSLog(@"DEBUG: retrieved savedSentencesWithIcons class=%@, isArray=%d, isString=%d",
          [retrieved class],
          [retrieved isKindOfClass:[NSArray class]],
          [retrieved isKindOfClass:[NSString class]]);
    self.savedSentences = retrieved;
    [self.tableView reloadData];
    [self updateEmptyState];
}

- (void)updateEmptyState {
    if (self.savedSentences.count > 0) {
        self.tableView.backgroundView = nil;
        return;
    }
    UILabel *empty = [[UILabel alloc] init];
    empty.text = [[self class] string:@"emptyState"];
    empty.numberOfLines = 0;
    empty.textAlignment = NSTextAlignmentCenter;
    empty.font = [LGThemeManager.sharedManager fontOfSize:17 weight:UIFontWeightRegular];
    empty.textColor = LGThemeManager.sharedManager.secondaryTextColor;
    empty.accessibilityIdentifier = @"sentence.emptyState";
    self.tableView.backgroundView = empty;
}

- (void)deleteAllSentences {
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:[[self class] string:@"flushTitle"]
                                            message:[[self class] string:@"flushMessage"]
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:[[self class] string:@"flushButton"]
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *action) {
        // Snapshot first: this is what gets flushed away.
        UIView *stage = self.navigationController.view ?: self.view;
        UIView *snapshot = [stage snapshotViewAfterScreenUpdates:NO];
        [LGDataStore.sharedStore deleteAllSentences];
        [self reloadData];
        [self playFlushFeedbackWithSnapshot:snapshot];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)sendSentenceToHomeAnimatingFromView:(UIView *)rowView completion:(void (^)(void))completion {
    CGRect frame = [rowView convertRect:rowView.bounds toView:self.view];
    UIView *ghost = [rowView snapshotViewAfterScreenUpdates:NO];
    ghost.frame = frame;
    [self.view addSubview:ghost];
    CGPoint exit = CGPointMake(-CGRectGetWidth(frame), CGRectGetMidY(frame));
    [UIView animateKeyframesWithDuration:0.6 delay:0 options:0 animations:^{
        [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:0.3 animations:^{
            ghost.transform = CGAffineTransformMakeScale(1.0, 0.7);
        }];
        [UIView addKeyframeWithRelativeStartTime:0.3 relativeDuration:0.7 animations:^{
            ghost.center = exit;
            ghost.transform = CGAffineTransformMakeScale(0.05, 0.4);
            ghost.alpha = 0;
        }];
    } completion:^(BOOL finished) {
        [ghost removeFromSuperview];
        completion();
    }];
}

- (BOOL)outputIsBuiltIn {
    for (AVAudioSessionPortDescription *port in [AVAudioSession sharedInstance].currentRoute.outputs) {
        BOOL builtIn = [port.portType isEqualToString:AVAudioSessionPortBuiltInSpeaker]
            || [port.portType isEqualToString:AVAudioSessionPortBuiltInReceiver];
        if (!builtIn) {
            return NO;
        }
    }
    return YES;
}

- (void)playFlushFeedbackWithSnapshot:(UIView *)snapshot {
    NSURL *soundURL = [[NSBundle mainBundle] URLForResource:@"flush" withExtension:@"wav"];
    if (soundURL && [self outputIsBuiltIn]) {
        [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryAmbient error:nil];
        self.flushPlayer = [[AVAudioPlayer alloc] initWithContentsOfURL:soundURL error:nil];
        self.flushPlayer.volume = 0.35;
        [self.flushPlayer play];
    }
    // Take over the whole screen, nav bar included.
    UIView *stage = self.navigationController.view ?: self.view;
    [LGFlushAnimator flushInView:stage snapshot:snapshot completion:nil];
}

- (void)applyTheme {
    LGThemeManager *theme = LGThemeManager.sharedManager;
    self.view.backgroundColor = theme.backgroundColor;
    self.tableView.backgroundColor = [UIColor clearColor]; // one marble for the whole screen, no seams
    self.favoritesButton.tintColor = theme.accentColor;
    self.tableView.separatorColor = theme.separatorColor;
    [self.tableView reloadData];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.savedSentences.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.savedSentences.count > 0 ? [[self class] string:@"savedHeader"] : nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:LGSavedSentenceCellID forIndexPath:indexPath];
    LGSentence *sentence = self.savedSentences[(NSUInteger)indexPath.row];
    LGThemeManager *theme = LGThemeManager.sharedManager;
    cell.backgroundColor = [UIColor clearColor];
    cell.textLabel.text = sentence.text;
    cell.textLabel.textColor = theme.primaryTextColor;
    cell.textLabel.font = [theme fontOfSize:18 weight:UIFontWeightMedium];
    cell.imageView.image = [UIImage systemImageNamed:sentence.iconSymbolName];
    cell.imageView.tintColor = theme.accentColor;
    return cell;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    UITableViewHeaderFooterView *header = (UITableViewHeaderFooterView *)view;
    header.backgroundView = [[UIView alloc] init];   // clear: let the marble through
    header.textLabel.textColor = LGThemeManager.sharedManager.secondaryTextColor;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    LGSentence *sentence = self.savedSentences[(NSUInteger)indexPath.row];
    [LGSpeechService.sharedService speakText:sentence.text];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return YES;
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
    leadingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    UIContextualAction *addAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
                                                                             title:@"Home"
                                                                           handler:^(UIContextualAction *action, UIView *sourceView, void (^completionHandler)(BOOL)) {
        LGSentence *sentence = self.savedSentences[indexPath.row];
        NSUInteger savedBefore = self.savedSentences.count;
        sourceView.hidden = YES;
        [self sendSentenceToHomeAnimatingFromView:sourceView completion:^{
            self.suppressSentenceReload = YES;
            [[LGDataStore sharedStore] addSentenceToHomeScreen:sentence];
            self.suppressSentenceReload = NO;
            NSArray<LGSentence *> *updated = LGDataStore.sharedStore.savedSentencesWithIcons;
            if (updated.count + 1 == savedBefore) {
                self.savedSentences = updated;
                [self.tableView deleteRowsAtIndexPaths:@[indexPath]
                                      withRowAnimation:UITableViewRowAnimationTop];
            } else {
                [self reloadData];
            }
            completionHandler(YES);
        }];
    }];

    addAction.backgroundColor = [UIColor systemGreenColor];
    addAction.image = [UIImage systemImageNamed:@"plus"];

    UISwipeActionsConfiguration *config = [UISwipeActionsConfiguration configurationWithActions:@[addAction]];
    config.performsFirstActionWithFullSwipe = NO;
    return config;
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
    trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    UIContextualAction *deleteAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                               title:@"Delete"
                                                                             handler:^(UIContextualAction *action, UIView *sourceView, void (^completionHandler)(BOOL)) {
        LGSentence *sentence = self.savedSentences[(NSUInteger)indexPath.row];
        [LGDataStore.sharedStore deleteSentenceWithID:sentence];
        [self reloadData];
        completionHandler(YES);
    }];

    UISwipeActionsConfiguration *config = [UISwipeActionsConfiguration configurationWithActions:@[deleteAction]];
    config.performsFirstActionWithFullSwipe = NO;
    return config;
}

#pragma mark - Sentence Interactions

- (void)sentenceTapped:(UITapGestureRecognizer *)gesture {
    CGPoint location = [gesture locationInView:self.tableView];
    NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:location];
    if (indexPath) {
        LGSentence *sentence = self.savedSentences[(NSUInteger)indexPath.row];
        [LGSpeechService.sharedService speakText:sentence.text];
    }
}

- (void)sentenceSwipedRight:(UISwipeGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateRecognized) return;
    CGPoint location = [gesture locationInView:self.tableView];
    NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:location];
    if (indexPath && indexPath.row < (NSInteger)self.savedSentences.count) {
        LGSentence *sentence = self.savedSentences[(NSUInteger)indexPath.row];
        [self showEditModalForSentence:sentence];
    }
}

- (void)showEditModalForSentence:(LGSentence *)sentence {
    LGSentenceEditModalViewController *editVC = [[LGSentenceEditModalViewController alloc]
        initWithSentence:sentence];
    editVC.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:editVC];
    nav.modalPresentationStyle = UIModalPresentationFormSheet;
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)sentenceDidUpdate:(LGSentence *)sentence {
    [self reloadData];
}

- (void)sentenceDidDelete:(LGSentence *)sentence {
    [self reloadData];
}

@end
