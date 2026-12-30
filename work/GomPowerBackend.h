#import <Foundation/Foundation.h>
#import <IOKit/pwr_mgt/IOPMLib.h>

NS_ASSUME_NONNULL_BEGIN

@protocol GomPowerBackend <NSObject>
- (BOOL)acquireAssertionOfType:(CFStringRef)kind
                          name:(CFStringRef)name
                timeoutSeconds:(NSTimeInterval)timeoutSeconds
                         token:(IOPMAssertionID *)token;
- (void)releaseAssertion:(IOPMAssertionID)token;
- (nullable NSString *)powerBlockReasonForACOnly:(BOOL)acOnly protectBattery:(BOOL)protectBattery;
@end

@interface GomIOPMPowerBackend : NSObject <GomPowerBackend>
@end

NS_ASSUME_NONNULL_END
