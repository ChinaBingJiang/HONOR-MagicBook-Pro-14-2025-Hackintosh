#include "NativeBridge.h"

#include <string.h>
#include <stdlib.h>
#include <time.h>
#include <pthread.h>
#include <sys/sysctl.h>
#include <mach/mach.h>
#include <mach/mach_host.h>
#include <mach/processor_info.h>
#include <mach/vm_map.h>
#include <IOKit/IOKitLib.h>

/* -------------------------------------------------------------------------- */
/* CPU per-core ticks via Mach host_processor_info                            */
/* -------------------------------------------------------------------------- */

int art14_read_cpu_ticks(Art14CpuTicks *out, int max_cpus) {
    if (!out || max_cpus <= 0) return 0;
    natural_t num_cpus = 0;
    processor_info_array_t info = NULL;
    mach_msg_type_number_t count = 0;

    kern_return_t kr = host_processor_info(
        mach_host_self(),
        PROCESSOR_CPU_LOAD_INFO,
        &num_cpus,
        &info,
        &count
    );
    if (kr != KERN_SUCCESS || !info) return 0;

    int n = (int)num_cpus;
    if (n > max_cpus) n = max_cpus;
    for (int i = 0; i < n; i++) {
        integer_t *base = &info[i * CPU_STATE_MAX];
        out[i].user   = (uint32_t)base[CPU_STATE_USER];
        out[i].system = (uint32_t)base[CPU_STATE_SYSTEM];
        out[i].idle   = (uint32_t)base[CPU_STATE_IDLE];
        out[i].nice   = (uint32_t)base[CPU_STATE_NICE];
    }

    vm_deallocate(mach_task_self(), (vm_address_t)info, (vm_size_t)(count * sizeof(integer_t)));
    return n;
}

/* -------------------------------------------------------------------------- */
/* VM Memory stats via Mach host_statistics64                                 */
/* -------------------------------------------------------------------------- */

int art14_read_vm_stats(Art14VmStats *out) {
    if (!out) return -1;
    memset(out, 0, sizeof(*out));

    uint64_t memsize = 0;
    size_t sz = sizeof(memsize);
    if (sysctlbyname("hw.memsize", &memsize, &sz, NULL, 0) != 0) {
        return -1;
    }

    vm_size_t page_size = 4096;
    host_page_size(mach_host_self(), &page_size);

    vm_statistics64_data_t vm;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    kern_return_t kr = host_statistics64(
        mach_host_self(),
        HOST_VM_INFO64,
        (host_info64_t)&vm,
        &count
    );
    if (kr != KERN_SUCCESS) return -1;

    uint64_t ps = (uint64_t)page_size;
    out->total_bytes       = memsize;
    out->page_size         = ps;
    out->active_bytes      = (uint64_t)vm.active_count * ps;
    out->inactive_bytes    = (uint64_t)vm.inactive_count * ps;
    out->wired_bytes       = (uint64_t)vm.wire_count * ps;
    out->compressed_bytes  = (uint64_t)vm.compressor_page_count * ps;
    out->free_bytes        = (uint64_t)vm.free_count * ps;
    out->purgeable_bytes   = (uint64_t)vm.purgeable_count * ps;
    out->speculative_bytes = (uint64_t)vm.speculative_count * ps;
    out->external_bytes    = (uint64_t)vm.external_page_count * ps;
    return 0;
}

/* -------------------------------------------------------------------------- */
/* Non-root AppleSMC reader                                                   */
/* -------------------------------------------------------------------------- */

typedef struct {
    char major, minor, build, reserved[1];
    uint16_t release;
} SMCKeyData_vers_t;

typedef struct {
    uint16_t version, length;
    uint32_t cpuPLimit, gpuPLimit, memPLimit;
} SMCKeyData_pLimitData_t;

typedef struct {
    uint32_t dataSize;
    uint32_t dataType;
    char dataAttributes;
} SMCKeyData_keyInfo_t;

