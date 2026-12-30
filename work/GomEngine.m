#import "GomEngine.h"
#import "GomRules.h"
#import "GomStrings.h"

#import <Carbon/Carbon.h>
#import <IOKit/ps/IOPowerSources.h>
#import <ServiceManagement/ServiceManagement.h>
#import <UserNotifications/UserNotifications.h>

static NSString * const GomHotkeyNotification = @"gomKey";
static NSString * const GomPowerNotification = @"gomPower";

static OSStatus GomShortcutHandler(EventHandlerCallRef handler, EventRef event, void *context) {
    (void)handler;
    (void)event;
    (void)context;
    [NSNotificationCenter.defaultCenter postNotificationName:GomHotkeyNotification object:nil];
    return noErr;
}

static void GomPowerChangedCallback(void *context) {
    (void)context;
    [NSNotificationCenter.defaultCenter postNotificationName:GomPowerNotification object:nil];
}

@interface GomEngine ()
@property (nonatomic, strong) NSUserDefaults *prefs;
@property (nonatomic, strong) id<GomPowerBackend> backend;

@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *mutableApplications;
@property (nonatomic, strong) NSMutableArray<NSString *> *mutableProcesses;

@property (nonatomic, assign) IOPMAssertionID systemAssertionID;
@property (nonatomic, assign) IOPMAssertionID displayAssertionID;
@property (nonatomic, assign) BOOL displayRequested;

@property (nonatomic, strong, nullable) NSDate *endDate;
@property (nonatomic, assign) double duration;
@property (nonatomic, strong, nullable) NSTimer *expiryTimer;
@property (nonatomic, strong, nullable) NSTimer *pollTimer;

@property (nonatomic, assign) BOOL failed;
@property (nonatomic, assign) BOOL downloadActive;
@property (nonatomic, assign) BOOL manual;
@property (nonatomic, assign) BOOL inactiveSession;
@property (nonatomic, assign) BOOL triggerActive;
@property (nonatomic, assign) BOOL muted;
@property (nonatomic, assign) BOOL alertPending;
@property (nonatomic, assign) BOOL scanningDownloads;
@property (nonatomic, assign) BOOL scanningProcesses;
@property (nonatomic, assign) BOOL finishByTime;
@property (nonatomic, assign) BOOL hasCustomDuration;

@property (nonatomic, strong, nullable) NSURL *downloadFolder;
@property (nonatomic, strong, nullable) NSURL *jobsFolder;
@property (nonatomic, copy, nullable) NSString *matchedProcess;
@property (nonatomic, copy, nullable) NSString *activity;
@property (nonatomic, copy, nullable) NSString *blockedReason;
@property (nonatomic, copy, nullable) NSString *customDurationTitle;
@property (nonatomic, copy) NSString *feedbackMessage;

@property (nonatomic, assign) double totalSeconds;
@property (nonatomic, assign) double savedSeconds;
@property (nonatomic, assign) double lastUptime;
@property (nonatomic, assign) double customSeconds;
@property (nonatomic, assign) NSInteger sessions;
@property (nonatomic, assign) NSInteger currentDurationTag;
@property (nonatomic, assign) NSInteger finishHour;
@property (nonatomic, assign) NSInteger finishMinute;
@property (nonatomic, assign) NSInteger shortcutIndex;

@property (nonatomic, assign) EventHotKeyRef hotKeyRef;
@property (nonatomic, assign) EventHandlerRef hotKeyHandlerRef;
@property (nonatomic, assign) BOOL monitoring;
@end

@implementation GomEngine {
    CFRunLoopSourceRef _powerRunLoopSource;
}

- (instancetype)initWithPreferences:(NSUserDefaults *)preferences
                            backend:(id<GomPowerBackend>)backend {
    self = [super init];
    if (self) {
        _prefs = preferences;
        _backend = backend;
        _feedbackMessage = @"";

        NSDictionary *storedApps = [_prefs dictionaryForKey:@"appIDs"];
        _mutableApplications = storedApps ? [storedApps mutableCopy] : [NSMutableDictionary dictionary];
        NSArray *storedProcesses = [_prefs stringArrayForKey:@"processNames"];
        _mutableProcesses = storedProcesses ? [storedProcesses mutableCopy] : [NSMutableArray array];

        _totalSeconds = [_prefs doubleForKey:@"seconds"];
        _savedSeconds = _totalSeconds;
        _sessions = [_prefs integerForKey:@"count"];

        NSInteger storedKey = [_prefs integerForKey:@"key"];
        NSInteger maxIndex = (NSInteger)GomShortcutLetters().count;
        _shortcutIndex = (storedKey >= 0 && storedKey <= maxIndex) ? storedKey : 0;
    }
    return self;
}

