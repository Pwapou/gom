- (BOOL)hasRules {
    return ([self pref:@"apps"] && applications.count) || ([self pref:@"process"] && processes.count && jobs);
}
- (NSString *)matchRules {
    if([self pref:@"apps"] && applications.count){
        for(NSRunningApplication *app in NSWorkspace.sharedWorkspace.runningApplications){
            if(app.terminated || !app.bundleIdentifier)continue;
            NSString *title=applications[app.bundleIdentifier];
            if(title)return title;
        }
    }
    return [self pref:@"process"] ? matchedProcess : nil;
}
- (void)scanProcesses {
    if(![self pref:@"process"] || !processes.count || !jobs || busy)return;
    busy=YES;NSURL *root=jobs;
    NSArray *snapshot=[processes copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{

        NSString *name=matchProcess(snapshot,root);
        dispatch_async(dispatch_get_main_queue(),^{
            self->busy=NO;
            if(root!=self->jobs || ![self pref:@"process"] || ![snapshot isEqual:self->processes])return;
            self->matchedProcess=name;
            [self applyTriggers];
        });
    });
}
- (void)reloadRules {
    [appList removeAllItems];[processList removeAllItems];
    for(NSString *key in [applications.allKeys sortedArrayUsingSelector:@selector(compare:)]){
        NSMenuItem *entry=[[NSMenuItem alloc]initWithTitle:applications[key] action:nil keyEquivalent:@""];
        entry.representedObject=key;entry.toolTip=key;[appList.menu addItem:entry];
    }
    [processList addItemsWithTitles:processes];
    for(NSPopUpButton *list in @[appList,processList]){
        list.enabled=list.numberOfItems>0;
        if(!list.enabled)[list addItemWithTitle:T(@"Liste vide")];
        [list selectItemAtIndex:0];
    }
    removeApp.enabled=appList.enabled;removeProcess.enabled=processList.enabled;
}
- (void)changedRules:(BOOL)wasAutomatic {
    [prefs setObject:applications forKey:@"appIDs"];
    [prefs setObject:processes forKey:@"processNames"];
    if(![processes containsObject:(matchedProcess ?: @"")])matchedProcess=nil;
    [self reloadRules];
    if(!wasAutomatic && [self hasRules] && manual && !end)[self stop];
    [self poll:nil];[self refresh];
}
- (void)addApp:(id)sender {
    NSOpenPanel *op=NSOpenPanel.openPanel;
    op.allowedContentTypes=@[UTTypeApplicationBundle];
    op.directoryURL=[NSURL fileURLWithPath:@"/Applications"];
    op.allowsMultipleSelection=YES;op.canChooseDirectories=NO;
    if([op runModal]!=NSModalResponseOK)return;
    BOOL before=[self hasRules];
    for(NSURL *url in op.URLs){
        NSString *key=[NSBundle bundleWithURL:url].bundleIdentifier;
        if(!key.length || [key isEqual:NSBundle.mainBundle.bundleIdentifier]){
            feedback.stringValue=T(@"Application incompatible.");continue;
        }
        applications[key]=url.lastPathComponent.stringByDeletingPathExtension;
    }
    [self changedRules:before];
}
- (void)addProcess:(id)sender {
    NSString *name=[processName.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(!validProcess(name)){feedback.stringValue=T(@"Indique le nom exact, sans chemin ni joker.");return;}
    BOOL before=[self hasRules];
    if(![processes containsObject:name])[processes addObject:name];
    processName.stringValue=@"";feedback.stringValue=@"";
    [self changedRules:before];
    [processList selectItemWithTitle:name];
}
- (void)deleteRule:(id)sender {
    BOOL before=[self hasRules];
    if(sender==removeApp && appList.enabled)[applications removeObjectForKey:appList.selectedItem.representedObject];
    if(sender==removeProcess && processList.enabled)[processes removeObject:processList.titleOfSelectedItem];
    [self changedRules:before];
}
- (void)tab:(NSSegmentedControl *)sender {
    general.hidden=sender.selectedSegment!=0;
    rulesView.hidden=!general.hidden;feedback.stringValue=@"";
}
- (void)jobTitle {
    jobButton.title=jobs?T(@"Déconnecter gom-jobs"):T(@"Connecter gom-jobs…");
}
- (void)chooseJobs:(id)sender {
    BOOL before=[self hasRules];
    if(jobs){
        [jobs stopAccessingSecurityScopedResource];jobs=nil;matchedProcess=nil;
        [prefs removeObjectForKey:@"jobs"];
    }else{
        NSOpenPanel *op=NSOpenPanel.openPanel;
        op.canChooseFiles=NO;op.canChooseDirectories=YES;
        op.message=T(@"Lance gom-run --init, puis sélectionne ~/gom-jobs.");
        if([op runModal]!=NSModalResponseOK)return;
        if(![op.URL.lastPathComponent isEqual:@"gom-jobs"]){feedback.stringValue=op.message;return;}
        NSData *data=[op.URL bookmarkDataWithOptions:NSURLBookmarkCreationWithSecurityScope|NSURLBookmarkCreationSecurityScopeAllowOnlyReadAccess includingResourceValuesForKeys:nil relativeToURL:nil error:nil];
        if(!data){feedback.stringValue=T(@"Impossible de mémoriser cet accès.");return;}
        [prefs setObject:data forKey:@"jobs"];[self restore:@"jobs"];
    }
    [self jobTitle];[self changedRules:before];
}
- (void)rulesUI {
    applications=[[prefs dictionaryForKey:@"appIDs"] mutableCopy] ?: [NSMutableDictionary dictionary];
    processes=[[prefs stringArrayForKey:@"processNames"] mutableCopy] ?: [NSMutableArray array];
    NSView *v=rulesView;
    for(int i=0;i<2;i++){
        int y=i?305:490;
        NSButton *b=[NSButton checkboxWithTitle:i?T(@"Processus en cours"):T(@"Applications ouvertes") target:self action:@selector(preference:)];
        b.identifier=i?@"process":@"apps";b.state=[self pref:b.identifier];
        b.font=[NSFont boldSystemFontOfSize:14];b.frame=NSMakeRect(26,y,380,26);[v addSubview:b];
        NSPopUpButton *list=[[NSPopUpButton alloc]initWithFrame:NSMakeRect(26,y-80,260,28) pullsDown:NO];
        list.accessibilityLabel=b.title;[v addSubview:list];
        NSButton *remove=[NSButton buttonWithTitle:T(@"Retirer") target:self action:@selector(deleteRule:)];
        remove.frame=NSMakeRect(292,y-80,116,28);[v addSubview:remove];
        NSButton *add=[NSButton buttonWithTitle:i?T(@"Ajouter"):T(@"Choisir des applications…") target:self action:i?@selector(addProcess:):@selector(addApp:)];
        add.frame=i?NSMakeRect(292,y-117,116,28):NSMakeRect(26,y-117,260,28);[v addSubview:add];
        if(i){processList=list;removeProcess=remove;}else{appList=list;removeApp=remove;}
        label(v,i?T(@"Nom exact, sensible à la casse. Aucun argument lu."):T(@"Une seule application de la liste suffit."),28,y-27,386,12).textColor=NSColor.secondaryLabelColor;
    }
    processName=[NSTextField textFieldWithString:@""];
    processName.placeholderString=@"python3";processName.frame=NSMakeRect(28,190,255,24);
    processName.target=self;processName.action=@selector(addProcess:);
    processName.accessibilityLabel=T(@"Nom du processus");[v addSubview:processName];
    jobButton=[NSButton buttonWithTitle:@"gom-jobs" target:self action:@selector(chooseJobs:)];
    jobButton.frame=NSMakeRect(26,151,257,28);[v addSubview:jobButton];
    [self restore:@"jobs"];[self jobTitle];
    label(v,T(@"Lance gom-run --init, puis sélectionne ~/gom-jobs."),28,127,390,12).textColor=NSColor.secondaryLabelColor;
    NSTextField *help=label(v,T(@"Coche une catégorie et ajoute une règle. gom reste actif tant qu’une règle correspond. Un arrêt manuel suspend la détection jusqu’à la fin des activités en cours."),28,48,376,12);
    help.frame=NSMakeRect(28,34,376,90);help.maximumNumberOfLines=5;help.lineBreakMode=NSLineBreakByWordWrapping;help.textColor=NSColor.secondaryLabelColor;
    [self reloadRules];
}
