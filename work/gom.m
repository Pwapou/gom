#import <Cocoa/Cocoa.h>
#import <IOKit/pwr_mgt/IOPMLib.h>

#import "Panel.h"
#import "PowerSwitch.h"
#import "GomStrings.h"
#import "Rules.h"
#import "Automation.h"
@interface gom : NSObject <NSApplicationDelegate,NSMenuDelegate> {
    NSView *general,*rulesView;
    NSMutableDictionary *applications;
    NSMutableArray *processes;
    NSTextField *processName;NSURL *jobs;NSButton *jobButton;
    NSPopUpButton *appList,*processList;
    NSButton *removeApp,*removeProcess,*more;
    NSString *matchedProcess;
    BOOL busy;
    double duration;
    NSStatusItem *bar;
    NSTextField *heading,*detail; PowerSwitch *toggle; NSPopUpButton *durationMenu; PowerSwitch *screen; NSPopover *pop; Panel *panel;
    IOPMAssertionID systemID,displayID;
    NSDate *end;
    NSTimer *timer;
    BOOL failed,down,manual,inactive,trigger,muted,alertPending,scanning,finishByTime;
    NSUserDefaults *prefs;
    NSWindow *settings;
    NSTextField *stats,*feedback,*folderText;
    NSButton *folderBtn;
    NSURL *folder;
    NSString *activity,*blocked;
    double total,saved,lastTime,customSeconds;
    NSInteger sessions,currentTag,hour,minute;
    NSMenuItem *custom;
    NSPopUpButton *keys;
    EventHotKeyRef hotKey;
    CFRunLoopSourceRef powerSource;
}
@end
@implementation gom
#include "Automation.inc"
#include "Interface.inc"
#include "Engine.inc"
#include "Settings.inc"
- (void)releasePower {
    [self account];[prefs setDouble:total forKey:@"seconds"];saved=total;[self cancelAlert];
    if(displayID) IOPMAssertionRelease(displayID);
    if(systemID) IOPMAssertionRelease(systemID);
    displayID=systemID=0;
    [timer invalidate]; timer=nil; end=nil;
}
- (void)refresh {
    if(!bar) return;
    NSString *status=failed?T(@"Activation impossible"):T(@"Veille autorisée");
    if(systemID) status=end?[NSString stringWithFormat:T(@"Actif jusqu’à %@"),[NSDateFormatter localizedStringFromDate:end dateStyle:NSDateFormatterNoStyle timeStyle:NSDateFormatterShortStyle]]:T(@"Actif sans limite");
    BOOL on=systemID!=0;
    if(blocked)status=blocked;
    if(on && !manual && activity)status=activity;

    [self updateClock];
    toggle.enabled=!blocked && !inactive;
    screen.enabled=on;
    screen.toolTip=on?T(@"Empêcher aussi la mise en veille de l’écran"):T(@"Active gom pour garder l’écran allumé");
    durationMenu.enabled=!blocked && !inactive;
    if(!on && (folder || [self hasRules]) && !blocked && !failed)status=muted?T(@"Détection suspendue"):T(@"En attente");
    if(on && !manual && activity)status=[@"● " stringByAppendingString:activity];
    detail.toolTip=status;
    detail.lineBreakMode=NSLineBreakByTruncatingTail;
    if(on!=panel.active && !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion){
        panel.bounce=1;
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *ctx){ctx.duration=.28;[[self->panel animator] setBounce:0];} completionHandler:nil];
    }
    panel.active=on;panel.needsDisplay=YES;
    detail.stringValue=(on && !end && manual)?T(@"Mac maintenu éveillé"):status;
    toggle.state=on;toggle.needsDisplay=YES;screen.needsDisplay=YES;
    more.hidden=!end;more.enabled=end && end.timeIntervalSinceNow<=92700;
    [self drawIcon];bar.button.accessibilityLabel=status;
    bar.button.toolTip=[@"gom · " stringByAppendingString:status];
}
- (void)stop {
    manual=NO;muted=trigger;[self releasePower]; failed=NO; screen.state=NSControlStateValueOff; [self refresh];
}
// A finite session expires in powerd even if the UI thread stalls.
- (BOOL)hold:(CFStringRef)kind name:(CFStringRef)name token:(IOPMAssertionID *)token {
    if (*token) return YES;
    NSTimeInterval remaining=end ? end.timeIntervalSinceNow : 0;
    if(end && remaining<=0) return NO;
    IOPMAssertionID fresh=0;
    IOReturn result=IOPMAssertionCreateWithDescription(kind,name,NULL,NULL,NULL,
        end ? ceil(remaining) : 0, end ? kIOPMAssertionTimeoutActionRelease : NULL,&fresh);
    if(result!=kIOReturnSuccess || !fresh) return NO;
    *token=fresh;
    return YES;
}
- (BOOL)enableDisplay {
    return systemID && [self hold:kIOPMAssertionTypePreventUserIdleDisplaySleep name:CFSTR("gom - écran") token:&displayID];
}
- (void)start:(NSTimeInterval)seconds {
    [self releasePower];
    if(!isfinite(seconds) || seconds<0 || seconds>93600) {failed=YES; [self refresh];return;}

    duration=seconds;
    if(seconds>0) end=[NSDate dateWithTimeIntervalSinceNow:seconds];
    failed=![self hold:kIOPMAssertionTypePreventUserIdleSystemSleep name:CFSTR("gom - Mac") token:&systemID];
    if(!failed && screen.state && ![self enableDisplay]) failed=YES;
    if(failed) [self releasePower];
    else if(seconds>0){
        timer=[NSTimer timerWithTimeInterval:seconds repeats:NO block:^(NSTimer *t){ [self stop]; }];
        [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
    }
    if(systemID){lastTime=NSProcessInfo.processInfo.systemUptime;sessions++;[prefs setInteger:sessions forKey:@"count"];[self alert];}
    [self refresh];
}
- (void)change:(id)sender {
    if(sender==durationMenu && !systemID){[self refresh];return;}
    if(sender!=durationMenu && systemID){[self stop];return;}
    if(blocked || inactive){NSBeep();[self refresh];return;}
    manual=YES;muted=NO;[self start:[self seconds]];
}
- (void)light:(id)sender {
    if(!systemID){screen.state=0;return;}
    if(!screen.state){
        if(displayID) IOPMAssertionRelease(displayID);
        displayID=0;
    } else if(systemID && ![self enableDisplay]) {screen.state=0;NSBeep();return;}

    [self refresh];
}
- (void)sessionInactive:(NSNotification *)note {
    inactive=YES;screen.state=NSControlStateValueOff;
    [self stop];
}
- (void)awake:(NSNotification *)n {
    if(end && end.timeIntervalSinceNow<=0) [self stop];
}
- (void)show:(id)sender {
    BOOL right=NSApp.currentEvent.type==NSEventTypeRightMouseUp || (NSApp.currentEvent.modifierFlags & NSEventModifierFlagControl);
    if(!right && ((NSApp.currentEvent.modifierFlags & NSEventModifierFlagOption) || [self pref:@"quick"])){
        [self change:sender]; return;
    }
    if(pop.shown){[pop performClose:nil];return;}
    [self awake:nil];
    [pop showRelativeToRect:bar.button.bounds ofView:bar.button preferredEdge:NSRectEdgeMinY];
}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    bar=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    [bar.button sendActionOn:NSEventMaskLeftMouseUp|NSEventMaskRightMouseUp];
    bar.button.imagePosition=NSImageLeft;
    bar.button.target=self;bar.button.action=@selector(show:);
    pop=[NSPopover new];pop.behavior=NSPopoverBehaviorTransient;
    pop.contentViewController=[NSViewController new];
    panel=[[Panel alloc]initWithFrame:NSMakeRect(0,0,316,202)];
    pop.contentViewController.view=panel;
    heading=label(panel,@"gom",67,14,150,15);
    heading.font=[NSFont systemFontOfSize:15 weight:NSFontWeightSemibold];
    detail=label(panel,@"",67,36,174,12);
    detail.textColor=NSColor.secondaryLabelColor;
    toggle=[[PowerSwitch alloc]initWithFrame:NSMakeRect(245,22,56,26)];
    toggle.target=self;toggle.action=@selector(change:);
    toggle.accessibilityLabel=T(@"Garder le Mac éveillé");
    toggle.toolTip=T(@"Garder le Mac éveillé");
    [panel addSubview:toggle];
    label(panel,T(@"Durée"),16,85,102,13);
    durationMenu=[[NSPopUpButton alloc]initWithFrame:NSMakeRect(139,80,161,28) pullsDown:NO];
    for(NSNumber *m in @[@0,@15,@30,@60,@120,@240]){
        int v=m.intValue;
        NSString *name=v==0?T(@"Sans limite"):(v<60?[NSString stringWithFormat:T(@"%d min"),v]:[NSString stringWithFormat:T(@"%d h"),v/60]);
        [durationMenu addItemWithTitle:name]; durationMenu.lastItem.tag=v;
    }
    [durationMenu addItemWithTitle:T(@"Durée libre")];custom=durationMenu.lastItem;custom.hidden=YES;custom.tag=-3;
    [durationMenu.menu addItem:NSMenuItem.separatorItem];
    [durationMenu addItemWithTitle:T(@"Personnaliser…")];durationMenu.lastItem.tag=-1;
    [durationMenu addItemWithTitle:T(@"Jusqu’à…")];durationMenu.lastItem.tag=-2;
    durationMenu.target=self;durationMenu.action=@selector(durationChoice:);durationMenu.accessibilityLabel=T(@"Durée");
    [panel addSubview:durationMenu];
    NSTextField *l=label(panel,T(@"Garder l’écran allumé"),16,124,208,13);
    screen=[[PowerSwitch alloc]initWithFrame:NSMakeRect(245,118,56,26)];
    screen.target=self;screen.action=@selector(light:);screen.accessibilityLabel=l.stringValue;
    [panel addSubview:screen];
    NSButton *gear=[NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"gearshape" accessibilityDescription:T(@"Réglages")] target:self action:@selector(openSettings:)];
    gear.bordered=NO;gear.title=T(@" Réglages");gear.imagePosition=NSImageLeft;gear.font=[NSFont systemFontOfSize:12];gear.frame=NSMakeRect(12,166,100,28);gear.toolTip=T(@"Réglages");[panel addSubview:gear];
    more=[NSButton buttonWithTitle:T(@"+15 min") target:self action:@selector(extend:)];
    more.frame=NSMakeRect(114,166,88,28);more.hidden=YES;[panel addSubview:more];
    NSButton *quit=[NSButton buttonWithTitle:T(@"Quitter") target:NSApp action:@selector(terminate:)];
    quit.frame=NSMakeRect(239,167,66,26);quit.bordered=NO;
    quit.font=[NSFont systemFontOfSize:12];[panel addSubview:quit];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(awake:) name:NSWorkspaceDidWakeNotification object:nil];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(sessionInactive:) name:NSWorkspaceSessionDidResignActiveNotification object:nil];
    prefs=NSUserDefaults.standardUserDefaults;
    total=saved=[prefs doubleForKey:@"seconds"];sessions=[prefs integerForKey:@"count"];
    EventTypeSpec spec={kEventClassKeyboard,kEventHotKeyPressed};
    InstallApplicationEventHandler(shortcutHandler,1,&spec,NULL,NULL);
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(shortcut:) name:@"gomKey" object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(poll:) name:@"gomPower" object:nil];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(resume:) name:NSWorkspaceSessionDidBecomeActiveNotification object:nil];
    powerSource=IOPSNotificationCreateRunLoopSource(powerChanged,NULL);
    if(powerSource)CFRunLoopAddSource(CFRunLoopGetMain(),powerSource,kCFRunLoopCommonModes);
    [self configure];manual=!folder && ![self hasRules];
    for(NSString *event in @[NSWorkspaceDidLaunchApplicationNotification,NSWorkspaceDidTerminateApplicationNotification])
        [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(poll:) name:event object:nil];
    [self poll:nil];[self refresh];
    [NSTimer scheduledTimerWithTimeInterval:10 target:self selector:@selector(poll:) userInfo:nil repeats:YES];

}
- (void)applicationWillTerminate:(NSNotification *)n {
    [self releasePower];[jobs stopAccessingSecurityScopedResource];[folder stopAccessingSecurityScopedResource];
    if(hotKey)UnregisterEventHotKey(hotKey);
    if(powerSource){CFRunLoopSourceInvalidate(powerSource);CFRelease(powerSource);}
}
#ifdef GOM_TEST
- (int)test {
    if(!validProcess(@"python3") || validProcess(@"*") || validProcess(@"/bin/sh") || validProcess(@"gom"))return 21;
    [self start:60];[self extend:nil];if(end.timeIntervalSinceNow<950 || duration!=960)return 22;[self stop];
    if(!blockReason(YES,NO,NO,90) || blockReason(YES,YES,YES,12) || !blockReason(NO,YES,NO,19) || blockReason(NO,YES,NO,20))return 9;
    if(!partial(@"crdownload",2)||partial(@"part",121)||partial(@"zip",2))return 10;
    if(![clockText(3601) isEqual:@"1:01"])return 11;
    currentTag=-3;customSeconds=2700;if([self seconds]!=2700)return 12;
    finishByTime=YES;hour=14;minute=30;if([self seconds]<=0 || [self seconds]>93600)return 13;
    if(validMinutes(@" 45 ")!=45 || validMinutes(@"0") || validMinutes(@"-1") || validMinutes(@"1a") || validMinutes(@"1441") || validMinutes(@"1440")!=1440)return 20;
    down=YES;[self applyTriggers];if(!systemID || manual)return 14;
    [self stop];[self applyTriggers];if(systemID || !muted)return 15;
    down=NO;[self applyTriggers];down=YES;[self applyTriggers];if(!systemID)return 16;
    down=NO;[self applyTriggers];if(systemID)return 17;
    NSURL *dir=[NSURL fileURLWithPath:NSProcessInfo.processInfo.environment[@"GOM_TEMP"] isDirectory:YES];
    NSURL *job=[dir URLByAppendingPathComponent:@"job.test"];
    [NSFileManager.defaultManager createDirectoryAtURL:job withIntermediateDirectories:YES attributes:nil error:nil];
    NSURL *signal=[job URLByAppendingPathComponent:@"python3.gom"];
    [NSData.data writeToURL:signal atomically:YES];
    if(!matchProcess(@[@"python3"],dir) || matchProcess(@[@"python"],dir))return 23;
    [NSFileManager.defaultManager setAttributes:@{NSFileModificationDate:[NSDate dateWithTimeIntervalSinceNow:-60]} ofItemAtPath:signal.path error:nil];
    if(matchProcess(@[@"python3"],dir))return 24;
    NSURL *part=[dir URLByAppendingPathComponent:@"test.crdownload"];
    if(![@"test" writeToURL:part atomically:YES encoding:NSUTF8StringEncoding error:nil] || !downloading(dir))return 18;
    [NSFileManager.defaultManager setAttributes:@{NSFileModificationDate:[NSDate dateWithTimeIntervalSinceNow:-180]} ofItemAtPath:part.path error:nil];
    if(downloading(dir))return 19;
    for(NSNumber *bad in @[@(-1),@(NAN),@(INFINITY),@93601]){
        [self start:bad.doubleValue];
        if(!failed || systemID || displayID || timer) return 1;
    }
    for(NSNumber *m in @[@0,@15,@30,@60,@120,@240]){
        [self start:m.doubleValue*60];
        if(!systemID || failed || (!!timer != (m.intValue!=0))) return 2;
        if(![self enableDisplay]) return 3;
        IOPMAssertionID previous=displayID;
        if(![self enableDisplay] || previous!=displayID) return 4;
    }
    [self sessionInactive:nil]; [self stop];
    if(systemID || displayID || timer || end || [self enableDisplay]) return 5;
    [self start:0.2];
    if(!systemID || ![self enableDisplay]) return 6;
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.4]];
    if(systemID || displayID || timer || end) return 7;
    [self start:15]; end=[NSDate distantPast]; [self awake:nil];
    return (systemID || displayID || timer || end)?8:0;
}
#endif
@end
int main(void){
    @autoreleasepool {
        __attribute__((objc_precise_lifetime)) gom *delegate=[gom new];
#ifdef GOM_TEST
        return [delegate test];
#else
        NSApplication *app=NSApplication.sharedApplication;
        app.delegate=delegate;
        [app run];
#endif
    }
    return 0;
}
