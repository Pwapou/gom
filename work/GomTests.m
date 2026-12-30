#import <Cocoa/Cocoa.h>

#import "GomEngine.h"
#import "GomPanelView.h"
#import "GomPowerBackend.h"
#import "GomRules.h"
#import "GomSettingsWindowController.h"

@interface GomMockPowerBackend : NSObject <GomPowerBackend>
@property (nonatomic, assign) IOPMAssertionID nextToken;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *activeTokens;
@property (nonatomic, copy, nullable) NSString *forcedBlockReason;
@end

@implementation GomMockPowerBackend

- (instancetype)init {
    self = [super init];
    if (self) {
        _nextToken = 100;
        _activeTokens = [NSMutableSet set];
    }
    return self;
}

- (BOOL)acquireAssertionOfType:(CFStringRef)kind
                          name:(CFStringRef)name
                timeoutSeconds:(NSTimeInterval)timeoutSeconds
                         token:(IOPMAssertionID *)token {
    (void)kind;
    (void)name;
    (void)timeoutSeconds;
    if (!token) {
        return NO;
    }
    if (*token != 0) {
        return YES;
    }
    IOPMAssertionID fresh = self.nextToken++;
    [self.activeTokens addObject:@(fresh)];
    *token = fresh;
    return YES;
}

- (void)releaseAssertion:(IOPMAssertionID)token {
    if (token != 0) {
        [self.activeTokens removeObject:@(token)];
    }
}

- (NSString *)powerBlockReasonForACOnly:(BOOL)acOnly protectBattery:(BOOL)protectBattery {
    (void)acOnly;
    (void)protectBattery;
    return self.forcedBlockReason;
}

@end

