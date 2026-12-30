static NSString *T(NSString *key){
    return [NSBundle.mainBundle localizedStringForKey:key value:key table:nil];
}
