/* Parser edge cases, independent of rendering. Codex 2026-09-24. */
#include "../src/rtlights.h"
#include <assert.h>
#include <stdio.h>
int main(int argc,char **argv) {
 rtl_light_t l;int i,valid=0,invalid=0;
 assert(RTL_ParseLine("# empty",&l)==0);
 assert(RTL_ParseLine("0 1 2 128 2 1 .5 3",&l)==1 && l.shadow && l.flags==2 && l.specular==1 && l.coronasize==.25f);
 assert(RTL_ParseLine("!0 1 2 128 2 1 .5 3 \"cubemaps/01\" .5 20 30 40 .25 .1 .2 .3 3 // comment",&l)==1 && !l.shadow && l.flags==3 && l.angles[2]==40 && l.specular==.3f);
 assert(RTL_ParseLine("0 0 0 nan 1 1 1 0",&l)==-1);
 assert(RTL_ParseLine("0 0 0 0 1 1 1 0",&l)==1);
 assert(RTL_ParseLine("0 0 0 -1 1 1 1 0",&l)==-1);
 assert(RTL_ParseLine("0 0 0 20 -1 1 1 0",&l)==-1);
 assert(RTL_ParseLine("0 0 0 20 1 1 1 256",&l)==-1);
 assert(RTL_ParseLine("0 0 0 20 1 1 1 .5",&l)==-1);
 assert(RTL_ParseLine("0 0 0 20 1 1 1 0 \"../bad\"",&l)==-1);
 assert(RTL_ParseLine("0 0 0 20 1 1 1 0 \"unterminated",&l)==-1);
 assert(RTL_ParseLine("0 0 0 20x 1 1 1 0",&l)==-1);
 for(i=1;i<argc;++i){FILE *f=fopen(argv[i],"r");char line[4096];int number=0;assert(f);while(fgets(line,sizeof(line),f)){int result=RTL_ParseLine(line,&l);++number;valid+=result==1;invalid+=result<0;if(result<0)printf("Rejected %s:%d: %s",argv[i],number,line);}fclose(f);}
 printf("%s: parser edge cases; package lights valid=%d invalid=%d\n",invalid?"FAIL":"PASS",valid,invalid);return invalid?1:0;
}
