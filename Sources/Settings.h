#import <AppKit/AppKit.h>

typedef NS_OPTIONS(NSUInteger, Fields) {
    LoadCPU=1, LoadGPU=2, UsedRAM=4, Pressure=8, Runtime=16,
    Thermal=32, Swap=64, Upload=128, Download=256,
    FastFields=LoadCPU|LoadGPU|UsedRAM|Pressure,
    DeskFields=FastFields|Runtime|Thermal, NetFields=Upload|Download
};
typedef NS_ENUM(NSInteger, DisplayMode) { Automatic, Always, Never };
@interface Settings : NSObject
@property(nonatomic,readonly) Fields enabled;
@property(nonatomic,copy) void (^changed)(void);
- (instancetype)initWithFields:(Fields)available;
- (DisplayMode)mode:(Fields)field;
- (void)addTo:(NSMenu *)menu;
@end

#if !NETWORK_ONLY
typedef struct { NSProcessInfoThermalState state; int limit; } Heat;
NSString *heatLabel(Heat heat, DisplayMode mode);
@interface ThermalMonitor : NSObject
@property(nonatomic,readonly) Heat value;
@property(nonatomic,copy) void (^changed)(void);
- (void)setMonitoring:(BOOL)active;
- (void)update;
@end
#endif
