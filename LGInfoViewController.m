#import "LGInfoViewController.h"
#import "LGLanguageManager.h"
#import "LGThemeManager.h"

@interface LGInfoViewController ()
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *blurbLabel;
@property (nonatomic, strong) UILabel *builtLabel;
@property (nonatomic, strong) UILabel *quoteLabel;
@property (nonatomic, strong) UILabel *quoteTranslationLabel;
@property (nonatomic, strong) UISwitch *pronunciationToggle;
@property (nonatomic, strong) UISwitch *translationToggle;
@property (nonatomic, strong) UILabel *darkModeLabel;
@property (nonatomic, strong) UISwitch *themeSwitch;
@property (nonatomic, strong) UILabel *languageLabel;
@property (nonatomic, strong) UIButton *languageButton;
@end

@implementation LGInfoViewController

+ (NSDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *)localizedStrings {
    return @{
        @"darkMode" : @{
            @"en" : @"Dark mode (black marble)",
            @"es" : @"Modo oscuro (mármol negro)",
            @"it" : @"Modalità scura (marmo nero)",
            @"fr" : @"Mode sombre (marbre noir)",
            @"yue" : @"深色模式（黑雲石）",
        },
        @"language" : @{
            @"en" : @"Language", @"es" : @"Idioma", @"it" : @"Lingua", @"fr" : @"Langue", @"yue" : @"語言",
        },
        @"blurb" : @{
            @"en" : @"Give yourself a schedule, then practice out loud.\n\n"
                    @"Tap a word to hear it. Star the ones worth keeping — the small grey "
                    @"word in front is its article, which tells you the gender.\n\n"
                    @"O (masculine) and H (feminine) are the articles you'll meet most; "
                    @"Το (neuter) is the third.\n\n"
                    @"Translate a word or phrase and star the ones worth keeping. In Προτάσεις, "
                    @"open Favorites to chain your starred words and phrases into a sentence. "
                    @"Play it, then tap the bookmark to save it. Saved sentences stay put — "
                    @"tap one to hear it again, swipe to delete.",
            @"es" : @"Date un horario y practica en voz alta.\n\n"
                    @"Toca una palabra para escucharla. Marca las que valga la pena guardar; "
                    @"la palabrita gris de delante es su artículo, que indica el género.\n\n"
                    @"Traduce una palabra o frase y marca con estrella las que valga la pena guardar. "
                    @"En Προτάσεις, abre Favoritos para encadenar tus palabras y frases marcadas. "
                    @"Reprodúcela y toca el marcador para guardarla. Las frases guardadas se "
                    @"quedan: tócalas para oírlas, deslízalas para borrarlas.",
            @"it" : @"Datti un programma, poi esercitati ad alta voce.\n\n"
                    @"Tocca una parola per ascoltarla. Aggiungi la stella a quelle da tenere; "
                    @"la paroletta grigia davanti è l'articolo, che indica il genere.\n\n"
                    @"Traduci una parola o frase e aggiungi la stella a quelle da tenere. "
                    @"In Προτάσεις, apri Preferiti per concatenare parole e frasi con la stella. "
                    @"Riproducila, poi tocca il segnalibro per salvarla. Le frasi salvate "
                    @"restano: toccale per riascoltarle, scorri per eliminarle.",
            @"fr" : @"Donne-toi un emploi du temps, puis pratique à voix haute.\n\n"
                    @"Touche un mot pour l'entendre. Étoile ceux qui valent la peine ; le petit "
                    @"mot gris devant est son article, qui indique le genre.\n\n"
                    @"Traduis un mot ou une phrase et étoile ceux qui valent la peine. "
                    @"Dans Προτάσεις, ouvre Favoris pour enchaîner tes mots et phrases étoilés. "
                    @"Écoute-la, puis touche le signet pour l'enregistrer. Les phrases "
                    @"enregistrées restent : touche pour réécouter, glisse pour supprimer.",
            @"yue" : @"為自己定個時間表，然後大聲練習。\n\n"
                     @"撳個字就聽到讀音。想留住嘅就撳星——前面嗰個細細灰色字係冠詞，"
                     @"話你知個字嘅性別。\n\n"
                     @"翻譯一個字或一句，再撳星儲起心愛嘅。喺 Προτάσεις 度開「最愛」，"
                     @"就可以將你加咗星嘅字同句串成一句。撳播放聽吓，再撳書籤儲起。"
                     @"儲低嘅句子會留喺度：撳一下再聽，掃走就刪除。",
        },
        @"built" : @{
            @"en" : @"Built with Objective-C, Swift and UIKit.\nNo ads. No tracking. No dependencies.\n"
                    @"Made by an independent developer learning Greek.",
            @"es" : @"Hecha con Objective-C, Swift y UIKit.\nSin anuncios. Sin rastreo. Sin dependencias.\n"
                    @"Creada por un desarrollador independiente que aprende griego.",
            @"it" : @"Costruita con Objective-C, Swift e UIKit.\nSenza pubblicità. Senza tracciamento. "
                    @"Senza dipendenze.\nCreata da uno sviluppatore indipendente che impara il greco.",
            @"fr" : @"Construite avec Objective-C, Swift et UIKit.\nSans publicité. Sans traçage. Sans "
                    @"dépendances.\nCréée par un développeur indépendant qui apprend le grec.",
            @"yue" : @"用 Objective-C、Swift 同 UIKit 打造。\n冇廣告。冇追蹤。冇依賴。\n"
                     @"由一位學緊希臘文嘅獨立開發者製作。",
        },
        @"quoteTranslation" : @{
            @"en" : @"We love beauty with simplicity. — Pericles",
            @"es" : @"Amamos la belleza con sencillez. — Pericles",
            @"it" : @"Amiamo la bellezza con semplicità. — Pericle",
            @"fr" : @"Nous aimons la beauté avec simplicité. — Périclès",
            @"yue" : @"我哋愛美，而不奢華。— 伯里克利",
        },
    };
}

