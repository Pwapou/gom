#import "PowerSwitch.h"

@implementation PowerSwitch

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self setButtonType:NSButtonTypeSwitch];
        self.title = @"";
        self.bordered = NO;
        self.focusRingType = NSFocusRingTypeExterior;
    }
    return self;
}

- (NSSize)intrinsicContentSize {
    return NSMakeSize(56, 26);
}

- (BOOL)acceptsFirstMouse:(NSEvent *)event {
    (void)event;
    return YES;
}

- (NSRect)trackRect {
    return NSInsetRect(self.bounds, 1, 1);
}

- (void)drawFocusRingMask {
    [[NSBezierPath bezierPathWithRoundedRect:self.trackRect xRadius:12 yRadius:12] fill];
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    BOOL on = (self.state == NSControlStateValueOn);
    NSRect track = self.trackRect;
    NSColor *blue = [NSColor colorWithSRGBRed:0 green:0.46 blue:0.97 alpha:1];
    NSColor *fill = on ? blue : [NSColor.secondaryLabelColor colorWithAlphaComponent:self.enabled ? 0.35 : 0.18];
    [fill setFill];
    [[NSBezierPath bezierPathWithRoundedRect:track xRadius:12 yRadius:12] fill];

    CGFloat width = self.highlighted ? 28 : 26;
    CGFloat x = on ? NSMaxX(track) - width - 2 : NSMinX(track) + 2;
    NSRect thumb = NSMakeRect(x, NSMinY(track) + 2, width, NSHeight(track) - 4);

    [NSGraphicsContext saveGraphicsState];
    NSShadow *shadow = [NSShadow new];
    shadow.shadowColor = [NSColor colorWithWhite:0 alpha:0.20];
    shadow.shadowOffset = NSMakeSize(0, -0.5);
    shadow.shadowBlurRadius = 1.5;
    [shadow set];
    [[NSColor.whiteColor colorWithAlphaComponent:self.enabled ? 1.0 : 0.65] setFill];
    [[NSBezierPath bezierPathWithRoundedRect:thumb xRadius:10 yRadius:10] fill];
    [NSGraphicsContext restoreGraphicsState];
}

@end
