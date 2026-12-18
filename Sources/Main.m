#import "View.h"
#import <IOKit/ps/IOPowerSources.h>
#import <ServiceManagement/ServiceManagement.h>

#define prefs NSUserDefaults.standardUserDefaults
#if NETWORK_ONLY
#define Product @"轻览网速"
#else
#define Product @"轻览仪表"
#endif

@interface Monitor : NSObject <NSApplicationDelegate,NSWindowDelegate,NSMenuDelegate>
- (void)powerChanged;
@end
static void powerCallback(void *ctx){[(__bridge Monitor *)ctx powerChanged];}

@implementation Monitor {
    NSMenu *_menu;
    NSMenuItem *_login,*_freq;
    NSTimer *_timer;
    CFRunLoopSourceRef _power;
    BOOL _sleep,_inactive,_asleep,_low,_dialog;
    int _period;
    Charge _charge;
    Settings *_settings;
#if NETWORK_ONLY
    NSStatusItem *_item;
    NSMenuItem *_upload,*_download;
    BOOL _open;
    Traffic _lastNet;
    NSString *_up,*_down;
#else
    NSPanel *_panel;
    GaugeView *_gauge;
    NSMenuItem *_memInfo,*_swapInfo;
    io_service_t _gpu;
    CPU _lastCPU;
    int _samples[3],_count,_cursor;
    BOOL _moving;
    ThermalMonitor *_thermal;
    NSMenuItem *_heatInfo;
    int _cpu,_graphics;
    Memory _memory;
#endif
}
#if NETWORK_ONLY
- (void)speedMenu {
    _upload.hidden=!(_settings.enabled&Upload);
    _download.hidden=!(_settings.enabled&Download);
    _upload.title=_upload.hidden ? @"" : [NSString stringWithFormat:@"上传    %@%@",_up?:@"—",_up && ![_up isEqual:@"—"]?@"B/s":@""];
    _download.title=_download.hidden ? @"" : [NSString stringWithFormat:@"下载    %@%@",_down?:@"—",_down && ![_down isEqual:@"—"]?@"B/s":@""];
}
- (void)readNet {
    Fields f=_settings.enabled&NetFields;
    if (!f) return;
    Traffic current={0};
    Rate r={-1,-1};
    if (network(&current)) r=delta(&current,&_lastNet);
    _lastNet=current;
    NSString *up=(f&Upload)?speed(r.up):nil, *down=(f&Download)?speed(r.down):nil;
    if ((up==_up || [up isEqual:_up]) && (down==_down || [down isEqual:_down])) return;
    _up=up;_down=down;
    [NSAnimationContext beginGrouping];
    NSAnimationContext.currentContext.duration=0;
    NSAnimationContext.currentContext.allowsImplicitAnimation=NO;
    _item.button.image=menuImage(up,down);
    [NSAnimationContext endGrouping];
    NSMutableArray *labels=[NSMutableArray array];
    if (up) [labels addObject:[@"上传 " stringByAppendingString:up]];
    if (down) [labels addObject:[@"下载 " stringByAppendingString:down]];
    _item.button.accessibilityLabel=[labels componentsJoinedByString:@"，"];
    if (_open) [self speedMenu];
}
- (void)menuWillOpen:(NSMenu *)menu{_open=YES;}
- (void)menuDidClose:(NSMenu *)menu{_open=NO;}
- (void)setupNet {
    _item=[NSStatusBar.systemStatusBar statusItemWithLength:60];
    _item.autosaveName=@"LightFlow";
    _item.menu=_menu;
    _item.button.toolTip=@"K / M / G 表示 KB/s、MB/s、GB/s";
}
#else
- (void)gaugeMenu {
    Fields f=_settings.enabled;
    _memInfo.hidden=!(f&(UsedRAM|Pressure));
    _swapInfo.hidden=!(f&Swap);
    _heatInfo.hidden=!(f&Thermal);
    _memInfo.title=_swapInfo.title=_heatInfo.title=@"";
    if (!_memInfo.hidden) {
        Memory m=readMemoryFields(f&UsedRAM,f&Pressure);
        NSMutableArray *parts=[NSMutableArray array];
        if (f&UsedRAM) [parts addObject:m.used<0 ? @"内存余量未知" :
            [NSString stringWithFormat:@"估算可用 %.1f GiB",m.total-m.used]];
        if (f&Pressure) [parts addObject:[@"内存压力" stringByAppendingString:pressureLabel(m.pressure)]];
        _memInfo.title=[parts componentsJoinedByString:@" · "];
    }
    if (!_swapInfo.hidden) {
        double swap=swapMiB();
        _swapInfo.title=swap<0?@"交换内存未知":(swap<1024?[NSString stringWithFormat:@"交换内存 %.0f MiB",swap]:[NSString stringWithFormat:@"交换内存 %.1f GiB",swap/1024]);
    }
    if (!_heatInfo.hidden) {
        [_thermal update];
        Heat t=_thermal.value;
        NSString *cap=t.limit<0 ? @"CPU 上限未知" : [NSString stringWithFormat:@"CPU 上限 %d%%",t.limit];
        _heatInfo.title=[NSString stringWithFormat:@"%@ · %@",heatLabel((Heat){t.state,-1},Always),cap];
    }
}
- (void)place{
    NSScreen *screen=NSScreen.screens.firstObject;
    if(!screen)return;
    NSRect f=screen.visibleFrame;
    NSPoint p=NSMakePoint(NSMinX(f)+20,NSMaxY(f)-184);
    NSString *saved=[prefs stringForKey:@"Position"];
    if(saved){
        NSPoint old=NSPointFromString(saved);
        for(NSScreen *s in NSScreen.screens){
            if(NSPointInRect(NSMakePoint(old.x+82,old.y+82),s.frame)){
                screen=s;p=old;break;
            }
        }
    }
    f=screen.visibleFrame;
    p.x=round(MAX(NSMinX(f),MIN(NSMaxX(f)-164,p.x)));
    p.y=round(MAX(NSMinY(f),MIN(NSMaxY(f)-164,p.y)));
    _moving=NO;
    [_panel setFrameOrigin:p];
}
- (void)windowWillMove:(NSNotification *)n{_moving=YES;}
- (void)windowDidMove:(NSNotification *)n{
    if(_moving && _panel.screen)[prefs setObject:NSStringFromPoint(_panel.frame.origin) forKey:@"Position"];
}
- (void)layout:(NSNotification *)n{[self place];}
- (void)reset:(id)sender{
    [prefs removeObjectForKey:@"Position"];
    [self place];if (_settings.enabled&DeskFields) [_panel orderFrontRegardless];
}
- (void)render {
    if (!_panel.visible || _sleep || _inactive || _asleep) return;
    Fields f=_settings.enabled;
    if (!_charge.battery && [_settings mode:Runtime]!=Always) f &= ~Runtime;
    Heat t=_thermal.value;
    NSString *heat=heatLabel(t,[_settings mode:Thermal]);
    NSInteger severity=heat ? (t.limit>=0 && t.limit<100 ? MAX(2,t.state) : t.state) : 0;
    [_gauge showCPU:_cpu gpu:_graphics memory:_memory charge:(f&Runtime)?_charge:(Charge){0}
             fields:f heat:heat severity:severity
            animate:!_low && !_charge.battery && severity<2];
}
- (void)readGauge {
    if (!_panel.visible || !(_panel.occlusionState&NSWindowOcclusionStateVisible)) return;
    Fields f=_settings.enabled;
    int gpu=(f&LoadGPU)?graphics(&_gpu):-1;
    if(gpu<0)_count=_cursor=0;
    else if(_period==2){
        _samples[_cursor]=gpu;_cursor=(_cursor+1)%3;_count=MIN(3,_count+1);
        int sum=0;for(int i=0;i<_count;i++)sum+=_samples[i];
        gpu=(int)lround((double)sum/_count);
    }
    _graphics=gpu;
    _cpu=(f&LoadCPU)?processor(&_lastCPU):-1;
    _memory=(f&(UsedRAM|Pressure))?readMemoryFields(f&UsedRAM,f&Pressure):(Memory){-1,0,0};
    [self render];
}
- (void)windowDidChangeOcclusionState:(NSNotification *)n {
    _lastCPU.valid=NO;_count=_cursor=0;
    [self schedule];
    if (_panel.occlusionState&NSWindowOcclusionStateVisible) [self render];
}
- (void)appearanceChanged:(NSNotification *)note{
    NSWorkspace *ws=NSWorkspace.sharedWorkspace;
    _panel.alphaValue=ws.accessibilityDisplayShouldReduceTransparency || ws.accessibilityDisplayShouldIncreaseContrast ? 1 : .91;
    _gauge.needsDisplay=YES;
}
- (void)setupDesk{
    NSRect rect=NSMakeRect(0,0,164,164);
    _panel=[[NSPanel alloc]initWithContentRect:rect styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    _panel.title=Product;
    _panel.hidesOnDeactivate=NO;_panel.opaque=NO;_panel.backgroundColor=NSColor.clearColor;
    _panel.hasShadow=NO;_panel.animationBehavior=NSWindowAnimationBehaviorNone;
    _panel.level=kCGDesktopIconWindowLevel+2;
    _panel.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorStationary|NSWindowCollectionBehaviorIgnoresCycle;
    _panel.releasedWhenClosed=NO;
    _gauge=[[GaugeView alloc]initWithFrame:rect];
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 260000
    if(@available(macOS 26.0,*)){
        NSGlassEffectView *glass=[[NSGlassEffectView alloc]initWithFrame:rect];
        glass.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
        glass.style=NSGlassEffectViewStyleClear;
        glass.cornerRadius=28;glass.contentView=_gauge;
        _panel.contentView=glass;
    }else
#endif
    _panel.contentView=_gauge;
    _gauge.menu=_menu;_panel.delegate=self;
    [self appearanceChanged:nil];[self place];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(appearanceChanged:) name:NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(layout:) name:NSApplicationDidChangeScreenParametersNotification object:nil];
}
#endif
- (void)tick:(NSTimer *)timer {
#if NETWORK_ONLY
    [self readNet];
#else
    [self readGauge];
#endif
 }
