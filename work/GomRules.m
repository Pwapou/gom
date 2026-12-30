#import "GomRules.h"
#import "GomStrings.h"

#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/ps/IOPSKeys.h>
#import <sys/stat.h>
#import <unistd.h>

BOOL GomValidProcessName(NSString *name) {
    if (name.length == 0 || name.length > 63) {
        return NO;
    }
    if ([name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) {
        return NO;
    }
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:
        @"0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ._+-"];
    if ([name rangeOfCharacterFromSet:allowed.invertedSet].location != NSNotFound) {
        return NO;
    }
    if ([name hasPrefix:@"-"] || [name.lowercaseString isEqualToString:@"gom"]) {
        return NO;
    }
    return YES;
}

NSString *GomMatchProcess(NSArray<NSString *> *names, NSURL *root) {
    if (names.count == 0 || root == nil) {
        return nil;
    }
    NSFileManager *fm = NSFileManager.defaultManager;
    NSArray<NSURL *> *entries = [fm contentsOfDirectoryAtURL:root
                                  includingPropertiesForKeys:nil
                                                     options:0
                                                       error:nil];
    uid_t me = getuid();
    time_t now = time(NULL);

    for (NSURL *dir in entries) {
        NSString *base = dir.lastPathComponent;
        if (![base hasPrefix:@"job."] && ![base hasPrefix:@"monitor."]) {
            continue;
        }
        struct stat st;
        if (lstat(dir.fileSystemRepresentation, &st) != 0 || !S_ISDIR(st.st_mode) || st.st_uid != me) {
            continue;
        }
        for (NSString *name in names) {
            if (!GomValidProcessName(name)) {
                continue;
            }
            NSURL *file = [dir URLByAppendingPathComponent:[name stringByAppendingString:@".gom"]];
            if (lstat(file.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != me) {
                continue;
            }
            double age = difftime(now, st.st_mtime);
            if (age >= -2.0 && age < 18.0) {
                return name;
            }
        }
    }
    return nil;
}

NSString *GomPowerBlockReason(BOOL acOnly, BOOL protectBattery, BOOL plugged, int percent) {
    if (acOnly && !plugged) {
        return T(@"Secteur requis");
    }
    if (protectBattery && !plugged && percent >= 0 && percent < 20) {
        return T(@"Batterie sous 20 %");
    }
    return nil;
}

NSString *GomCheckPowerSource(BOOL acOnly, BOOL protectBattery) {
    if (!acOnly && !protectBattery) {
        return nil;
    }
    CFTypeRef info = IOPSCopyPowerSourcesInfo();
    if (!info) {
        return T(@"Alimentation inconnue");
    }
    CFStringRef source = IOPSGetProvidingPowerSourceType(info);
    BOOL plugged = (source != NULL && CFEqual(source, CFSTR(kIOPSACPowerValue)));
    int level = -1;

    NSArray *list = CFBridgingRelease(IOPSCopyPowerSourcesList(info));
    for (id item in list) {
        NSDictionary *desc = (__bridge NSDictionary *)IOPSGetPowerSourceDescription(info, (__bridge CFTypeRef)item);
        if (![desc[@kIOPSTypeKey] isEqual:@kIOPSInternalBatteryType]) {
            continue;
        }
        int maxCapacity = [desc[@kIOPSMaxCapacityKey] intValue];
        if (maxCapacity > 0) {
            level = (int)([desc[@kIOPSCurrentCapacityKey] doubleValue] * 100.0 / maxCapacity);
        }
    }
    CFRelease(info);
    return GomPowerBlockReason(acOnly, protectBattery, plugged, level);
}

BOOL GomIsRecentPartialExtension(NSString *ext, NSTimeInterval age) {
    if (age < -5.0 || age >= 120.0) {
        return NO;
    }
    NSString *lower = ext.lowercaseString;
    return [lower isEqualToString:@"crdownload"]
        || [lower isEqualToString:@"download"]
        || [lower isEqualToString:@"part"]
        || [lower isEqualToString:@"opdownload"];
}

BOOL GomHasActiveDownload(NSURL *folder) {
    if (folder == nil) {
        return NO;
    }
    NSArray<NSURLResourceKey> *keys = @[NSURLContentModificationDateKey, NSURLIsSymbolicLinkKey];
    NSFileManager *fm = NSFileManager.defaultManager;
    NSArray<NSURL *> *items = [fm contentsOfDirectoryAtURL:folder
                                includingPropertiesForKeys:keys
                                                   options:0
                                                     error:nil];
    for (NSURL *url in items) {
        if (!GomIsRecentPartialExtension(url.pathExtension, 0)) {
            continue;
        }
        NSDictionary *values = [url resourceValuesForKeys:keys error:nil];
        if ([values[NSURLIsSymbolicLinkKey] boolValue]) {
            continue;
        }
        NSDate *date = values[NSURLContentModificationDateKey];
        if (date != nil && GomIsRecentPartialExtension(url.pathExtension, -date.timeIntervalSinceNow)) {
            return YES;
        }
        if ([url.pathExtension.lowercaseString isEqualToString:@"download"]) {
            NSArray<NSURL *> *pieces = [fm contentsOfDirectoryAtURL:url
                                         includingPropertiesForKeys:keys
                                                            options:0
                                                              error:nil];
            for (NSURL *piece in pieces) {
                NSDictionary *meta = [piece resourceValuesForKeys:keys error:nil];
                NSDate *modified = meta[NSURLContentModificationDateKey];
                if (modified != nil
                    && ![meta[NSURLIsSymbolicLinkKey] boolValue]
                    && GomIsRecentPartialExtension(@"download", -modified.timeIntervalSinceNow)) {
                    return YES;
                }
            }
        }
    }
    return NO;
}

NSArray<NSString *> *GomShortcutLetters(void) {
    return @[@"V", @"M", @"E", @"S", @"K", @"J", @"L", @"P", @"U", @"W"];
}

NSString *GomFormatClock(double seconds) {
    NSInteger minutes = MAX(0, (NSInteger)ceil(seconds / 60.0));
    return [NSString stringWithFormat:@"%ld:%02ld", (long)(minutes / 60), (long)(minutes % 60)];
}

NSInteger GomParseValidMinutes(NSString *text) {
    NSString *trimmed = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (trimmed.length == 0 || trimmed.length > 4) {
        return 0;
    }
    NSCharacterSet *digits = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"];
    if ([trimmed rangeOfCharacterFromSet:digits.invertedSet].location != NSNotFound) {
        return 0;
    }
    NSInteger value = trimmed.integerValue;
    return (value >= 1 && value <= 1440) ? value : 0;
}
