#import "Signals.h"
#include <dlfcn.h>
#include <math.h>

// Optional hardware counters. The interface is not guaranteed across OS
// releases. Reject missing symbols and any channel schema we don't know.
typedef struct {
    CFMutableDictionaryRef (*channels)(CFStringRef,CFStringRef,uint64_t,uint64_t,uint64_t);
    CFTypeRef (*subscribe)(void *,CFMutableDictionaryRef,CFMutableDictionaryRef *,uint64_t,CFTypeRef);
    CFDictionaryRef (*read)(CFTypeRef,CFMutableDictionaryRef,CFTypeRef);
    NSString *(*name)(NSDictionary *);
    int (*format)(NSDictionary *);
    int (*count)(NSDictionary *);
    NSString *(*state)(NSDictionary *,int);
    int64_t (*ticks)(NSDictionary *,int);
} CounterAPI;
static CounterAPI io;
static BOOL resolveCounters(void) {
    static dispatch_once_t once;
    static BOOL ok;
    dispatch_once(&once, ^{
        void *lib=dlopen("/usr/lib/libIOReport.dylib",RTLD_LAZY|RTLD_LOCAL);
        if (!lib) return;
        io.channels=dlsym(lib,"IOReportCopyChannelsInGroup");
        io.subscribe=dlsym(lib,"IOReportCreateSubscription");
        io.read=dlsym(lib,"IOReportCreateSamples");
        io.name=dlsym(lib,"IOReportChannelGetChannelName");
        io.format=dlsym(lib,"IOReportChannelGetFormat");
        io.count=dlsym(lib,"IOReportStateGetCount");
        io.state=dlsym(lib,"IOReportStateGetNameForIndex");
        io.ticks=dlsym(lib,"IOReportStateGetResidency");
        ok=io.channels && io.subscribe && io.read && io.name && io.format && io.count && io.state && io.ticks;
    });
    return ok;
}

double activeShare(Counts a, Counts b) {
    if (a.on<0 || a.off<0 || b.on<a.on || b.off<a.off) return -1;
    double on=b.on-a.on, off=b.off-a.off;
    return on+off>0 ? on/(on+off) : -1;
}
NSString *shareText(double f) {
    if (!isfinite(f) || f<0 || f>1) return @"—";
    if (f>0 && f<.01) return @"<1%";
    return [NSString stringWithFormat:@"%ld%%",lround(100*f)];
}

enum { Capacity=128, History=10 };
typedef struct { double stamp; Counts channel[Capacity]; } Snapshot;

@implementation SignalReader {
    CFTypeRef _subscription;
    CFMutableDictionaryRef _subscribed;
    NSMutableDictionary *_filter;
    NSArray<NSString *> *_names;
    BOOL _gpu[Capacity],_tried;
    Snapshot _history[History];
    NSUInteger _count;
}
- (instancetype)init {
    if ((self=[super init])) [self pause];
    return self;
}
- (BOOL)connect {
    if (_subscription) return YES;
    if (_tried) return NO;
    _tried=YES;
    if (!resolveCounters()) return NO;
    NSDictionary *available=CFBridgingRelease(io.channels(CFSTR("SoC Stats"),CFSTR("Events"),0,0,0));
    if (![available isKindOfClass:NSDictionary.class] ||
        ![available[@"IOReportChannels"] isKindOfClass:NSArray.class]) return NO;
    NSMutableArray *channels=[NSMutableArray new], *names=[NSMutableArray new];
    NSRegularExpression *match=[NSRegularExpression regularExpressionWithPattern:
        @"^([PEM]CPU[0-9]*|GFX_(SOC|FAB|QOS|C1PPT))_THROTTLE_[A-Z0-9_]+_TRIG[0-9]*$" options:0 error:nil];
    for (NSDictionary *entry in available[@"IOReportChannels"]) {
        if (![entry isKindOfClass:NSDictionary.class] || io.format(entry)!=2) continue;
        NSString *name=io.name(entry);
        if (![name isKindOfClass:NSString.class] || ![name containsString:@"_THROTTLE_"]) continue;
        if (![match firstMatchInString:name options:0 range:NSMakeRange(0,name.length)]) continue;
        if (channels.count==Capacity) return NO;
        _gpu[channels.count]=[name hasPrefix:@"GFX_"];
        [names addObject:[name copy]];
        [channels addObject:entry];
    }
    if (!channels.count) return NO;
    _names=[names copy];
    _filter=[available mutableCopy];
    _filter[@"IOReportChannels"]=channels;
    _subscription=io.subscribe(NULL,(__bridge CFMutableDictionaryRef)_filter,&_subscribed,0,NULL);
    return _subscription!=NULL;
}
- (void)sampleAt:(double)time minimumInterval:(double)interval {
    if (_count) {
        double age=time-_history[_count-1].stamp;
        if (age>0 && age<interval*.95) return;
        if (age<=0 || age>30) [self pause];
    }
    if (![self connect]) return;
    NSDictionary *sample=CFBridgingRelease(io.read(_subscription,(__bridge CFMutableDictionaryRef)_filter,NULL));
    NSArray *channels=[sample isKindOfClass:NSDictionary.class] ? sample[@"IOReportChannels"] : nil;
    if (![channels isKindOfClass:NSArray.class] || channels.count!=_names.count) {
        [self pause];return;
    }
    // Compare cumulative values against the oldest available sample within
    // the last 30 seconds. Concurrent triggers can overlap, so never sum them.
    NSUInteger drop=0;
    while (drop<_count && (time-_history[drop].stamp>30 || _count-drop>=History)) drop++;
    if (drop) {
        _count-=drop;
        memmove(_history,_history+drop,_count*sizeof(Snapshot));
    }
    Snapshot *next=&_history[_count];
    next->stamp=time;
    LimitSignals result={-1,-1};
    for (NSUInteger i=0; i<channels.count; i++) {
        NSDictionary *c=channels[i];
        Counts t={-1,-1};
        if ([c isKindOfClass:NSDictionary.class] && io.format(c)==2 && [io.name(c) isEqual:_names[i]] &&
            io.count(c)==2 && [io.state(c,0) isEqual:@"INACT"] && [io.state(c,1) isEqual:@"ACT"]) {
            t.on=io.ticks(c,1); t.off=io.ticks(c,0);
        }
        next->channel[i]=t;
        if (!_count) continue;
        double f=activeShare(_history[0].channel[i],t);
        if (_gpu[i]) result.gpu=MAX(result.gpu,f);
        else result.cpu=MAX(result.cpu,f);
    }
    _values=result; _count++;
}
- (void)pause {
    _count=0;
    _values=(LimitSignals){-1,-1};
}
- (void)stop {
    [self pause];
    if (_subscription) CFRelease(_subscription);
    if (_subscribed) CFRelease(_subscribed);
    _subscription=NULL; _subscribed=NULL; _filter=nil; _names=nil;
    _tried=NO;
}
- (void)dealloc {
    if (_subscription) CFRelease(_subscription);
    if (_subscribed) CFRelease(_subscribed);
}
@end
