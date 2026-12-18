#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, ModelSource) { NoModel, Ollama, LMStudio };
typedef NS_ENUM(NSInteger, ModelState) { Idle, Loaded, Offline, NeedsAccess, InvalidResponse, Checking };
NSArray<NSString *> *loadedNames(NSData *data, ModelSource source);
NSString *modelName(NSString *raw);
NSString *shortName(NSString *name);
NSString *stateDescription(ModelState state);
NSURL *modelEndpoint(ModelSource source);

@interface ModelReader : NSObject
@property(nonatomic,readonly) ModelState state;
@property(nonatomic,readonly) NSString *card;
@property(nonatomic,readonly) NSString *details;
@property(nonatomic,copy) void (^changed)(void);
- (void)update:(ModelSource)source time:(double)now interval:(double)interval;
- (void)stop;
@end