- (void)dealloc {
    [self shutdown];
}

#pragma mark - Derived State

- (BOOL)isActive {
    return self.systemAssertionID != 0;
}

- (BOOL)isDisplayAwake {
    return self.displayAssertionID != 0;
}

- (BOOL)hasActiveTimer {
    return self.expiryTimer != nil;
}

- (NSDictionary<NSString *, NSString *> *)applications {
    return [self.mutableApplications copy];
}

- (NSArray<NSString *> *)processes {
    return [self.mutableProcesses copy];
}

- (BOOL)canToggle {
    return self.blockedReason == nil && !self.inactiveSession;
}

- (BOOL)canExtend {
    return self.endDate != nil && self.endDate.timeIntervalSinceNow <= 92700.0;
}

- (double)progressFraction {
    if (self.endDate == nil || self.duration <= 0) {
        return -1.0;
    }
    return MAX(0.0, MIN(1.0, self.endDate.timeIntervalSinceNow / self.duration));
}

- (NSString *)statusText {
    BOOL on = self.isActive;
    NSString *status = self.failed ? T(@"Activation impossible") : T(@"Veille autorisée");
    if (on) {
        if (self.endDate != nil) {
            NSString *timeString = [NSDateFormatter localizedStringFromDate:self.endDate
                                                                  dateStyle:NSDateFormatterNoStyle
                                                                  timeStyle:NSDateFormatterShortStyle];
            status = [NSString stringWithFormat:T(@"Actif jusqu’à %@"), timeString];
        } else {
            status = T(@"Actif sans limite");
        }
    }
    if (self.blockedReason != nil) {
        status = self.blockedReason;
    }
    if (on && !self.manual && self.activity != nil) {
        status = self.activity;
    }
    if (!on && (self.downloadFolder != nil || [self hasRules]) && self.blockedReason == nil && !self.failed) {
        status = self.muted ? T(@"Détection suspendue") : T(@"En attente");
    }
    if (on && !self.manual && self.activity != nil) {
        status = [@"● " stringByAppendingString:self.activity];
    }
    return status;
}

- (NSString *)panelDetailText {
    if (self.isActive && self.endDate == nil && self.manual) {
        return T(@"Mac maintenu éveillé");
    }
    return self.statusText;
}

- (NSString *)menuBarClockText {
    if ([self boolPref:@"clock"] && self.endDate != nil) {
        return [@" " stringByAppendingString:GomFormatClock(self.endDate.timeIntervalSinceNow)];
    }
    return @"";
}

- (NSString *)statsText {
    NSString *word = self.sessions > 1 ? T(@"sessions") : T(@"session");
    return [NSString stringWithFormat:T(@"%ld %@   ·   %ld h %02ld min"),
            (long)self.sessions,
            word,
            (long)self.totalSeconds / 3600,
            ((long)self.totalSeconds / 60) % 60];
}

#pragma mark - Lifecycle & Monitoring

- (void)startMonitoring {
    if (self.monitoring) {
        return;
    }
    self.monitoring = YES;

    [self restoreBookmarkForKey:@"folder"];
    [self restoreBookmarkForKey:@"jobs"];

    EventTypeSpec spec = { kEventClassKeyboard, kEventHotKeyPressed };
    InstallApplicationEventHandler(GomShortcutHandler, 1, &spec, NULL, &_hotKeyHandlerRef);

    NSNotificationCenter *dc = NSNotificationCenter.defaultCenter;
    [dc addObserver:self selector:@selector(handleShortcutNotification:) name:GomHotkeyNotification object:nil];
    [dc addObserver:self selector:@selector(handlePollNotification:) name:GomPowerNotification object:nil];

    NSNotificationCenter *wc = NSWorkspace.sharedWorkspace.notificationCenter;
    [wc addObserver:self selector:@selector(handleWakeNotification:) name:NSWorkspaceDidWakeNotification object:nil];
    [wc addObserver:self selector:@selector(handleSessionInactiveNotification:) name:NSWorkspaceSessionDidResignActiveNotification object:nil];
    [wc addObserver:self selector:@selector(handleSessionActiveNotification:) name:NSWorkspaceSessionDidBecomeActiveNotification object:nil];
    [wc addObserver:self selector:@selector(handlePollNotification:) name:NSWorkspaceDidLaunchApplicationNotification object:nil];
    [wc addObserver:self selector:@selector(handlePollNotification:) name:NSWorkspaceDidTerminateApplicationNotification object:nil];

    _powerRunLoopSource = IOPSNotificationCreateRunLoopSource(GomPowerChangedCallback, NULL);
    if (_powerRunLoopSource != NULL) {
        CFRunLoopAddSource(CFRunLoopGetMain(), _powerRunLoopSource, kCFRunLoopCommonModes);
    }

    [self installHotKey];
    self.manual = (self.downloadFolder == nil && ![self hasRules]);
    [self poll];

    self.pollTimer = [NSTimer scheduledTimerWithTimeInterval:10.0
                                                      target:self
                                                    selector:@selector(handlePollNotification:)
                                                    userInfo:nil
                                                     repeats:YES];
}

