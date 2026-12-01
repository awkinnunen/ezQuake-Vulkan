/* MAT-LITE, OpenAI Codex, 2026-09-24. GPL-2.0-or-later.
 * Optional sidecar textures; no changes to original/nQuake images. */
#ifdef RENDERER_OPTION_VULKAN
#include <vulkan/vulkan.h>
#include "quakedef.h"
#include "gl_model.h"
#include "r_texture_internal.h"
#include "r_matrix.h"
#include "vk_local.h"
#include "competitive_visuals.h"
#include "vk_materials.h"

typedef struct { texture_ref normal, properties; VkDescriptorSet set[3]; char name[64]; qbool checked; } material_t;
static material_t materials[MAX_GLTEXTURES];
static texture_ref flatNormal, flatProperties, environment;
static VkDescriptorSetLayout layout;
static VkDescriptorPool pool;
static model_t *world;
static char worldName[MAX_QPATH];
static qbool loaded, environmentAvailable;
static int normalCount;
byte *VK_MaterialReadText(const char *path, unsigned maxBytes)
{
 vfsfile_t *file = FS_OpenVFS(path, "rb", FS_ANY);
 unsigned long length;
 byte *data;
 if (!file) return NULL;
 length = VFS_GETLEN(file);
 if (length > maxBytes) {
  Con_Printf("Material text exceeds %u bytes: %s\n", maxBytes, path);
  VFS_CLOSE(file);
  return NULL;
 }
 data = Q_malloc((size_t)length + 1);
 if (length && VFS_READ(file, data, (int)length, NULL) != (int)length) {
  Con_Printf("Could not read material text: %s\n", path);
  Q_free(data);
  VFS_CLOSE(file);
  return NULL;
 }
 VFS_CLOSE(file);
 data[length] = 0;
 return data;
}
static texture_ref cookieAtlas;static char cookieNames[32][128];static int cookieCount;
int VK_MaterialCookieIndex(const char *name){int i;for(i=0;i<cookieCount;++i)if(!strcmp(name,cookieNames[i]))return i+1;return 0;}
int VK_MaterialCookieRows(void){int rows=1;while(rows<cookieCount)rows*=2;return rows;}
void VK_MaterialCookieDescriptor(VkDescriptorImageInfo *image){VK_TextureDescriptorImageInfo(VK_TextureReady(cookieAtlas)?cookieAtlas:solidwhite_texture,false,image);}
qbool VK_MaterialHasEnvironment(void) { return environmentAvailable; }
void VK_MaterialParams(cv_params_t *params,const float *modelview) {
 float view[16];int axis,col,k;R_GetModelviewMatrix(view);R_SetIdentityMatrix(params->matworld);
 for(axis=0;axis<3;++axis)for(col=0;col<4;++col){float value=col==3?r_refdef.vieworg[axis]:0;
  for(k=0;k<3;++k)value+=view[axis*4+k]*modelview[col*4+k];params->matworld[col*4+axis]=value;}
 VectorCopy(r_refdef.vieworg,params->matcamera);params->matcamera[3]=CV_Value(CV_mirrors);
 params->matview[0]=(float)vk_options.swapChain.imageSize.width;params->matview[1]=(float)vk_options.swapChain.imageSize.height;
 params->matview[2]=(float)r_refdef2.time;params->matview[3]=VK_MaterialWaterActive()?0:1;
 if(!environmentAvailable){params->mat2[0]=0;params->water[2]=0;params->matcamera[3]=0;}
}
static struct { VkImage image; VkDeviceMemory memory; VkImageView view; VkSampler sampler; VkFormat format; unsigned w,h; qbool initialized; } capture[3];

qbool VK_MaterialWaterActive(void) { return CV_Value(CV_waterrefract)>0 && !cl_multiview.integer && (vk_options.swapChain.postProcessActive || (vk_options.physicalDeviceSurfaceCapabilities.supportedUsageFlags&VK_IMAGE_USAGE_TRANSFER_SRC_BIT)); }

