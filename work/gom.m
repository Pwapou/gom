#import <Cocoa/Cocoa.h>

#import "GomEngine.h"
#import "GomPanelView.h"
#import "GomPowerBackend.h"
#import "GomRules.h"
#import "GomSettingsWindowController.h"
#import "GomStrings.h"
#import "Mark.h"

@interface GomAppDelegate : NSObject <NSApplicationDelegate, GomEngineDelegate, GomPanelViewDelegate>
@property (nonatomic, strong) GomEngine *engine;
@property (nonatomic, strong) NSStatusItem *statusItem;
@property (nonatomic, strong) NSPopover *popover;
@property (nonatomic, strong) GomPanelView *panelView;
@property (nonatomic, strong, nullable) NSWindow *panelWindow;
@property (nonatomic, strong, nullable) GomPanelView *windowPanelView;
@property (nonatomic, strong) GomSettingsWindowController *settingsController;
@end

@implementation GomAppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;

    id<GomPowerBackend> backend = [GomIOPMPowerBackend new];
    self.engine = [[GomEngine alloc] initWithPreferences:NSUserDefaults.standardUserDefaults backend:backend];
    self.engine.delegate = self;

    self.statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    self.statusItem.autosaveName = @"gom";
    [self.statusItem.button sendActionOn:NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp];
    self.statusItem.button.imagePosition = NSImageLeft;
    self.statusItem.button.target = self;
    self.statusItem.button.action = @selector(handleStatusBarClick:);

    self.panelView = [[GomPanelView alloc] initWithFrame:NSMakeRect(0, 0, 324, 200)];
    self.panelView.delegate = self;

    self.popover = [NSPopover new];
    self.popover.behavior = NSPopoverBehaviorTransient;
    self.popover.contentViewController = [NSViewController new];
    self.popover.contentViewController.view = self.panelView;
    NSSize initialSize = self.panelView.fittingSize;
    self.panelView.frame = NSMakeRect(0, 0, initialSize.width, initialSize.height);
    self.popover.contentSize = initialSize;

    self.settingsController = [[GomSettingsWindowController alloc] initWithEngine:self.engine];

    [self.engine startMonitoring];
    [self refreshUI];

    // If the menu bar icon is occluded (e.g. behind a MacBook camera notch),
    // open the standalone panel window so gom remains immediately reachable.
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (strongSelf && ![strongSelf isStatusItemVisibleOnScreen]) {
            [strongSelf showPanelWindow];
        }
    });
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    (void)sender;
    (void)flag;
    [self showPanelWindow];
    return YES;
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [self.engine shutdown];
}

#pragma mark - Status Item Visibility & Fallback Window

- (BOOL)isStatusItemVisibleOnScreen {
    NSWindow *win = self.statusItem.button.window;
    if (!win || NSIsEmptyRect(win.frame)) {
        return NO;
    }
    if ((win.occlusionState & NSWindowOcclusionStateVisible) == 0) {
        return NO;
    }
    NSScreen *screen = win.screen ?: NSScreen.mainScreen;
    if (screen) {
        NSRect rightArea = screen.auxiliaryTopRightArea;
        if (!NSIsEmptyRect(rightArea) && NSMinX(win.frame) < NSMinX(rightArea) - 1.0) {
            return NO;
        }
    }
    return YES;
}

- (void)showPanelWindow {
    if (!self.panelWindow) {
        self.windowPanelView = [[GomPanelView alloc] initWithFrame:NSMakeRect(0, 0, 324, 200)];
        self.windowPanelView.delegate = self;
        [self.windowPanelView updateWithEngine:self.engine];
        NSSize size = self.windowPanelView.fittingSize;
        self.windowPanelView.frame = NSMakeRect(0, 0, size.width, size.height);

        NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, size.width, size.height)
                                                    styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
                                                      backing:NSBackingStoreBuffered
                                                        defer:NO];
        win.title = @"gom";
        win.releasedWhenClosed = NO;
        win.contentView = self.windowPanelView;

        NSScreen *screen = NSScreen.mainScreen;
        if (screen) {
            NSRect visible = screen.visibleFrame;
            NSRect frame = win.frame;
            CGFloat x = NSMaxX(visible) - NSWidth(frame) - 16.0;
            CGFloat y = NSMaxY(visible) - NSHeight(frame) - 16.0;
            [win setFrameOrigin:NSMakePoint(x, y)];
        } else {
            [win center];
        }
        self.panelWindow = win;
    }

    [self.engine handleWake];
    [self.windowPanelView updateWithEngine:self.engine];
    NSSize size = self.windowPanelView.fittingSize;
    if (size.width > 0 && size.height > 0) {
        [self.panelWindow setContentSize:size];
    }
    [NSApp activateIgnoringOtherApps:YES];
    [self.panelWindow makeKeyAndOrderFront:nil];
}