- (void)schedule {
    BOOL needsTimer=NO;
#if NETWORK_ONLY
    needsTimer=(_settings.enabled&NetFields)!=0;
#else
    if (_panel.visible && (_panel.occlusionState&NSWindowOcclusionStateVisible) &&
        (_settings.enabled&FastFields)) needsTimer=YES;
#endif
    int delay=needsTimer && !_sleep && !_inactive && !_asleep ? interval(_low,_charge.battery) : 0;
    if (_period==delay) return;
    _period=delay;
    [_timer invalidate];_timer=nil;
#if NETWORK_ONLY
    _lastNet=(Traffic){0};
#else
    _lastCPU.valid=NO;_count=_cursor=0;
#endif
    if (!delay) return;
    _timer=[NSTimer timerWithTimeInterval:delay target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    _timer.tolerance=.15*delay;
    [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
    [self tick:nil];
}
- (void)powerChanged {
    _charge=readChargeDetails((_settings.enabled&Runtime)!=0);
    _low=NSProcessInfo.processInfo.lowPowerModeEnabled;
    [self schedule];
#if !NETWORK_ONLY
    [_thermal update];
    [self render];
#endif
}
- (void)applyOptions {
    Fields f=_settings.enabled;
    [_timer invalidate];_timer=nil;_period=0;
#if NETWORK_ONLY
    _up=_down=nil;
    _item.button.image=nil;
    _item.button.accessibilityLabel=@"";
    _item.visible=(f&NetFields)!=0;
    [self speedMenu];
#else
    _cpu=_graphics=-1;_memory=(Memory){-1,0,0};
    if (!(f&LoadGPU) && _gpu) { IOObjectRelease(_gpu);_gpu=0; }
    [_thermal setMonitoring:(f&Thermal)!=0];
    if (f&DeskFields) [_panel orderFrontRegardless];
    else { [_panel orderOut:nil]; }
#endif
    [self powerChanged];
}
- (void)state:(NSNotification *)note{
    NSString *s=note.name;
    if([s isEqual:NSWorkspaceScreensDidSleepNotification])_sleep=YES;
    if([s isEqual:NSWorkspaceScreensDidWakeNotification])_sleep=NO;
    if([s isEqual:NSWorkspaceWillSleepNotification])_asleep=YES;
    if([s isEqual:NSWorkspaceDidWakeNotification])_asleep=NO;
    if([s isEqual:NSWorkspaceSessionDidResignActiveNotification])_inactive=YES;
    if([s isEqual:NSWorkspaceSessionDidBecomeActiveNotification])_inactive=NO;
    [self powerChanged];
}
- (void)login:(id)sender{
    SMAppService *service=SMAppService.mainAppService;
    NSError *error=nil;
    if(service.status==SMAppServiceStatusEnabled)[service unregisterAndReturnError:&error];
    else if(service.status==SMAppServiceStatusRequiresApproval){[SMAppService openSystemSettingsLoginItems];return;}
    else [service registerAndReturnError:&error];
    if(error){
        NSAlert *a=[NSAlert new];
        a.messageText=@"登录项未更改";
        a.informativeText=[NSString stringWithFormat:@"请先将%@放入“应用程序”，再在“系统设置 › 通用 › 登录项与扩展”中手动添加。\n\n%@",Product,error.localizedDescription];
        [a addButtonWithTitle:@"好"];[a addButtonWithTitle:@"打开登录项"];
        if([a runModal]==NSAlertSecondButtonReturn)[SMAppService openSystemSettingsLoginItems];
    }else if(service.status==SMAppServiceStatusRequiresApproval)[SMAppService openSystemSettingsLoginItems];
}
- (void)quit:(id)sender{[NSApp terminate:nil];}
- (NSMenuItem *)entry:(NSString *)title action:(SEL)action{
    NSMenuItem *m=[_menu addItemWithTitle:title action:action keyEquivalent:@""];
    m.target=self;m.enabled=action!=NULL;return m;
}
- (void)menuNeedsUpdate:(NSMenu *)menu{
#if NETWORK_ONLY
    [self speedMenu];
#else
    [self gaugeMenu];
#endif
    SMAppServiceStatus st=SMAppService.mainAppService.status;
    _login.state=st==SMAppServiceStatusEnabled?NSControlStateValueOn:NSControlStateValueOff;
    _login.title=st==SMAppServiceStatusRequiresApproval?@"允许登录时打开…":@"登录时打开";
    _freq.title=!_period ? @"按状态变化更新" : [NSString stringWithFormat:@"%@ · 每 %d 秒更新",_low?@"低电量模式":_charge.battery?@"电池":@"接电",interval(_low,_charge.battery)];
}
- (void)help:(id)sender{
    if(_dialog)return;
    _dialog=YES;
    [NSApp activate];
    NSAlert *a=[NSAlert new];a.messageText=Product;
#if NETWORK_ONLY
    a.informativeText=@"菜单栏上行是上传，下行是下载。点数字可查看完整单位。在“显示项目”中选择上传、下载或两者。\n\n退出后，在聚焦搜索“轻览网速”可重新打开。";
#else
    a.informativeText=@"在桌面左上角找到仪表。按住拖动，右键打开菜单。在“显示项目”中自选读数。温控提示和续航默认按需出现。\n\n退出后，在聚焦搜索“轻览仪表”可重新打开。";
#endif
    NSButton *box=[NSButton checkboxWithTitle:@"登录时打开" target:nil action:NULL];
    BOOL enabled=SMAppService.mainAppService.status==SMAppServiceStatusEnabled;
    box.state=enabled?NSControlStateValueOn:NSControlStateValueOff;
    [box sizeToFit];a.accessoryView=box;
    [a addButtonWithTitle:@"好"];
#if !NETWORK_ONLY
    [a addButtonWithTitle:@"恢复默认位置"];
#endif
    [a addButtonWithTitle:[@"退出" stringByAppendingString:Product]];
    NSModalResponse r=[a runModal];
    _dialog=NO;
    if(r==NSAlertFirstButtonReturn){
        if((box.state==NSControlStateValueOn)!=enabled)[self login:nil];
    }
#if !NETWORK_ONLY
    else if(r==NSAlertSecondButtonReturn)[self reset:nil];
#endif
    else if(r>=NSAlertSecondButtonReturn)[self quit:nil];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible{
    [NSApp activate];
    [_menu popUpMenuPositioningItem:nil atLocation:NSEvent.mouseLocation inView:nil];
    return YES;
}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    _menu=[[NSMenu alloc]initWithTitle:Product];_menu.delegate=self;_menu.autoenablesItems=NO;
    [_menu addItem:[NSMenuItem sectionHeaderWithTitle:Product]];
    Fields available=0;
#if NETWORK_ONLY
    available |= NetFields;
    _upload=[self entry:@"上传" action:NULL];_download=[self entry:@"下载" action:NULL];
#else
    available |= DeskFields|Swap;
    _memInfo=[self entry:@"内存" action:NULL];_swapInfo=[self entry:@"交换内存" action:NULL];
    _heatInfo=[self entry:@"热状态" action:NULL];
    _thermal=[ThermalMonitor new];
#endif
    _freq=[self entry:@"更新间隔" action:NULL];
    [_menu addItem:NSMenuItem.separatorItem];
    _settings=[[Settings alloc]initWithFields:available];
    [_settings addTo:_menu];
    __weak Monitor *weakSelf=self;
    _settings.changed=^{ [weakSelf applyOptions]; };
#if !NETWORK_ONLY
    _thermal.changed=^{ [weakSelf render]; };
    [self entry:@"恢复默认位置" action:@selector(reset:)];
#endif
    _login=[self entry:@"登录时打开" action:@selector(login:)];
    [self entry:@"使用说明…" action:@selector(help:)];
    [_menu addItem:NSMenuItem.separatorItem];
    [self entry:[@"退出" stringByAppendingString:Product] action:@selector(quit:)];
#if NETWORK_ONLY
    [self setupNet];
#else
    [self setupDesk];
#endif
    NSNotificationCenter *ws=NSWorkspace.sharedWorkspace.notificationCenter;
    for(NSString *key in @[NSWorkspaceScreensDidSleepNotification,NSWorkspaceScreensDidWakeNotification,NSWorkspaceWillSleepNotification,NSWorkspaceDidWakeNotification,NSWorkspaceSessionDidResignActiveNotification,NSWorkspaceSessionDidBecomeActiveNotification]){
        [ws addObserver:self selector:@selector(state:) name:key object:nil];
    }
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(state:) name:NSProcessInfoPowerStateDidChangeNotification object:nil];
    _power=IOPSNotificationCreateRunLoopSource(powerCallback,(__bridge void *)self);
    if(_power)CFRunLoopAddSource(CFRunLoopGetMain(),_power,kCFRunLoopCommonModes);
    [self applyOptions];
    if(![prefs boolForKey:@"WelcomeSeen"]){
        [prefs setBool:YES forKey:@"WelcomeSeen"];
        [self performSelector:@selector(help:) withObject:nil afterDelay:0];
    }
}
- (void)applicationWillTerminate:(NSNotification *)n{
    [_timer invalidate];
    if(_power){CFRunLoopSourceInvalidate(_power);CFRelease(_power);}
#if !NETWORK_ONLY
    if(_gpu)IOObjectRelease(_gpu);
#endif
}
@end
int main(void){
    @autoreleasepool{
        NSApplication *app=NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        Monitor *delegate=[Monitor new];app.delegate=delegate;
        [app run];(void)delegate;
    }
    return 0;
}
