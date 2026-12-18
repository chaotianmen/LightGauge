// Optional 60-second check for a running app. Never linked into either app.
#include <errno.h>
#include <libproc.h>
#include <limits.h>
#include <mach/mach_time.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>
#include <unistd.h>

static const double MiB = 1024.0 * 1024.0;

static int sample(int pid, struct rusage_info_v4 *info) {
    return proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)info);
}

int main(int argc, char **argv) {
    char *end = NULL, name[128] = {0};
    errno = 0;
    long pid = argc == 2 ? strtol(argv[1], &end, 10) : 0;
    if (errno || pid < 1 || pid > INT_MAX || !end || *end ||
        proc_name((int)pid, name, sizeof name) <= 0 ||
        (strcmp(name, "LightGaugeDesk") && strcmp(name, "LightGaugeFlow"))) {
        fprintf(stderr, "Pass the PID of one running LightGauge Desk or Flow process.\n");
        return 2;
    }
    struct rusage_info_v4 start, current;
    mach_timebase_info_data_t scale;
    if (mach_timebase_info(&scale) != KERN_SUCCESS || sample((int)pid, &start)) {
        fprintf(stderr, "Unable to read process usage.\n");
        return 1;
    }

    uint64_t begin = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    uint64_t low = UINT64_MAX, high = 0;
    for (int i = 0; i < 60; i++) {
        sleep(1);
        if (sample((int)pid, &current) ||
            current.ri_proc_start_abstime != start.ri_proc_start_abstime) {
            fprintf(stderr, "The app exited or became unavailable.\n");
            return 1;
        }
        uint64_t bytes = current.ri_phys_footprint;
        if (bytes < low) low = bytes;
        if (bytes > high) high = bytes;
    }
    double elapsed = (clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - begin) / 1e9;
    double ticks = (current.ri_user_time - start.ri_user_time) +
                   (current.ri_system_time - start.ri_system_time);
    double cpuSeconds = ticks * scale.numer / scale.denom / 1e9;
    printf("%s, %.2f s, CPU %.4f%% of one core, physical footprint %.2f–%.2f MiB, "
           "final RSS %.2f MiB\n", name, elapsed, 100 * cpuSeconds / elapsed,
           low / MiB, high / MiB, current.ri_resident_size / MiB);
    return 0;
}
