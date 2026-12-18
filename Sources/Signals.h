#import <Foundation/Foundation.h>

// Values are time fractions, or -1 when the channel is unavailable.
typedef struct { double cpu, gpu; } LimitSignals;
typedef struct { int64_t on, off; } Counts;
double activeShare(Counts start, Counts end);
NSString *shareText(double fraction);

@interface SignalReader : NSObject
@property(nonatomic,readonly) LimitSignals values;
- (void)sampleAt:(double)time minimumInterval:(double)interval;
- (void)pause;
- (void)stop;
@end
