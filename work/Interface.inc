- (void)drawIcon {
    BOOL on=systemID!=0;
    double fraction=(end && duration>0)?MAX(0,MIN(1,end.timeIntervalSinceNow/duration)):-1;
    NSImage *icon=[NSImage imageWithSize:NSMakeSize(20,20) flipped:YES drawingHandler:^BOOL(NSRect rect){
        CGContextRef c=NSGraphicsContext.currentContext.CGContext;
        CGContextSaveGState(c);
        if(fraction>=0){
            CGContextSetLineWidth(c,1.8);
            CGContextSetRGBStrokeColor(c,.55,.55,.55,.45);
            CGContextStrokeEllipseInRect(c,CGRectMake(1,1,18,18));
            CGContextSetRGBStrokeColor(c,.16,.68,.98,1);
            CGContextAddArc(c,10,10,9,-M_PI_2,-M_PI_2+2*M_PI*fraction,0);CGContextStrokePath(c);
            CGContextTranslateCTM(c,3,3);CGContextScaleCTM(c,.14,.14);
        }else CGContextScaleCTM(c,.2,.2);
        bear(c,on,YES);CGContextRestoreGState(c);return YES;
    }];
    bar.button.image=icon;
}
- (void)extend:(id)sender {
    if(!end || !systemID || end.timeIntervalSinceNow<=0)return;
    double remaining=end.timeIntervalSinceNow+900;
    if(remaining>93600)return;
    double previous=duration;
    [self start:remaining];
    if(systemID){
        duration=previous+900;sessions--;[prefs setInteger:sessions forKey:@"count"];
        [self refresh];
    }
}
