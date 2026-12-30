#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/ps/IOPSKeys.h>
#import <ServiceManagement/ServiceManagement.h>
#import <UserNotifications/UserNotifications.h>
#import <Carbon/Carbon.h>
#import <sys/stat.h>
#import <fcntl.h>
#import <unistd.h>
static NSString *blockReason(BOOL acOnly,BOOL protect,BOOL plugged,int percent){
 if(acOnly && !plugged)return T(@"Secteur requis");
 if(protect && !plugged && percent>=0 && percent<20)return T(@"Batterie sous 20 %");
 return nil;
}
static NSString *powerCheck(BOOL acOnly,BOOL protect){
 if(!acOnly&&!protect)return nil;
 CFTypeRef info=IOPSCopyPowerSourcesInfo();
 if(!info)return T(@"Alimentation inconnue");
 CFStringRef source=IOPSGetProvidingPowerSourceType(info);
 BOOL plugged=source && CFEqual(source,CFSTR(kIOPSACPowerValue));
 int level=-1;
 NSArray *list=CFBridgingRelease(IOPSCopyPowerSourcesList(info));
 for(id item in list){
    NSDictionary *d=(__bridge NSDictionary *)IOPSGetPowerSourceDescription(info,(__bridge CFTypeRef)item);
    if(![d[@kIOPSTypeKey] isEqual:@kIOPSInternalBatteryType])continue;
    int max=[d[@kIOPSMaxCapacityKey] intValue];
    if(max>0)level=(int)([d[@kIOPSCurrentCapacityKey] doubleValue]*100/max);
 }
 CFRelease(info);
 return blockReason(acOnly,protect,plugged,level);
}
static BOOL partial(NSString *ext,NSTimeInterval age){
 return age>=-5 && age<120 && [@[@"crdownload",@"download",@"part",@"opdownload"] containsObject:ext.lowercaseString];
}
static BOOL downloading(NSURL *folder){
 NSArray *keys=@[NSURLContentModificationDateKey,NSURLIsSymbolicLinkKey];
 for(NSURL *url in [NSFileManager.defaultManager contentsOfDirectoryAtURL:folder includingPropertiesForKeys:keys options:0 error:nil]){
    if(!partial(url.pathExtension,0))continue;
    NSDictionary *v=[url resourceValuesForKeys:keys error:nil];
    if([v[NSURLIsSymbolicLinkKey] boolValue])continue;
    NSDate *date=v[NSURLContentModificationDateKey];
    if(date && partial(url.pathExtension,-date.timeIntervalSinceNow))return YES;
    if([url.pathExtension.lowercaseString isEqual:@"download"]){
        for(NSURL *piece in [NSFileManager.defaultManager contentsOfDirectoryAtURL:url includingPropertiesForKeys:keys options:0 error:nil]){
            NSDictionary *meta=[piece resourceValuesForKeys:keys error:nil];
            NSDate *modified=meta[NSURLContentModificationDateKey];
            if(modified && ![meta[NSURLIsSymbolicLinkKey] boolValue] && partial(@"download",-modified.timeIntervalSinceNow))return YES;
        }
    }
 }
 return NO;
}
static OSStatus shortcutHandler(EventHandlerCallRef handler,EventRef event,void *context){
 [[NSNotificationCenter defaultCenter] postNotificationName:@"gomKey" object:nil];return noErr;
}
static void powerChanged(void *context){
 [[NSNotificationCenter defaultCenter] postNotificationName:@"gomPower" object:nil];
}
static NSArray *letters(void){return @[@"V",@"M",@"E",@"S",@"K",@"J",@"L",@"P",@"U",@"W"];}
static NSString *clockText(double seconds){
 NSInteger m=MAX(0,(NSInteger)ceil(seconds/60));
 return [NSString stringWithFormat:@"%ld:%02ld",(long)m/60,(long)m%60];
}