- (void)shutdown {
    [self releasePower];

    if (self.pollTimer != nil) {
        [self.pollTimer invalidate];
        self.pollTimer = nil;
    }
    if (self.jobsFolder != nil) {
        [self.jobsFolder stopAccessingSecurityScopedResource];
        self.jobsFolder = nil;
    }
    if (self.downloadFolder != nil) {
        [self.downloadFolder stopAccessingSecurityScopedResource];
        self.downloadFolder = nil;
    }
    if (self.hotKeyRef != NULL) {
        UnregisterEventHotKey(self.hotKeyRef);
        self.hotKeyRef = NULL;
    }
    if (self.hotKeyHandlerRef != NULL) {
        RemoveEventHandler(self.hotKeyHandlerRef);
        self.hotKeyHandlerRef = NULL;
    }
    if (_powerRunLoopSource != NULL) {
        CFRunLoopSourceInvalidate(_powerRunLoopSource);
        CFRelease(_powerRunLoopSource);
        _powerRunLoopSource = NULL;
    }
    if (self.monitoring) {
        [NSNotificationCenter.defaultCenter removeObserver:self];
        [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
        self.monitoring = NO;
    }
}

#pragma mark - Notifications & Delegates

- (void)notifyStateChanged {
    [self.delegate engineDidUpdateState:self];
}

- (void)notifyRulesChanged {
    if ([self.delegate respondsToSelector:@selector(engineDidUpdateRules:)]) {
        [self.delegate engineDidUpdateRules:self];
    }
}

- (void)setFeedback:(NSString *)message {
    self.feedbackMessage = message ?: @"";
    if ([self.delegate respondsToSelector:@selector(engine:didUpdateFeedback:)]) {
        [self.delegate engine:self didUpdateFeedback:self.feedbackMessage];
    }
}

- (void)clearFeedback {
    [self setFeedback:@""];
}

- (void)handleShortcutNotification:(NSNotification *)note {
    (void)note;
    [self toggleManual];
}

- (void)handlePollNotification:(id)sender {
    (void)sender;
    [self poll];
}

- (void)handleWakeNotification:(NSNotification *)note {
    (void)note;
    [self handleWake];
}

- (void)handleSessionInactiveNotification:(NSNotification *)note {
    (void)note;
    [self handleSessionInactive];
}

- (void)handleSessionActiveNotification:(NSNotification *)note {
    (void)note;
    [self handleSessionActive];
}

#pragma mark - Preferences & Stats

- (BOOL)boolPref:(NSString *)key {
    return [self.prefs boolForKey:key];
}

- (void)setBoolPref:(BOOL)value forKey:(NSString *)key {
    [self clearFeedback];
    BOOL wasAutomatic = [self hasRules];
    [self.prefs setBool:value forKey:key];

    if ([key isEqualToString:@"apps"] || [key isEqualToString:@"process"]) {
        if (![self boolPref:@"process"]) {
            self.matchedProcess = nil;
        }
        [self finishRuleMutation:wasAutomatic];
        return;
    }

    if ([key isEqualToString:@"notify"]) {
        if (!value) {
            [self cancelAlert];
        } else if (NSBundle.mainBundle.bundleIdentifier.length > 0) {
            __weak typeof(self) weakSelf = self;
            [UNUserNotificationCenter.currentNotificationCenter
                requestAuthorizationWithOptions:UNAuthorizationOptionAlert
                              completionHandler:^(BOOL granted, NSError * _Nullable error) {
                (void)error;
                dispatch_async(dispatch_get_main_queue(), ^{
                    __strong typeof(weakSelf) strongSelf = weakSelf;
                    if (!strongSelf) {
                        return;
                    }
                    if (!granted) {
                        [strongSelf.prefs setBool:NO forKey:key];
                        [strongSelf setFeedback:T(@"Notifications refusées par macOS.")];
                    }
                    [strongSelf scheduleAlert];
                    [strongSelf notifyStateChanged];
                });
            }];
        }
    }

    [self poll];
    [self notifyStateChanged];
}

- (void)account {
    double now = NSProcessInfo.processInfo.systemUptime;
    if (self.systemAssertionID != 0 && self.lastUptime > 0) {
        self.totalSeconds += MAX(0.0, now - self.lastUptime);
    }
    self.lastUptime = now;
    if (self.totalSeconds != self.savedSeconds && (self.systemAssertionID == 0 || self.totalSeconds - self.savedSeconds >= 60.0)) {
        [self.prefs setDouble:self.totalSeconds forKey:@"seconds"];
        self.savedSeconds = self.totalSeconds;
    }
}

- (void)resetStats {
    [self account];
    self.totalSeconds = 0;
    self.savedSeconds = 0;
    self.sessions = (self.systemAssertionID != 0) ? 1 : 0;
    [self.prefs setInteger:self.sessions forKey:@"count"];
    [self.prefs setDouble:0 forKey:@"seconds"];
    [self notifyStateChanged];
}

#pragma mark - Expiry Alerts

- (void)cancelAlert {
    if (!self.alertPending) {
        return;
    }
    self.alertPending = NO;
    if (NSBundle.mainBundle.bundleIdentifier.length > 0) {
        [UNUserNotificationCenter.currentNotificationCenter removePendingNotificationRequestsWithIdentifiers:@[@"expiry"]];
    }
}

- (void)scheduleAlert {
    [self cancelAlert];
    if (![self boolPref:@"notify"] || self.endDate == nil || self.endDate.timeIntervalSinceNow < 3.0) {
        return;
    }
    if (NSBundle.mainBundle.bundleIdentifier.length == 0) {
        return;
    }
    UNMutableNotificationContent *msg = [UNMutableNotificationContent new];
    msg.title = @"gom";
    msg.body = T(@"La veille sera bientôt autorisée.");

    double left = self.endDate.timeIntervalSinceNow;
    NSTimeInterval delay = MAX(1.0, left - MIN(60.0, left / 2.0));
    UNTimeIntervalNotificationTrigger *trigger =
        [UNTimeIntervalNotificationTrigger triggerWithTimeInterval:delay repeats:NO];
    self.alertPending = YES;

    __weak typeof(self) weakSelf = self;
    [UNUserNotificationCenter.currentNotificationCenter
        addNotificationRequest:[UNNotificationRequest requestWithIdentifier:@"expiry" content:msg trigger:trigger]
         withCompletionHandler:^(NSError * _Nullable err) {
        if (err != nil) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf setFeedback:T(@"Vérifie les autorisations de notifications.")];
            });
        }
    }];
}

