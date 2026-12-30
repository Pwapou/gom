#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

// Only compare names. Never inspect command arguments, paths or environment.
static BOOL validProcess(NSString *name) {
    return name.length && name.length<=63 &&
        [name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location==NSNotFound &&
        [name rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/:*?"]].location==NSNotFound &&
        [name rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ._+-"].invertedSet].location==NSNotFound && ![name hasPrefix:@"-"] && ![name.lowercaseString isEqual:@"gom"];
}
static NSString *matchProcess(NSArray<NSString *> *names,NSURL *root) {
    if(!names.count || !root)return nil;
    NSFileManager *fm=NSFileManager.defaultManager;
    for(NSURL *dir in [fm contentsOfDirectoryAtURL:root includingPropertiesForKeys:nil options:0 error:nil]){
        if(![dir.lastPathComponent hasPrefix:@"job."] && ![dir.lastPathComponent hasPrefix:@"monitor."])continue;
        struct stat st;
        if(lstat(dir.fileSystemRepresentation,&st) || !S_ISDIR(st.st_mode) || st.st_uid!=getuid())continue;
        for(NSString *name in names){
            if(!validProcess(name))continue;
            NSURL *file=[dir URLByAppendingPathComponent:[name stringByAppendingString:@".gom"]];
            if(lstat(file.fileSystemRepresentation,&st) || !S_ISREG(st.st_mode) || st.st_uid!=getuid())continue;
            double age=difftime(time(NULL),st.st_mtime);
            if(age>=-2 && age<18)return name;
        }
    }
    return nil;
}
