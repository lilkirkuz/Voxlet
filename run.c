#include "api.h"
#include <stdio.h>
#include <time.h>
#include <stdlib.h>
double now(void){return clock_gettime_nsec_np(CLOCK_UPTIME_RAW)*1e-9;}
int main(int argc,char **argv){
 if(argc<3)return 1;
 char err[512]={0};double start=now();
 tinyasr_models *m=tinyasr_load_file(argv[1],argv[2],err,512);
 if(!m){fprintf(stderr,"%s\n",err);return 1;}
 tinyasr_set_threads(m,4);
 fprintf(stderr,"load %.4f\n",now()-start);
 int16_t buf[16000]; float samples[16000];size_t n,total=0; const char *j;
 start=now();
 tinyasr_file *f=tinyasr_file_new(m,"ru",4,err,512);
 if(!f){fprintf(stderr,"%s\n",err);return 1;}
 while((n=fread(buf,2,16000,stdin))){
 total+=n;for(int i=0;i<n;i++)samples[i]=buf[i]/32768.f;
 tinyasr_file_push(f,samples,n);while((j=tinyasr_file_next(f)))puts(j);
 }
 tinyasr_file_finish(f);while((j=tinyasr_file_next(f)))puts(j);
 fprintf(stderr,"audio %.4f process %.4f\n",total/16000.,now()-start);
 tinyasr_file_free(f);tinyasr_free(m);
}
