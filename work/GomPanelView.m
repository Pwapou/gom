#import "GomPanelView.h"
#import "GomEngine.h"
#import "GomStrings.h"
#import "Mark.h"
#import "PowerSwitch.h"

#import <QuartzCore/QuartzCore.h>

@interface GomPanelSpacer : NSView
@end

@implementation GomPanelSpacer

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

@interface GomBearView : NSView
@property (nonatomic, assign) BOOL active;
@property (nonatomic, assign) CGFloat bounce;
@end

@implementation GomBearView

+ (id)defaultAnimationForKey:(NSString *)key {
    if ([key isEqualToString:@"bounce"]) {
        return [CABasicAnimation animation];
    }
    return [super defaultAnimationForKey:key];
}

- (NSSize)intrinsicContentSize {
    return NSMakeSize(44, 44);
}

- (BOOL)isFlipped {
    return YES;
}

- (void)setBounce:(CGFloat)bounce {
    _bounce = bounce;
    self.needsDisplay = YES;
}

- (void)setActive:(BOOL)active {
    if (_active != active) {
        _active = active;
        self.needsDisplay = YES;
    }
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    CGContextRef c = NSGraphicsContext.currentContext.CGContext;
    CGContextSaveGState(c);
    CGContextTranslateCTM(c, 0, -3.0 * sin(self.bounce * M_PI));
    CGContextScaleCTM(c, 0.44, 0.44);
    bear(c, self.active, NO);
    CGContextRestoreGState(c);
}

@end

@interface GomSeparatorView : NSView
@end

@implementation GomSeparatorView

- (NSSize)intrinsicContentSize {
    return NSMakeSize(NSViewNoIntrinsicMetric, 1.0);
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    [NSColor.separatorColor setFill];
    NSRectFill(NSMakeRect(0, 0, NSWidth(self.bounds), 0.5));
}

@end

@interface GomPanelView ()
@property (nonatomic, strong) GomBearView *bearView;
@property (nonatomic, strong) NSTextField *headingLabel;
@property (nonatomic, strong) NSTextField *detailLabel;
@property (nonatomic, strong) PowerSwitch *powerSwitch;
@property (nonatomic, strong) NSPopUpButton *durationMenu;
@property (nonatomic, strong) NSMenuItem *customDurationItem;
@property (nonatomic, strong) PowerSwitch *screenSwitch;
@property (nonatomic, strong) NSButton *extendButton;
@property (nonatomic, assign) BOOL initializedActiveState;
@end

@implementation GomPanelView

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self buildUI];
    }
    return self;
}

