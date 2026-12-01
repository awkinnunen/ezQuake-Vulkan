/* Optional DarkPlaces/FTE light-file reader. Codex, 2026-09-24, GPL-2.0-or-later. */
#ifndef EZ_RTLIGHTS_H
#define EZ_RTLIGHTS_H
typedef struct {
 float origin[3],radius,color[3],corona,angles[3],coronasize,ambient,diffuse,specular;
 int style,flags,shadow;
 char cubemap[128];
} rtl_light_t;
/* 1: light, 0: blank/comment, -1: malformed. No engine or filesystem dependencies. */
int RTL_ParseLine(const char *line,rtl_light_t *light);
#endif
