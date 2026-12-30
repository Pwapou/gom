#import <Cocoa/Cocoa.h>
#import "GomPowerBackend.h"

NS_ASSUME_NONNULL_BEGIN

@class GomEngine;

@protocol GomEngineDelegate <NSObject>
- (void)engineDidUpdateState:(GomEngine *)engine;
@optional
- (void)engine:(GomEngine *)engine didUpdateFeedback:(NSString *)message;
- (void)engineDidUpdateRules:(GomEngine *)engine;
@end

@interface GomEngine : NSObject

@property (nonatomic, weak, nullable) id<GomEngineDelegate> delegate;

@property (nonatomic, readonly, getter=isActive) BOOL active;
@property (nonatomic, readonly, getter=isDisplayAwake) BOOL displayAwake;
@property (nonatomic, readonly, getter=isManual) BOOL manual;
@property (nonatomic, readonly, getter=isInactiveSession) BOOL inactiveSession;
@property (nonatomic, readonly, getter=isMuted) BOOL muted;
@property (nonatomic, readonly) BOOL failed;
@property (nonatomic, readonly) BOOL triggerActive;

@property (nonatomic, readonly, nullable) NSDate *endDate;
@property (nonatomic, readonly) double duration;
@property (nonatomic, readonly, nullable) NSString *activity;
@property (nonatomic, readonly, nullable) NSString *blockedReason;
@property (nonatomic, readonly) NSInteger currentDurationTag;
@property (nonatomic, readonly, nullable) NSString *customDurationTitle;
@property (nonatomic, readonly) BOOL hasCustomDuration;

@property (nonatomic, readonly) NSDictionary<NSString *, NSString *> *applications;
@property (nonatomic, readonly) NSArray<NSString *> *processes;
@property (nonatomic, readonly, nullable) NSURL *downloadFolder;
@property (nonatomic, readonly, nullable) NSURL *jobsFolder;
@property (nonatomic, readonly) NSInteger shortcutIndex;
@property (nonatomic, readonly) NSString *feedbackMessage;

@property (nonatomic, readonly) BOOL canToggle;
@property (nonatomic, readonly) BOOL canExtend;
@property (nonatomic, readonly) double progressFraction;
@property (nonatomic, readonly) NSString *statusText;
@property (nonatomic, readonly) NSString *panelDetailText;
@property (nonatomic, readonly) NSString *menuBarClockText;
@property (nonatomic, readonly) NSString *statsText;

// Exposed for unit tests.
@property (nonatomic, readonly) IOPMAssertionID systemAssertionID;
@property (nonatomic, readonly) IOPMAssertionID displayAssertionID;
@property (nonatomic, readonly) BOOL hasActiveTimer;

- (instancetype)initWithPreferences:(NSUserDefaults *)preferences
                            backend:(id<GomPowerBackend>)backend NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

- (void)startMonitoring;
- (void)shutdown;

- (BOOL)boolPref:(NSString *)key;
- (void)setBoolPref:(BOOL)value forKey:(NSString *)key;
- (BOOL)hasRules;

- (void)startWithSeconds:(NSTimeInterval)seconds;
- (void)stop;
- (void)toggleManual;
- (void)selectDurationTag:(NSInteger)tag;
- (void)setCustomMinutes:(NSInteger)minutes;
- (void)setFinishAtHour:(NSInteger)hour minute:(NSInteger)minute;
- (void)extendBy15Minutes;
- (BOOL)setDisplayAwakeEnabled:(BOOL)enabled;
- (double)selectedSeconds;

- (void)handleWake;
- (void)handleSessionInactive;
- (void)handleSessionActive;
- (void)poll;
- (void)applyTriggers;
- (void)reconcile;
- (void)account;
- (void)resetStats;
- (void)clearFeedback;
- (void)setFeedback:(NSString *)message;

- (void)setShortcutIndex:(NSInteger)index;
- (BOOL)setLoginItemEnabled:(BOOL)enabled;
- (BOOL)isLoginItemEnabled;

- (BOOL)addApplicationBundleID:(NSString *)bundleID displayName:(NSString *)displayName;
- (void)removeApplicationBundleID:(NSString *)bundleID;
- (BOOL)addProcessName:(NSString *)rawName;
- (void)removeProcessName:(NSString *)name;

- (BOOL)setDownloadFolderURL:(nullable NSURL *)url;
- (BOOL)setJobsFolderURL:(nullable NSURL *)url;
- (void)restoreBookmarkForKey:(NSString *)key;

// Testing hooks.
- (void)setDownloadActiveForTesting:(BOOL)active;
- (void)setEndDateForTesting:(nullable NSDate *)endDate;

@end

NS_ASSUME_NONNULL_END