#pragma mark - Status Item & Icon

- (void)drawStatusIcon {
    BOOL on = self.engine.isActive;
    double fraction = self.engine.progressFraction;
    NSImage *icon = [NSImage imageWithSize:NSMakeSize(20, 20) flipped:YES drawingHandler:^BOOL(NSRect rect) {
        (void)rect;
        CGContextRef c = NSGraphicsContext.currentContext.CGContext;
        CGContextSaveGState(c);
        if (fraction >= 0) {
            CGContextSetLineWidth(c, 1.8);
            CGContextSetRGBStrokeColor(c, 0.55, 0.55, 0.55, 0.45);
            CGContextStrokeEllipseInRect(c, CGRectMake(1, 1, 18, 18));
            CGContextSetRGBStrokeColor(c, 0.16, 0.68, 0.98, 1.0);
            CGContextAddArc(c, 10, 10, 9, -M_PI_2, -M_PI_2 + 2 * M_PI * fraction, 0);
            CGContextStrokePath(c);
            CGContextTranslateCTM(c, 3, 3);
            CGContextScaleCTM(c, 0.14, 0.14);
        } else {
            CGContextScaleCTM(c, 0.2, 0.2);
        }
        bear(c, on, YES);
        CGContextRestoreGState(c);
        return YES;
    }];
    self.statusItem.button.image = icon;
}

- (void)refreshUI {
    if (!self.statusItem) {
        return;
    }

    NSString *clock = self.engine.menuBarClockText;
    if (![self.statusItem.button.title isEqualToString:clock]) {
        self.statusItem.button.title = clock;
    }
    CGFloat desiredLength = (clock.length > 0) ? NSVariableStatusItemLength : NSSquareStatusItemLength;
    if (self.statusItem.length != desiredLength) {
        self.statusItem.length = desiredLength;
    }
    [self drawStatusIcon];

    NSString *status = self.engine.statusText;
    self.statusItem.button.accessibilityLabel = status;
    self.statusItem.button.toolTip = [@"gom · " stringByAppendingString:status];

    [self.panelView updateWithEngine:self.engine];
    if (self.panelWindow.isVisible) {
        [self.windowPanelView updateWithEngine:self.engine];
    }
    if (self.settingsController.window.isVisible) {
        [self.settingsController syncWithEngine];
    }
}

- (void)showPopover {
    if (!self.statusItem.button) {
        [self showPanelWindow];
        return;
    }
    [self.engine handleWake];
    [self.panelView updateWithEngine:self.engine];
    NSSize size = self.panelView.fittingSize;
    if (size.width > 0 && size.height > 0) {
        self.popover.contentSize = size;
    }
    if (!self.popover.shown) {
        [self.popover showRelativeToRect:self.statusItem.button.bounds
                                  ofView:self.statusItem.button
                           preferredEdge:NSRectEdgeMinY];
    }
    if (!self.popover.shown) {
        [self showPanelWindow];
    }
}

- (void)handleStatusBarClick:(id)sender {
    (void)sender;
    NSEvent *event = NSApp.currentEvent;
    BOOL rightClick = (event.type == NSEventTypeRightMouseUp)
        || ((event.modifierFlags & NSEventModifierFlagControl) != 0);
    BOOL quickToggle = !rightClick
        && (((event.modifierFlags & NSEventModifierFlagOption) != 0) || [self.engine boolPref:@"quick"]);

    if (quickToggle) {
        [self.engine toggleManual];
        return;
    }
    if (self.popover.shown) {
        [self.popover performClose:nil];
        return;
    }
    [self showPopover];
}

