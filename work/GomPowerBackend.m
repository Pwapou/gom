#import "GomPowerBackend.h"
#import "GomRules.h"

@implementation GomIOPMPowerBackend

// A finite session expires in powerd even if the UI thread stalls.
- (BOOL)acquireAssertionOfType:(CFStringRef)kind
                          name:(CFStringRef)name
                timeoutSeconds:(NSTimeInterval)timeoutSeconds
                         token:(IOPMAssertionID *)token {
    if (!token) {
        return NO;
    }
    if (*token != 0) {
        return YES;
    }
    BOOL finite = (timeoutSeconds > 0);
    IOPMAssertionID fresh = 0;
    IOReturn result = IOPMAssertionCreateWithDescription(
        kind,
        name,
        NULL,
        NULL,
        NULL,
        finite ? ceil(timeoutSeconds) : 0,
        finite ? kIOPMAssertionTimeoutActionRelease : NULL,
        &fresh
    );
    if (result != kIOReturnSuccess || fresh == 0) {
        return NO;
    }
    *token = fresh;
    return YES;
}

- (void)releaseAssertion:(IOPMAssertionID)token {
    if (token != 0) {
        IOPMAssertionRelease(token);
    }
}

- (NSString *)powerBlockReasonForACOnly:(BOOL)acOnly protectBattery:(BOOL)protectBattery {
    return GomCheckPowerSource(acOnly, protectBattery);
}

@end
