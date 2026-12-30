#import "GomSettingsWindowController.h"
#import "GomEngine.h"
#import "GomRules.h"
#import "GomStrings.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface GomSettingsSpacer : NSView
@end

@implementation GomSettingsSpacer

- (instancetype)init {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        [self setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
        [self setContentCompressionResistancePriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
        [self.heightAnchor constraintEqualToConstant:1].active = YES;
    }
    return self;
}

@end

@interface GomCardView : NSView
@property (nonatomic, strong) NSStackView *contentStack;
@end

@implementation GomCardView

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        _contentStack = [NSStackView stackViewWithViews:@[]];
        _contentStack.translatesAutoresizingMaskIntoConstraints = NO;
        _contentStack.orientation = NSUserInterfaceLayoutOrientationVertical;
        _contentStack.alignment = NSLayoutAttributeLeading;
        _contentStack.spacing = 8;
        [self addSubview:_contentStack];

        [NSLayoutConstraint activateConstraints:@[
            [_contentStack.topAnchor constraintEqualToAnchor:self.topAnchor constant:12],
            [_contentStack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-12],
            [_contentStack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:14],
            [_contentStack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14],
        ]];
    }
    return self;
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect inset = NSInsetRect(self.bounds, 0.5, 0.5);
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:inset xRadius:11 yRadius:11];
    [NSColor.controlBackgroundColor setFill];
    [path fill];
    [NSColor.separatorColor setStroke];
    path.lineWidth = 0.5;
    [path stroke];
}

@end

@interface GomRuleTableView : NSTableView
@property (nonatomic, copy, nullable) void (^onDeleteKey)(void);
@end

@implementation GomRuleTableView

- (void)keyDown:(NSEvent *)event {
    NSString *chars = event.charactersIgnoringModifiers;
    if (chars.length == 1) {
        unichar ch = [chars characterAtIndex:0];
        if (ch == NSDeleteCharacter || ch == NSBackspaceCharacter || ch == NSDeleteFunctionKey) {
            if (self.onDeleteKey != nil && self.selectedRow >= 0) {
                self.onDeleteKey();
                return;
            }
        }
    }
    [super keyDown:event];
}

@end

@interface GomSettingsWindowController () <NSTableViewDataSource, NSTableViewDelegate>
@property (nonatomic, weak) GomEngine *engine;

@property (nonatomic, strong) NSSegmentedControl *tabs;
@property (nonatomic, strong) NSView *generalTab;
@property (nonatomic, strong) NSView *rulesTab;
@property (nonatomic, strong) NSTextField *feedbackLabel;

// General controls
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSButton *> *prefCheckboxes;
@property (nonatomic, strong) NSPopUpButton *shortcutMenu;
@property (nonatomic, strong) NSTextField *folderLabel;
@property (nonatomic, strong) NSButton *folderButton;
@property (nonatomic, strong) NSTextField *statsLabel;

// Automation controls
@property (nonatomic, strong) GomRuleTableView *appsTable;
@property (nonatomic, strong) NSTextField *appsEmptyLabel;
@property (nonatomic, strong) NSButton *removeAppButton;
@property (nonatomic, strong) NSArray<NSString *> *sortedAppIDs;

@property (nonatomic, strong) GomRuleTableView *processTable;
@property (nonatomic, strong) NSTextField *processEmptyLabel;
@property (nonatomic, strong) NSTextField *processField;
@property (nonatomic, strong) NSButton *removeProcessButton;
@property (nonatomic, strong) NSButton *jobsButton;
@end

@implementation GomSettingsWindowController

- (instancetype)initWithEngine:(GomEngine *)engine {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 468, 660)
                                                   styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
    window.title = T(@"gom — Réglages");
    window.releasedWhenClosed = NO;
    [window center];

    self = [super initWithWindow:window];
    if (self) {
        _engine = engine;
        _prefCheckboxes = [NSMutableDictionary dictionary];
        _sortedAppIDs = @[];
        [self buildUI];
        [self reloadRules];
        [self syncWithEngine];
    }
    return self;
}

#pragma mark - UI Helpers

- (NSTextField *)sectionTitle:(NSString *)title {
    NSTextField *label = [NSTextField labelWithString:title];
    label.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    return label;
}

