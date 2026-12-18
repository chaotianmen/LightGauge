#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#import <mach/mach.h>
#import <net/if.h>

typedef struct {uint64_t rx,tx; char name[IFNAMSIZ];} Link;
typedef struct {Link links[64]; int count; double t;} Traffic;
typedef struct {double down,up;} Rate;
typedef struct {host_cpu_load_info_data_t data; BOOL valid;} CPU;

static inline int interval(BOOL low, BOOL battery) {return low?6:battery?4:2;}
BOOL network(Traffic *sample);
Rate delta(const Traffic *now, const Traffic *last);
NSString *speed(double rate);
int processor(CPU *last);
int graphics(io_service_t *gpu);

typedef struct {double used,total; int pressure;} Memory;
Memory readMemory(void);
NSString *pressureLabel(int pressure);
double swapMiB(void);
typedef struct {BOOL battery; int minutes; int percent;} Charge;
Charge readCharge(void);
NSString *durationText(int minutes);

Memory readMemoryFields(BOOL usage,BOOL pressure);
Charge readChargeDetails(BOOL details);
