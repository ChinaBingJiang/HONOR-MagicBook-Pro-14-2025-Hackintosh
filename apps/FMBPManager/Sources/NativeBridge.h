#ifndef ART14_NATIVE_BRIDGE_H
#define ART14_NATIVE_BRIDGE_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    uint32_t user;
    uint32_t system;
    uint32_t idle;
    uint32_t nice;
} Art14CpuTicks;

typedef struct {
    uint64_t total_bytes;
    uint64_t active_bytes;
    uint64_t inactive_bytes;
    uint64_t wired_bytes;
    uint64_t compressed_bytes;
    uint64_t free_bytes;
    uint64_t purgeable_bytes;
    uint64_t speculative_bytes;
    uint64_t external_bytes;
    uint64_t page_size;
} Art14VmStats;

typedef struct {
    char key[5];
    double celsius;
} Art14CoreTemp;

typedef struct {
    bool available;
    uint32_t total_keys;

    bool has_cpu_pkg_temp;
    double cpu_pkg_temp_c;

    int core_temp_count;
    Art14CoreTemp core_temps[16];

    bool has_gpu_temp;
    double gpu_temp_c;

    bool has_battery_smc_temp;
    double battery_smc_temp_c;

    bool has_pkg_power;
    double pkg_power_w;

    bool has_ia_power;
    double ia_power_w;

    bool has_gt_power;
    double gt_power_w;

    bool has_rail_power;
    double rail_power_w;

    int fan_count;
    bool has_fan0;
    double fan0_rpm;
    bool has_fan1;
    double fan1_rpm;

    bool has_ambient_light;
    bool ambient_valid;
    uint16_t ambient_chan0;

    bool has_lid_state;
    bool lid_closed;
} Art14SmcSnapshot;

typedef enum {
    ART14_CORE_UNKNOWN = 0,
    ART14_CORE_P = 1,
    ART14_CORE_E = 2,
    ART14_CORE_LPE = 3
} Art14CoreKind;

typedef struct {
    double ghz;
    double elapsed_ms;
    uint32_t apic_start;
    uint32_t apic_end;
    Art14CoreKind core_kind;
} Art14BenchTrial;

typedef struct {
    int total_trials;
    int p_hits;
    double best_ghz;
    double avg_ghz;
    double best_ms;
    Art14BenchTrial trials[3];
} Art14Bench1T;

typedef struct {
    int thread_count;
    double wall_ms;
    double min_ghz;
    double avg_ghz;
    double max_ghz;
    Art14BenchTrial threads[16];
} Art14Bench16T;

int art14_read_cpu_ticks(Art14CpuTicks *out, int max_cpus);
int art14_read_vm_stats(Art14VmStats *out);
int art14_smc_snapshot(Art14SmcSnapshot *out);
void art14_bench_1t(Art14Bench1T *out);
void art14_bench_16t(Art14Bench16T *out);

#ifdef __cplusplus
}
#endif

#endif /* ART14_NATIVE_BRIDGE_H */
