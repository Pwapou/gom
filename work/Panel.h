#import <QuartzCore/QuartzCore.h>
#import "Mark.h"
@interface Panel:NSView
@property BOOL active;
@property(nonatomic) CGFloat bounce;

@end
@implementation Panel
+ (id)defaultAnimationForKey:(NSString *)key {
    if([key isEqual:@"bounce"])return [CABasicAnimation animation];
    return [super defaultAnimationForKey:key];
}
- (void)setBounce:(CGFloat)value{_bounce=value;self.needsDisplay=YES;}
-(BOOL)isFlipped{return YES;}
-(void)drawRect:(NSRect)dirty{
    CGContextRef c=NSGraphicsContext.currentContext.CGContext;
    CGContextSaveGState(c);
    CGContextTranslateCTM(c,13,13-3*sin(_bounce*M_PI)); CGContextScaleCTM(c,.44,.44);
    bear(c,_active,NO);
    CGContextRestoreGState(c);
    [NSColor.separatorColor setFill];
    for(NSNumber *y in @[@70,@158]) NSRectFill(NSMakeRect(16,y.doubleValue,284,0.5));
}
@end
static NSTextField *label(NSView *parent,NSString *title,int x,int y,int w,int size){
    NSTextField *l=[NSTextField labelWithString:title];
    l.frame=NSMakeRect(x,y,w,size+6);
    l.font=[NSFont systemFontOfSize:size];[parent addSubview:l];return l;
}
@interface PreferencesView:NSView
@end
@implementation PreferencesView
- (void)drawRect:(NSRect)dirty{
    [NSColor.windowBackgroundColor setFill];NSRectFill(self.bounds);
    NSRect cards[]={NSMakeRect(18,362,396,158),NSMakeRect(18,241,396,76),NSMakeRect(18,107,396,96),NSMakeRect(18,24,396,48)};
    for(int i=0;i<4;i++){
        NSBezierPath *path=[NSBezierPath bezierPathWithRoundedRect:cards[i] xRadius:11 yRadius:11];
        [NSColor.controlBackgroundColor setFill];[path fill];
        [NSColor.separatorColor setStroke];path.lineWidth=.5;[path stroke];
    }
}
@end
static NSInteger validMinutes(NSString *text){
    NSString *s=[text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(!s.length || s.length>4 || [s rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet].location!=NSNotFound)return 0;
    return s.integerValue<=1440?s.integerValue:0;
}
