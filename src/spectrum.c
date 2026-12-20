#include <pulse/simple.h>
#include <fftw3.h>
#include <math.h>
#include <stdio.h>
#include <unistd.h>
int main(void) {
    const pa_sample_spec spec={PA_SAMPLE_FLOAT32NE,16000,1};
    const pa_buffer_attr attr={.maxlength=(uint32_t)-1,.fragsize=2048};
    int err;
    pa_simple *stream=pa_simple_new(NULL,"Melody",PA_STREAM_RECORD,"@DEFAULT_MONITOR@","Output spectrum",&spec,NULL,&attr,&err);
    if(!stream) return 1;
    float x[512],window[512],peak[12]={0};
    fftwf_complex y[257];
    fftwf_plan plan=fftwf_plan_dft_r2c_1d(512,x,y,FFTW_ESTIMATE);
    if (!plan) return 2;
    const int edges[]={1,3,5,8,12,17,25,36,52,76,110,162,251};
    for(int i=0;i<512;i++) window[i]=0.5f-0.5f*cosf(2*M_PI*i/511);
    while(pa_simple_read(stream,x,sizeof x,&err)==0) {
        for(int i=0;i<512;i++) x[i]*=window[i];
        fftwf_execute(plan);
        putchar('[');
        for(int k=0;k<12;k++){
            float power=0;
            for(int i=edges[k];i<edges[k+1];i++) power+=y[i][0]*y[i][0]+y[i][1]*y[i][1];
            float level=fminf(1,fmaxf(0,(10*log10f(power/16384+1e-10f)+56+k*.95f)/52));
            peak[k]=fmaxf(level,peak[k]*.80f);
            printf("%s%d",k?",":"",(int)(peak[k]*100));
        }
        puts("]"); fflush(stdout);
    }
    return 0;
}
