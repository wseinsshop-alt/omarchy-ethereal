#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <glob.h>
#include <dlfcn.h>
#include <signal.h>
#include <stdlib.h>

static int read_value(const char *path, char *out) {
    FILE *f=fopen(path,"r");
    if (!f) return 0;
    int ok=fscanf(f,"%63s",out)==1;
    fclose(f);
    return ok;
}

// Read native kernel sensors without assuming a specific motherboard or GPU.
static int hwmon_temp(int gpu) {
    glob_t paths = {0};
    int best = -1, priority = -1;
    if (!glob("/sys/class/hwmon/hwmon*/temp*_input", 0, NULL, &paths)) {
        for (size_t i = 0; i < paths.gl_pathc; ++i) {
            const char *path = paths.gl_pathv[i];
            char name[64], label[64] = "", buf[64], file[512];
            snprintf(file, sizeof file, "%.*s/name", (int)(strrchr(path, '/')-path), path);
            if (!read_value(file, name)) continue;
            if (gpu) {
                if (strcmp(name,"amdgpu") && strcmp(name,"i915") &&
                    strcmp(name,"xe") && strcmp(name,"nouveau")) continue;
            } else if (strcmp(name,"coretemp") && strcmp(name,"k10temp") &&
                       strcmp(name,"zenpower")) continue;
            snprintf(file, sizeof file, "%.*s_label", (int)(strrchr(path,'_')-path), path);
            read_value(file, label);
            int raw;
            if (!read_value(path, buf) || sscanf(buf, "%d", &raw) != 1 ||
                raw < 0 || raw >= 200000) continue;
            int rank = (!strcmp(label, "Tctl") || !strcmp(label, "Package") ||
                        !strcmp(label, "edge") || !strcmp(label, "GPU")) ? 2 : 1;
            if (rank > priority) {
                best = (raw + 500) / 1000;
                priority = rank;
            }
        }
    }
    globfree(&paths);
    return best;
}

typedef struct nvmlDevice_st *Device;
static int gpu_temp(void) {
    void *lib=dlopen("libnvidia-ml.so.1",RTLD_LAZY|RTLD_LOCAL);
    if (!lib) return -1;
    int (*init)(void)=dlsym(lib,"nvmlInit_v2");
    int (*device)(unsigned,Device*)=dlsym(lib,"nvmlDeviceGetHandleByIndex_v2");
    int (*temp)(Device,unsigned,unsigned*)=dlsym(lib,"nvmlDeviceGetTemperature");
    int (*stop)(void)=dlsym(lib,"nvmlShutdown");
    Device d;
    unsigned t;
    int result=-1;
    if (init && device && temp && stop && !init()) {
        if (!device(0,&d) && !temp(d,0,&t) && t<200) result=(int)t;
        stop();
    }
    return result;
}

int main(void) {
    alarm(3);
    int cpu=hwmon_temp(0), gpu=gpu_temp();
    if (gpu < 0) gpu=hwmon_temp(1);
    unsigned long total=0,avail=0;
    char line[256];
    FILE *f=fopen("/proc/meminfo","r");
    if (!f) return 1;
    while (fgets(line,sizeof line,f)) {
        if (sscanf(line,"MemTotal: %lu",&total)==1) continue;
        if (sscanf(line,"MemAvailable: %lu",&avail)==1) break;
    }
    fclose(f);
    if (!total || avail>total || !avail) return 1;
    if (cpu<0) printf("- "); else printf("%d ",cpu);
    if (gpu<0) printf("- "); else printf("%d ",gpu);
    printf("%.0f %.1f %.1f\n",100.0*(total-avail)/total,(total-avail)/1048576.0,total/1048576.0);
    return 0;
}
