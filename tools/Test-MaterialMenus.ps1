param([string]$Label='material-menus',[string]$Configuration='Debug')
$ErrorActionPreference='Stop';$root=Split-Path $PSScriptRoot -Parent
$steps=@('developer 1','cfg_save_unchanged 1','r_cv_materials 1','r_cv_normal 1.7','r_cv_depthmode 2','r_cv_mirrors 1','r_cv_lightcookies .4','r_cv_waterrefract 3','menu_graphics','dev_graphics inventory','dev_graphics select r_cv_normal','dev_graphics browse','dev_graphics saveas materials-roundtrip','dev_graphics cancel','r_cv_normal .2','gfx load materials-roundtrip','cfg_save materials-loaded','r_cv_materials 0','dev_graphics select r_cv_normal','dev_graphics key RIGHTARROW','cfg_save materials-disabled','r_cv_materials 1','dev_graphics select r_cv_waterrefract','dev_graphics browse','dev_graphics preview Materials-preview','dev_graphics cancel','cfg_save materials-cancel','gfx load Materials-preview','gfx load Ultra-competitive','cfg_save materials-ultra','gfx load Balanced','cfg_save materials-balanced','gfx load Athmospheric','cfg_save materials-atmospheric')
$steps+=@('r_cv_rtlights 1','r_cv_maplights 2','r_dynamic 1','gl_flashblend 0','r_cv_shadows 0','dev_graphics select r_cv_lightcookies','r_cv_shadows 1','gl_coronas 0','dev_graphics select r_cv_lightcoronas','r_fastturb 1','dev_graphics select r_cv_waterrefract')
& "$PSScriptRoot/Test-VulkanRuntime.ps1" -Label $Label -Configuration $Configuration -TimeoutSeconds 90 -GameLibrary "$env:EZQUAKE_GAME_DIR/qw/qwprogs.dll" -Commands $steps -PrepareProfile {
 param($p)
 New-Item -ItemType Directory -Force "$p/ezquake/presets/graphics"|Out-Null
 Copy-Item -Recurse "$root/profiles/ezquake/presets/graphics/builtin" "$p/ezquake/presets/graphics"
 Copy-Item "$root/profiles/ezquake/presets/graphics/Materials-preview.cfg" "$p/ezquake/presets/graphics"
}
$p="$root/cache/runtime-$Label";$log=Get-Content "$p/qw/qconsole.log" -Raw
foreach($name in @('materials','normal','depthmode','depth','reliefsteps','depthdistance','specular','gloss','roughness','pbr','metalness','environment','mirrors','waterrefract','waterwaves','waterreflect','watertint','rtlights','lightcookies','lightcoronas')){
 if($log -notmatch "GFX_OPTION [23] r_cv_$name\b"){throw "Missing native material/light menu option: $name"}
}
if($log -notmatch 'GFX_SELECTED r_cv_normal enabled=0'){throw 'Disabled parent policy was not exercised'}
foreach($name in @('lightcookies','lightcoronas','waterrefract')){
 if($log -notmatch "GFX_SELECTED r_cv_$name enabled=0"){throw "Dependent control was not disabled: $name"}
}
$loaded=Get-Content "$p/ezquake/configs/materials-loaded.cfg" -Raw
$disabled=Get-Content "$p/ezquake/configs/materials-disabled.cfg" -Raw
if($loaded -notmatch 'r_cv_normal\s+"1.7"' -or $disabled -notmatch 'r_cv_normal\s+"1.7"'){throw 'Roundtrip or disabled control changed the normal value'}
if($log -match 'GFX_LOAD .*rejected'){throw 'A preset was rejected'}
Write-Output 'PASS: 20 native controls, grouping, dependency, save/load, preview/cancel and builtin presets.'
