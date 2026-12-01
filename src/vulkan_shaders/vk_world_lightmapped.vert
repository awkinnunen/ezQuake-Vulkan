#version 450
#extension GL_GOOGLE_include_directive : require

layout(location = 0) in vec3 inPosition;
layout(location = 1) in vec2 inTexCoord;
layout(location = 2) in vec3 inLightmapCoord;
layout(location = 3) in vec2 inDetailCoord;
layout(location = 4) in uint inFlags;

#include "vk_world_push.glsl"
#define CV_SET 4
#include "vk_competitive.glsl"
layout(location=4) out vec3 materialPosition;

layout(location = 0) out vec2 outTexCoord;
layout(location = 1) out vec2 outLightmapCoord;
layout(location = 2) out vec2 outDetailCoord;
layout(location = 3) flat out uint outFlags;

void main()
{
	vec4 clip = pushConstants.mvp * vec4(inPosition, 1.0);

	clip.y = -clip.y;
	clip.z = clip.z * 0.5 + clip.w * 0.5;

	gl_Position = clip;
 materialPosition=(cv.matWorld*vec4(inPosition,1)).xyz;
	outTexCoord = inTexCoord;
	outLightmapCoord = inLightmapCoord.xy;
	outDetailCoord = inDetailCoord;
	outFlags = inFlags;
}