- (NSTextField *)wrappingSecondaryLabel:(NSString *)text size:(CGFloat)size {
    NSTextField *label = [NSTextField wrappingLabelWithString:text];
    label.font = [NSFont systemFontOfSize:size];
    label.textColor = NSColor.secondaryLabelColor;
    label.maximumNumberOfLines = 0;
    [label setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                    forOrientation:NSLayoutConstraintOrientationHorizontal];
    return label;
}

- (NSView *)buildRuleTableContainer:(GomRuleTableView * _Nonnull * _Nonnull)outTable
                         emptyLabel:(NSTextField * _Nonnull * _Nonnull)outEmpty
                 accessibilityLabel:(NSString *)accessibilityLabel {
    GomRuleTableView *table = [[GomRuleTableView alloc] initWithFrame:NSZeroRect];
    table.headerView = nil;
    table.rowHeight = 22;
    table.intercellSpacing = NSMakeSize(0, 2);
    table.allowsMultipleSelection = NO;
    table.allowsEmptySelection = YES;
    table.usesAlternatingRowBackgroundColors = NO;
    table.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle;
    table.dataSource = self;
    table.delegate = self;
    table.accessibilityLabel = accessibilityLabel;

    NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"name"];
    col.resizingMask = NSTableColumnAutoresizingMask;
    [table addTableColumn:col];

    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.hasVerticalScroller = YES;
    scroll.autohidesScrollers = YES;
    scroll.borderType = NSBezelBorder;
    scroll.drawsBackground = YES;
    scroll.documentView = table;
    [scroll.heightAnchor constraintEqualToConstant:92].active = YES;

    NSTextField *empty = [NSTextField labelWithString:T(@"Liste vide")];
    empty.translatesAutoresizingMaskIntoConstraints = NO;
    empty.font = [NSFont systemFontOfSize:12];
    empty.textColor = NSColor.tertiaryLabelColor;

    NSView *wrapper = [NSView new];
    wrapper.translatesAutoresizingMaskIntoConstraints = NO;
    [wrapper addSubview:scroll];
    [wrapper addSubview:empty];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:wrapper.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:wrapper.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:wrapper.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:wrapper.trailingAnchor],
        [empty.centerXAnchor constraintEqualToAnchor:scroll.centerXAnchor],
        [empty.centerYAnchor constraintEqualToAnchor:scroll.centerYAnchor],
    ]];

    *outTable = table;
    *outEmpty = empty;
    return wrapper;
}

#pragma mark - Build Layout

- (void)buildUI {
    NSView *root = self.window.contentView;

    self.tabs = [NSSegmentedControl segmentedControlWithLabels:@[T(@"Général"), T(@"Automatismes")]
                                                  trackingMode:NSSegmentSwitchTrackingSelectOne
                                                        target:self
                                                        action:@selector(handleTabChange:)];
    self.tabs.translatesAutoresizingMaskIntoConstraints = NO;
    self.tabs.selectedSegment = 0;

    NSView *tabContainer = [NSView new];
    tabContainer.translatesAutoresizingMaskIntoConstraints = NO;

    self.generalTab = [self buildGeneralTab];
    self.rulesTab = [self buildRulesTab];
    self.rulesTab.hidden = YES;

    [tabContainer addSubview:self.generalTab];
    [tabContainer addSubview:self.rulesTab];

    self.feedbackLabel = [self wrappingSecondaryLabel:@"" size:11];
    self.feedbackLabel.translatesAutoresizingMaskIntoConstraints = NO;

    [root addSubview:self.tabs];
    [root addSubview:tabContainer];
    [root addSubview:self.feedbackLabel];

    [NSLayoutConstraint activateConstraints:@[
        [root.widthAnchor constraintGreaterThanOrEqualToConstant:460],

        [self.tabs.topAnchor constraintEqualToAnchor:root.topAnchor constant:14],
        [self.tabs.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],
        [self.tabs.widthAnchor constraintGreaterThanOrEqualToConstant:320],

        [tabContainer.topAnchor constraintEqualToAnchor:self.tabs.bottomAnchor constant:14],
        [tabContainer.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:18],
        [tabContainer.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-18],

        [self.generalTab.topAnchor constraintEqualToAnchor:tabContainer.topAnchor],
        [self.generalTab.leadingAnchor constraintEqualToAnchor:tabContainer.leadingAnchor],
        [self.generalTab.trailingAnchor constraintEqualToAnchor:tabContainer.trailingAnchor],
        [self.generalTab.bottomAnchor constraintLessThanOrEqualToAnchor:tabContainer.bottomAnchor],

        [self.rulesTab.topAnchor constraintEqualToAnchor:tabContainer.topAnchor],
        [self.rulesTab.leadingAnchor constraintEqualToAnchor:tabContainer.leadingAnchor],
        [self.rulesTab.trailingAnchor constraintEqualToAnchor:tabContainer.trailingAnchor],
        [self.rulesTab.bottomAnchor constraintLessThanOrEqualToAnchor:tabContainer.bottomAnchor],

        [self.feedbackLabel.topAnchor constraintEqualToAnchor:tabContainer.bottomAnchor constant:10],
        [self.feedbackLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:20],
        [self.feedbackLabel.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-20],
        [self.feedbackLabel.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-12],
        [self.feedbackLabel.heightAnchor constraintGreaterThanOrEqualToConstant:15],
    ]];
}