#pragma mark - Power Assertions & Sessions

- (void)releasePower {
    [self account];
    [self.prefs setDouble:self.totalSeconds forKey:@"seconds"];
    self.savedSeconds = self.totalSeconds;
    [self cancelAlert];

    if (self.displayAssertionID != 0) {
        [self.backend releaseAssertion:self.displayAssertionID];
        self.displayAssertionID = 0;
    }
    if (self.systemAssertionID != 0) {
        [self.backend releaseAssertion:self.systemAssertionID];
        self.systemAssertionID = 0;
    }
    if (self.expiryTimer != nil) {
        [self.expiryTimer invalidate];
        self.expiryTimer = nil;
    }
    self.endDate = nil;
}

- (BOOL)holdAssertion:(CFStringRef)kind name:(CFStringRef)name token:(IOPMAssertionID *)token {
    if (*token != 0) {
        return YES;
    }
    NSTimeInterval remaining = self.endDate != nil ? self.endDate.timeIntervalSinceNow : 0;
    if (self.endDate != nil && remaining <= 0) {
        return NO;
    }
    return [self.backend acquireAssertionOfType:kind
                                           name:name
                                 timeoutSeconds:(self.endDate != nil ? remaining : 0)
                                          token:token];
}

- (BOOL)enableDisplayAssertion {
    if (self.systemAssertionID == 0) {
        return NO;
    }
    IOPMAssertionID token = self.displayAssertionID;
    BOOL ok = [self holdAssertion:kIOPMAssertionTypePreventUserIdleDisplaySleep
                             name:CFSTR("gom - écran")
                            token:&token];
    if (ok) {
        self.displayAssertionID = token;
    }
    return ok;
}

