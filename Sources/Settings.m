#import "Settings.h"
#import <IOKit/pwr_mgt/IOPM.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#import <notify.h>

@implementation Settings {
    Fields _available, _always;
    NSMenu *_options;
}
static NSString *key(Fields field) {
    return [NSString stringWithFormat:@"Display.%lu",(unsigned long)field];
}
- (instancetype)initWithFields:(Fields)available {
    if ((self=[super init])) {
        _available=available;
        for (Fields bit=1; bit<=available; bit<<=1) {
            if (!(available & bit)) continue;
            NSInteger mode=[NSUserDefaults.standardUserDefaults integerForKey:key(bit)];
            if (mode != Never) _enabled |= bit;
            if (mode == Always) _always |= bit;
        }
    }
    return self;
}
- (DisplayMode)mode:(Fields)field {
    if (!(_enabled & field)) return Never;
    return (_always & field) ? Always : Automatic;
}
- (void)sync {
    for (NSMenuItem *item in _options.itemArray) {
        if (!item.tag) continue;
        DisplayMode mode=[self mode:item.tag];
        if (!item.submenu) item.state=mode!=Never;
        else {
            for (NSMenuItem *choice in item.submenu.itemArray) choice.state=choice.tag==mode;
            item.title=[NSString stringWithFormat:@"%@ · %@",item.representedObject,[item.submenu itemAtIndex:mode].title];
        }
    }
}
- (void)select:(NSMenuItem *)sender {
    Fields field=sender.representedObject ? [sender.representedObject unsignedIntegerValue] : sender.tag;
    DisplayMode mode=sender.representedObject ? sender.tag : ((_enabled&field) ? Never : Always);
    if (!field) {
        _enabled=_available; _always=0;
        for (Fields bit=1; bit<=_available; bit<<=1)
            if (_available&bit) [NSUserDefaults.standardUserDefaults removeObjectForKey:key(bit)];
    } else {
        if (mode==Never) _enabled &= ~field; else _enabled |= field;
        if (mode==Always) _always |= field; else _always &= ~field;
        [NSUserDefaults.standardUserDefaults setInteger:mode forKey:key(field)];
    }
    [self sync];
    if (self.changed) self.changed();
}
- (void)addTo:(NSMenu *)menu {
    NSMenuItem *parent=[menu addItemWithTitle:@"显示项目" action:nil keyEquivalent:@""];
    parent.enabled=YES;
    parent.submenu=_options=[NSMenu new];
    NSArray *titles=@[@"CPU 使用率",@"GPU 使用率",@"内存用量",@"内存压力",@"预计续航",@"热状态与 CPU 限制",@"交换内存（菜单）",@"上传速度",@"下载速度"];
    for (NSUInteger i=0; i<titles.count; i++) {
        Fields field=1UL<<i;
        if (!(_available&field)) continue;
        NSMenuItem *row=[_options addItemWithTitle:titles[i] action:NULL keyEquivalent:@""];
        row.tag=field;
        if (field & (Runtime|Thermal)) {
            row.representedObject=titles[i];
            row.submenu=[NSMenu new];
            for (NSString *label in @[@"自动",@"始终显示",@"不显示"]) {
                NSMenuItem *choice=[row.submenu addItemWithTitle:label action:@selector(select:) keyEquivalent:@""];
                choice.target=self; choice.tag=row.submenu.numberOfItems-1; choice.representedObject=@(field);
            }
        } else {
            row.target=self;row.action=@selector(select:);
        }
    }
    [_options addItem:NSMenuItem.separatorItem];
    [_options addItemWithTitle:@"恢复默认显示" action:@selector(select:) keyEquivalent:@""].target=self;
    [self sync];
}
@end

#if !NETWORK_ONLY
NSString *heatLabel(Heat heat,DisplayMode mode) {
    if (mode==Never) return nil;
    BOOL capped=heat.limit>=0 && heat.limit<100;
    BOOL hot=heat.state>=NSProcessInfoThermalStateSerious;
    if (mode==Automatic && !capped && !hot) return nil;
    NSString *level=@"未知";
    switch(heat.state) {
        case NSProcessInfoThermalStateNominal: level=@"正常";break;
        case NSProcessInfoThermalStateFair: level=@"温热";break;
        case NSProcessInfoThermalStateSerious: level=@"较高";break;
        case NSProcessInfoThermalStateCritical: level=@"过热";break;
    }
    if (capped) return [NSString stringWithFormat:@"CPU 上限 %d%%%@",heat.limit,
        hot ? [@" · " stringByAppendingString:level] : @""];
    return [@"热状态  " stringByAppendingString:level];
}

@implementation ThermalMonitor {
    BOOL _active;
    int _token;
}
- (void)update {
    if (!_active) return;
    Heat next={NSProcessInfo.processInfo.thermalState,-1};
    CFDictionaryRef status=NULL;
    if (IOPMCopyCPUPowerStatus(&status)==kIOReturnSuccess && status) {
        NSDictionary *info=CFBridgingRelease(status);
        NSNumber *cap=info[@kIOPMCPUPowerLimitProcessorSpeedKey];
        if ([cap isKindOfClass:NSNumber.class] && cap.doubleValue>=0 && cap.doubleValue<=100)
            next.limit=cap.intValue;
    }
    if (next.state==_value.state && next.limit==_value.limit) return;
    _value=next;
    if (self.changed) self.changed();
}
- (void)stateChanged:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{ [self update]; });
}
- (void)setMonitoring:(BOOL)active {
    if (_active==active) return;
    _active=active;
    if (!active) {
        [NSNotificationCenter.defaultCenter removeObserver:self];
        if (_token>=0) notify_cancel(_token);
        _token=-1;
        _value=(Heat){NSProcessInfoThermalStateNominal,-1};
        return;
    }
    _value=(Heat){NSProcessInfo.processInfo.thermalState,-1};
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(stateChanged:) name:NSProcessInfoThermalStateDidChangeNotification object:nil];
    __weak ThermalMonitor *weakSelf=self;
    if (notify_register_dispatch(kIOPMCPUPowerNotificationKey,&_token,dispatch_get_main_queue(),
        ^(int token){ [weakSelf update]; })!=NOTIFY_STATUS_OK) _token=-1;
    [self update];
}
- (void)dealloc {
    if (_active && _token>=0) notify_cancel(_token);
}
@end
#endif