- (NSView *)buildGeneralTab {
    NSStackView *stack = [NSStackView stackViewWithViews:@[]];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 12;

    // 1. Behavior card
    NSTextField *behaviorTitle = [self sectionTitle:T(@"Fonctionnement")];
    GomCardView *behaviorCard = [GomCardView new];
    NSArray<NSString *> *ids = @[@"login", @"ac", @"low", @"clock", @"notify"];
    NSArray<NSString *> *names = @[
        T(@"Ouvrir gom à la connexion"),
        T(@"Garder le Mac éveillé uniquement sur secteur"),
        T(@"Autoriser la veille sous 20 % de batterie"),
        T(@"Afficher le temps restant dans la barre"),
        T(@"Me prévenir avant la fin de la minuterie"),
    ];
    for (NSUInteger i = 0; i < ids.count; i++) {
        NSButton *cb = [NSButton checkboxWithTitle:names[i] target:self action:@selector(handlePreferenceCheckbox:)];
        cb.identifier = ids[i];
        self.prefCheckboxes[ids[i]] = cb;
        [behaviorCard.contentStack addArrangedSubview:cb];
    }

    // 2. Shortcuts card
    NSTextField *shortcutsTitle = [self sectionTitle:T(@"Raccourcis")];
    GomCardView *shortcutsCard = [GomCardView new];
    NSTextField *toggleLabel = [NSTextField labelWithString:T(@"Activer ou désactiver")];
    toggleLabel.font = [NSFont systemFontOfSize:13];

    self.shortcutMenu = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.shortcutMenu.accessibilityLabel = T(@"Raccourci global");
    [self.shortcutMenu addItemWithTitle:T(@"Désactivé")];
    for (NSString *letter in GomShortcutLetters()) {
        [self.shortcutMenu addItemWithTitle:[@"⌥⌘ " stringByAppendingString:letter]];
    }
    self.shortcutMenu.target = self;
    self.shortcutMenu.action = @selector(handleShortcutChange:);
    [self.shortcutMenu.widthAnchor constraintGreaterThanOrEqualToConstant:156].active = YES;

    NSStackView *shortcutRow = [NSStackView stackViewWithViews:@[toggleLabel, [GomSettingsSpacer new], self.shortcutMenu]];
    shortcutRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    shortcutRow.alignment = NSLayoutAttributeCenterY;
    shortcutRow.spacing = 10;

    NSButton *quickToggle = [NSButton checkboxWithTitle:T(@"Clic gauche pour basculer, clic droit pour le menu")
                                                 target:self
                                                 action:@selector(handlePreferenceCheckbox:)];
    quickToggle.identifier = @"quick";
    quickToggle.font = [NSFont systemFontOfSize:12];
    self.prefCheckboxes[@"quick"] = quickToggle;

    [shortcutsCard.contentStack addArrangedSubview:shortcutRow];
    [shortcutsCard.contentStack addArrangedSubview:quickToggle];
    [shortcutRow.widthAnchor constraintEqualToAnchor:shortcutsCard.contentStack.widthAnchor].active = YES;

    // 3. Downloads card
    NSTextField *downloadsTitle = [self sectionTitle:T(@"Téléchargements")];
    GomCardView *downloadsCard = [GomCardView new];
    self.folderLabel = [NSTextField labelWithString:@""];
    self.folderLabel.font = [NSFont systemFontOfSize:13];
    self.folderLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [self.folderLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                               forOrientation:NSLayoutConstraintOrientationHorizontal];

    self.folderButton = [NSButton buttonWithTitle:T(@"Choisir…") target:self action:@selector(handleDownloadFolder:)];
    [self.folderButton setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSStackView *folderRow = [NSStackView stackViewWithViews:@[self.folderLabel, [GomSettingsSpacer new], self.folderButton]];
    folderRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    folderRow.alignment = NSLayoutAttributeCenterY;
    folderRow.spacing = 10;

    NSTextField *downloadDesc = [self wrappingSecondaryLabel:
        T(@"gom garde le Mac éveillé pendant les téléchargements détectés dans ce dossier. Après 2 min sans activité, elle autorise la veille.")
                                                        size:12];

    [downloadsCard.contentStack addArrangedSubview:folderRow];
    [downloadsCard.contentStack addArrangedSubview:downloadDesc];
    [folderRow.widthAnchor constraintEqualToAnchor:downloadsCard.contentStack.widthAnchor].active = YES;
    [downloadDesc.widthAnchor constraintEqualToAnchor:downloadsCard.contentStack.widthAnchor].active = YES;

    // 4. Stats card
    NSTextField *statsTitle = [self sectionTitle:T(@"Utilisation sur ce Mac")];
    GomCardView *statsCard = [GomCardView new];
    self.statsLabel = [NSTextField labelWithString:@""];
    self.statsLabel.font = [NSFont systemFontOfSize:12];

    NSButton *resetButton = [NSButton buttonWithTitle:T(@"Réinitialiser") target:self action:@selector(handleResetStats:)];
    [resetButton setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSStackView *statsRow = [NSStackView stackViewWithViews:@[self.statsLabel, [GomSettingsSpacer new], resetButton]];
    statsRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    statsRow.alignment = NSLayoutAttributeCenterY;
    statsRow.spacing = 10;

    [statsCard.contentStack addArrangedSubview:statsRow];
    [statsRow.widthAnchor constraintEqualToAnchor:statsCard.contentStack.widthAnchor].active = YES;

    NSArray<NSView *> *arranged = @[
        behaviorTitle, behaviorCard,
        shortcutsTitle, shortcutsCard,
        downloadsTitle, downloadsCard,
        statsTitle, statsCard,
    ];
    for (NSView *view in arranged) {
        [stack addArrangedSubview:view];
    }
    [stack setCustomSpacing:6 afterView:behaviorTitle];
    [stack setCustomSpacing:6 afterView:shortcutsTitle];
    [stack setCustomSpacing:6 afterView:downloadsTitle];
    [stack setCustomSpacing:6 afterView:statsTitle];

    [NSLayoutConstraint activateConstraints:@[
        [behaviorCard.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [shortcutsCard.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [downloadsCard.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [statsCard.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
    ]];

    return stack;
}

- (NSView *)buildRulesTab {
    NSStackView *stack = [NSStackView stackViewWithViews:@[]];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 12;

    // 1. Applications card
    GomCardView *appsCard = [GomCardView new];
    NSButton *appsCheckbox = [NSButton checkboxWithTitle:T(@"Applications ouvertes")
                                                  target:self
                                                  action:@selector(handlePreferenceCheckbox:)];
    appsCheckbox.identifier = @"apps";
    appsCheckbox.font = [NSFont boldSystemFontOfSize:14];
    self.prefCheckboxes[@"apps"] = appsCheckbox;

    NSTextField *appsSub = [self wrappingSecondaryLabel:T(@"Une seule application de la liste suffit.") size:12];

    GomRuleTableView *appsTable = nil;
    NSTextField *appsEmpty = nil;
    NSView *appsTableContainer = [self buildRuleTableContainer:&appsTable
                                                    emptyLabel:&appsEmpty
                                            accessibilityLabel:appsCheckbox.title];
    self.appsTable = appsTable;
    self.appsEmptyLabel = appsEmpty;
    __weak typeof(self) weakSelf = self;
    self.appsTable.onDeleteKey = ^{
        [weakSelf handleRemoveApp:nil];
    };

    NSButton *addAppButton = [NSButton buttonWithTitle:T(@"Choisir des applications…")
                                                target:self
                                                action:@selector(handleAddApp:)];
    self.removeAppButton = [NSButton buttonWithTitle:T(@"Retirer")
                                              target:self
                                              action:@selector(handleRemoveApp:)];
    self.removeAppButton.enabled = NO;

    NSStackView *appsButtons = [NSStackView stackViewWithViews:@[addAppButton, [GomSettingsSpacer new], self.removeAppButton]];
    appsButtons.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    appsButtons.alignment = NSLayoutAttributeCenterY;
    appsButtons.spacing = 8;

    [appsCard.contentStack addArrangedSubview:appsCheckbox];
    [appsCard.contentStack addArrangedSubview:appsSub];
    [appsCard.contentStack addArrangedSubview:appsTableContainer];
    [appsCard.contentStack addArrangedSubview:appsButtons];
    [appsSub.widthAnchor constraintEqualToAnchor:appsCard.contentStack.widthAnchor].active = YES;
    [appsTableContainer.widthAnchor constraintEqualToAnchor:appsCard.contentStack.widthAnchor].active = YES;
    [appsButtons.widthAnchor constraintEqualToAnchor:appsCard.contentStack.widthAnchor].active = YES;

    // 2. Processes card
    GomCardView *processCard = [GomCardView new];
    NSButton *processCheckbox = [NSButton checkboxWithTitle:T(@"Processus en cours")
                                                     target:self
                                                     action:@selector(handlePreferenceCheckbox:)];
    processCheckbox.identifier = @"process";
    processCheckbox.font = [NSFont boldSystemFontOfSize:14];
    self.prefCheckboxes[@"process"] = processCheckbox;

    NSTextField *processSub = [self wrappingSecondaryLabel:T(@"Nom exact, sensible à la casse. Aucun argument lu.") size:12];

    GomRuleTableView *processTable = nil;
    NSTextField *processEmpty = nil;
    NSView *processTableContainer = [self buildRuleTableContainer:&processTable
                                                       emptyLabel:&processEmpty
                                               accessibilityLabel:processCheckbox.title];
    self.processTable = processTable;
    self.processEmptyLabel = processEmpty;
    self.processTable.onDeleteKey = ^{
        [weakSelf handleRemoveProcess:nil];
    };

    self.processField = [NSTextField textFieldWithString:@""];
    self.processField.placeholderString = @"python3";
    self.processField.target = self;
    self.processField.action = @selector(handleAddProcess:);
    self.processField.accessibilityLabel = T(@"Nom du processus");
    [self.processField setContentHuggingPriority:NSLayoutPriorityDefaultLow
                                  forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSButton *addProcessButton = [NSButton buttonWithTitle:T(@"Ajouter")
                                                    target:self
                                                    action:@selector(handleAddProcess:)];
    self.removeProcessButton = [NSButton buttonWithTitle:T(@"Retirer")
                                                  target:self
                                                  action:@selector(handleRemoveProcess:)];
    self.removeProcessButton.enabled = NO;

    NSStackView *processInputRow = [NSStackView stackViewWithViews:@[
        self.processField, addProcessButton, self.removeProcessButton
    ]];
    processInputRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    processInputRow.alignment = NSLayoutAttributeCenterY;
    processInputRow.spacing = 8;

    self.jobsButton = [NSButton buttonWithTitle:T(@"Connecter gom-jobs…")
                                         target:self
                                         action:@selector(handleJobsFolder:)];
    NSTextField *jobsHint = [self wrappingSecondaryLabel:T(@"Lance gom-run --init, puis sélectionne ~/gom-jobs.") size:12];

    [processCard.contentStack addArrangedSubview:processCheckbox];
    [processCard.contentStack addArrangedSubview:processSub];
    [processCard.contentStack addArrangedSubview:processTableContainer];
    [processCard.contentStack addArrangedSubview:processInputRow];
    [processCard.contentStack addArrangedSubview:self.jobsButton];
    [processCard.contentStack addArrangedSubview:jobsHint];
    [processSub.widthAnchor constraintEqualToAnchor:processCard.contentStack.widthAnchor].active = YES;
    [processTableContainer.widthAnchor constraintEqualToAnchor:processCard.contentStack.widthAnchor].active = YES;
    [processInputRow.widthAnchor constraintEqualToAnchor:processCard.contentStack.widthAnchor].active = YES;
    [jobsHint.widthAnchor constraintEqualToAnchor:processCard.contentStack.widthAnchor].active = YES;

    // 3. Footer help text
    NSTextField *helpLabel = [self wrappingSecondaryLabel:
        T(@"Coche une catégorie et ajoute une règle. gom reste actif tant qu’une règle correspond. Un arrêt manuel suspend la détection jusqu’à la fin des activités en cours.")
                                                     size:12];

    [stack addArrangedSubview:appsCard];
    [stack addArrangedSubview:processCard];
    [stack addArrangedSubview:helpLabel];

    [NSLayoutConstraint activateConstraints:@[
        [appsCard.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [processCard.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [helpLabel.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
    ]];

    return stack;
}

#pragma mark - Presentation & Sync

- (void)presentWindow {
    [self.engine account];
    [self reloadRules];
    self.prefCheckboxes[@"login"].state = [self.engine isLoginItemEnabled] ? NSControlStateValueOn : NSControlStateValueOff;
    [self syncWithEngine];
    [NSApp activateIgnoringOtherApps:YES];
    [self.window makeKeyAndOrderFront:nil];
}

- (void)syncWithEngine {
    GomEngine *engine = self.engine;
    if (!engine) {
        return;
    }

    for (NSString *key in @[@"ac", @"low", @"clock", @"notify", @"quick", @"apps", @"process"]) {
        self.prefCheckboxes[key].state = [engine boolPref:key] ? NSControlStateValueOn : NSControlStateValueOff;
    }

    NSInteger idx = engine.shortcutIndex;
    if (idx >= 0 && idx < self.shortcutMenu.numberOfItems) {
        [self.shortcutMenu selectItemAtIndex:idx];
    }

    NSURL *folder = engine.downloadFolder;
    self.folderButton.title = folder ? T(@"Retirer") : T(@"Choisir…");
    self.folderButton.toolTip = folder.path;
    self.folderLabel.stringValue = folder ? folder.lastPathComponent : T(@"Aucun dossier sélectionné");

    self.jobsButton.title = engine.jobsFolder ? T(@"Déconnecter gom-jobs") : T(@"Connecter gom-jobs…");
    self.jobsButton.toolTip = engine.jobsFolder.path;

    self.statsLabel.stringValue = engine.statsText;
    self.feedbackLabel.stringValue = engine.feedbackMessage;
}

- (void)reloadRules {
    GomEngine *engine = self.engine;
    if (!engine) {
        return;
    }

    NSDictionary<NSString *, NSString *> *apps = engine.applications;
    self.sortedAppIDs = [apps.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        NSComparisonResult byName = [apps[a] localizedCaseInsensitiveCompare:apps[b]];
        return byName != NSOrderedSame ? byName : [a compare:b];
    }];

    [self.appsTable reloadData];
    [self.processTable reloadData];

    self.appsEmptyLabel.hidden = (self.sortedAppIDs.count > 0);
    self.processEmptyLabel.hidden = (engine.processes.count > 0);
    [self updateRemoveButtonStates];
}

- (void)updateRemoveButtonStates {
    self.removeAppButton.enabled = (self.appsTable.selectedRow >= 0 && (NSUInteger)self.appsTable.selectedRow < self.sortedAppIDs.count);
    self.removeProcessButton.enabled = (self.processTable.selectedRow >= 0 && (NSUInteger)self.processTable.selectedRow < self.engine.processes.count);
}

- (void)updateFeedback:(NSString *)message {
    self.feedbackLabel.stringValue = message ?: @"";
}

#pragma mark - Table View DataSource & Delegate

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    if (tableView == self.appsTable) {
        return (NSInteger)self.sortedAppIDs.count;
    }
    return (NSInteger)self.engine.processes.count;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    (void)tableColumn;
    NSTextField *cell = [tableView makeViewWithIdentifier:@"RuleCell" owner:self];
    if (!cell) {
        cell = [NSTextField labelWithString:@""];
        cell.identifier = @"RuleCell";
        cell.font = [NSFont systemFontOfSize:12];
        cell.lineBreakMode = NSLineBreakByTruncatingTail;
    }
    if (tableView == self.appsTable) {
        NSString *bundleID = self.sortedAppIDs[(NSUInteger)row];
        cell.stringValue = self.engine.applications[bundleID] ?: bundleID;
        cell.toolTip = bundleID;
    } else {
        NSString *name = self.engine.processes[(NSUInteger)row];
        cell.stringValue = name;
        cell.toolTip = name;
    }
    return cell;
}

- (void)tableViewSelectionDidChange:(NSNotification *)notification {
    (void)notification;
    [self updateRemoveButtonStates];
}

#pragma mark - Actions

- (void)handleTabChange:(NSSegmentedControl *)sender {
    BOOL showGeneral = (sender.selectedSegment == 0);
    self.generalTab.hidden = !showGeneral;
    self.rulesTab.hidden = showGeneral;
    [self.engine clearFeedback];
}

- (void)handlePreferenceCheckbox:(NSButton *)sender {
    NSString *key = sender.identifier;
    if ([key isEqualToString:@"login"]) {
        BOOL enabled = [self.engine setLoginItemEnabled:(sender.state == NSControlStateValueOn)];
        sender.state = enabled ? NSControlStateValueOn : NSControlStateValueOff;
        return;
    }
    [self.engine setBoolPref:(sender.state == NSControlStateValueOn) forKey:key];
}

- (void)handleShortcutChange:(NSPopUpButton *)sender {
    [self.engine setShortcutIndex:sender.indexOfSelectedItem];
}

- (void)handleDownloadFolder:(id)sender {
    (void)sender;
    if (self.engine.downloadFolder != nil) {
        [self.engine setDownloadFolderURL:nil];
        return;
    }
    NSOpenPanel *panel = NSOpenPanel.openPanel;
    panel.canChooseFiles = NO;
    panel.canChooseDirectories = YES;
    panel.allowsMultipleSelection = NO;
    panel.message = T(@"Choisis le dossier où ton navigateur enregistre les téléchargements.");
    if ([panel runModal] == NSModalResponseOK) {
        [self.engine setDownloadFolderURL:panel.URL];
    }
}

- (void)handleResetStats:(id)sender {
    (void)sender;
    [self.engine resetStats];
}

- (void)handleAddApp:(id)sender {
    (void)sender;
    NSOpenPanel *panel = NSOpenPanel.openPanel;
    panel.allowedContentTypes = @[UTTypeApplicationBundle];
    panel.directoryURL = [NSURL fileURLWithPath:@"/Applications"];
    panel.allowsMultipleSelection = YES;
    panel.canChooseDirectories = NO;
    if ([panel runModal] != NSModalResponseOK) {
        return;
    }
    for (NSURL *url in panel.URLs) {
        NSString *bundleID = [NSBundle bundleWithURL:url].bundleIdentifier;
        NSString *name = url.lastPathComponent.stringByDeletingPathExtension;
        [self.engine addApplicationBundleID:bundleID ?: @"" displayName:name ?: @""];
    }
}

- (void)handleRemoveApp:(id)sender {
    (void)sender;
    NSInteger row = self.appsTable.selectedRow;
    if (row >= 0 && (NSUInteger)row < self.sortedAppIDs.count) {
        [self.engine removeApplicationBundleID:self.sortedAppIDs[(NSUInteger)row]];
    }
}

- (void)handleAddProcess:(id)sender {
    (void)sender;
    NSString *raw = self.processField.stringValue;
    if ([self.engine addProcessName:raw]) {
        NSString *trimmed = [raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        self.processField.stringValue = @"";
        NSUInteger idx = [self.engine.processes indexOfObject:trimmed];
        if (idx != NSNotFound) {
            [self.processTable selectRowIndexes:[NSIndexSet indexSetWithIndex:idx] byExtendingSelection:NO];
            [self.processTable scrollRowToVisible:(NSInteger)idx];
        }
    }
}

- (void)handleRemoveProcess:(id)sender {
    (void)sender;
    NSInteger row = self.processTable.selectedRow;
    if (row >= 0 && (NSUInteger)row < self.engine.processes.count) {
        [self.engine removeProcessName:self.engine.processes[(NSUInteger)row]];
    }
}

- (void)handleJobsFolder:(id)sender {
    (void)sender;
    if (self.engine.jobsFolder != nil) {
        [self.engine setJobsFolderURL:nil];
        return;
    }
    NSOpenPanel *panel = NSOpenPanel.openPanel;
    panel.canChooseFiles = NO;
    panel.canChooseDirectories = YES;
    panel.allowsMultipleSelection = NO;
    panel.message = T(@"Lance gom-run --init, puis sélectionne ~/gom-jobs.");
    if ([panel runModal] == NSModalResponseOK) {
        [self.engine setJobsFolderURL:panel.URL];
    }
}

@end
