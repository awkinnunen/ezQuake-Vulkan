/* Clean implementation of the documented text format; no upstream code copied. */
#include "rtlights.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
int RTL_ParseLine(const char *s,rtl_light_t *l) {
 char tokens[18][128];int n=0,i;float v[18]={0};
 memset(l,0,sizeof(*l));l->shadow=1;l->diffuse=l->specular=1;l->coronasize=.25f;l->flags=2;
 while(isspace((unsigned char)*s))++s;
 if(*s=='!'){l->shadow=0;++s;}
 while(*s){int len=0,quote;while(isspace((unsigned char)*s))++s;
  if(!*s||*s=='#'||(s[0]=='/'&&s[1]=='/'))break;
  if(n==18)return -1;quote=*s=='"';if(quote)++s;
  while(*s && (quote?*s!='"':!isspace((unsigned char)*s))){if(len==127)return -1;tokens[n][len++]=*s++;}
  if(quote){if(*s!='"')return -1;++s;if(*s&&!isspace((unsigned char)*s))return -1;}
  tokens[n++][len]=0;
 }
 if(!n)return 0;if(n<8)return -1;
 for(i=0;i<n;++i)if(i!=8){char *end;double x=strtod(tokens[i],&end);if(end==tokens[i]||*end||!isfinite(x)||fabs(x)>1048576)return -1;v[i]=(float)x;}
 if(v[3]<0||v[3]>4096||v[7]<0||v[7]>255||v[7]!=(int)v[7])return -1;
 for(i=0;i<3;++i){if(v[4+i]<0||v[4+i]>16)return -1;l->origin[i]=v[i];l->color[i]=v[4+i];}
 l->radius=v[3];l->style=(int)v[7];
 if(n>8){if(strstr(tokens[8],"..")||strchr(tokens[8],':')||tokens[8][0]=='/'||strchr(tokens[8],'\\'))return -1;memcpy(l->cubemap,tokens[8],strlen(tokens[8])+1);}
 if(n>9)l->corona=v[9];for(i=0;i<3;++i)if(n>10+i)l->angles[i]=v[10+i];
 if(n>13)l->coronasize=v[13];if(n>14)l->ambient=v[14];if(n>15)l->diffuse=v[15];if(n>16)l->specular=v[16];
 if(n>17){if(v[17]<0||v[17]>3||v[17]!=(int)v[17])return -1;l->flags=(int)v[17];}
 if(l->ambient<0||l->ambient>16||l->diffuse<0||l->diffuse>16||l->specular<0||l->specular>16||l->corona<0||l->corona>16||l->coronasize<0||l->coronasize>16)return -1;
 return 1;
}
