#import "View.h"
#import <IOKit/ps/IOPowerSources.h>
#import <ServiceManagement/ServiceManagement.h>

#define prefs NSUserDefaults.standardUserDefaults
#define HAS_FLOW NETWORK_ONLY
#define HAS_DESK (!NETWORK_ONLY)
#if NETWORK_ONLY
#define Product L(@"轻览网速",@"LightGauge Flow")
#else
#define Product L(@"轻览仪表",@"LightGauge Desk")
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
    NSButton *_welcomeLogin;
    BOOL _loginChoice;
#if HAS_FLOW
    NSStatusItem *_item;
    NSMenuItem *_upload,*_download;
    BOOL _open;
    Traffic _lastNet;
    NSString *_up,*_down;
#endif
#if HAS_DESK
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
    SignalReader *_reader;
    LimitSignals _signals;
    dispatch_queue_t _readingQueue;
    NSUInteger _epoch;
    BOOL _pending, _observing;
    double _nextSignal;
    NSMenuItem *_signalInfo,*_modelInfo;
    ModelReader *_models;
    double _modelNoticeUntil;
#endif
}
#if HAS_FLOW
- (void)speedMenu {
    _upload.hidden=!(_settings.enabled&Upload);
    _download.hidden=!(_settings.enabled&Download);
    _upload.title=_upload.hidden ? @"" : [NSString stringWithFormat:L(@"上传    %@%@",@"Upload    %@%@"),_up?:@"—",_up && ![_up isEqual:@"—"]?@"B/s":@""];
    _download.title=_download.hidden ? @"" : [NSString stringWithFormat:L(@"下载    %@%@",@"Download    %@%@"),_down?:@"—",_down && ![_down isEqual:@"—"]?@"B/s":@""];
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
    if (up) [labels addObject:[L(@"上传 ",@"Upload ") stringByAppendingString:up]];
    if (down) [labels addObject:[L(@"下载 ",@"Download ") stringByAppendingString:down]];
    _item.button.accessibilityLabel=[labels componentsJoinedByString:L(@"，",@", ")];
    if (_open) [self speedMenu];
}
- (void)menuWillOpen:(NSMenu *)menu{_open=YES;}
- (void)menuDidClose:(NSMenu *)menu{_open=NO;}
- (void)setupNet {
    _item=[NSStatusBar.systemStatusBar statusItemWithLength:60];
    _item.autosaveName=@"LightFlow";
    _item.menu=_menu;
    _item.button.toolTip=L(@"K / M / G 表示 KB/s、MB/s、GB/s",@"K / M / G indicate KB/s, MB/s and GB/s");
}
#endif
#if HAS_DESK
- (void)gaugeMenu {
    Fields f=_settings.enabled;
    _memInfo.hidden=!(f&(UsedRAM|Pressure));
    _swapInfo.hidden=!(f&Swap);
    _heatInfo.hidden=_signalInfo.hidden=!(f&Thermal);
    _modelInfo.hidden=!(f&ModelStatus);
    _memInfo.title=_swapInfo.title=_heatInfo.title=_signalInfo.title=_modelInfo.title=@"";
    if (!_memInfo.hidden) {
        Memory m=readMemoryFields(f&UsedRAM,f&Pressure);
        NSMutableArray *parts=[NSMutableArray array];
        if (f&UsedRAM) [parts addObject:m.used<0 ? L(@"内存余量未知",@"Available memory unknown") :
            [NSString stringWithFormat:L(@"估算可用 %.1f GiB",@"Approx. %.1f GiB available"),m.total-m.used]];
        if (f&Pressure) [parts addObject:[L(@"内存压力 ",@"Pressure  ") stringByAppendingString:pressureLabel(m.pressure)]];
        _memInfo.title=[parts componentsJoinedByString:@" · "];
    }
    if (!_swapInfo.hidden) {
        double swap=swapMiB();
        NSString *value=swap<0?@"—":(swap<1024?[NSString stringWithFormat:@"%.0f MiB",swap]:[NSString stringWithFormat:@"%.1f GiB",swap/1024]);
        _swapInfo.title=[L(@"交换内存  ",@"Swap  ") stringByAppendingString:value];
    }
    if (!_heatInfo.hidden) {
        [_thermal update];
        Heat t=_thermal.value;
        _heatInfo.title=thermalDetail(t);
        if (t.limit>=0) _heatInfo.title=[_heatInfo.title stringByAppendingFormat:L(@" · CPU 速度上限 %d%%",@" · CPU speed cap %d%%"),t.limit];
        _signalInfo.title=[NSString stringWithFormat:L(@"限速信号占时   CPU %@   GPU %@",@"Throttle triggers   CPU %@   GPU %@"),
                           shareText(_signals.cpu),shareText(_signals.gpu)];
        _signalInfo.toolTip=L(@"近 30 秒，取单个限速信号的最高活跃时间占比。横线表示数据不足。",
                             @"Highest active time share of a single throttle signal in up to 30 seconds. A dash means unavailable.");
    }
    if (!_modelInfo.hidden) {
        NSString *state=stateDescription(_models.state);
        NSString *summary=_models.details;
        if (summary.length>50) summary=[summary substringWithRange:[summary rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,49)]];
        _modelInfo.title=summary.length ? [NSString stringWithFormat:@"%@ · %@%@",state,summary,
                  _models.details.length>summary.length?@"…":@""] : state;
        _modelInfo.toolTip=_models.details;
        _modelInfo.enabled=_models.state==NeedsAccess || _models.state==Offline || _models.state==InvalidResponse;
        if (_modelInfo.enabled) _modelInfo.title=[_modelInfo.title stringByAppendingString:@"…"];
    }
}
- (void)modelHelp:(id)sender {
    if (_dialog || !(_settings.enabled&ModelStatus) || !modelEndpoint(_settings.source)) return;
    if (_models.state!=NeedsAccess && _models.state!=Offline && _models.state!=InvalidResponse) return;
    _dialog=YES;
    [NSApp activate];
    NSAlert *a=[NSAlert new];
    a.messageText=stateDescription(_models.state);
    if (_models.state==NeedsAccess) {
        a.informativeText=_settings.source==LMStudio ?
            L(@"请在 LM Studio 的 Developer → Server Settings 检查访问设置。轻览不使用密钥，无法读取需要密钥的模型列表。",
              @"Check Developer → Server Settings in LM Studio. LightGauge can’t read a list that requires an API token.") :
            L(@"请检查本机 Ollama 服务的访问设置。轻览不使用密钥，无法读取需要密钥的模型列表。",
              @"Check access in your local Ollama server. LightGauge can’t read a list that requires an API token.");
    } else {
        a.informativeText=_settings.source==Ollama ?
          L(@"请检查本机 Ollama 服务是否在端口 11434 运行。",@"Check that Ollama is running on this Mac on port 11434.") :
          L(@"请检查 LM Studio 本地服务器及端口 1234，需支持 v1 模型列表。",@"Check your LM Studio server on port 1234. It needs to support the v1 model list.");
    }
    [a addButtonWithTitle:L(@"好",@"OK")];
    NSString *bundle=_settings.source==Ollama ? @"com.electron.ollama" : @"ai.elementlabs.lmstudio";
    NSURL *app=[NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:bundle];
    if (app) [a addButtonWithTitle:_settings.source==Ollama ? L(@"打开 Ollama",@"Open Ollama") : L(@"打开 LM Studio",@"Open LM Studio")];
    NSModalResponse choice=[a runModal];
    _dialog=NO;
    if (choice==NSAlertSecondButtonReturn && app)
        [NSWorkspace.sharedWorkspace openApplicationAtURL:app configuration:NSWorkspaceOpenConfiguration.configuration completionHandler:nil];
}
- (void)modelChanged {
    [self render];
    // Only an explicit choice can bring up a dialog. Background checks stay quiet.
    BOOL recent=_modelNoticeUntil>NSProcessInfo.processInfo.systemUptime;
    _modelNoticeUntil=0;
    if (recent && _models.state==NeedsAccess && [self deskVisible]) [self modelHelp:nil];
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
- (BOOL)deskVisible {
    return _panel.visible && (_panel.occlusionState&NSWindowOcclusionStateVisible) && !_sleep && !_asleep && !_inactive;
}
- (void)render {
    if (![self deskVisible]) return;
    Fields f=_settings.enabled;
    if (!_charge.battery && [_settings mode:Runtime]!=Always) f &= ~Runtime;
    Heat t=_thermal.value;
    NSString *heat=heatLabel(t,_signals,[_settings mode:Thermal]);
    BOOL alarm=(t.limit>=0 && t.limit<100) || MAX(_signals.cpu,_signals.gpu)>=.01;
    NSInteger severity=alarm ? MAX(2,t.state) : 0;
    NSString *model=(f&ModelStatus) ? _models.card : nil;
    if (!model && [_settings mode:ModelStatus]==Always) model=stateDescription(_models.state);
    [_gauge showCPU:_cpu gpu:_graphics memory:_memory charge:(f&Runtime)?_charge:(Charge){0}
             fields:f model:model heat:heat severity:severity
            animate:!_low && !_charge.battery && t.state<2 && !alarm];
}
// Counter reads share the existing refresh timer and never block AppKit.
- (void)sampleSignals:(double)now {
    if (_pending || now<_nextSignal) return;
    NSUInteger epoch=_epoch;
    double period=_low?18:_charge.battery?12:8;
    if (_thermal.value.state>=NSProcessInfoThermalStateSerious) period=_low?12:_charge.battery?8:4;
    _nextSignal=now+period-.3;
    _pending=YES;
    SignalReader *reader=_reader;
    dispatch_async(_readingQueue, ^{
        @autoreleasepool {
            [reader sampleAt:now minimumInterval:1];
            LimitSignals result=reader.values;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (epoch!=self->_epoch) return;
                self->_pending=NO;
                if (![self deskVisible] || !(self->_settings.enabled&Thermal)) return;
                self->_signals=result;
                [self render];
            });
        }
    });
}
- (void)resetSampling {
    _epoch++; _pending=NO; _nextSignal=0;
    _signals=(LimitSignals){-1,-1};
    _lastCPU.valid=NO;_count=_cursor=0;
    _cpu=_graphics=-1; _memory=(Memory){-1,0,0};
    [_models stop];
    SignalReader *reader=_reader;
    BOOL enabled=(_settings.enabled&Thermal)!=0;
    dispatch_async(_readingQueue, ^{ if (enabled) [reader pause]; else [reader stop]; });
}
- (void)readGauge {
    if (![self deskVisible]) return;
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
    double now=NSProcessInfo.processInfo.systemUptime;
    if (f&Thermal) [self sampleSignals:now];
    if (f&ModelStatus) [_models update:_settings.source time:now interval:_low?30:_charge.battery?20:10];
    [self render];
}
- (void)windowDidChangeOcclusionState:(NSNotification *)n {
    [self schedule];
    if ([self deskVisible]) [self render];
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
#if HAS_FLOW
    [self readNet];
#endif
#if HAS_DESK
    if (_settings.enabled&(FastFields|Thermal|ModelStatus)) [self readGauge];
#endif
}
- (void)schedule {
    BOOL needsTimer=NO;
    int delay=interval(_low,_charge.battery);
#if HAS_FLOW
    needsTimer=(_settings.enabled&NetFields)!=0;
#endif
#if HAS_DESK
    BOOL observing=[self deskVisible];
    BOOL changed=observing!=_observing;
    if (changed) {
        _observing=observing;
        [self resetSampling];
    }
    if (observing && (_settings.enabled&(FastFields|Thermal|ModelStatus))) {
        if (!needsTimer && !(_settings.enabled&FastFields)) delay=_low?18:_charge.battery?12:8;
        needsTimer=YES;
    }
#endif
    if (!needsTimer || _sleep || _inactive || _asleep) delay=0;
    if (_period==delay) {
#if HAS_DESK
        if (delay && changed && observing) [self readGauge];
#endif
        return;
    }
    _period=delay;
    [_timer invalidate];_timer=nil;
#if HAS_FLOW
    _lastNet=(Traffic){0};
#endif
#if HAS_DESK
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
#if HAS_DESK
    [_thermal update];
    [self render];
#endif
}
- (void)applyOptions {
    Fields f=_settings.enabled;
    [_timer invalidate];_timer=nil;_period=0;
#if HAS_FLOW
    _up=_down=nil;
    _item.button.image=nil;
    _item.button.accessibilityLabel=@"";
    _item.visible=(f&NetFields)!=0;
    _item.button.toolTip=L(@"K / M / G 表示 KB/s、MB/s、GB/s",@"K / M / G indicate KB/s, MB/s and GB/s");
    [self speedMenu];
#endif
#if HAS_DESK
    _modelNoticeUntil=_settings.choseSource ? NSProcessInfo.processInfo.systemUptime+5 : 0;
    [self resetSampling];
    if (!(f&LoadGPU) && _gpu) { IOObjectRelease(_gpu);_gpu=0; }
    [_thermal setMonitoring:(f&Thermal)!=0];
    if (f&DeskFields) [_panel orderFrontRegardless];
    else [_panel orderOut:nil];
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
- (void)openLoginSettings:(id)sender {
    [SMAppService openSystemSettingsLoginItems];
}
- (void)login:(id)sender {
    SMAppService *service=SMAppService.mainAppService;
    if (service.status==SMAppServiceStatusRequiresApproval) { [self openLoginSettings:nil];return; }
    NSError *error=nil;
    if (service.status==SMAppServiceStatusEnabled) [service unregisterAndReturnError:&error];
    else [service registerAndReturnError:&error];
    if (service.status==SMAppServiceStatusRequiresApproval) { [self openLoginSettings:nil];return; }
    if (error) {
        NSAlert *a=[NSAlert new];
        a.messageText=L(@"无法更改登录项",@"Couldn’t change login items");
        a.informativeText=[NSString stringWithFormat:
            L(@"请先将%@拖到“应用程序”，再到“登录项”中添加。",@"Move %@ to Applications, then add it in Login Items."),Product];
        [a addButtonWithTitle:L(@"打开登录项",@"Open Login Items")];
        [a addButtonWithTitle:L(@"稍后",@"Later")];
        if ([a runModal]==NSAlertFirstButtonReturn) [self openLoginSettings:nil];
    }
}
- (void)quit:(id)sender { [NSApp terminate:nil]; }
- (NSMenuItem *)entry:(NSString *)title action:(SEL)action {
    NSMenuItem *m=[_menu addItemWithTitle:title action:action keyEquivalent:@""];
    m.target=self; m.enabled=action!=NULL;
    return m;
}
- (void)menuNeedsUpdate:(NSMenu *)menu {
#if HAS_FLOW
    [self speedMenu];
#endif
#if HAS_DESK
    [self gaugeMenu];
#endif
    SMAppServiceStatus st=SMAppService.mainAppService.status;
    _login.toolTip=L(@"如需批准，将打开系统设置中的登录项。",@"If approval is needed, Login Items will open in System Settings.");
    _login.state=st==SMAppServiceStatusEnabled?NSControlStateValueOn:NSControlStateValueOff;
    _login.title=st==SMAppServiceStatusRequiresApproval ?
        L(@"需要允许登录项…",@"Approve in Login Items…") : L(@"登录时打开",@"Open at Login");
    _freq.title=!_period ? L(@"按状态变化更新",@"Updates on change") :
        [NSString stringWithFormat:L(@"%@ · 每 %d 秒更新",@"%@ · Every %d s"),
         _low?L(@"低电量模式",@"Low Power Mode"):_charge.battery?L(@"电池",@"Battery"):L(@"接电",@"Plugged in"),_period];
}
- (void)buildMenu {
    _menu=[[NSMenu alloc]initWithTitle:Product];
    _menu.delegate=self; _menu.autoenablesItems=NO;
    [_menu addItem:[NSMenuItem sectionHeaderWithTitle:Product]];
#if HAS_FLOW
    _upload=[self entry:L(@"上传",@"Upload") action:NULL];
    _download=[self entry:L(@"下载",@"Download") action:NULL];
#endif
#if HAS_DESK
    _memInfo=[self entry:L(@"内存",@"Memory") action:NULL];
    _swapInfo=[self entry:L(@"交换内存",@"Swap") action:NULL];
    _signalInfo=[self entry:L(@"限速信号",@"Throttling signals") action:NULL];
    _heatInfo=[self entry:L(@"热状态",@"Thermal state") action:NULL];
    _modelInfo=[self entry:L(@"本地模型",@"Local model") action:@selector(modelHelp:)];
#endif
    _freq=[self entry:L(@"更新间隔",@"Refresh interval") action:NULL];
    [_menu addItem:NSMenuItem.separatorItem];
    [_settings addTo:_menu];
#if HAS_DESK
    [self entry:L(@"恢复默认位置",@"Reset position") action:@selector(reset:)];
#endif
    NSMenuItem *lang=[self entry:@"语言 / Language" action:NULL];
    lang.enabled=YES;lang.submenu=[NSMenu new];
    for (NSString *name in languageNames()) {
        NSMenuItem *choice=[lang.submenu addItemWithTitle:name action:@selector(switchLanguage:) keyEquivalent:@""];
        choice.target=self;choice.tag=lang.submenu.numberOfItems-1;
        choice.state=choice.tag==selectedLanguage();
    }
    _login=[self entry:L(@"登录时打开",@"Open at Login") action:@selector(login:)];
    [self entry:L(@"使用说明…",@"Quick start…") action:@selector(help:)];
    [_menu addItem:NSMenuItem.separatorItem];
    [self entry:[L(@"退出",@"Quit ") stringByAppendingString:Product] action:@selector(quit:)];
}
- (void)switchLanguage:(id)sender {
    BOOL welcome=[sender isKindOfClass:NSPopUpButton.class];
    Language value=welcome ? [(NSPopUpButton *)sender indexOfSelectedItem] : [(NSMenuItem *)sender tag];
    if (value==selectedLanguage()) return;
    chooseLanguage(value);
    [self buildMenu];
#if HAS_DESK
    _gauge.menu=_menu; _panel.title=Product;
#endif
#if HAS_FLOW
    _item.menu=_menu;
#endif
    [self applyOptions];
    if (welcome && _dialog) {
        _loginChoice=_welcomeLogin.state==NSControlStateValueOn;
        [NSApp stopModalWithCode:1800];
    }
}
- (void)help:(id)sender {
    if (_dialog) return;
    _dialog=YES; [NSApp activate];
    BOOL enabled=SMAppService.mainAppService.status==SMAppServiceStatusEnabled;
    _loginChoice=enabled;
    NSModalResponse r;
    do {
        NSAlert *a=[NSAlert new];
        a.messageText=Product;
#if NETWORK_ONLY
        a.informativeText=L(@"菜单栏上排是上传，下排是下载。点数字可自选显示项目。",
                            @"Upload appears above download in the menu bar. Click the rates to choose what to show.");
#else
        a.informativeText=L(@"仪表在桌面左上角。拖动可换位置，右键可选择显示项目。",
                            @"Look in the upper left of your desktop. Drag to move the panel. Right-click to choose what to show.");
#endif
        _welcomeLogin=[NSButton checkboxWithTitle:L(@"登录时打开",@"Open at Login") target:nil action:NULL];
        _welcomeLogin.state=_loginChoice?NSControlStateValueOn:NSControlStateValueOff;
        _welcomeLogin.toolTip=L(@"如需批准，将打开系统设置中的登录项。",@"If approval is needed, Login Items will open in System Settings.");
        [_welcomeLogin sizeToFit];
        NSPopUpButton *picker=[[NSPopUpButton alloc]initWithFrame:NSMakeRect(0,0,185,25) pullsDown:NO];
        [picker addItemsWithTitles:languageNames()];[picker selectItemAtIndex:selectedLanguage()];
        picker.target=self;picker.action=@selector(switchLanguage:);
        picker.accessibilityLabel=@"语言 / Language";
        NSImageView *globe=[NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:@"globe" accessibilityDescription:@"语言 / Language"]];
        globe.contentTintColor=NSColor.secondaryLabelColor;
        NSStackView *row=[NSStackView stackViewWithViews:@[globe,picker]];
        row.orientation=NSUserInterfaceLayoutOrientationHorizontal;
        row.spacing=5;
        NSStackView *options=[NSStackView stackViewWithViews:@[row,_welcomeLogin]];
        options.orientation=NSUserInterfaceLayoutOrientationVertical;
        options.alignment=NSLayoutAttributeCenterX;
        options.spacing=10;
        [options setFrameSize:options.fittingSize];
        a.accessoryView=options;
        [a addButtonWithTitle:L(@"好",@"Done")];
        r=[a runModal];
        if (r==NSAlertFirstButtonReturn) _loginChoice=(_welcomeLogin.state==NSControlStateValueOn);
        _welcomeLogin=nil;
    } while (r==1800);
    _dialog=NO;
    if (r==NSAlertFirstButtonReturn && _loginChoice!=enabled) [self login:nil];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    if (_dialog) { [NSApp activate];return NO; }
    [NSApp activate];
    // Reopening may be the only way to reach settings if every field is hidden.
    // Keep the bottom actions reachable on the display containing the pointer.
    [_menu update];
    NSPoint point=NSEvent.mouseLocation;
    for (NSScreen *screen in NSScreen.screens) {
        if (!NSPointInRect(point,screen.frame)) continue;
        NSRect safe=NSInsetRect(screen.visibleFrame,16,24);
        NSSize size=_menu.size;
        point.x=MAX(NSMinX(safe),MIN(point.x,NSMaxX(safe)-size.width));
        point.y=MIN(NSMaxY(safe),MAX(point.y,NSMinY(safe)+size.height));
        break;
    }
    [_menu popUpMenuPositioningItem:nil atLocation:point inView:nil];
    return YES;
}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    Fields available=0;
    __weak Monitor *weakSelf=self;
