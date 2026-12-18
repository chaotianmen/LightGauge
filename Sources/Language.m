#import "Language.h"
static BOOL initialized, chinese;
static Language preference;

BOOL wantsChinese(NSArray<NSString *> *languages) {
    for (NSString *tag in languages) {
        if (![tag isKindOfClass:NSString.class]) continue;
        NSString *code=[[tag stringByReplacingOccurrencesOfString:@"_" withString:@"-"] lowercaseString];
        if ([code isEqual:@"zh"] || [code hasPrefix:@"zh-"]) return YES;
        if ([code isEqual:@"en"] || [code hasPrefix:@"en-"]) return NO;
    }
    return NO;
}
static void apply(Language value) {
    preference=value==English || value==SimplifiedChinese ? value : FollowSystem;
    chinese=preference==SimplifiedChinese || (preference==FollowSystem && wantsChinese(NSLocale.preferredLanguages));
    initialized=YES;
}
BOOL usesChinese(void) {
    if (!initialized) apply([NSUserDefaults.standardUserDefaults integerForKey:@"InterfaceLanguage"]);
    return chinese;
}
Language selectedLanguage(void) {
    (void)usesChinese();
    return preference;
}
void chooseLanguage(Language value) {
    apply(value);
    [NSUserDefaults.standardUserDefaults setInteger:preference forKey:@"InterfaceLanguage"];
}
NSArray<NSString *> *languageNames(void) {
    return @[L(@"跟随系统",@"System Default"), @"简体中文", @"English"];
}
