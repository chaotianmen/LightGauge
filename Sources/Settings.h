#import <AppKit/AppKit.h>
#import "Language.h"
#import "Models.h"
#import "Signals.h"

typedef NS_OPTIONS(NSUInteger, Fields) {
    LoadCPU=1, LoadGPU=2, UsedRAM=4, Pressure=8, Runtime=16,
    Thermal=32, Swap=64, Upload=128, Download=256, ModelStatus=512,
    FastFields=LoadCPU|LoadGPU|UsedRAM|Pressure,
    DeskFields=FastFields|Runtime|Thermal|ModelStatus, NetFields=Upload|Download
};
typedef NS_ENUM(NSInteger, DisplayMode) { Automatic, Always, Never };
@interface Settings : NSObject
@property(nonatomic,readonly) Fields enabled;
@property(nonatomic,readonly) ModelSource source;
@property(nonatomic,readonly) BOOL choseSource;
@property(nonatomic,copy) void (^changed)(void);
- (instancetype)initWithFields:(Fields)available;
- (DisplayMode)mode:(Fields)field;
- (void)addTo:(NSMenu *)menu;
@end

#if !NETWORK_ONLY
typedef struct { NSProcessInfoThermalState state; int limit; } Heat;
NSString *heatLabel(Heat heat, LimitSignals signals, DisplayMode mode);
NSString *thermalDetail(Heat heat);
@interface ThermalMonitor : NSObject
@property(nonatomic,readonly) Heat value;
@property(nonatomic,copy) void (^changed)(void);
- (void)setMonitoring:(BOOL)active;
- (void)update;
@end
#endif