VkDescriptorSetLayout VK_MaterialLayout(void) {
 if(!layout) {
  VkDescriptorSetLayoutBinding b[5]={{0}};VkDescriptorSetLayoutCreateInfo ci={0};int i;
  for(i=0;i<5;++i){b[i].binding=i;b[i].descriptorCount=i==0?2:1;b[i].descriptorType=VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER;b[i].stageFlags=VK_SHADER_STAGE_FRAGMENT_BIT;}
  ci.sType=VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO;ci.bindingCount=5;ci.pBindings=b;
  if(vkCreateDescriptorSetLayout(vk_options.logicalDevice,&ci,NULL,&layout)!=VK_SUCCESS)Sys_Error("Material layout allocation failed");
 }
 return layout;
}
static texture_ref Load(const char *path) { return R_LoadTextureImage(path,path,0,0,TEX_MIPMAP|TEX_ALPHA|TEX_LUMA|TEX_NOSCALE|TEX_NOCOMPRESS|TEX_DATA); }
static void CaptureFree(int f) {
 if(capture[f].sampler)vkDestroySampler(vk_options.logicalDevice,capture[f].sampler,NULL);
 if(capture[f].view)vkDestroyImageView(vk_options.logicalDevice,capture[f].view,NULL);
 if(capture[f].image)vkDestroyImage(vk_options.logicalDevice,capture[f].image,NULL);
 if(capture[f].memory)vkFreeMemory(vk_options.logicalDevice,capture[f].memory,NULL);
 memset(&capture[f],0,sizeof(capture[f]));
}
static void CapturePrepare(int f) {
 unsigned w=VK_MaterialWaterActive()?vk_options.swapChain.imageSize.width:1,h=VK_MaterialWaterActive()?vk_options.swapChain.imageSize.height:1;
 VkFormat format=VK_SceneFormat();VkImageViewCreateInfo vi={0};VkSamplerCreateInfo si={0};
 if(capture[f].image && capture[f].w==w && capture[f].h==h && capture[f].format==format)return;
 /* This frame's fence has retired. No descriptors from it are in flight. */
 CaptureFree(f);capture[f].w=w;capture[f].h=h;capture[f].format=format;
 if(!VK_CreateImageResource(w,h,1,VK_SAMPLE_COUNT_1_BIT,format,VK_IMAGE_TILING_OPTIMAL,VK_IMAGE_USAGE_TRANSFER_DST_BIT|VK_IMAGE_USAGE_SAMPLED_BIT,VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT,&capture[f].image,&capture[f].memory))Sys_Error("Water capture allocation failed");
 vi.sType=VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO;vi.image=capture[f].image;vi.viewType=VK_IMAGE_VIEW_TYPE_2D;vi.format=format;vi.subresourceRange.aspectMask=VK_IMAGE_ASPECT_COLOR_BIT;vi.subresourceRange.levelCount=vi.subresourceRange.layerCount=1;
 if(vkCreateImageView(vk_options.logicalDevice,&vi,NULL,&capture[f].view)!=VK_SUCCESS)Sys_Error("Water capture view failed");
 si.sType=VK_STRUCTURE_TYPE_SAMPLER_CREATE_INFO;si.magFilter=si.minFilter=VK_FILTER_LINEAR;si.addressModeU=si.addressModeV=si.addressModeW=VK_SAMPLER_ADDRESS_MODE_CLAMP_TO_EDGE;si.maxLod=0;
 if(vkCreateSampler(vk_options.logicalDevice,&si,NULL,&capture[f].sampler)!=VK_SUCCESS)Sys_Error("Water capture sampler failed");
 /* All descriptor images must have valid layouts, even when the branch is off. */
 {
  VkCommandBuffer cmd=VK_BeginImmediateCommands();VkImageMemoryBarrier b={0};VkImageSubresourceRange range=vi.subresourceRange;VkClearColorValue clear={{0,0,0,1}};
  b.sType=VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER;b.image=capture[f].image;b.subresourceRange=range;b.srcQueueFamilyIndex=b.dstQueueFamilyIndex=VK_QUEUE_FAMILY_IGNORED;b.oldLayout=VK_IMAGE_LAYOUT_UNDEFINED;b.newLayout=VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL;b.dstAccessMask=VK_ACCESS_TRANSFER_WRITE_BIT;
  vkCmdPipelineBarrier(cmd,VK_PIPELINE_STAGE_TOP_OF_PIPE_BIT,VK_PIPELINE_STAGE_TRANSFER_BIT,0,0,NULL,0,NULL,1,&b);
  vkCmdClearColorImage(cmd,b.image,b.newLayout,&clear,1,&range);
  b.oldLayout=b.newLayout;b.newLayout=VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL;b.srcAccessMask=b.dstAccessMask;b.dstAccessMask=VK_ACCESS_SHADER_READ_BIT;
  vkCmdPipelineBarrier(cmd,VK_PIPELINE_STAGE_TRANSFER_BIT,VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT,0,0,NULL,0,NULL,1,&b);VK_EndImmediateCommands(cmd);
 }
}
void VK_MaterialBeginFrame(void) {
 int i,f=vk_options.frame.currentFrame; qbool want=CV_Value(CV_materials)>0;
 if(!pool) {
  VkDescriptorPoolSize size={VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER,MAX_GLTEXTURES*18};VkDescriptorPoolCreateInfo ci={0};
  byte n[4]={128,128,255,128},p[4]={0,204,0,0};
  flatNormal=R_LoadTexturePixels(n,"ezv/mat/neutral-nh",1,1,TEX_ALPHA|TEX_LUMA|TEX_NOSCALE|TEX_DATA);
  flatProperties=R_LoadTexturePixels(p,"ezv/mat/neutral-properties",1,1,TEX_ALPHA|TEX_LUMA|TEX_NOSCALE|TEX_DATA);
  cookieAtlas=R_LoadTextureImage("materials/light-cookies","materials/light-cookies",0,0,TEX_LUMA|TEX_NOSCALE);
  {byte *data=VK_MaterialReadText("materials/light-cookies.txt",8192);const char *s=(const char*)data;cookieCount=0;
   if(data && VK_TextureReady(cookieAtlas))while((s=COM_Parse(s)) && cookieCount<32)strlcpy(cookieNames[cookieCount++],com_token,128);Q_free(data);}
  environment=Load("materials/environment");environmentAvailable=VK_TextureReady(environment);if(!environmentAvailable)environment=flatProperties;
  ci.sType=VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO;ci.maxSets=MAX_GLTEXTURES*3;ci.poolSizeCount=1;ci.pPoolSizes=&size;
  if(vkCreateDescriptorPool(vk_options.logicalDevice,&ci,NULL,&pool)!=VK_SUCCESS)Sys_Error("Material descriptor allocation failed");
 }
 CapturePrepare(f);
 if(world!=cl.worldmodel || (cl.worldmodel && strcmp(worldName,cl.worldmodel->name)) || (want&&!loaded)) {
  world=cl.worldmodel;loaded=want;normalCount=0;
  strlcpy(worldName,world?world->name:"",sizeof(worldName));
  for(i=0;i<MAX_GLTEXTURES;++i){materials[i].name[0]=0;materials[i].normal=materials[i].properties=null_texture_reference;}
  /* Staged off-frame map changes may reuse base texture slots. */
  if(world && want)for(i=0;i<world->numtextures;++i) {
   texture_t *t=world->textures[i];material_t *m;char path[128],map[64];
   if(!t || !R_TextureReferenceIsValid(t->gl_texturenum))continue;
   m=&materials[t->gl_texturenum.index];COM_FileBase(world->name,map);
   snprintf(path,sizeof(path),"%s/%s",map,t->name);
   if(strcmp(m->name,path)) {
    strlcpy(m->name,path,sizeof(m->name));
    snprintf(path,sizeof(path),"materials/%s/%s_nh",map,t->name);m->normal=Load(path);
    if(!R_TextureReferenceIsValid(m->normal)){snprintf(path,sizeof(path),"materials/%s_nh",t->name);m->normal=Load(path);}
    snprintf(path,sizeof(path),"materials/%s/%s_props",map,t->name);m->properties=Load(path);
    if(!R_TextureReferenceIsValid(m->properties)){snprintf(path,sizeof(path),"materials/%s_props",t->name);m->properties=Load(path);}
   }
   if(R_TextureReferenceIsValid(m->normal))++normalCount;
  }
  if(world)Con_Printf("MATERIAL_MAP loaded=%d textures=%d world=%s\n",normalCount,world->numtextures,world->name);
 }
 /* Refresh only this retired frame's immutable sets before command recording. */
 if(want && world)for(i=1;i<MAX_GLTEXTURES;++i){
  const char *id=gltextures[i].identifier;size_t len=strlen(id);material_t *m=&materials[i];char path[128];
  if(m->name[0] || !len || id[0]=='@' || strchr(id,'/') || len<3 || id[len-2]!='_' || id[len-1]<'0'||id[len-1]>'9' || !VK_TextureReady(gltextures[i].reference))continue;
  snprintf(m->name,sizeof(m->name),"@%s",id);
  snprintf(path,sizeof(path),"materials/models/%s_nh",id);m->normal=Load(path);
  snprintf(path,sizeof(path),"materials/models/%s_props",id);m->properties=Load(path);
 }
 for(i=0;i<MAX_GLTEXTURES;++i)materials[i].checked=false;
}
VkDescriptorSet VK_MaterialSet(texture_ref base) {
 int f=vk_options.frame.currentFrame,j;material_t *m;VkDescriptorImageInfo images[6];VkWriteDescriptorSet writes[5]={{0}};
 if(!R_TextureReferenceIsValid(base))base=solidwhite_texture;
 m=&materials[base.index];
 /* One write per frame, before first reference. Other view draws share it. */
 if(m->checked && m->set[f])return m->set[f];
 if(!m->set[f]) {
  VkDescriptorSetAllocateInfo ai={0};VkDescriptorSetLayout l=VK_MaterialLayout();
  ai.sType=VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO;ai.descriptorPool=pool;ai.descriptorSetCount=1;ai.pSetLayouts=&l;
  if(vkAllocateDescriptorSets(vk_options.logicalDevice,&ai,&m->set[f])!=VK_SUCCESS)Sys_Error("Material set allocation failed");
 }
 VK_TextureDescriptorImageInfo(base,false,&images[0]);VK_TextureDescriptorImageInfo(base,true,&images[1]);
 VK_TextureDescriptorImageInfo(VK_TextureReady(m->normal)?m->normal:flatNormal,false,&images[2]);
 VK_TextureDescriptorImageInfo(VK_TextureReady(m->properties)?m->properties:flatProperties,false,&images[3]);
 VK_TextureDescriptorImageInfo(environment,false,&images[4]);
 images[5].imageView=capture[f].view;images[5].sampler=capture[f].sampler;images[5].imageLayout=VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL;
 for(j=0;j<5;++j){writes[j].sType=VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET;writes[j].dstSet=m->set[f];writes[j].dstBinding=j;writes[j].descriptorCount=j==0?2:1;writes[j].descriptorType=VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER;writes[j].pImageInfo=&images[j==0?0:j+1];}
 vkUpdateDescriptorSets(vk_options.logicalDevice,5,writes,0,NULL);m->checked=true;return m->set[f];
}
void VK_MaterialCapture(void) {
 int f=vk_options.frame.currentFrame;VkCommandBuffer cmd;VkImageMemoryBarrier b[2]={{0}};VkImageCopy copy={0};VkImage src;VkImageLayout original;
 if(!VK_MaterialWaterActive())return;
 src=vk_options.swapChain.postProcessActive?vk_options.swapChain.postProcessColorImages[vk_options.frame.imageIndex]:vk_options.swapChain.images[vk_options.frame.imageIndex];
 original=VK_HDRActive()?VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL:VK_IMAGE_LAYOUT_PRESENT_SRC_KHR;
 VK_EndScenePass();cmd=VK_CurrentCommandBuffer();
 for(int i=0;i<2;++i){b[i].sType=VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER;b[i].srcQueueFamilyIndex=b[i].dstQueueFamilyIndex=VK_QUEUE_FAMILY_IGNORED;b[i].subresourceRange.aspectMask=VK_IMAGE_ASPECT_COLOR_BIT;b[i].subresourceRange.levelCount=b[i].subresourceRange.layerCount=1;}
 b[0].image=src;b[0].oldLayout=original;b[0].newLayout=VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL;b[0].srcAccessMask=VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT;b[0].dstAccessMask=VK_ACCESS_TRANSFER_READ_BIT;
 b[1].image=capture[f].image;b[1].oldLayout=VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL;b[1].newLayout=VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL;b[1].srcAccessMask=VK_ACCESS_SHADER_READ_BIT;b[1].dstAccessMask=VK_ACCESS_TRANSFER_WRITE_BIT;
 vkCmdPipelineBarrier(cmd,VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT|VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT,VK_PIPELINE_STAGE_TRANSFER_BIT,0,0,NULL,0,NULL,2,b);
 copy.srcSubresource.aspectMask=copy.dstSubresource.aspectMask=VK_IMAGE_ASPECT_COLOR_BIT;copy.srcSubresource.layerCount=copy.dstSubresource.layerCount=1;copy.extent.width=capture[f].w;copy.extent.height=capture[f].h;copy.extent.depth=1;
 vkCmdCopyImage(cmd,src,b[0].newLayout,capture[f].image,b[1].newLayout,1,&copy);
 for(int i=0;i<2;++i){VkImageLayout next=i?VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL:original;b[i].oldLayout=b[i].newLayout;b[i].newLayout=next;b[i].srcAccessMask=b[i].dstAccessMask;b[i].dstAccessMask=i?VK_ACCESS_SHADER_READ_BIT:VK_ACCESS_COLOR_ATTACHMENT_READ_BIT|VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT;}
 vkCmdPipelineBarrier(cmd,VK_PIPELINE_STAGE_TRANSFER_BIT,VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT|VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT,0,0,NULL,0,NULL,2,b);
 VK_BeginWaterResumePass();
}
void VK_MaterialShutdown(void) {
 for(int i=0;i<3;++i)CaptureFree(i);
 if(pool)vkDestroyDescriptorPool(vk_options.logicalDevice,pool,NULL);
 if(layout)vkDestroyDescriptorSetLayout(vk_options.logicalDevice,layout,NULL);
 cookieCount=0;cookieAtlas=null_texture_reference;
 pool=VK_NULL_HANDLE;layout=VK_NULL_HANDLE;memset(materials,0,sizeof(materials));world=NULL;worldName[0]=0;loaded=false;
 flatNormal=flatProperties=environment=null_texture_reference;
 environmentAvailable=false;
}
#endif
