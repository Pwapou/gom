#import <Cocoa/Cocoa.h>

@class GomEngine;

NS_ASSUME_NONNULL_BEGIN

@interface GomSettingsWindowController : NSWindowController

- (instancetype)initWithEngine:(GomEngine *)engine NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithWindow:(nullable NSWindow *)window NS_UNAVAILABLE;
- (instancetype)initWithCoder:(NSCoder *)coder NS_UNAVAILABLE;

- (void)presentWindow;
- (void)syncWithEngine;
- (void)reloadRules;
- (void)updateFeedback:(NSString *)message;

@end

NS_ASSUME_NONNULL_END