+ (NSString *)string:(NSString *)key {
    NSDictionary *entry = [self localizedStrings][key];
    return entry[LGLanguageManager.sharedManager.languageCode] ?: entry[@"en"];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Βοήθεια";

    self.nameLabel = [[UILabel alloc] init];
    self.nameLabel.text = @"LearnGreek";
    self.nameLabel.textAlignment = NSTextAlignmentCenter;
    self.nameLabel.accessibilityIdentifier = @"credits.name";

    self.blurbLabel = [[UILabel alloc] init];
    self.blurbLabel.text = [[self class] string:@"blurb"];
    self.blurbLabel.numberOfLines = 0;
    self.blurbLabel.textAlignment = NSTextAlignmentCenter;
    self.blurbLabel.accessibilityIdentifier = @"info.blurb";

    self.builtLabel = [[UILabel alloc] init];
    self.builtLabel.text = [[self class] string:@"built"];
    self.builtLabel.numberOfLines = 0;
    self.builtLabel.textAlignment = NSTextAlignmentCenter;
    self.builtLabel.accessibilityIdentifier = @"credits.built";

    self.quoteLabel = [[UILabel alloc] init];
    // Pericles' funeral oration (Thucydides 2.40) — a fitting line for an app
    // that is deliberately plain.
    self.quoteLabel.text = @"Φιλοκαλοῦμεν μετ' εὐτελείας";
    self.quoteLabel.numberOfLines = 0;
    self.quoteLabel.textAlignment = NSTextAlignmentCenter;
    self.quoteLabel.accessibilityIdentifier = @"credits.quote";

    self.quoteTranslationLabel = [[UILabel alloc] init];
    self.quoteTranslationLabel.text = [[self class] string:@"quoteTranslation"];
    self.quoteTranslationLabel.numberOfLines = 0;
    self.quoteTranslationLabel.textAlignment = NSTextAlignmentCenter;
    self.quoteTranslationLabel.accessibilityIdentifier = @"credits.quoteTranslation";

    UILabel *pronunciationLabel = [[UILabel alloc] init];
    pronunciationLabel.text = @"Show Pronunciation";
    pronunciationLabel.textAlignment = NSTextAlignmentCenter;
    self.pronunciationToggle = [[UISwitch alloc] init];
    self.pronunciationToggle.on = [LGThemeManager sharedManager].showPronunciation;
    [self.pronunciationToggle addTarget:self action:@selector(pronunciationToggled) forControlEvents:UIControlEventValueChanged];
    UIStackView *pronunciationStack = [[UIStackView alloc] initWithArrangedSubviews:@[pronunciationLabel, self.pronunciationToggle]];
    pronunciationStack.axis = UILayoutConstraintAxisVertical;
    pronunciationStack.spacing = 8;
    pronunciationStack.alignment = UIStackViewAlignmentCenter;

    UILabel *translationLabel = [[UILabel alloc] init];
    translationLabel.text = @"Show Translation";
    translationLabel.textAlignment = NSTextAlignmentCenter;
    self.translationToggle = [[UISwitch alloc] init];
    self.translationToggle.on = [LGThemeManager sharedManager].showTranslation;
    self.translationToggle.accessibilityIdentifier = @"info.translationToggle";
    [self.translationToggle addTarget:self action:@selector(translationToggled) forControlEvents:UIControlEventValueChanged];
    UIStackView *translationStack = [[UIStackView alloc] initWithArrangedSubviews:@[translationLabel, self.translationToggle]];
    translationStack.axis = UILayoutConstraintAxisVertical;
    translationStack.spacing = 8;
    translationStack.alignment = UIStackViewAlignmentCenter;

    // Appearance and language live here so the home bar stays quiet.
    self.darkModeLabel = [[UILabel alloc] init];
    self.darkModeLabel.textAlignment = NSTextAlignmentCenter;
    self.themeSwitch = [[UISwitch alloc] init];
    self.themeSwitch.accessibilityIdentifier = @"info.themeSwitch";
    [self.themeSwitch addTarget:self action:@selector(themeToggled) forControlEvents:UIControlEventValueChanged];
    UIStackView *themeStack = [[UIStackView alloc] initWithArrangedSubviews:@[ self.darkModeLabel, self.themeSwitch ]];
    themeStack.axis = UILayoutConstraintAxisVertical;
    themeStack.spacing = 8;
    themeStack.alignment = UIStackViewAlignmentCenter;

    self.languageLabel = [[UILabel alloc] init];
    self.languageLabel.textAlignment = NSTextAlignmentCenter;
    self.languageButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.languageButton.accessibilityIdentifier = @"info.languageButton";
    [self.languageButton addTarget:self action:@selector(languageTapped) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *languageStack = [[UIStackView alloc] initWithArrangedSubviews:@[ self.languageLabel, self.languageButton ]];
    languageStack.axis = UILayoutConstraintAxisVertical;
    languageStack.spacing = 4;
    languageStack.alignment = UIStackViewAlignmentCenter;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        self.nameLabel, self.blurbLabel, themeStack, languageStack, pronunciationStack, translationStack,
        self.builtLabel, self.quoteLabel, self.quoteTranslationLabel
    ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 24;
    [stack setCustomSpacing:48 afterView:self.builtLabel];
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    // With the settings added this no longer fits one small screen, so it scrolls.
    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.accessibilityIdentifier = @"info.scroll";
    [self.view addSubview:scroll];
    [scroll addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:24],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-40],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:28],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-28],
    ]];

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(applyTheme) name:LGThemeDidChangeNotification object:nil];
    [center addObserver:self selector:@selector(refreshStrings) name:LGLanguageDidChangeNotification object:nil];

    [self refreshStrings];
    [self applyTheme];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)refreshStrings {
    self.blurbLabel.text = [[self class] string:@"blurb"];
    self.builtLabel.text = [[self class] string:@"built"];
    self.quoteTranslationLabel.text = [[self class] string:@"quoteTranslation"];
    self.darkModeLabel.text = [[self class] string:@"darkMode"];
    self.languageLabel.text = [[self class] string:@"language"];
    NSString *current = [LGLanguageManager displayNameForLanguageCode:LGLanguageManager.sharedManager.languageCode];
    [self.languageButton setTitle:[NSString stringWithFormat:@"%@  ▾", current] forState:UIControlStateNormal];
}

