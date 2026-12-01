param([string]$Label='material-lights',[string]$Configuration='Release')
$ErrorActionPreference='Stop'
function Frames([int]$n=24){1..$n|ForEach-Object{if($_%8 -eq 0){'dev_competitive checkpoint'};'wait'}}
$steps=@('developer 1','con_notify 0','scr_centertime 0','viewsize 120','scr_newhud 0','show_fps 0','crosshair 0','r_drawviewmodel 0','gl_polyblend 0','r_cv_enable 0','r_cv_materials 1','r_cv_depthmode 0','r_cv_hdr 0','r_cv_shadows 1','r_dynamic 1','gl_flashblend 0','r_cv_rtlights 2','r_cv_maplights 2','r_cv_maplightscale 1','gl_coronas 1','r_cv_lightcoronas 0','r_cv_lightcookies 0')+(Frames 80)+@('dev_competitive photo freeze','dev_competitive photo camera 480 48 46 0 90 0')+(Frames)+@('screenshot','r_cv_lightcookies 1')+(Frames)+@('screenshot','r_cv_lightcoronas 1')+(Frames)+@('screenshot','r_cv_lightcoronas 0','r_cv_lightcookies 0')+(Frames)+@('screenshot','dev_competitive shadows')
& "$PSScriptRoot/Test-VulkanRuntime.ps1" -Label $Label -Configuration $Configuration -TimeoutSeconds 90 -GameLibrary "$env:EZQUAKE_GAME_DIR/qw/qwprogs.dll" -BeforeMap @('sv_cheats 1') -ExtraArguments @('-visual-tests') -Commands $steps -PrepareProfile {
 param($p);New-Item -ItemType Directory -Force "$p/qw/maps"|Out-Null
 '!460 90 65 350 .8 1 .7 0 "cubemaps/01" .3 0 35 0 .12 0 1 1 2'|Set-Content -Encoding ascii "$p/qw/maps/e1m1.rtlights"
 '// Isolated fixture.'|Set-Content -Encoding ascii "$p/qw/server.cfg"
}
& python "$PSScriptRoot/check-material-images.py" "$(Split-Path $PSScriptRoot -Parent)/cache/runtime-$Label" --lights
if($LASTEXITCODE){throw 'Cookie/corona image comparison failed'}
