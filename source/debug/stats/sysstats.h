#ifndef SYSSTATS_H
#define SYSSTATS_H

#ifdef __cplusplus
extern "C" {
#endif

double sysStatsCpu(void);
double sysStatsGpu(void);
double sysStatsTemp(void);
double sysStatsMemory(void);
int sysStatsTempSource(void);

#ifdef __cplusplus
}
#endif

#endif
