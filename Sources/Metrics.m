#import "Language.h"
#import "Metrics.h"
#include <sys/sysctl.h>
#include <net/if_mib.h>
#include <time.h>
#include <math.h>

static BOOL physical(const char *name) {
    if(strncmp(name,"en",2)) return NO;
    return name[2] && strspn(name+2,"0123456789")==strlen(name+2);
}

// All physical links in a single read, with full 64-bit counters.
BOOL network(Traffic *sample) {
    static struct ifmibdata buf[256];
    int mib[]={CTL_NET,PF_LINK,NETLINK_GENERIC,IFMIB_IFALLDATA,0,IFDATA_GENERAL};
    *sample=(Traffic){0};
    size_t size=sizeof(buf);
    if(sysctl(mib,6,buf,&size,NULL,0)<0 || size>sizeof buf)return NO;
    sample->t=clock_gettime_nsec_np(CLOCK_UPTIME_RAW)/1e9;
    for(size_t i=0;i<size/sizeof(buf[0]) && sample->count<64;i++){
        struct ifmibdata *d=&buf[i];
        if(!(d->ifmd_flags&IFF_UP) || !(d->ifmd_flags&IFF_RUNNING) ||
           !physical(d->ifmd_name)) continue;
        Link *l=&sample->links[sample->count++];
        strlcpy(l->name,d->ifmd_name,sizeof l->name);
        l->rx=d->ifmd_data.ifi_ibytes;
        l->tx=d->ifmd_data.ifi_obytes;
    }
    return YES;
}

Rate delta(const Traffic *now,const Traffic *last) {
    double seconds=now->t-last->t;
    if(!last->t || seconds<=0 || seconds>30)return (Rate){-1,-1};
    Rate r={0};
    for(int i=0;i<now->count;i++) {
        const Link *n=now->links+i;
        for(int j=0;j<last->count;j++) {
            const Link *l=last->links+j;
            if(strcmp(n->name,l->name))continue;
            if(n->rx>=l->rx) r.down+=(n->rx-l->rx)/seconds;
            if(n->tx>=l->tx) r.up+=(n->tx-l->tx)/seconds;
            break;
        }
    }
    return r;
}
NSString *speed(double rate){
    if(rate<0 || !isfinite(rate))return @"—";
    const char *units[]={"K","M","G","T"};
    double x=rate/1000;
    int k=0;
    while(x>=999.5 && k<3){x/=1000;k++;}
    if(x>=9.95 || x<0.05) return [NSString stringWithFormat:@"%.0f%s",x,units[k]];
    return [NSString stringWithFormat:@"%.1f%s",x,units[k]];
}
int processor(CPU *last) {
    CPU now={0};
    mach_msg_type_number_t n=HOST_CPU_LOAD_INFO_COUNT;
    static host_t host;
    if(!host)host=mach_host_self();
    if(host_statistics(host,HOST_CPU_LOAD_INFO,(host_info_t)&now.data,&n)!=KERN_SUCCESS){
        last->valid=NO;return -1;
    }
    now.valid=YES;
    CPU old=*last;
    *last=now;
    if(!old.valid)return -1;
    uint64_t total=0,idle=0;
    for(int i=0;i<CPU_STATE_MAX;i++){
        uint32_t d=now.data.cpu_ticks[i]-old.data.cpu_ticks[i];
        total+=d;
        if(i==CPU_STATE_IDLE)idle=d;
    }
    return total? (int)lround(100.*(total-idle)/total):-1;
}
int graphics(io_service_t *gpu) {
    if(!*gpu) *gpu=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IOAccelerator"));
    if(!*gpu)return -1;
    NSDictionary *stats=CFBridgingRelease(IORegistryEntryCreateCFProperty(*gpu,CFSTR("PerformanceStatistics"),kCFAllocatorDefault,0));
    if(!stats){IOObjectRelease(*gpu);*gpu=0;return -1;}
    NSNumber *v=stats[@"Device Utilization %"];
    return [v isKindOfClass:NSNumber.class] && v.doubleValue>=0 && v.doubleValue<=100 ? (int)lround(v.doubleValue) : -1;
}

// Estimate resident use excluding the file cache.
Memory readMemory(void) {return readMemoryFields(YES,YES);}
Memory readMemoryFields(BOOL usage,BOOL pressure) {
    static host_t host;
    static double total;
    if(!host){host=mach_host_self();total=NSProcessInfo.processInfo.physicalMemory/1073741824.;}
    vm_statistics64_data_t vm={0};
    mach_msg_type_number_t n=HOST_VM_INFO64_COUNT;
    Memory m={-1,total,0};
    if(usage && host_statistics64(host,HOST_VM_INFO64,(host_info64_t)&vm,&n)==KERN_SUCCESS){
        uint64_t pages=(uint64_t)vm.wire_count+vm.internal_page_count+vm.compressor_page_count;
        m.used=MIN(total,pages*vm_kernel_page_size/1073741824.);
    }
    size_t size=sizeof m.pressure;
    if(pressure && sysctlbyname("kern.memorystatus_vm_pressure_level",&m.pressure,&size,NULL,0))m.pressure=0;
    return m;
}
NSString *pressureLabel(int pressure){
    switch(pressure){
        case 1:return L(@"正常",@"Normal");
        case 2:return L(@"偏高",@"High");
        case 4:return L(@"紧张",@"Critical");
        default:return L(@"未知",@"Unknown");
    }
}
double swapMiB(void){
    struct xsw_usage s={0};size_t n=sizeof s;
    return sysctlbyname("vm.swapusage",&s,&n,NULL,0)?-1:s.xsu_used/1048576.;
}

#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/ps/IOPSKeys.h>
Charge readCharge(void) {return readChargeDetails(YES);}
Charge readChargeDetails(BOOL details) {
    Charge c={NO,-1,-1};
    CFTypeRef snapshot=IOPSCopyPowerSourcesInfo();
    if(!snapshot)return c;
    CFStringRef source=IOPSGetProvidingPowerSourceType(snapshot);
    c.battery=source && CFEqual(source,CFSTR(kIOPSBatteryPowerValue));
    if(details && c.battery){
        NSArray *sources=CFBridgingRelease(IOPSCopyPowerSourcesList(snapshot));
        for(id p in sources){
            NSDictionary *d=(__bridge NSDictionary *)IOPSGetPowerSourceDescription(snapshot,(__bridge CFTypeRef)p);
            if(![d[@kIOPSTypeKey] isEqual:@kIOPSInternalBatteryType])continue;
            NSNumber *t=d[@kIOPSTimeToEmptyKey],*left=d[@kIOPSCurrentCapacityKey],*max=d[@kIOPSMaxCapacityKey];
            if(left && max.doubleValue>0)c.percent=(int)lround(100*left.doubleValue/max.doubleValue);
            if(t && t.integerValue>0 && t.integerValue<65535 && ![d[@kIOPSIsChargingKey] boolValue])c.minutes=t.intValue;
            break;
        }
    }
    CFRelease(snapshot);return c;
}
NSString *durationText(int minutes) {
    if(minutes<=0 || minutes>=65535)return @"—";
    int h=minutes/60,m=minutes%60;
    if(!h)return [NSString stringWithFormat:@"%dm",m];
    if(!m)return [NSString stringWithFormat:@"%dh",h];
    return [NSString stringWithFormat:@"%dh %02dm",h,m];
}
