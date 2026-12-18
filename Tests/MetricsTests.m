#import "Metrics.h"
#import "Settings.h"
#include <unistd.h>
#include <assert.h>
int main(){@autoreleasepool{
    assert(interval(0,0)==2 && interval(0,1)==4 && interval(1,1)==6 && interval(1,0)==6);
    for (int state=0;state<=3;state++) {
        for (int limit=-1;limit<=100;limit++) {
            Heat heat={state,limit};
            assert(!heatLabel(heat,Never));
            assert(heatLabel(heat,Always).length);
            BOOL warning=state>=2 || (limit>=0 && limit<100);
            assert((heatLabel(heat,Automatic)!=nil)==warning);
        }
    }
    assert(![heatLabel((Heat){2,-1},Always) containsString:@"CPU"]);
    assert([heatLabel((Heat){0,85},Automatic) containsString:@"85%"]);
    Memory hidden=readMemoryFields(NO,NO);assert(hidden.used<0 && !hidden.pressure);
    assert(!readMemoryFields(YES,NO).pressure);
    Charge off=readChargeDetails(NO);assert(off.minutes<0 && off.percent<0);
    ThermalMonitor *monitor=[ThermalMonitor new];
    [monitor setMonitoring:YES];
    printf("Thermal state %ld, CPU limit %d (-1 if unavailable)\n",(long)monitor.value.state,monitor.value.limit);
    [monitor setMonitoring:NO];assert(monitor.value.limit==-1);
    Traffic a={.links={{100,200,"en0"}},.count=1,.t=1},b={.links={{900,1000,"en1"},{900,100,"en0"}},.count=2,.t=3};
    Rate test=delta(&b,&a);assert(test.down==400 && test.up==0);
    assert([speed(999950) isEqual:@"1.0M"] && [speed(2500) isEqual:@"2.5K"] && [speed(-1) isEqual:@"—"]);
    Memory m=readMemory();assert(m.total>0 && m.used>=0 && m.used<=m.total && swapMiB()>=0);
    printf("Memory %.1f / %.1f GiB; free %.1f; pressure %d; swap %.1f MiB\n",m.used,m.total,m.total-m.used,m.pressure,swapMiB());
    assert([pressureLabel(4) isEqual:@"紧张"] && [pressureLabel(0) isEqual:@"未知"]);
    assert([durationText(320) isEqual:@"5h 20m"]);
    assert([durationText(301) isEqual:@"5h 01m"]);
    assert([durationText(38) isEqual:@"38m"]);
    assert([durationText(60) isEqual:@"1h"]);
    assert([durationText(-1) isEqual:@"—"] && [durationText(65535) isEqual:@"—"]);
    Charge c=readCharge(); printf("Battery %d, remaining minutes %d, percent %d\n",c.battery,c.minutes,c.percent);
    CPU cpu={0}; io_service_t gpu=0;
    assert(network(&a));processor(&cpu);
    for(int i=0;i<3;i++){
        sleep(2);assert(network(&b));Rate r=delta(&b,&a);a=b;
        int c=processor(&cpu),g=graphics(&gpu);
        for(int j=0;j<a.count;j++)printf("%s %llu/%llu ",a.links[j].name,a.links[j].rx,a.links[j].tx);
        printf("down %.1f up %.1f CPU %d GPU %d\n",r.down,r.up,c,g);
        assert(c>=0 && c<=100 && g>=-1 && g<=100 && r.down>=0 && r.up>=0);
    }
    if(gpu)IOObjectRelease(gpu);
}}