- (void)startWithSeconds:(NSTimeInterval)seconds {
    [self releasePower];
    if (!isfinite(seconds) || seconds < 0 || seconds > 93600.0) {
        self.failed = YES;
        [self notifyStateChanged];
        return;
    }

    self.duration = seconds;
    if (seconds > 0) {
        self.endDate = [NSDate dateWithTimeIntervalSinceNow:seconds];
    }

    IOPMAssertionID sysToken = 0;
    BOOL ok = [self holdAssertion:kIOPMAssertionTypePreventUserIdleSystemSleep
                             name:CFSTR("gom - Mac")
                            token:&sysToken];
    self.systemAssertionID = ok ? sysToken : 0;
    self.failed = !ok;

    if (!self.failed && self.displayRequested && ![self enableDisplayAssertion]) {
        self.failed = YES;
    }

    if (self.failed) {
        [self releasePower];
    } else if (seconds > 0) {
        __weak typeof(self) weakSelf = self;
        self.expiryTimer = [NSTimer timerWithTimeInterval:seconds repeats:NO block:^(NSTimer * _Nonnull t) {
            (void)t;
            [weakSelf stop];
        }];
        [NSRunLoop.mainRunLoop addTimer:self.expiryTimer forMode:NSRunLoopCommonModes];
    }

    if (self.systemAssertionID != 0) {
        self.lastUptime = NSProcessInfo.processInfo.systemUptime;
        self.sessions += 1;
        [self.prefs setInteger:self.sessions forKey:@"count"];
        [self scheduleAlert];
    }

    [self notifyStateChanged];
}

- (void)stop {
    self.manual = NO;
    self.muted = self.triggerActive;
    self.displayRequested = NO;
    [self releasePower];
    self.failed = NO;
    [self notifyStateChanged];
}

- (void)toggleManual {
    if (self.systemAssertionID != 0) {
        [self stop];
        return;
    }
    if (self.blockedReason != nil || self.inactiveSession) {
        NSBeep();
        [self notifyStateChanged];
        return;
    }
    self.manual = YES;
    self.muted = NO;
    [self startWithSeconds:[self selectedSeconds]];
}

- (void)selectDurationTag:(NSInteger)tag {
    self.currentDurationTag = tag;
    if (self.systemAssertionID == 0) {
        [self notifyStateChanged];
        return;
    }
    if (self.blockedReason != nil || self.inactiveSession) {
        NSBeep();
        [self notifyStateChanged];
        return;
    }
    self.manual = YES;
    self.muted = NO;
    [self startWithSeconds:[self selectedSeconds]];
}

- (void)setCustomMinutes:(NSInteger)minutes {
    if (minutes < 1 || minutes > 1440) {
        return;
    }
    self.customSeconds = (double)minutes * 60.0;
    self.finishByTime = NO;
    self.hasCustomDuration = YES;
    self.customDurationTitle = [NSString stringWithFormat:T(@"%ld min"), (long)minutes];
    [self selectDurationTag:-3];
}

- (void)setFinishAtHour:(NSInteger)hour minute:(NSInteger)minute {
    self.finishHour = hour;
    self.finishMinute = minute;
    self.finishByTime = YES;
    self.hasCustomDuration = YES;
    self.customDurationTitle = [NSString stringWithFormat:T(@"Fin à %02ld:%02ld"), (long)hour, (long)minute];
    [self selectDurationTag:-3];
}

- (double)selectedSeconds {
    if (self.currentDurationTag != -3) {
        return (double)self.currentDurationTag * 60.0;
    }
    if (!self.finishByTime) {
        return self.customSeconds;
    }
    NSDate *next = [NSCalendar.currentCalendar nextDateAfterDate:NSDate.date
                                                    matchingHour:self.finishHour
                                                          minute:self.finishMinute
                                                          second:0
                                                         options:NSCalendarMatchNextTime];
    return next ? MAX(1.0, next.timeIntervalSinceNow) : -1.0;
}

- (void)extendBy15Minutes {
    if (self.endDate == nil || self.systemAssertionID == 0 || self.endDate.timeIntervalSinceNow <= 0) {
        return;
    }
    double remaining = self.endDate.timeIntervalSinceNow + 900.0;
    if (remaining > 93600.0) {
        return;
    }
    double previousDuration = self.duration;
    [self startWithSeconds:remaining];
    if (self.systemAssertionID != 0) {
        self.duration = previousDuration + 900.0;
        self.sessions = MAX(0, self.sessions - 1);
        [self.prefs setInteger:self.sessions forKey:@"count"];
        [self notifyStateChanged];
    }
}

