#import <AppKit/AppKit.h>
#import "Metrics.h"
@interface GaugeView:NSView
- (void)showCPU:(int)cpu gpu:(int)gpu memory:(Memory)memory charge:(Charge)charge animate:(BOOL)animate;
@end
NSImage *menuImage(NSString *up,NSString *down);
