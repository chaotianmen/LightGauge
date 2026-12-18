#import <Foundation/Foundation.h>

// Use the first supported language in the Mac's ordered list. A choice here
// only changes LightGauge and never rewrites the system AppleLanguages key.
typedef NS_ENUM(NSInteger, Language) { FollowSystem, SimplifiedChinese, English };
BOOL wantsChinese(NSArray<NSString *> *languages);
BOOL usesChinese(void);
Language selectedLanguage(void);
void chooseLanguage(Language choice);
NSArray<NSString *> *languageNames(void);
#define L(zh,en) (usesChinese() ? (zh) : (en))