- (BOOL)setDisplayAwakeEnabled:(BOOL)enabled {
    if (self.systemAssertionID == 0) {
        self.displayRequested = NO;
        [self notifyStateChanged];
        return NO;
    }
    self.displayRequested = enabled;
    if (!enabled) {
        if (self.displayAssertionID != 0) {
            [self.backend releaseAssertion:self.displayAssertionID];
            self.displayAssertionID = 0;
        }
        [self notifyStateChanged];
        return YES;
    }
    if (![self enableDisplayAssertion]) {
        self.displayRequested = NO;
        NSBeep();
        [self notifyStateChanged];
        return NO;
    }
    [self notifyStateChanged];
    return YES;
}

- (void)handleWake {
    if (self.endDate != nil && self.endDate.timeIntervalSinceNow <= 0) {
        [self stop];
    }
}

- (void)handleSessionInactive {
    self.inactiveSession = YES;
    [self stop];
}

- (void)handleSessionActive {
    self.inactiveSession = NO;
    [self poll];
}

#pragma mark - Rules & Polling

- (BOOL)hasRules {
    return ([self boolPref:@"apps"] && self.mutableApplications.count > 0)
        || ([self boolPref:@"process"] && self.mutableProcesses.count > 0 && self.jobsFolder != nil);
}

- (NSString *)matchRules {
    if ([self boolPref:@"apps"] && self.mutableApplications.count > 0) {
        for (NSRunningApplication *app in NSWorkspace.sharedWorkspace.runningApplications) {
            if (app.terminated || app.bundleIdentifier == nil) {
                continue;
            }
            NSString *title = self.mutableApplications[app.bundleIdentifier];
            if (title != nil) {
                return title;
            }
        }
    }
    return [self boolPref:@"process"] ? self.matchedProcess : nil;
}

- (void)scanProcesses {
    if (![self boolPref:@"process"] || self.mutableProcesses.count == 0 || self.jobsFolder == nil || self.scanningProcesses) {
        return;
    }
    self.scanningProcesses = YES;
    NSURL *root = self.jobsFolder;
    NSArray<NSString *> *snapshot = [self.mutableProcesses copy];

    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSString *name = GomMatchProcess(snapshot, root);
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) {
                return;
            }
            strongSelf.scanningProcesses = NO;
            if (root != strongSelf.jobsFolder
                || ![strongSelf boolPref:@"process"]
                || ![snapshot isEqualToArray:strongSelf.mutableProcesses]) {
                return;
            }
            strongSelf.matchedProcess = name;
            [strongSelf applyTriggers];
        });
    });
}

- (void)poll {
    [self handleWake];
    [self account];
    [self scanProcesses];

    if (!self.scanningDownloads && self.downloadFolder != nil) {
        self.scanningDownloads = YES;
        NSURL *folder = self.downloadFolder;
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            BOOL downloading = GomHasActiveDownload(folder);
            dispatch_async(dispatch_get_main_queue(), ^{
                __strong typeof(weakSelf) strongSelf = weakSelf;
                if (!strongSelf) {
                    return;
                }
                strongSelf.scanningDownloads = NO;
                if (strongSelf.downloadFolder == folder) {
                    strongSelf.downloadActive = downloading;
                    [strongSelf applyTriggers];
                }
            });
        });
    }

    [self applyTriggers];
    [self notifyStateChanged];
}

- (void)applyTriggers {
    NSString *previousActivity = self.activity;
    NSString *matched = [self matchRules];
    self.activity = matched ?: (self.downloadActive ? T(@"Téléchargement") : nil);
    self.triggerActive = (self.activity != nil);
    if (!self.triggerActive) {
        self.muted = NO;
    }
    [self reconcile];
    BOOL activityChanged = !((previousActivity == self.activity) || [previousActivity isEqualToString:self.activity]);
    if (activityChanged) {
        [self notifyStateChanged];
    }
}

- (void)reconcile {
    NSString *reason = [self.backend powerBlockReasonForACOnly:[self boolPref:@"ac"]
                                                protectBattery:[self boolPref:@"low"]];
    BOOL want = !self.inactiveSession && (self.manual || (self.triggerActive && !self.muted));
    BOOL changed = !((reason == self.blockedReason) || [reason isEqualToString:self.blockedReason]);
    self.blockedReason = reason;

    if (!want || reason != nil) {
        if (self.systemAssertionID != 0) {
            if (reason != nil) {
                // Any power restriction cancels a manual session (timed or unlimited),
                // while leaving automatic rules unmuted so they resume once power returns.
                self.manual = NO;
            }
            self.displayRequested = NO;
            [self releasePower];
            changed = YES;
        } else if (reason != nil && self.manual) {
            self.manual = NO;
            changed = YES;
        }
        if (changed) {
            [self notifyStateChanged];
        }
    } else if (self.systemAssertionID == 0) {
        [self startWithSeconds:self.manual ? [self selectedSeconds] : 0];
    } else if (changed) {
        [self notifyStateChanged];
    }
}