typedef struct {
    uint32_t key;
    SMCKeyData_vers_t vers;
    SMCKeyData_pLimitData_t pLimitData;
    SMCKeyData_keyInfo_t keyInfo;
    char result;
    char status;
    char data8;
    uint32_t data32;
    unsigned char bytes[32];
} SMCKeyData_t;

static uint32_t smc_str4(const char *s) {
    return ((uint32_t)(uint8_t)s[0] << 24) |
           ((uint32_t)(uint8_t)s[1] << 16) |
           ((uint32_t)(uint8_t)s[2] << 8)  |
           ((uint32_t)(uint8_t)s[3]);
}

static void smc_u32str(uint32_t v, char out[5]) {
    out[0] = (char)((v >> 24) & 0xFF);
    out[1] = (char)((v >> 16) & 0xFF);
    out[2] = (char)((v >> 8) & 0xFF);
    out[3] = (char)(v & 0xFF);
    out[4] = '\0';
}

static kern_return_t smc_call(io_connect_t conn, const SMCKeyData_t *in, SMCKeyData_t *out) {
    size_t out_size = sizeof(*out);
    memset(out, 0, sizeof(*out));
    return IOConnectCallStructMethod(conn, 2, in, sizeof(*in), out, &out_size);
}

static bool smc_read_raw(io_connect_t conn, const char *key, unsigned char out_bytes[32], uint32_t *out_size, char out_type[5]) {
    SMCKeyData_t in, out;
    memset(&in, 0, sizeof(in));
    in.key = smc_str4(key);
    in.data8 = 9; /* kSMCGetKeyInfo */
    if (smc_call(conn, &in, &out) != KERN_SUCCESS || out.result != 0) {
        return false;
    }
    uint32_t sz = out.keyInfo.dataSize;
    uint32_t dt = out.keyInfo.dataType;
    if (sz == 0 || sz > 32) return false;

    in.keyInfo.dataSize = sz;
    in.data8 = 5; /* kSMCReadKey */
    if (smc_call(conn, &in, &out) != KERN_SUCCESS || out.result != 0) {
        return false;
    }
    memcpy(out_bytes, out.bytes, sz);
    if (out_size) *out_size = sz;
    if (out_type) smc_u32str(dt, out_type);
    return true;
}

static bool smc_decode_number(const unsigned char *b, uint32_t sz, const char *type, double *val_out) {
    if (strcmp(type, "sp78") == 0 && sz == 2) {
        int16_t raw = (int16_t)((b[0] << 8) | b[1]);
        *val_out = (double)raw / 256.0;
        return true;
    }
    if (strcmp(type, "sp96") == 0 && sz == 2) {
        int16_t raw = (int16_t)((b[0] << 8) | b[1]);
        *val_out = (double)raw / 64.0;
        return true;
    }
    if (strcmp(type, "sp87") == 0 && sz == 2) {
        int16_t raw = (int16_t)((b[0] << 8) | b[1]);
        *val_out = (double)raw / 128.0;
        return true;
    }
    if (strcmp(type, "sp3c") == 0 && sz == 2) {
        int16_t raw = (int16_t)((b[0] << 8) | b[1]);
        *val_out = (double)raw / 4096.0;
        return true;
    }
    if (strcmp(type, "fpe2") == 0 && sz == 2) {
        uint16_t raw = (uint16_t)((b[0] << 8) | b[1]);
        *val_out = (double)raw / 4.0;
        return true;
    }
    if (strcmp(type, "flt ") == 0 && sz == 4) {
        float f = 0.0f;
        memcpy(&f, b, 4);
        *val_out = (double)f;
        return true;
    }
    if (strcmp(type, "ui8 ") == 0 && sz == 1) {
        *val_out = (double)b[0];
        return true;
    }
    if (strcmp(type, "ui16") == 0 && sz == 2) {
        uint16_t raw = (uint16_t)((b[0] << 8) | b[1]);
        *val_out = (double)raw;
        return true;
    }
    if (strcmp(type, "si16") == 0 && sz == 2) {
        int16_t raw = (int16_t)((b[0] << 8) | b[1]);
        *val_out = (double)raw;
        return true;
    }
    if (strcmp(type, "ui32") == 0 && sz == 4) {
        uint32_t raw = ((uint32_t)b[0] << 24) | ((uint32_t)b[1] << 16) |
                       ((uint32_t)b[2] << 8)  | (uint32_t)b[3];
        *val_out = (double)raw;
        return true;
    }
    return false;
}

