/* MAT-LITE, OpenAI Codex, 2026-09-24. GPL-2.0-or-later. */
#ifndef EZ_VK_MATERIALS_H
#define EZ_VK_MATERIALS_H
#include "competitive_visuals.h"
VkDescriptorSetLayout VK_MaterialLayout(void);
VkDescriptorSet VK_MaterialSet(texture_ref base);
void VK_MaterialBeginFrame(void);
void VK_MaterialShutdown(void);
void VK_MaterialParams(cv_params_t *params, const float *modelview);
void VK_MaterialCapture(void);
int VK_MaterialCookieIndex(const char *name);
int VK_MaterialCookieRows(void);
void VK_MaterialCookieDescriptor(VkDescriptorImageInfo *image);
qbool VK_MaterialWaterActive(void);
qbool VK_MaterialHasEnvironment(void);
byte *VK_MaterialReadText(const char *path, unsigned maxBytes);
#endif
