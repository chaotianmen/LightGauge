#import "Metrics.h"
#import "Settings.h"
#include <unistd.h>
#include <assert.h>
int main(){@autoreleasepool{
    assert(interval(0,0)==2 && interval(0,1)==4 && interval(1,1)==6 && interval(1,0)==6);
    assert(wantsChinese(@[@"zh-Hans-CN",@"en"]));
    assert(wantsChinese(@[@"fr-FR",@"zh_Hant_HK"]));
    assert(!wantsChinese(@[@"en-US",@"zh-Hans"]));
    assert(!wantsChinese(@[@"fr",@"de"]));
    assert(!wantsChinese(@[]));
    LimitSignals unknown={-1,-1}, zero={0,0}, busy={.12,.08};
    for (int state=0;state<=3;state++) {
        for (int limit=-1;limit<=100;limit++) {
            Heat heat={state,limit};
            assert(!heatLabel(heat,busy,Never));
            assert(heatLabel(heat,unknown,Always).length);
            assert((heatLabel(heat,zero,Automatic)!=nil)==(limit>=0 && limit<100));
            assert(heatLabel(heat,busy,Automatic).length);
        }
    }
    Heat fair={NSProcessInfoThermalStateFair,-1};
    assert([heatLabel(fair,unknown,Always) containsString:@"—"]);
    assert([heatLabel(fair,zero,Always) containsString:@"0%"]);
    assert([heatLabel(fair,busy,Always) containsString:@"12%"]);
    assert([heatLabel(fair,busy,Always) containsString:@"CPU"]);
    assert([heatLabel((Heat){0,85},busy,Automatic) containsString:@"85%"]);
    assert([heatLabel(fair,(LimitSignals){-1,.65},Automatic) containsString:@"GPU"]);
    assert(!heatLabel(fair,(LimitSignals){.001,.009},Automatic));
    assert([shareText(.009) isEqual:@"<1%"]);
    assert([shareText(-1) isEqual:@"—"]);
    assert(activeShare((Counts){0,1},(Counts){10,91})==.1);
    assert(activeShare((Counts){2,2},(Counts){1,3})<0);
    assert(activeShare((Counts){1,2},(Counts){1,2})<0);
    assert(activeShare((Counts){-1,2},(Counts){2,5})<0);
    assert(!modelEndpoint(NoModel));
    assert([modelEndpoint(Ollama).host isEqual:@"127.0.0.1"]);
    assert([modelEndpoint(LMStudio).host isEqual:@"127.0.0.1"]);
    assert(!modelName(@"file:///some/path"));
    assert(!modelName(@"/home/private"));
    assert(!modelName(@"line\nbreak"));
    assert(!modelName(@"example@example.com"));
    assert(!modelName((id)NSNull.null));
    NSDictionary *mock=@{@"models":@[
        @{@"name":@"group/sample:8b",@"type":@"llm",@"key":@"active",@"loaded_instances":@[@{@"id":@"one"}]},
        @{@"name":@"second",@"key":@"unused",@"loaded_instances":@[]},
        @{@"name":@"second",@"key":@"excluded",@"type":@"embedding",@"loaded_instances":@[@{}]},
        @{@"name":NSNull.null}]};
    NSData *bytes=[NSJSONSerialization dataWithJSONObject:mock options:0 error:nil];
    assert(([loadedNames(bytes,Ollama) isEqual:@[@"sample:8b",@"second"]]));
    assert([loadedNames(bytes,LMStudio) isEqual:@[@"active"]]);
    assert(!loadedNames([NSData data],LMStudio));
    assert(!loadedNames([NSMutableData dataWithLength:524289],Ollama));
    assert(!loadedNames([@"{}" dataUsingEncoding:NSUTF8StringEncoding],Ollama));
    assert([shortName(@"a:latest") isEqual:@"a"]);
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
    assert([pressureLabel(4) isEqual:L(@"紧张",@"Critical")] && [pressureLabel(0) isEqual:L(@"未知",@"Unknown")]);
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

        printf("down %.1f up %.1f CPU %d GPU %d\n",r.down,r.up,c,g);
        assert(c>=0 && c<=100 && g>=-1 && g<=100 && r.down>=0 && r.up>=0);
    }
    if(gpu)IOObjectRelease(gpu);
    puts("Tests passed");
}}
