# Isolated, deterministic material comparisons; never save the user's settings.
param([string]$Label='materials', [string]$Configuration='Release', [switch]$Synthetic)
$ErrorActionPreference='Stop'
function Frames([int]$n=20){1..$n|ForEach-Object{if($_%8 -eq 0){'dev_competitive checkpoint'};'wait'}}
$steps=@('developer 1','con_notify 0','con_notifytime 0','scr_centertime 0','viewsize 120','scr_newhud 0','show_fps 0','crosshair 0','r_drawviewmodel 0','gl_polyblend 0','r_fastsky 1','r_fastturb 0','gl_flashblend 0','r_cv_enable 0','r_cv_hdr 1','r_cv_ao 0','r_cv_bloom 0','gl_outline 0','r_cv_shadows 1','r_dynamic 1','r_cv_maplights 0','r_cv_shadowdistance 2048','r_cv_shadowquality 256','r_cv_shadowlights 1','r_cv_shadowupdates 8','r_cv_shadowcache 0','vid_framebuffer_multisample 4','vid_framebuffer_fxaa 0','gl_texturemode GL_LINEAR_MIPMAP_LINEAR')+(Frames 100)+@('dev_competitive photo freeze','dev_competitive photo camera 480.0625 48.0625 46.0938 0 90 0','dev_competitive photo actors','dev_competitive photo light 0 480 48 46 350','vid_restart')+(Frames)
$cases=@(
 @('legacy',@('r_cv_materials 0','r_cv_waterrefract 0','r_cv_waterreflect 0')),
 @('normal0',@('r_cv_materials 1','r_cv_normal 0','r_cv_environment 0','r_cv_specular 0','r_cv_depthmode 0','r_cv_pbr 0','r_cv_mirrors 0')),
 @('normal',@('r_cv_normal 2')),
 @('specular',@('r_cv_specular 2')),
 @('gloss',@('r_cv_gloss 3')),
 @('roughness',@('r_cv_roughness 2')),
 @('environment',@('r_cv_environment 1')),
 @('metal',@('r_cv_pbr 1','r_cv_metalness 1')),
 @('workflow-off',@('r_cv_pbr 0')),
 @('workflow-on',@('r_cv_pbr 1')),
 @('metal-off',@('r_cv_metalness 0')),
 @('mirror',@('r_cv_mirrors 1')),
 @('mirror-off',@('r_cv_mirrors 0')),
 @('parallax',@('r_cv_depthmode 1','r_cv_depth 4')),
 @('relief',@('r_cv_depthmode 2')),
 @('relief8',@('r_cv_reliefsteps 8')),
 @('relief48',@('r_cv_reliefsteps 48')),
 @('depth-zero',@('r_cv_depth 0')),
 @('depth-fade',@('r_cv_depth 4','r_cv_depthdistance 128')),
 @('depth-return',@('r_cv_depthdistance 768')),
 @('legacy-return',@('r_cv_materials 0')),
 @('model-style-off',@('r_cv_materials 1','r_cv_enable 1','r_cv_worldlight 0','r_cv_modellight 0','r_cv_light 1','r_cv_lightmix 1','r_cv_shadow .7','r_cv_midtone 1','r_cv_highlight 1.5')),
 @('model-style-on',@('r_cv_modellight 1')),
 @('external',@('r_cv_enable 0','r_cv_materials 1','r_cv_rtlights 1','r_cv_maplights 2','r_cv_shadowlights 8','r_cv_maplightscale 1')),
 @('bsp-return',@('r_cv_rtlights 0','r_cv_maplights 1')),
 @('water-legacy',@('dev_competitive photo camera 700 1050 -190 45 150 0')),
 @('water-hdr-msaa',@('r_cv_waterrefract 8','r_cv_waterreflect 1','r_cv_waterwaves 2','r_cv_watertint .3')),
 @('water-waves',@('r_cv_waterwaves 0')),
 @('water-tint',@('r_cv_watertint .8')),
 @('water-reflection',@('r_cv_waterreflect 0')),
 @('water-sdr-msaa',@('r_cv_hdr 0','vid_restart')),
 @('water-sdr-no-msaa',@('vid_framebuffer_multisample 0','vid_restart')),
 @('water-hdr-no-msaa',@('r_cv_hdr 1','vid_restart')),
 @('water-off',@('r_cv_waterrefract 0','r_cv_waterreflect 0')),
 @('dm6',(@('map dm6')+(Frames 80)+@('dev_competitive photo freeze','dev_competitive photo camera 232 -1512 62 0 180 0'))),
 @('external-dm6',@('r_cv_rtlights 1','r_cv_maplights 2'))
)
$records=@();$shot=0
foreach($case in $cases){$steps+=@("echo MATERIAL_CASE $($case[0])")+$case[1]+(Frames)+@('screenshot');$records+=@{name=$case[0];shot=('ezquake{0:d3}.png' -f $shot)};$shot++}
& "$PSScriptRoot/Test-VulkanRuntime.ps1" -Label $Label -Configuration $Configuration -TimeoutSeconds 180 -GameLibrary "$env:EZQUAKE_GAME_DIR/qw/qwprogs.dll" -BeforeMap @('sv_cheats 1') -ExtraArguments @('-visual-tests') -Commands $steps -PrepareProfile {param($p);'// Isolated fixture.'|Set-Content -Encoding ascii "$p/qw/server.cfg"; $records|ConvertTo-Json|Set-Content -Encoding utf8 "$p/material-cases.json";if($Synthetic){& python "$PSScriptRoot/make-test-materials.py" $p;if($LASTEXITCODE){throw 'Material fixture creation failed'}}}
if($Synthetic){
 & python "$PSScriptRoot/check-material-images.py" "$(Split-Path $PSScriptRoot -Parent)/cache/runtime-$Label"
 if($LASTEXITCODE){throw 'Material image comparisons failed'}
}