- (void)reopenActivePanel:(BOOL)fromPopover {
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        if (fromPopover && [strongSelf isStatusItemVisibleOnScreen]) {
            [strongSelf showPopover];
        } else {
            [strongSelf showPanelWindow];
        }
    });
}

#pragma mark - GomEngineDelegate

- (void)engineDidUpdateState:(GomEngine *)engine {
    (void)engine;
    [self refreshUI];
}

- (void)engineDidUpdateRules:(GomEngine *)engine {
    (void)engine;
    [self.settingsController reloadRules];
}

- (void)engine:(GomEngine *)engine didUpdateFeedback:(NSString *)message {
    (void)engine;
    [self.settingsController updateFeedback:message];
}

#pragma mark - GomPanelViewDelegate

- (void)panelDidTogglePower:(id)sender {
    (void)sender;
    [self.engine toggleManual];
}

- (void)panelDidSelectDurationTag:(NSInteger)tag {
    if (tag == -1 || tag == -2) {
        [self promptCustomDurationForTag:tag];
        return;
    }
    [self.engine selectDurationTag:tag];
}

- (void)promptCustomDurationForTag:(NSInteger)tag {
    BOOL fromPopover = self.popover.shown;
    if (fromPopover) {
        [self.popover performClose:nil];
    }
    [NSApp activateIgnoringOtherApps:YES];

    NSAlert *alert = [NSAlert new];
    alert.messageText = (tag == -1) ? T(@"Durée en minutes") : T(@"Heure de fin");
    [alert addButtonWithTitle:T(@"Valider")];
    [alert addButtonWithTitle:T(@"Annuler")];

    NSTextField *input = [NSTextField textFieldWithString:@"45"];
    input.frame = NSMakeRect(0, 0, 180, 25);

    NSDatePicker *timePicker = [NSDatePicker new];
    timePicker.datePickerElements = NSDatePickerElementFlagHourMinute;
    timePicker.dateValue = [NSDate dateWithTimeIntervalSinceNow:3600];
    timePicker.frame = NSMakeRect(0, 0, 180, 28);

    alert.accessoryView = (tag == -1) ? (NSView *)input : (NSView *)timePicker;
    alert.informativeText = (tag == -1)
        ? T(@"Entre 1 et 1 440 minutes.")
        : T(@"Si cette heure est passée, gom s’arrêtera demain.");

    [self.panelView.durationMenu selectItemWithTag:self.engine.currentDurationTag];
    [self.windowPanelView.durationMenu selectItemWithTag:self.engine.currentDurationTag];
    alert.window.initialFirstResponder = alert.accessoryView;

    while (YES) {
        if ([alert runModal] != NSAlertFirstButtonReturn) {
            [self reopenActivePanel:fromPopover];
            return;
        }
        if (tag == -2 || GomParseValidMinutes(input.stringValue) > 0) {
            break;
        }
        alert.informativeText = T(@"Durée invalide. Saisis un nombre entier de 1 à 1 440.");
        [input selectText:nil];
    }

    if (tag == -1) {
        [self.engine setCustomMinutes:GomParseValidMinutes(input.stringValue)];
    } else {
        NSDateComponents *comps = [NSCalendar.currentCalendar components:NSCalendarUnitHour | NSCalendarUnitMinute
                                                                fromDate:timePicker.dateValue];
        [self.engine setFinishAtHour:comps.hour minute:comps.minute];
    }
    [self reopenActivePanel:fromPopover];
}

- (void)panelDidToggleScreen:(BOOL)enabled {
    [self.engine setDisplayAwakeEnabled:enabled];
}

- (void)panelDidRequestSettings:(id)sender {
    (void)sender;
    if (self.popover.shown) {
        [self.popover performClose:nil];
    }
    [self.settingsController presentWindow];
}

- (void)panelDidRequestExtend:(id)sender {
    (void)sender;
    [self.engine extendBy15Minutes];
}

- (void)panelDidRequestQuit:(id)sender {
    [NSApp terminate:sender];
}

@end

int main(void) {
    @autoreleasepool {
        __attribute__((objc_precise_lifetime)) GomAppDelegate *delegate = [GomAppDelegate new];
        NSApplication *app = NSApplication.sharedApplication;
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