static int runEngineTests(NSUserDefaults *prefs, GomMockPowerBackend *backend, NSURL *tempDir) {
    GomEngine *engine = [[GomEngine alloc] initWithPreferences:prefs backend:backend];

    // 1. Process name validation
    if (!GomValidProcessName(@"python3") || GomValidProcessName(@"*") || GomValidProcessName(@"/bin/sh") || GomValidProcessName(@"gom")) {
        return 21;
    }

    // 2. Extend by 15 minutes
    [engine startWithSeconds:60];
    [engine extendBy15Minutes];
    if (engine.endDate.timeIntervalSinceNow < 950 || engine.duration != 960) {
        return 22;
    }
    [engine stop];

    // 3. Power block helper & download / clock / minute parsing
    if (!GomPowerBlockReason(YES, NO, NO, 90)
        || GomPowerBlockReason(YES, YES, YES, 12)
        || !GomPowerBlockReason(NO, YES, NO, 19)
        || GomPowerBlockReason(NO, YES, NO, 20)) {
        return 9;
    }
    if (!GomIsRecentPartialExtension(@"crdownload", 2)
        || GomIsRecentPartialExtension(@"part", 121)
        || GomIsRecentPartialExtension(@"zip", 2)) {
        return 10;
    }
    if (![GomFormatClock(3601) isEqualToString:@"1:01"]) {
        return 11;
    }

    [engine setCustomMinutes:45];
    if ([engine selectedSeconds] != 2700) {
        return 12;
    }
    [engine setFinishAtHour:14 minute:30];
    double untilSecs = [engine selectedSeconds];
    if (untilSecs <= 0 || untilSecs > 93600) {
        return 13;
    }
    [engine selectDurationTag:0];

    if (GomParseValidMinutes(@" 45 ") != 45
        || GomParseValidMinutes(@"0") != 0
        || GomParseValidMinutes(@"-1") != 0
        || GomParseValidMinutes(@"1a") != 0
        || GomParseValidMinutes(@"1441") != 0
        || GomParseValidMinutes(@"1440") != 1440) {
        return 20;
    }

    // 4. Automatic triggers & manual mute behavior
    [engine setDownloadActiveForTesting:YES];
    [engine applyTriggers];
    if (!engine.isActive || engine.isManual) {
        return 14;
    }
    [engine stop];
    [engine applyTriggers];
    if (engine.isActive || !engine.isMuted) {
        return 15;
    }
    [engine setDownloadActiveForTesting:NO];
    [engine applyTriggers];
    [engine setDownloadActiveForTesting:YES];
    [engine applyTriggers];
    if (!engine.isActive) {
        return 16;
    }
    [engine setDownloadActiveForTesting:NO];
    [engine applyTriggers];
    if (engine.isActive) {
        return 17;
    }

    // 5. Power restriction consistency in reconcile:
    // 5a. Manual unlimited session cancelled by power block stays off when power returns
    [engine toggleManual];
    if (!engine.isActive || !engine.isManual || engine.endDate != nil) {
        return 25;
    }
    backend.forcedBlockReason = @"Secteur requis";
    [engine reconcile];
    if (engine.isActive || engine.isManual) {
        return 26;
    }
    backend.forcedBlockReason = nil;
    [engine reconcile];
    if (engine.isActive || engine.isManual) {
        return 27;
    }

    // 5b. Automatic rule interrupted by power block resumes automatically when power returns
    [engine setDownloadActiveForTesting:YES];
    [engine applyTriggers];
    if (!engine.isActive || engine.isManual) {
        return 28;
    }
    backend.forcedBlockReason = @"Batterie sous 20 %";
    [engine reconcile];
    if (engine.isActive || engine.isMuted) {
        return 29;
    }
    backend.forcedBlockReason = nil;
    [engine reconcile];
    if (!engine.isActive || engine.isManual) {
        return 30;
    }
    [engine setDownloadActiveForTesting:NO];
    [engine applyTriggers];

    // 6. Process markers & download files on disk
    NSURL *job = [tempDir URLByAppendingPathComponent:@"job.test"];
    [NSFileManager.defaultManager createDirectoryAtURL:job withIntermediateDirectories:YES attributes:nil error:nil];
    NSURL *signal = [job URLByAppendingPathComponent:@"python3.gom"];
    [NSData.data writeToURL:signal atomically:YES];
    if (!GomMatchProcess(@[@"python3"], tempDir) || GomMatchProcess(@[@"python"], tempDir)) {
        return 23;
    }
    [NSFileManager.defaultManager setAttributes:@{NSFileModificationDate: [NSDate dateWithTimeIntervalSinceNow:-60]}
                                   ofItemAtPath:signal.path
                                          error:nil];
    if (GomMatchProcess(@[@"python3"], tempDir)) {
        return 24;
    }

    NSURL *part = [tempDir URLByAppendingPathComponent:@"test.crdownload"];
    if (![@"test" writeToURL:part atomically:YES encoding:NSUTF8StringEncoding error:nil] || !GomHasActiveDownload(tempDir)) {
        return 18;
    }
    [NSFileManager.defaultManager setAttributes:@{NSFileModificationDate: [NSDate dateWithTimeIntervalSinceNow:-180]}
                                   ofItemAtPath:part.path
                                          error:nil];
    if (GomHasActiveDownload(tempDir)) {
        return 19;
    }

    // 7. Invalid durations
    for (NSNumber *bad in @[@(-1), @(NAN), @(INFINITY), @93601]) {
        [engine startWithSeconds:bad.doubleValue];
        if (!engine.failed || engine.systemAssertionID != 0 || engine.displayAssertionID != 0 || engine.hasActiveTimer) {
            return 1;
        }
    }

    // 8. Preset durations & display sleep assertion idempotency
    for (NSNumber *m in @[@0, @15, @30, @60, @120, @240]) {
        [engine startWithSeconds:m.doubleValue * 60.0];
        if (engine.systemAssertionID == 0 || engine.failed || (engine.hasActiveTimer != (m.intValue != 0))) {
            return 2;
        }
        if (![engine setDisplayAwakeEnabled:YES]) {
            return 3;
        }
        IOPMAssertionID previous = engine.displayAssertionID;
        if (![engine setDisplayAwakeEnabled:YES] || previous != engine.displayAssertionID) {
            return 4;
        }
    }

    // 9. Session inactive, short timer expiry, wake with expired endDate
    [engine handleSessionInactive];
    [engine stop];
    if (engine.systemAssertionID != 0
        || engine.displayAssertionID != 0
        || engine.hasActiveTimer
        || engine.endDate != nil
        || [engine setDisplayAwakeEnabled:YES]) {
        return 5;
    }

    [engine handleSessionActive];
    [engine startWithSeconds:0.2];
    if (engine.systemAssertionID == 0 || ![engine setDisplayAwakeEnabled:YES]) {
        return 6;
    }
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.4]];
    if (engine.systemAssertionID != 0 || engine.displayAssertionID != 0 || engine.hasActiveTimer || engine.endDate != nil) {
        return 7;
    }

    [engine startWithSeconds:15];
    [engine setEndDateForTesting:NSDate.distantPast];
    [engine handleWake];
    if (engine.systemAssertionID != 0 || engine.displayAssertionID != 0 || engine.hasActiveTimer || engine.endDate != nil) {
        return 8;
    }

    if (backend.activeTokens.count != 0) {
        return 31;
    }

    // 10. Rules mutation + Auto Layout UI sanity check
    if (![engine addApplicationBundleID:@"com.example.VideoEditor" displayName:@"VideoEditor"]) {
        return 32;
    }
    if (![engine addProcessName:@"python3"] || [engine addProcessName:@"../bad"]) {
        return 33;
    }

    GomPanelView *panel = [[GomPanelView alloc] initWithFrame:NSZeroRect];
    [panel updateWithEngine:engine];
    [panel layoutSubtreeIfNeeded];
    NSSize panelSize = panel.fittingSize;
    if (panelSize.width < 300 || panelSize.height < 140) {
        return 34;
    }

    GomSettingsWindowController *settings = [[GomSettingsWindowController alloc] initWithEngine:engine];
    [settings reloadRules];
    [settings syncWithEngine];
    [settings.window.contentView layoutSubtreeIfNeeded];
    NSSize winSize = settings.window.contentView.fittingSize;
    if (winSize.width < 400 || winSize.height < 300) {
        return 35;
    }

    [engine removeApplicationBundleID:@"com.example.VideoEditor"];
    [engine removeProcessName:@"python3"];
    if (engine.applications.count != 0 || engine.processes.count != 0) {
        return 36;
    }

    [engine shutdown];
    return 0;
}