- (void)buildUI {
    // Keep translatesAutoresizingMaskIntoConstraints = YES on the root view
    // hosted by NSPopover's contentViewController so AppKit sizes the popover cleanly.

    self.bearView = [[GomBearView alloc] initWithFrame:NSZeroRect];
    self.bearView.translatesAutoresizingMaskIntoConstraints = NO;

    self.headingLabel = [NSTextField labelWithString:@"gom"];
    self.headingLabel.font = [NSFont systemFontOfSize:15 weight:NSFontWeightSemibold];

    self.detailLabel = [NSTextField labelWithString:@""];
    self.detailLabel.font = [NSFont systemFontOfSize:12];
    self.detailLabel.textColor = NSColor.secondaryLabelColor;
    self.detailLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self.detailLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                               forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSStackView *titleStack = [NSStackView stackViewWithViews:@[self.headingLabel, self.detailLabel]];
    titleStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    titleStack.alignment = NSLayoutAttributeLeading;
    titleStack.spacing = 2;
    [titleStack setContentHuggingPriority:NSLayoutPriorityDefaultLow
                           forOrientation:NSLayoutConstraintOrientationHorizontal];
    [titleStack setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                         forOrientation:NSLayoutConstraintOrientationHorizontal];

    self.powerSwitch = [[PowerSwitch alloc] initWithFrame:NSZeroRect];
    self.powerSwitch.target = self;
    self.powerSwitch.action = @selector(handlePowerToggle:);
    self.powerSwitch.accessibilityLabel = T(@"Garder le Mac éveillé");
    self.powerSwitch.toolTip = T(@"Garder le Mac éveillé");

    NSStackView *headerRow = [NSStackView stackViewWithViews:@[
        self.bearView, titleStack, [GomPanelSpacer new], self.powerSwitch
    ]];
    headerRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    headerRow.alignment = NSLayoutAttributeCenterY;
    headerRow.spacing = 10;

    GomSeparatorView *sep1 = [GomSeparatorView new];

    NSTextField *durationTitle = [NSTextField labelWithString:T(@"Durée")];
    durationTitle.font = [NSFont systemFontOfSize:13];
    [durationTitle setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];

    self.durationMenu = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    for (NSNumber *m in @[@0, @15, @30, @60, @120, @240]) {
        int v = m.intValue;
        NSString *name = (v == 0)
            ? T(@"Sans limite")
            : (v < 60 ? [NSString stringWithFormat:T(@"%d min"), v]
                      : [NSString stringWithFormat:T(@"%d h"), v / 60]);
        [self.durationMenu addItemWithTitle:name];
        self.durationMenu.lastItem.tag = v;
    }
    [self.durationMenu addItemWithTitle:T(@"Durée libre")];
    self.customDurationItem = self.durationMenu.lastItem;
    self.customDurationItem.hidden = YES;
    self.customDurationItem.tag = -3;
    [self.durationMenu.menu addItem:NSMenuItem.separatorItem];
    [self.durationMenu addItemWithTitle:T(@"Personnaliser…")];
    self.durationMenu.lastItem.tag = -1;
    [self.durationMenu addItemWithTitle:T(@"Jusqu’à…")];
    self.durationMenu.lastItem.tag = -2;
    self.durationMenu.target = self;
    self.durationMenu.action = @selector(handleDurationChange:);
    self.durationMenu.accessibilityLabel = T(@"Durée");
    [self.durationMenu.widthAnchor constraintGreaterThanOrEqualToConstant:156].active = YES;

    NSStackView *durationRow = [NSStackView stackViewWithViews:@[
        durationTitle, [GomPanelSpacer new], self.durationMenu
    ]];
    durationRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    durationRow.alignment = NSLayoutAttributeCenterY;
    durationRow.spacing = 10;

    NSTextField *screenTitle = [NSTextField labelWithString:T(@"Garder l’écran allumé")];
    screenTitle.font = [NSFont systemFontOfSize:13];
    [screenTitle setContentCompressionResistancePriority:NSLayoutPriorityDefaultHigh
                                          forOrientation:NSLayoutConstraintOrientationHorizontal];

    self.screenSwitch = [[PowerSwitch alloc] initWithFrame:NSZeroRect];
    self.screenSwitch.target = self;
    self.screenSwitch.action = @selector(handleScreenToggle:);
    self.screenSwitch.accessibilityLabel = screenTitle.stringValue;

    NSStackView *screenRow = [NSStackView stackViewWithViews:@[
        screenTitle, [GomPanelSpacer new], self.screenSwitch
    ]];
    screenRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    screenRow.alignment = NSLayoutAttributeCenterY;
    screenRow.spacing = 10;

    GomSeparatorView *sep2 = [GomSeparatorView new];

    NSImage *gearIcon = [NSImage imageWithSystemSymbolName:@"gearshape"
                                  accessibilityDescription:T(@"Réglages")];
    NSButton *settingsButton = [NSButton buttonWithImage:gearIcon
                                                  target:self
                                                  action:@selector(handleSettings:)];
    settingsButton.bordered = NO;
    settingsButton.title = T(@" Réglages");
    settingsButton.imagePosition = NSImageLeft;
    settingsButton.font = [NSFont systemFontOfSize:12];
    settingsButton.toolTip = T(@"Réglages");

    self.extendButton = [NSButton buttonWithTitle:T(@"+15 min")
                                           target:self
                                           action:@selector(handleExtend:)];
    self.extendButton.controlSize = NSControlSizeSmall;
    self.extendButton.hidden = YES;

    NSButton *quitButton = [NSButton buttonWithTitle:T(@"Quitter")
                                              target:self
                                              action:@selector(handleQuit:)];
    quitButton.bordered = NO;
    quitButton.font = [NSFont systemFontOfSize:12];

    NSStackView *footerRow = [NSStackView stackViewWithViews:@[]];
    footerRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    footerRow.alignment = NSLayoutAttributeCenterY;
    footerRow.distribution = NSStackViewDistributionGravityAreas;
    footerRow.spacing = 8;
    [footerRow addView:settingsButton inGravity:NSStackViewGravityLeading];
    [footerRow addView:self.extendButton inGravity:NSStackViewGravityCenter];
    [footerRow addView:quitButton inGravity:NSStackViewGravityTrailing];

    NSStackView *rootStack = [NSStackView stackViewWithViews:@[
        headerRow, sep1, durationRow, screenRow, sep2, footerRow
    ]];
    rootStack.translatesAutoresizingMaskIntoConstraints = NO;
    rootStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    rootStack.alignment = NSLayoutAttributeLeading;
    rootStack.spacing = 12;
    [rootStack setCustomSpacing:10 afterView:durationRow];

    [self addSubview:rootStack];

    [NSLayoutConstraint activateConstraints:@[
        [rootStack.widthAnchor constraintGreaterThanOrEqualToConstant:292],
        [rootStack.topAnchor constraintEqualToAnchor:self.topAnchor constant:14],
        [rootStack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-12],
        [rootStack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
        [rootStack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16],

        [headerRow.widthAnchor constraintEqualToAnchor:rootStack.widthAnchor],
        [sep1.widthAnchor constraintEqualToAnchor:rootStack.widthAnchor],
        [durationRow.widthAnchor constraintEqualToAnchor:rootStack.widthAnchor],
        [screenRow.widthAnchor constraintEqualToAnchor:rootStack.widthAnchor],
        [sep2.widthAnchor constraintEqualToAnchor:rootStack.widthAnchor],
        [footerRow.widthAnchor constraintEqualToAnchor:rootStack.widthAnchor],
    ]];
}

- (void)updateWithEngine:(GomEngine *)engine {
    BOOL on = engine.isActive;

    if (self.initializedActiveState
        && on != self.bearView.active
        && !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion) {
        self.bearView.bounce = 1.0;
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *ctx) {
            ctx.duration = 0.28;
            [[self.bearView animator] setBounce:0.0];
        } completionHandler:nil];
    }
    self.initializedActiveState = YES;
    self.bearView.active = on;

    self.detailLabel.stringValue = engine.panelDetailText;
    self.detailLabel.toolTip = engine.statusText;

    self.powerSwitch.enabled = engine.canToggle;
    self.powerSwitch.state = on ? NSControlStateValueOn : NSControlStateValueOff;
    self.powerSwitch.needsDisplay = YES;

    self.durationMenu.enabled = engine.canToggle;
    if (engine.hasCustomDuration && engine.customDurationTitle.length > 0) {
        self.customDurationItem.title = engine.customDurationTitle;
        self.customDurationItem.hidden = NO;
    } else {
        self.customDurationItem.hidden = YES;
    }
    if (self.durationMenu.selectedItem.tag != engine.currentDurationTag) {
        [self.durationMenu selectItemWithTag:engine.currentDurationTag];
    }

    self.screenSwitch.enabled = on;
    self.screenSwitch.state = engine.isDisplayAwake ? NSControlStateValueOn : NSControlStateValueOff;
    self.screenSwitch.toolTip = on
        ? T(@"Empêcher aussi la mise en veille de l’écran")
        : T(@"Active gom pour garder l’écran allumé");
    self.screenSwitch.needsDisplay = YES;

    self.extendButton.hidden = (engine.endDate == nil);
    self.extendButton.enabled = engine.canExtend;
}

#pragma mark - Actions

- (void)handlePowerToggle:(id)sender {
    [self.delegate panelDidTogglePower:sender];
}

- (void)handleDurationChange:(id)sender {
    (void)sender;
    [self.delegate panelDidSelectDurationTag:self.durationMenu.selectedItem.tag];
}

- (void)handleScreenToggle:(id)sender {
    (void)sender;
    BOOL enabled = (self.screenSwitch.state == NSControlStateValueOn);
    [self.delegate panelDidToggleScreen:enabled];
}

- (void)handleSettings:(id)sender {
    [self.delegate panelDidRequestSettings:sender];
}

- (void)handleExtend:(id)sender {
    [self.delegate panelDidRequestExtend:sender];
}

- (void)handleQuit:(id)sender {
    [self.delegate panelDidRequestQuit:sender];
}

@end