#pragma mark - Rule Mutation

- (void)finishRuleMutation:(BOOL)wasAutomatic {
    [self.prefs setObject:self.mutableApplications forKey:@"appIDs"];
    [self.prefs setObject:self.mutableProcesses forKey:@"processNames"];
    if (self.matchedProcess != nil && ![self.mutableProcesses containsObject:self.matchedProcess]) {
        self.matchedProcess = nil;
    }
    if (!wasAutomatic && [self hasRules] && self.manual && self.endDate == nil) {
        [self stop];
    }
    [self notifyRulesChanged];
    [self poll];
    [self notifyStateChanged];
}

- (BOOL)addApplicationBundleID:(NSString *)bundleID displayName:(NSString *)displayName {
    if (bundleID.length == 0 || [bundleID isEqualToString:NSBundle.mainBundle.bundleIdentifier]) {
        [self setFeedback:T(@"Application incompatible.")];
        return NO;
    }
    BOOL before = [self hasRules];
    self.mutableApplications[bundleID] = displayName.length > 0 ? displayName : bundleID;
    [self clearFeedback];
    [self finishRuleMutation:before];
    return YES;
}

- (void)removeApplicationBundleID:(NSString *)bundleID {
    if (bundleID.length == 0 || self.mutableApplications[bundleID] == nil) {
        return;
    }
    BOOL before = [self hasRules];
    [self.mutableApplications removeObjectForKey:bundleID];
    [self finishRuleMutation:before];
}

- (BOOL)addProcessName:(NSString *)rawName {
    NSString *name = [rawName stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!GomValidProcessName(name)) {
        [self setFeedback:T(@"Indique le nom exact, sans chemin ni joker.")];
        return NO;
    }
    BOOL before = [self hasRules];
    if (![self.mutableProcesses containsObject:name]) {
        [self.mutableProcesses addObject:name];
    }
    [self clearFeedback];
    [self finishRuleMutation:before];
    return YES;
}

- (void)removeProcessName:(NSString *)name {
    if (name.length == 0 || ![self.mutableProcesses containsObject:name]) {
        return;
    }
    BOOL before = [self hasRules];
    [self.mutableProcesses removeObject:name];
    [self finishRuleMutation:before];
}

#pragma mark - Security-Scoped Bookmarks

- (NSData *)createReadOnlyBookmarkForURL:(NSURL *)url {
    return [url bookmarkDataWithOptions:NSURLBookmarkCreationWithSecurityScope | NSURLBookmarkCreationSecurityScopeAllowOnlyReadAccess
         includingResourceValuesForKeys:nil
                          relativeToURL:nil
                                  error:nil];
}

- (void)refreshStaleBookmarkForURL:(NSURL *)url key:(NSString *)key {
    NSData *refreshed = [self createReadOnlyBookmarkForURL:url];
    if (refreshed != nil) {
        [self.prefs setObject:refreshed forKey:key];
    }
}

- (void)restoreBookmarkForKey:(NSString *)key {
    NSData *bookmark = [self.prefs dataForKey:key];
    if (bookmark == nil) {
        return;
    }
    BOOL stale = NO;
    NSURL *url = [NSURL URLByResolvingBookmarkData:bookmark
                                           options:NSURLBookmarkResolutionWithSecurityScope | NSURLBookmarkResolutionWithoutUI
                                     relativeToURL:nil
                               bookmarkDataIsStale:&stale
                                             error:nil];
    if (url == nil || ![url startAccessingSecurityScopedResource]) {
        [self.prefs removeObjectForKey:key];
        [self setFeedback:T(@"Sélectionne de nouveau la source locale.")];
        return;
    }
    if (stale) {
        [self refreshStaleBookmarkForURL:url key:key];
    }
    if ([key isEqualToString:@"jobs"]) {
        if (self.jobsFolder != nil && self.jobsFolder != url) {
            [self.jobsFolder stopAccessingSecurityScopedResource];
        }
        self.jobsFolder = url;
    } else {
        if (self.downloadFolder != nil && self.downloadFolder != url) {
            [self.downloadFolder stopAccessingSecurityScopedResource];
        }
        self.downloadFolder = url;
    }
}

