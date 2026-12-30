- (void)openSettings:(id)sender {
    [pop performClose:nil];[self account];
    [NSApp activateIgnoringOtherApps:YES];[settings makeKeyAndOrderFront:nil];
}
- (void)preference:(NSButton *)item {
    feedback.stringValue=@"";
    NSString *key=item.identifier;
    if([key isEqual:@"login"]){
        NSError *err=nil;SMAppService *service=SMAppService.mainAppService;
        if(item.state)[service registerAndReturnError:&err];else [service unregisterAndReturnError:&err];
        item.state=service.status==SMAppServiceStatusEnabled || service.status==SMAppServiceStatusRequiresApproval;
        if(err)feedback.stringValue=T(@"Connexion indisponible. Vérifie les réglages macOS.");
        else if(service.status==SMAppServiceStatusRequiresApproval)feedback.stringValue=T(@"Autorise gom dans Ouverture et extensions.");
        return;
    }
    BOOL before=[self hasRules];
    [prefs setBool:item.state forKey:key];
    if([key isEqual:@"apps"] || [key isEqual:@"process"]){
        if(![self pref:@"process"]){matchedProcess=nil;}
        [self changedRules:before];return;
    }
    if([key isEqual:@"notify"]){
        if(!item.state)[self cancelAlert];
        else [UNUserNotificationCenter.currentNotificationCenter requestAuthorizationWithOptions:UNAuthorizationOptionAlert completionHandler:^(BOOL granted,NSError *error){
            dispatch_async(dispatch_get_main_queue(),^{
                if(!granted){item.state=0;[self->prefs setBool:NO forKey:key];self->feedback.stringValue=T(@"Notifications refusées par macOS.");}
                [self alert];
            });
        }];
    }
    [self poll:nil];[self refresh];
}
- (void)selection:(NSPopUpButton *)item {
    feedback.stringValue=@"";
    if(item==keys)[self installKey];
    [prefs setInteger:item.indexOfSelectedItem forKey:item.identifier];[self refresh];
}
- (void)configure {
    settings=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,432,626) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    settings.title=T(@"gom — Réglages");settings.releasedWhenClosed=NO;[settings center];
    NSView *root=settings.contentView;
    NSSegmentedControl *tabs=[NSSegmentedControl segmentedControlWithLabels:@[T(@"Général"),T(@"Automatismes")] trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(tab:)];
    tabs.frame=NSMakeRect(40,583,352,30);tabs.selectedSegment=0;[root addSubview:tabs];
    general=[[PreferencesView alloc]initWithFrame:NSMakeRect(0,14,432,562)];
    rulesView=[[NSView alloc]initWithFrame:general.frame];rulesView.hidden=YES;
    [root addSubview:general];[root addSubview:rulesView];[self rulesUI];
    NSView *v=general;
    NSArray *titles=@[T(@"Fonctionnement"),T(@"Raccourcis"),T(@"Téléchargements"),T(@"Utilisation sur ce Mac")];
    int positions[]={527,324,210,78};
    for(int i=0;i<4;i++)label(v,titles[i],20,positions[i],392,13).font=[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    feedback=label(root,@"",20,4,396,11);feedback.textColor=NSColor.secondaryLabelColor;
    NSArray *ids=@[@"login",@"ac",@"low",@"clock",@"notify"];
    NSArray *names=@[T(@"Ouvrir gom à la connexion"),T(@"Garder le Mac éveillé uniquement sur secteur"),T(@"Autoriser la veille sous 20 % de batterie"),T(@"Afficher le temps restant dans la barre"),T(@"Me prévenir avant la fin de la minuterie")];
    for(int i=0;i<5;i++){
        NSButton *b=[NSButton checkboxWithTitle:names[i] target:self action:@selector(preference:)];
        b.frame=NSMakeRect(31,489-i*29,370,22);b.identifier=ids[i];
        if(i==0){SMAppServiceStatus status=SMAppService.mainAppService.status;b.state=status==SMAppServiceStatusEnabled||status==SMAppServiceStatusRequiresApproval;}
        else b.state=[self pref:ids[i]];
        [v addSubview:b];
    }
    label(v,T(@"Activer ou désactiver"),32,286,180,13);
    keys=[[NSPopUpButton alloc]initWithFrame:NSMakeRect(224,282,176,26) pullsDown:NO];
    keys.identifier=@"key";keys.accessibilityLabel=T(@"Raccourci global");
    [keys addItemWithTitle:T(@"Désactivé")];
    for(NSString *l in letters())[keys addItemWithTitle:[@"⌥⌘ " stringByAppendingString:l]];
    NSInteger idx=[prefs integerForKey:@"key"];
    [keys selectItemAtIndex:idx>=0 && idx<keys.numberOfItems?idx:0];
    keys.target=self;keys.action=@selector(selection:);[v addSubview:keys];
    NSButton *quick=[NSButton checkboxWithTitle:T(@"Clic gauche pour basculer, clic droit pour le menu") target:self action:@selector(preference:)];
    quick.identifier=@"quick";quick.state=[self pref:@"quick"];quick.frame=NSMakeRect(30,249,374,24);quick.font=[NSFont systemFontOfSize:12];[v addSubview:quick];
    folderText=label(v,@"",32,172,244,13);folderText.lineBreakMode=NSLineBreakByTruncatingMiddle;
    folderBtn=[NSButton buttonWithTitle:T(@"Choisir…") target:self action:@selector(source:)];
    folderBtn.frame=NSMakeRect(290,167,112,28);[v addSubview:folderBtn];
    NSTextField *desc=label(v,T(@"gom garde le Mac éveillé pendant les téléchargements détectés dans ce dossier. Après 2 min sans activité, elle autorise la veille."),20,145,350,12);
    desc.frame=NSMakeRect(32,112,368,51);desc.maximumNumberOfLines=3;desc.lineBreakMode=NSLineBreakByWordWrapping;desc.textColor=NSColor.secondaryLabelColor;
    stats=label(v,@"",32,39,242,12);
    NSButton *reset=[NSButton buttonWithTitle:T(@"Réinitialiser") target:self action:@selector(resetStats:)];
    reset.frame=NSMakeRect(284,34,118,28);[v addSubview:reset];
    [self restore:@"folder"];[self sources];[self installKey];
}
- (void)durationChoice:(id)sender {
    NSInteger tag=durationMenu.selectedItem.tag;
    if(tag==-1 || tag==-2){
        [pop performClose:nil];[NSApp activateIgnoringOtherApps:YES];
        NSAlert *a=[NSAlert new];a.messageText=tag==-1?T(@"Durée en minutes"):T(@"Heure de fin");
        [a addButtonWithTitle:T(@"Valider")];[a addButtonWithTitle:T(@"Annuler")];
        NSTextField *input=[NSTextField textFieldWithString:@"45"];input.frame=NSMakeRect(0,0,180,25);
        NSDatePicker *time=[NSDatePicker new];time.datePickerElements=NSDatePickerElementFlagHourMinute;time.dateValue=[NSDate dateWithTimeIntervalSinceNow:3600];time.frame=NSMakeRect(0,0,180,28);
        a.accessoryView=tag==-1?(NSView *)input:time;
        a.informativeText=tag==-1?T(@"Entre 1 et 1 440 minutes."):T(@"Si cette heure est passée, gom s’arrêtera demain.");
        [durationMenu selectItemWithTag:currentTag];
        a.window.initialFirstResponder=a.accessoryView;
        while(YES){
            if([a runModal]!=NSAlertFirstButtonReturn){[self reopen];return;}
            if(tag==-2 || validMinutes(input.stringValue))break;
            a.informativeText=T(@"Durée invalide. Saisis un nombre entier de 1 à 1 440.");
            [input selectText:nil];
        }
        if(tag==-1){
            customSeconds=validMinutes(input.stringValue)*60;
            custom.title=[NSString stringWithFormat:T(@"%ld min"),(long)(customSeconds/60)];
        }else{
            NSDateComponents *c=[NSCalendar.currentCalendar components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:time.dateValue];
            hour=c.hour;minute=c.minute;
            custom.title=[NSString stringWithFormat:T(@"Fin à %02ld:%02ld"),(long)hour,(long)minute];
        }
        finishByTime=tag==-2;custom.hidden=NO;[durationMenu selectItem:custom];
    }
    currentTag=durationMenu.selectedItem.tag;[self change:durationMenu];
    if(tag==-1 || tag==-2)[self reopen];
}
- (void)reopen {
    dispatch_async(dispatch_get_main_queue(),^{
        if(!self->pop.shown)[self->pop showRelativeToRect:self->bar.button.bounds ofView:self->bar.button preferredEdge:NSRectEdgeMinY];
    });
}
- (double)seconds {
    if(currentTag!=-3)return currentTag*60;
    if(!finishByTime)return customSeconds;
    NSDate *next=[NSCalendar.currentCalendar nextDateAfterDate:NSDate.date matchingHour:hour minute:minute second:0 options:NSCalendarMatchNextTime];
    return next?MAX(1,next.timeIntervalSinceNow):-1;
}
