#import <Cocoa/Cocoa.h>

// The status-item popover can be non-key. Keep the track color tied to
// the assertion, while retaining AppKit's checkbox actions and keyboard input.
@interface PowerSwitch : NSButton
@end
