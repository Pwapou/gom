// The status-item popover can be non-key. Keep the track color tied to
// the assertion, while retaining AppKit's checkbox actions and keyboard input.
@interface PowerSwitch : NSButton
@end
@implementation PowerSwitch
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self = [super initWithFrame:frame])) {
        [self setButtonType:NSButtonTypeSwitch];
        self.title = @"";
        self.bordered = NO;
        self.focusRingType = NSFocusRingTypeExterior;
    }
    return self;
}
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (NSRect)trackRect { return NSInsetRect(self.bounds, 1, 1); }
- (void)drawFocusRingMask {
    [[NSBezierPath bezierPathWithRoundedRect:self.trackRect xRadius:12 yRadius:12] fill];
}
- (void)drawRect:(NSRect)dirty {
    BOOL on = self.state == NSControlStateValueOn;
    NSRect track = self.trackRect;
    NSColor *blue = [NSColor colorWithSRGBRed:0 green:0.46 blue:0.97 alpha:1];
    NSColor *fill = on ? blue : [NSColor.secondaryLabelColor colorWithAlphaComponent:self.enabled ? .35 : .18];
    [fill setFill];
    [[NSBezierPath bezierPathWithRoundedRect:track xRadius:12 yRadius:12] fill];
    CGFloat width = self.highlighted ? 28 : 26;
    CGFloat x = on ? NSMaxX(track)-width-2 : NSMinX(track)+2;
    NSRect thumb = NSMakeRect(x,NSMinY(track)+2,width,NSHeight(track)-4);
    [NSGraphicsContext saveGraphicsState];
    NSShadow *shadow = [NSShadow new];
    shadow.shadowColor = [NSColor colorWithWhite:0 alpha:.20];
    shadow.shadowOffset = NSMakeSize(0,-.5);
    shadow.shadowBlurRadius = 1.5;
    [shadow set];
    [[NSColor.whiteColor colorWithAlphaComponent:self.enabled ? 1 : .65] setFill];
    [[NSBezierPath bezierPathWithRoundedRect:thumb xRadius:10 yRadius:10] fill];
    [NSGraphicsContext restoreGraphicsState];
}
@end