static bool smc_read_double(io_connect_t conn, const char *key, double *val_out) {
    unsigned char buf[32];
    uint32_t sz = 0;
    char t[5];
    if (!smc_read_raw(conn, key, buf, &sz, t)) return false;
    return smc_decode_number(buf, sz, t, val_out);
}

int art14_smc_snapshot(Art14SmcSnapshot *out) {
    if (!out) return -1;
    memset(out, 0, sizeof(*out));

    io_service_t svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (!svc) return -1;

    io_connect_t conn = 0;
    kern_return_t kr = IOServiceOpen(svc, mach_task_self(), 0, &conn);
    IOObjectRelease(svc);
    if (kr != KERN_SUCCESS || !conn) return -1;

    out->available = true;
    double v = 0.0;

    if (smc_read_double(conn, "#KEY", &v)) {
        out->total_keys = (uint32_t)v;
    }

    if (smc_read_double(conn, "TC0P", &v) && v > 0.0 && v < 125.0) {
        out->has_cpu_pkg_temp = true;
        out->cpu_pkg_temp_c = v;
    } else if (smc_read_double(conn, "TC0D", &v) && v > 0.0 && v < 125.0) {
        out->has_cpu_pkg_temp = true;
        out->cpu_pkg_temp_c = v;
    }

    const char *core_keys[16] = {
        "TC1C", "TC2C", "TC3C", "TC4C", "TC5C", "TC6C", "TC7C", "TC8C",
        "TC9C", "TCAC", "TCBC", "TCCC", "TCDC", "TCEC", "TCFC", "TCGC"
    };
    int ct = 0;
    for (int i = 0; i < 16 && ct < 16; i++) {
        if (smc_read_double(conn, core_keys[i], &v) && v > 0.0 && v < 125.0) {
            memcpy(out->core_temps[ct].key, core_keys[i], 5);
            out->core_temps[ct].celsius = v;
            ct++;
        }
    }
    out->core_temp_count = ct;

    if ((smc_read_double(conn, "TG0P", &v) || smc_read_double(conn, "TG0D", &v)) && v > 0.0 && v < 125.0) {
        out->has_gpu_temp = true;
        out->gpu_temp_c = v;
    }

    if (smc_read_double(conn, "TB0T", &v) && v > -20.0 && v < 90.0) {
        out->has_battery_smc_temp = true;
        out->battery_smc_temp_c = v;
    }

    if ((smc_read_double(conn, "PCPR", &v) || smc_read_double(conn, "PCTR", &v)) && v >= 0.0 && v < 250.0) {
        out->has_pkg_power = true;
        out->pkg_power_w = v;
    }
    if (smc_read_double(conn, "PCPC", &v) && v >= 0.0 && v < 250.0) {
        out->has_ia_power = true;
        out->ia_power_w = v;
    }
    if (smc_read_double(conn, "PCPG", &v) && v >= 0.0 && v < 250.0) {
        out->has_gt_power = true;
        out->gt_power_w = v;
    }
    if (smc_read_double(conn, "PC0R", &v) && v >= 0.0 && v < 250.0) {
        out->has_rail_power = true;
        out->rail_power_w = v;
    }

    if (smc_read_double(conn, "FNum", &v)) {
        out->fan_count = (int)v;
    }
    if (out->fan_count > 0) {
        if (smc_read_double(conn, "F0Ac", &v) && v >= 0.0) {
            out->has_fan0 = true;
            out->fan0_rpm = v;
        }
        if (out->fan_count > 1 && smc_read_double(conn, "F1Ac", &v) && v >= 0.0) {
            out->has_fan1 = true;
            out->fan1_rpm = v;
        }
    }

    unsigned char raw[32];
    uint32_t sz = 0;
    char t[5];
    if (smc_read_raw(conn, "ALV0", raw, &sz, t) && sz >= 4) {
        out->has_ambient_light = true;
        out->ambient_valid = (raw[0] != 0);
        out->ambient_chan0 = (uint16_t)((raw[2] << 8) | raw[3]);
    }

    if (smc_read_double(conn, "MSLD", &v)) {
        out->has_lid_state = true;
        out->lid_closed = (v != 0.0);
    }

    IOServiceClose(conn);
    return 0;
}