static int runLiveIOKitSmokeTest(void) {
    GomIOPMPowerBackend *live = [GomIOPMPowerBackend new];
    IOPMAssertionID token = 0;
    BOOL acquired = [live acquireAssertionOfType:kIOPMAssertionTypePreventUserIdleSystemSleep
                                            name:CFSTR("gom - test")
                                  timeoutSeconds:5.0
                                           token:&token];
    if (!acquired) {
        BOOL requireIOKit = [NSProcessInfo.processInfo.environment[@"GOM_REQUIRE_IOKIT"] isEqualToString:@"1"];
        if (requireIOKit) {
            fprintf(stderr, "Live IOKit assertion failed while GOM_REQUIRE_IOKIT=1\n");
            return 40;
        }
        printf("Live IOKit smoke test skipped (powerd unavailable in current sandbox)\n");
        return 0;
    }
    [live releaseAssertion:token];
    printf("Live IOKit smoke test passed\n");
    return 0;
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];

        NSString *suite = [NSString stringWithFormat:@"io.github.pwapou.gom.test.%d", getpid()];
        NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:suite];
        [prefs removePersistentDomainForName:suite];

        NSString *tempPath = NSProcessInfo.processInfo.environment[@"GOM_TEMP"];
        if (tempPath.length == 0) {
            fprintf(stderr, "GOM_TEMP is required\n");
            return 99;
        }
        NSURL *tempDir = [NSURL fileURLWithPath:tempPath isDirectory:YES];

        GomMockPowerBackend *backend = [GomMockPowerBackend new];
        int code = runEngineTests(prefs, backend, tempDir);
        [prefs removePersistentDomainForName:suite];
        if (code != 0) {
            fprintf(stderr, "Engine/UI test failed with code %d\n", code);
            return code;
        }

        return runLiveIOKitSmokeTest();
    }
}
