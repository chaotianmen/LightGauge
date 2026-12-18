#import "Metrics.h"
#import "Settings.h"
#if !NETWORK_ONLY
@interface GaugeView:NSView
- (void)showCPU:(int)cpu gpu:(int)gpu memory:(Memory)memory charge:(Charge)charge
         fields:(Fields)fields model:(NSString *)model heat:(NSString *)heat severity:(NSInteger)severity
        animate:(BOOL)animate;
@end
#endif
NSImage *menuImage(NSString *up,NSString *down);