/* -------------------------------------------------------------------------- */
/* 1T / 14T serial 4x addq real-clock benchmark with CPUID APIC & core type   */
/* -------------------------------------------------------------------------- */

static void read_cpuid_info(uint32_t *apic_out, Art14CoreKind *kind_out) {
#if defined(__x86_64__)
    uint32_t eax = 0, ebx = 0, ecx = 0, edx = 0;
    __asm__ __volatile__(
        "cpuid"
        : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx)
        : "a"(0x0B), "c"(0)
    );
    uint32_t apic = edx;
    if (apic_out) *apic_out = apic;

    __asm__ __volatile__(
        "cpuid"
        : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx)
        : "a"(0x1A), "c"(0)
    );
    uint32_t core_type = (eax >> 24) & 0xFF;
    Art14CoreKind kind = ART14_CORE_UNKNOWN;
    if (core_type == 0x40) {
        kind = ART14_CORE_P;
    } else if (core_type == 0x20) {
        kind = (apic >= 64) ? ART14_CORE_LPE : ART14_CORE_E;
    }
    if (kind_out) *kind_out = kind;
#else
    if (apic_out) *apic_out = 0;
    if (kind_out) *kind_out = ART14_CORE_UNKNOWN;
#endif
}

static void run_serial_add_trial(Art14BenchTrial *res, uint64_t iters) {
    uint32_t apic_s = 0, apic_e = 0;
    Art14CoreKind kind = ART14_CORE_UNKNOWN;
    read_cpuid_info(&apic_s, &kind);

    uint64_t t0 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
#if defined(__x86_64__)
    uint64_t acc = 0;
    uint64_t n = iters;
    uint64_t step = 1;
    __asm__ __volatile__(
        ".p2align 4\n"
        "1:\n"
        "addq %2, %0\n"
        "addq %2, %0\n"
        "addq %2, %0\n"
        "addq %2, %0\n"
        "decq %1\n"
        "jnz 1b\n"
        : "+r"(acc), "+r"(n)
        : "r"(step)
        : "cc"
    );
    (void)acc;
#else
    volatile uint64_t acc = 0;
    for (uint64_t i = 0; i < iters * 4; i++) acc += 1;
#endif
    uint64_t t1 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);

    read_cpuid_info(&apic_e, &kind);
    uint64_t dt_ns = (t1 > t0) ? (t1 - t0) : 1;
    double dt_ms = (double)dt_ns / 1e6;
    /* 4 serial dependent addq per iteration -> 4 cycles per iteration on x86 */
    double total_cycles = (double)iters * 4.0;
    double ghz = total_cycles / (double)dt_ns; /* cycles / ns == GHz */

    res->ghz = ghz;
    res->elapsed_ms = dt_ms;
    res->apic_start = apic_s;
    res->apic_end = apic_e;
    res->core_kind = kind;
}