- (void)themeToggled {
    [[LGThemeManager sharedManager] toggleTheme];
}

- (void)languageTapped {
    UIAlertController *sheet =
        [UIAlertController alertControllerWithTitle:[[self class] string:@"language"]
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
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.languageButton;
    sheet.popoverPresentationController.sourceRect = self.languageButton.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)pronunciationToggled {
    [[LGThemeManager sharedManager] togglePronunciation];
}

- (void)translationToggled {
    [[LGThemeManager sharedManager] toggleTranslation];
}

- (void)applyTheme {
    LGThemeManager *theme = LGThemeManager.sharedManager;
    self.view.backgroundColor = theme.backgroundColor;
    self.nameLabel.textColor = theme.primaryTextColor;
    self.nameLabel.font = [theme fontOfSize:28 weight:UIFontWeightBold];
    self.blurbLabel.textColor = theme.primaryTextColor;
    self.blurbLabel.font = [theme fontOfSize:15 weight:UIFontWeightRegular];
    self.builtLabel.textColor = theme.secondaryTextColor;
    self.builtLabel.font = [theme fontOfSize:15 weight:UIFontWeightRegular];
    self.quoteLabel.textColor = theme.accentColor;
    self.quoteLabel.font = [theme fontOfSize:20 weight:UIFontWeightSemibold];
    self.quoteTranslationLabel.textColor = theme.secondaryTextColor;
    self.quoteTranslationLabel.font = [theme fontOfSize:14 weight:UIFontWeightRegular];
    self.pronunciationToggle.onTintColor = theme.accentColor;
    self.translationToggle.onTintColor = theme.accentColor;

    self.themeSwitch.on = theme.isDark;
    self.themeSwitch.onTintColor = theme.accentColor;
    self.darkModeLabel.textColor = theme.primaryTextColor;
    self.darkModeLabel.font = [theme fontOfSize:17 weight:UIFontWeightRegular];
    self.languageLabel.textColor = theme.primaryTextColor;
    self.languageLabel.font = [theme fontOfSize:17 weight:UIFontWeightRegular];
    self.languageButton.tintColor = theme.accentColor;
    self.languageButton.titleLabel.font = [theme fontOfSize:18 weight:UIFontWeightSemibold];
    // Changing the theme here must restyle this screen's own bar too.
    if (self.navigationController) {
        [theme applyToNavigationController:self.navigationController];
    }
}

@end
