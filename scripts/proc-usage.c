// Prints the resource counters of one process of this user, from proc_pid_rusage, which does not disturb it.
// Fields: CPU ms, idle wakeups, interrupt wakeups, footprint bytes, disk bytes written.
// Fails while the display is off or the session is locked. Statbar does not sample then, so it would look too cheap.
#include <CoreGraphics/CoreGraphics.h>
#include <libproc.h>
#include <mach/mach_time.h>
#include <stdio.h>
#include <stdlib.h>

static int session_is_locked(void) {
    CFDictionaryRef session = CGSessionCopyCurrentDictionary();
    if (session == NULL) return 1;
    CFBooleanRef locked = CFDictionaryGetValue(session, CFSTR("CGSSessionScreenIsLocked"));
    int result = locked != NULL && CFBooleanGetValue(locked);
    CFRelease(session);
    return result;
}

int main(int argc, char **argv) {
    struct rusage_info_v4 usage;
    if (argc != 2 || proc_pid_rusage(atoi(argv[1]), RUSAGE_INFO_V4, (rusage_info_t *)&usage) != 0) {
        fprintf(stderr, "usage: proc-usage <pid of a running process of this user>\n");
        return 1;
    }
    if (CGDisplayIsAsleep(CGMainDisplayID()) || session_is_locked()) {
        fprintf(stderr, "The display is off or the session is locked, so Statbar does not sample.\n");
        return 1;
    }
    mach_timebase_info_data_t base;
    mach_timebase_info(&base);
    double cpu = (double)(usage.ri_user_time + usage.ri_system_time) * base.numer / base.denom / 1e6;
    printf("%.3f %llu %llu %llu %llu\n", cpu, usage.ri_pkg_idle_wkups, usage.ri_interrupt_wkups,
           usage.ri_phys_footprint, usage.ri_diskio_byteswritten);
    return 0;
}