void art14_bench_1t(Art14Bench1T *out) {
    if (!out) return;
    memset(out, 0, sizeof(*out));
    const uint64_t iters = 150000000ULL; /* 600M dependent adds (~118 ms @ 5.08 GHz) */

    /* Brief warmup to wake turbo */
    Art14BenchTrial warm;
    run_serial_add_trial(&warm, 15000000ULL);

    out->total_trials = 3;
    double sum_ghz = 0.0;
    double best_ghz = 0.0;
    double best_ms = 1e9;
    int p_hits = 0;

    for (int i = 0; i < 3; i++) {
        run_serial_add_trial(&out->trials[i], iters);
        sum_ghz += out->trials[i].ghz;
        if (out->trials[i].ghz > best_ghz) {
            best_ghz = out->trials[i].ghz;
            best_ms = out->trials[i].elapsed_ms;
        }
        if (out->trials[i].core_kind == ART14_CORE_P) {
            p_hits++;
        }
    }
    out->best_ghz = best_ghz;
    out->avg_ghz = sum_ghz / 3.0;
    out->best_ms = best_ms;
    out->p_hits = p_hits;
}

typedef struct {
    pthread_mutex_t mu;
    pthread_cond_t cv;
    int waiting;
    int target;
    int phase;
} Art14Barrier;

static void barrier_init(Art14Barrier *b, int target) {
    pthread_mutex_init(&b->mu, NULL);
    pthread_cond_init(&b->cv, NULL);
    b->waiting = 0;
    b->target = target;
    b->phase = 0;
}

static void barrier_wait(Art14Barrier *b) {
    pthread_mutex_lock(&b->mu);
    int my_phase = b->phase;
    b->waiting++;
    if (b->waiting >= b->target) {
        b->waiting = 0;
        b->phase++;
        pthread_cond_broadcast(&b->cv);
    } else {
        while (b->phase == my_phase) {
            pthread_cond_wait(&b->cv, &b->mu);
        }
    }
    pthread_mutex_unlock(&b->mu);
}

static void barrier_destroy(Art14Barrier *b) {
    pthread_mutex_destroy(&b->mu);
    pthread_cond_destroy(&b->cv);
}

typedef struct {
    Art14Barrier *barrier;
    uint64_t iters;
    Art14BenchTrial *result;
} Art14WorkerArg;

static void *bench_worker(void *arg) {
    Art14WorkerArg *w = (Art14WorkerArg *)arg;
    barrier_wait(w->barrier);
    run_serial_add_trial(w->result, w->iters);
    return NULL;
}

void art14_bench_16t(Art14Bench16T *out) {
    if (!out) return;
    memset(out, 0, sizeof(*out));

    int ncpu = 16;
    size_t sz = sizeof(ncpu);
    if (sysctlbyname("hw.logicalcpu", &ncpu, &sz, NULL, 0) != 0 || ncpu <= 0) {
        ncpu = 16;
    }
    if (ncpu > 16) ncpu = 16;

    const uint64_t iters = 150000000ULL;
    Art14Barrier barrier;
    barrier_init(&barrier, ncpu + 1);

    pthread_t tids[16];
    Art14WorkerArg args[16];
    for (int i = 0; i < ncpu; i++) {
        args[i].barrier = &barrier;
        args[i].iters = iters;
        args[i].result = &out->threads[i];
        pthread_create(&tids[i], NULL, bench_worker, &args[i]);
    }

    barrier_wait(&barrier);
    uint64_t t0 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    for (int i = 0; i < ncpu; i++) {
        pthread_join(tids[i], NULL);
    }
    uint64_t t1 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    barrier_destroy(&barrier);

    out->thread_count = ncpu;
    out->wall_ms = (double)(t1 - t0) / 1e6;
    double min_g = 1e9, max_g = 0.0, sum_g = 0.0;
    for (int i = 0; i < ncpu; i++) {
        double g = out->threads[i].ghz;
        if (g < min_g) min_g = g;
        if (g > max_g) max_g = g;
        sum_g += g;
    }
    out->min_ghz = (ncpu > 0) ? min_g : 0.0;
    out->max_ghz = max_g;
    out->avg_ghz = (ncpu > 0) ? (sum_g / (double)ncpu) : 0.0;
}
