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
static ModelSource defaultSource(void) { return NoModel; }
static NSArray *sources(void) {
    return @[L(@"不显示",@"Off"),@"Ollama",@"LM Studio"];
}
- (instancetype)initWithFields:(Fields)available {
    if ((self=[super init])) {
        NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;
        _available=available;
        for (Fields bit=1; bit<=available; bit<<=1) {
            if (!(available & bit)) continue;
            NSInteger mode=[prefs integerForKey:key(bit)];
            if (mode!=Never) _enabled |= bit;
            if (mode==Always) _always |= bit;
        }
        if (available&ModelStatus) {
            _source=[prefs objectForKey:@"ModelSource"] ? [prefs integerForKey:@"ModelSource"] : defaultSource();
            if (!(_enabled&ModelStatus) || _source<0 || _source>=(NSInteger)sources().count) _source=NoModel;
            if (!_source) _enabled &= ~ModelStatus;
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
        if (item.tag==ModelStatus) {
            for (NSMenuItem *option in item.submenu.itemArray) {
                if (option.isSeparatorItem) continue;
                if (option.tag==100) { option.state=mode==Always; option.enabled=mode!=Never; }
                else option.state=option.tag==_source;
            }
            item.title=[NSString stringWithFormat:@"%@ · %@",item.representedObject,sources()[_source]];
        } else if (!item.submenu) item.state=mode!=Never;
        else {
            for (NSMenuItem *choice in item.submenu.itemArray) choice.state=choice.tag==mode;
            item.title=[NSString stringWithFormat:@"%@ · %@",item.representedObject,[item.submenu itemAtIndex:mode].title];
        }
    }
}
- (void)select:(NSMenuItem *)sender {
    NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;
    Fields field=sender.representedObject ? [sender.representedObject unsignedIntegerValue] : sender.tag;
    DisplayMode mode=sender.representedObject ? sender.tag : ((_enabled&field) ? Never : Always);
    _choseSource=field==ModelStatus && sender.tag!=100 && sender.tag!=NoModel;
    if (field==ModelStatus) {
        if (sender.tag==100) {
            if (!_source) return;
            mode=(_always&ModelStatus)?Automatic:Always;
        } else {
            _source=sender.tag;
            mode=_source ? ((_always&ModelStatus)?Always:Automatic) : Never;
            [prefs setInteger:_source forKey:@"ModelSource"];
        }
    }
    if (!field) {
        _enabled=_available; _always=0;
        if (_available&ModelStatus) {
            _source=defaultSource();
            if (!_source) _enabled &= ~ModelStatus;
            [prefs removeObjectForKey:@"ModelSource"];
        }
        for (Fields bit=1; bit<=_available; bit<<=1)
            if (_available&bit) [prefs removeObjectForKey:key(bit)];
    } else {
        if (mode==Never) _enabled &= ~field; else _enabled |= field;
        if (mode==Always) _always |= field; else _always &= ~field;
        [prefs setInteger:mode forKey:key(field)];
    }
    [self sync];
    if (self.changed) self.changed();
    _choseSource=NO;
}
- (void)addTo:(NSMenu *)menu {
    NSMenuItem *parent=[menu addItemWithTitle:L(@"显示项目",@"Show") action:nil keyEquivalent:@""];
    parent.enabled=YES;
    parent.submenu=_options=[NSMenu new];
    NSArray *titles=@[L(@"CPU 使用率",@"CPU usage"),L(@"GPU 使用率",@"GPU usage"),
        L(@"内存用量",@"Memory used"),L(@"内存压力",@"Memory pressure"),
        L(@"预计续航",@"Battery time"),L(@"限速信号",@"Throttling signals"),
        L(@"交换内存（菜单）",@"Swap in menu"),L(@"上传速度",@"Upload"),L(@"下载速度",@"Download"),
        L(@"本地模型",@"Local model")];
    for (NSUInteger i=0; i<titles.count; i++) {
        Fields field=1UL<<i;
        if (!(_available&field)) continue;
        NSMenuItem *row=[_options addItemWithTitle:titles[i] action:NULL keyEquivalent:@""];
        row.tag=field;
        if (field & (Runtime|Thermal|ModelStatus)) {
            row.representedObject=titles[i];
            row.submenu=[NSMenu new];
            NSArray *labels=field==ModelStatus ? sources() : @[L(@"自动",@"Auto"),L(@"始终显示",@"Always"),L(@"不显示",@"Off")];
            for (NSString *label in labels) {
                NSMenuItem *choice=[row.submenu addItemWithTitle:label action:@selector(select:) keyEquivalent:@""];
                choice.target=self; choice.tag=row.submenu.numberOfItems-1; choice.representedObject=@(field);
            }
            if (field==ModelStatus) {
                row.submenu.autoenablesItems=NO;
                [row.submenu addItem:NSMenuItem.separatorItem];
                NSMenuItem *keep=[row.submenu addItemWithTitle:L(@"空闲时也显示",@"Show when idle") action:@selector(select:) keyEquivalent:@""];
                keep.target=self;keep.tag=100;keep.representedObject=@(field);
                [row.submenu itemAtIndex:Ollama].toolTip=L(@"仅查询本机 11434 端口的已加载模型",@"Read loaded models from this Mac on port 11434");
                [row.submenu itemAtIndex:LMStudio].toolTip=L(@"仅查询本机 1234 端口的已加载模型",@"Read loaded models from this Mac on port 1234");
            }
        } else {
            row.target=self;row.action=@selector(select:);
        }
    }
    [_options addItem:NSMenuItem.separatorItem];
    [_options addItemWithTitle:L(@"恢复默认显示",@"Restore defaults") action:@selector(select:) keyEquivalent:@""].target=self;
    [self sync];
}
@end

#if !NETWORK_ONLY
NSString *thermalDetail(Heat heat) {
    NSString *level=L(@"未知",@"Unknown");
    switch(heat.state) {
        case NSProcessInfoThermalStateNominal: level=L(@"正常",@"Nominal");break;
        case NSProcessInfoThermalStateFair: level=L(@"温热",@"Fair");break;
        case NSProcessInfoThermalStateSerious: level=L(@"较高",@"Serious");break;
        case NSProcessInfoThermalStateCritical: level=L(@"过热",@"Critical");break;
    }
    return [L(@"热状态  ",@"Thermal state  ") stringByAppendingString:level];
}
NSString *heatLabel(Heat heat, LimitSignals signals, DisplayMode mode) {
    if (mode==Never) return nil;
    if (heat.limit>=0 && heat.limit<100)
        return [NSString stringWithFormat:L(@"CPU 速度上限 %d%%",@"CPU speed cap %d%%"),heat.limit];
    double share=MAX(signals.cpu,signals.gpu);
    if (mode==Automatic && share<.01) return nil;
    if (share<0) return L(@"限速信号  —",@"Throttle signal  —");
    if (!share && signals.cpu==0 && signals.gpu==0) return L(@"限速信号占时  0%",@"Trigger time  0%");
    NSString *device=signals.cpu>=signals.gpu ? @"CPU" : @"GPU";
    return [NSString stringWithFormat:L(@"%@ 限速占时  %@",@"%@ trigger time  %@"),device,shareText(share)];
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
