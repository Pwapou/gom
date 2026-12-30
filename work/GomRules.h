#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Only compare names. Never inspect command arguments, paths or environment.
BOOL GomValidProcessName(NSString *name);
NSString * _Nullable GomMatchProcess(NSArray<NSString *> *names, NSURL * _Nullable root);

NSString * _Nullable GomPowerBlockReason(BOOL acOnly, BOOL protectBattery, BOOL plugged, int percent);
NSString * _Nullable GomCheckPowerSource(BOOL acOnly, BOOL protectBattery);

BOOL GomIsRecentPartialExtension(NSString *ext, NSTimeInterval age);
BOOL GomHasActiveDownload(NSURL * _Nullable folder);

NSArray<NSString *> *GomShortcutLetters(void);
NSString *GomFormatClock(double seconds);
NSInteger GomParseValidMinutes(NSString *text);

NS_ASSUME_NONNULL_END