#if HAS_FLOW
    available|=NetFields;
#endif
#if HAS_DESK
    available|=DeskFields|Swap;
    _thermal=[ThermalMonitor new];
    _models=[ModelReader new];
    _reader=[SignalReader new];
    _readingQueue=dispatch_queue_create("LightGauge.Counters",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_UTILITY,0));
    _signals=(LimitSignals){-1,-1};
    _thermal.changed=^{ [weakSelf render]; };
    _models.changed=^{ [weakSelf modelChanged]; };
#endif
    _settings=[[Settings alloc]initWithFields:available];
    _settings.changed=^{ [weakSelf applyOptions]; };
    [self buildMenu];
#if HAS_FLOW
    [self setupNet];
#endif
#if HAS_DESK
    [self setupDesk];
#endif
    NSNotificationCenter *ws=NSWorkspace.sharedWorkspace.notificationCenter;
    for (NSString *key in @[NSWorkspaceScreensDidSleepNotification,NSWorkspaceScreensDidWakeNotification,NSWorkspaceWillSleepNotification,NSWorkspaceDidWakeNotification,NSWorkspaceSessionDidResignActiveNotification,NSWorkspaceSessionDidBecomeActiveNotification]) {
        [ws addObserver:self selector:@selector(state:) name:key object:nil];
    }
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(state:) name:NSProcessInfoPowerStateDidChangeNotification object:nil];
    _power=IOPSNotificationCreateRunLoopSource(powerCallback,(__bridge void *)self);
    if (_power) CFRunLoopAddSource(CFRunLoopGetMain(),_power,kCFRunLoopCommonModes);
    [self applyOptions];
    if (![prefs boolForKey:@"WelcomeSeen"]) {
        [prefs setBool:YES forKey:@"WelcomeSeen"];
        [self performSelector:@selector(help:) withObject:nil afterDelay:0];
    }
}
- (void)applicationWillTerminate:(NSNotification *)n {
    [_timer invalidate];
    if (_power) { CFRunLoopSourceInvalidate(_power);CFRelease(_power); }
#if HAS_DESK
    [_models stop]; [_thermal setMonitoring:NO];
    if (_gpu) IOObjectRelease(_gpu);
#endif
}
@end
int main(void) {
    @autoreleasepool {
        NSApplication *app=NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        Monitor *delegate=[Monitor new];
        app.delegate=delegate;
        [app run];(void)delegate;
    }
    return 0;
}
