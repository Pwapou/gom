- (BOOL)pref:(NSString *)key {return [prefs boolForKey:key];}
- (void)account {
    double now=NSProcessInfo.processInfo.systemUptime;
    if(systemID && lastTime>0)total+=MAX(0,now-lastTime);
    lastTime=now;
    if(prefs && total!=saved && (!systemID || total-saved>=60)){[prefs setDouble:total forKey:@"seconds"];saved=total;}
    stats.stringValue=[NSString stringWithFormat:T(@"%ld %@   ·   %ld h %02ld min"),(long)sessions,sessions>1?T(@"sessions"):T(@"session"),(long)total/3600,(long)total/60%60];
}
- (void)cancelAlert {
    if(!alertPending)return;
    alertPending=NO;
    [UNUserNotificationCenter.currentNotificationCenter removePendingNotificationRequestsWithIdentifiers:@[@"expiry"]];
}
- (void)alert {
    [self cancelAlert];
    if(![self pref:@"notify"] || !end || end.timeIntervalSinceNow<3)return;
    UNMutableNotificationContent *msg=[UNMutableNotificationContent new];
    msg.title=@"gom";msg.body=T(@"La veille sera bientôt autorisée.");
    double left=end.timeIntervalSinceNow;
    UNTimeIntervalNotificationTrigger *expiryTrigger=[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:MAX(1,left-MIN(60,left/2)) repeats:NO];
    alertPending=YES;
    [UNUserNotificationCenter.currentNotificationCenter addNotificationRequest:[UNNotificationRequest requestWithIdentifier:@"expiry" content:msg trigger:expiryTrigger] withCompletionHandler:^(NSError *err){
        if(err)dispatch_async(dispatch_get_main_queue(),^{self->feedback.stringValue=T(@"Vérifie les autorisations de notifications.");});
    }];
}
- (void)updateClock {
    NSString *value=([self pref:@"clock"] && end)?[@" " stringByAppendingString:clockText(end.timeIntervalSinceNow)]:@"";
    if(![bar.button.title isEqual:value])bar.button.title=value;
}
- (void)reconcile {
    NSString *reason=powerCheck([self pref:@"ac"],[self pref:@"low"]);
    BOOL want=!inactive && (manual || (trigger && !muted));
    BOOL changed= !((reason==blocked)||[reason isEqualToString:blocked]);
    blocked=reason;
    if(!want || reason){
        if(systemID){
            if(end){manual=NO;muted=trigger;}
            screen.state=0;[self releasePower];changed=YES;
        }
        if(changed)[self refresh];
    }else if(!systemID){
        [self start:manual?[self seconds]:0];
    }else if(changed)[self refresh];
}
- (void)poll:(id)sender {
    if(!prefs)return;
    [self awake:nil];[self account];[self updateClock];
    [self scanProcesses];if(end)[self drawIcon];
    if(!scanning && folder){
        scanning=YES;
        NSURL *f=folder;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
            BOOL download=f && downloading(f);
            dispatch_async(dispatch_get_main_queue(),^{
                self->scanning=NO;
                if(self->folder==f){
                    self->down=download;
                    [self applyTriggers];
                }
            });
        });
    }
    [self applyTriggers];
}
- (void)applyTriggers {
    NSString *old=activity;
    activity=[self matchRules] ?: (down?T(@"Téléchargement"):nil);
    trigger=activity!=nil;
    if(!trigger)muted=NO;
    [self reconcile];if(old!=activity && ![old isEqual:activity])[self refresh];
}
- (void)resume:(NSNotification *)n {inactive=NO;[self poll:nil];}
- (void)resetStats:(id)sender {
    [self account];total=0;sessions=systemID?1:0;[prefs setInteger:sessions forKey:@"count"];
    [prefs setDouble:0 forKey:@"seconds"];[self account];
}
- (void)shortcut:(id)sender {[self change:nil];}
- (void)installKey {
    if(hotKey){UnregisterEventHotKey(hotKey);hotKey=NULL;}
    NSInteger index=keys.indexOfSelectedItem;
    if(index<=0)return;
    const UInt32 codes[]={kVK_ANSI_V,kVK_ANSI_M,kVK_ANSI_E,kVK_ANSI_S,kVK_ANSI_K,kVK_ANSI_J,kVK_ANSI_L,kVK_ANSI_P,kVK_ANSI_U,kVK_ANSI_W};
    EventHotKeyID uid={'GomK',1};
    if(index>10 || RegisterEventHotKey(codes[index-1],cmdKey|optionKey,uid,GetApplicationEventTarget(),0,&hotKey)!=noErr){
        [keys selectItemAtIndex:0];feedback.stringValue=T(@"Raccourci indisponible.");
    }
}
- (void)restore:(NSString *)key {
    NSData *bookmark=[prefs dataForKey:key];if(!bookmark)return;
    BOOL stale=NO;
    NSURL *url=[NSURL URLByResolvingBookmarkData:bookmark options:NSURLBookmarkResolutionWithSecurityScope|NSURLBookmarkResolutionWithoutUI relativeToURL:nil bookmarkDataIsStale:&stale error:nil];
    if(!url || ![url startAccessingSecurityScopedResource]){[prefs removeObjectForKey:key];feedback.stringValue=T(@"Sélectionne de nouveau la source locale.");return;}
    if([key isEqual:@"jobs"])jobs=url;else folder=url;
}
- (void)source:(NSButton *)button {

    NSString *key=@"folder";
    NSURL *old=folder;
    if(old){
        [old stopAccessingSecurityScopedResource];[prefs removeObjectForKey:key];
        folder=nil;down=NO;
    }else{
        NSOpenPanel *op=NSOpenPanel.openPanel;
        op.canChooseFiles=NO;op.canChooseDirectories=YES;op.allowsMultipleSelection=NO;
        op.message=T(@"Choisis le dossier où ton navigateur enregistre les téléchargements.");
        if([op runModal]!=NSModalResponseOK)return;
        NSData *data=[op.URL bookmarkDataWithOptions:NSURLBookmarkCreationWithSecurityScope|NSURLBookmarkCreationSecurityScopeAllowOnlyReadAccess includingResourceValuesForKeys:nil relativeToURL:nil error:nil];
        if(!data){feedback.stringValue=T(@"Impossible de mémoriser cet accès.");return;}
        [prefs setObject:data forKey:key];[self restore:key];
        if(folder && manual && !end)[self stop];
    }
    [self sources];[self poll:nil];
}
- (void)sources {
    folderBtn.title=folder?T(@"Retirer"):T(@"Choisir…");
    folderBtn.toolTip=folder.path;
    folderText.stringValue=folder?folder.lastPathComponent:T(@"Aucun dossier sélectionné");
}
