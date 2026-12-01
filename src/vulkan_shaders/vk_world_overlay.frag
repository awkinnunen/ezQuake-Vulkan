#version 450
#extension GL_GOOGLE_include_directive : require
#include "vk_hdr.glsl"
#extension GL_GOOGLE_include_directive : require

layout(set = 0, binding = 0) uniform sampler2D overlayTexture[2];
layout(set = 1, binding = 0) uniform sampler2D detailTexture[2];

layout(location = 0) in vec2 inTexCoord;
layout(location = 1) in vec2 inDetailCoord;
layout(location = 2) flat in uint inFlags;

#include "vk_world_push.glsl"
#define CV_SET 3
#define MATERIAL_SET 2
#include "vk_competitive.glsl"
#include "vk_shadows.glsl"
#include "vk_materials.glsl"

layout(location = 0) out vec4 fragColour;

void shadeScene()
{
	// Displace emission by the same material height as its base surface.
	vec4 texColour = texture(overlayTexture[0], matUV(inTexCoord));

	if (worldFlag(VK_WORLD_DETAIL)) {
		vec4 detail = texture(detailTexture[0], inDetailCoord);
		texColour = vec4(detail.rgb * texColour.rgb * 2.0, texColour.a);
	}

	if (texColour.a <= 0.0 && max(max(texColour.r, texColour.g), texColour.b) <= 0.0) {
		discard;
	}

	// Fullbright/luma overlay: linear emission may exceed display white.
	fragColour = vec4(hdrMaterial(texColour.rgb) * (hdrScene ? 2.0 : 1.0), texColour.a);
}

// HDR-001: emission follows the same coverage as color, independently of albedo.
layout(location=1) out vec4 fragEmission;
void main() {
 shadeScene();
 fragEmission=vec4(fragColour.rgb, fragColour.a);
}