- (BOOL)setDownloadFolderURL:(NSURL *)url {
    [self clearFeedback];
    if (url == nil) {
        if (self.downloadFolder != nil) {
            [self.downloadFolder stopAccessingSecurityScopedResource];
            self.downloadFolder = nil;
        }
        [self.prefs removeObjectForKey:@"folder"];
        self.downloadActive = NO;
        [self notifyRulesChanged];
        [self poll];
        return YES;
    }
    NSData *data = [self createReadOnlyBookmarkForURL:url];
    if (data == nil) {
        [self setFeedback:T(@"Impossible de mémoriser cet accès.")];
        return NO;
    }
    [self.prefs setObject:data forKey:@"folder"];
    [self restoreBookmarkForKey:@"folder"];
    if (self.downloadFolder != nil && self.manual && self.endDate == nil) {
        [self stop];
    }
    [self notifyRulesChanged];
    [self poll];
    return self.downloadFolder != nil;
}

- (BOOL)setJobsFolderURL:(NSURL *)url {
    [self clearFeedback];
    BOOL before = [self hasRules];
    if (url == nil) {
        if (self.jobsFolder != nil) {
            [self.jobsFolder stopAccessingSecurityScopedResource];
            self.jobsFolder = nil;
        }
        self.matchedProcess = nil;
        [self.prefs removeObjectForKey:@"jobs"];
        [self finishRuleMutation:before];
        return YES;
    }
    if (![url.lastPathComponent isEqualToString:@"gom-jobs"]) {
        [self setFeedback:T(@"Lance gom-run --init, puis sélectionne ~/gom-jobs.")];
        return NO;
    }
    NSData *data = [self createReadOnlyBookmarkForURL:url];
    if (data == nil) {
        [self setFeedback:T(@"Impossible de mémoriser cet accès.")];
        return NO;
    }
    [self.prefs setObject:data forKey:@"jobs"];
    [self restoreBookmarkForKey:@"jobs"];
    [self finishRuleMutation:before];
    return self.jobsFolder != nil;
}

#pragma mark - Global Shortcut & Login Item

- (void)installHotKey {
    if (self.hotKeyRef != NULL) {
        UnregisterEventHotKey(self.hotKeyRef);
        self.hotKeyRef = NULL;
    }
    if (self.shortcutIndex <= 0) {
        return;
    }
    const UInt32 codes[] = {
        kVK_ANSI_V, kVK_ANSI_M, kVK_ANSI_E, kVK_ANSI_S, kVK_ANSI_K,
        kVK_ANSI_J, kVK_ANSI_L, kVK_ANSI_P, kVK_ANSI_U, kVK_ANSI_W
    };
    const NSInteger count = (NSInteger)(sizeof(codes) / sizeof(codes[0]));
    EventHotKeyID uid = { 'GomK', 1 };
    if (self.shortcutIndex > count
        || RegisterEventHotKey(codes[self.shortcutIndex - 1],
                               cmdKey | optionKey,
                               uid,
                               GetApplicationEventTarget(),
                               0,
                               &_hotKeyRef) != noErr) {
        self.shortcutIndex = 0;
        [self.prefs setInteger:0 forKey:@"key"];
        [self setFeedback:T(@"Raccourci indisponible.")];
    }
}

- (void)setShortcutIndex:(NSInteger)index {
    [self clearFeedback];
    NSInteger maxIndex = (NSInteger)GomShortcutLetters().count;
    _shortcutIndex = (index >= 0 && index <= maxIndex) ? index : 0;
    [self installHotKey];
    [self.prefs setInteger:_shortcutIndex forKey:@"key"];
    [self notifyStateChanged];
}

- (BOOL)isLoginItemEnabled {
    SMAppServiceStatus status = SMAppService.mainAppService.status;
    return status == SMAppServiceStatusEnabled || status == SMAppServiceStatusRequiresApproval;
}

- (BOOL)setLoginItemEnabled:(BOOL)enabled {
    [self clearFeedback];
    NSError *err = nil;
    SMAppService *service = SMAppService.mainAppService;
    if (enabled) {
        [service registerAndReturnError:&err];
    } else {
        [service unregisterAndReturnError:&err];
    }
    if (err != nil) {
        [self setFeedback:T(@"Connexion indisponible. Vérifie les réglages macOS.")];
    } else if (service.status == SMAppServiceStatusRequiresApproval) {
        [self setFeedback:T(@"Autorise gom dans Ouverture et extensions.")];
    }
    return [self isLoginItemEnabled];
}

#pragma mark - Testing Hooks

- (void)setDownloadActiveForTesting:(BOOL)active {
    self.downloadActive = active;
}

- (void)setEndDateForTesting:(NSDate *)endDate {
    self.endDate = endDate;
}

@end
