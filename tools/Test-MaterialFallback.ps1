# Missing sidecars must preserve ordinary surfaces and water, Codex 2026-09-24.
param([string]$Label='material-fallback',[string]$Configuration='Release')
$ErrorActionPreference='Stop'
function Frames([int]$n=24){1..$n|ForEach-Object{if($_%8 -eq 0){'dev_competitive checkpoint'};'wait'}}
$steps=@('developer 1','con_notify 0','scr_centertime 0','viewsize 120','scr_newhud 0','show_fps 0','crosshair 0','r_drawviewmodel 0','gl_polyblend 0','r_cv_enable 0','r_cv_materials 0','r_cv_waterrefract 0','r_cv_waterreflect 0','r_cv_hdr 0','r_fastturb 0')+(Frames 80)+@('dev_competitive photo freeze','dev_competitive photo camera 480 48 46 0 90 0')+(Frames)+@('screenshot','r_cv_materials 1')+(Frames)+@('screenshot','dev_competitive photo camera 700 1050 -190 45 150 0')+(Frames)+@('screenshot','r_cv_waterreflect 2')+(Frames)+@('screenshot','dev_graphics select r_cv_environment','dev_graphics select r_cv_waterreflect')
& "$PSScriptRoot/Test-VulkanRuntime.ps1" -Label $Label -Configuration $Configuration -TimeoutSeconds 90 -GameLibrary "$env:EZQUAKE_GAME_DIR/qw/qwprogs.dll" -BeforeMap @('sv_cheats 1') -ExtraArguments @('-visual-tests') -Commands $steps -PrepareProfile {
 param($p)
 # Remove only these two test-profile hardlinks, never the installed archives.
 foreach($name in @('ezv-materials-local.pk3','ezv-rtlights-local.pk3')){
  Remove-Item -LiteralPath (Join-Path $p "qw/$name")
 }
 '// Isolated fixture.'|Set-Content -Encoding ascii "$p/qw/server.cfg"
}
& python "$PSScriptRoot/check-material-images.py" "$(Split-Path $PSScriptRoot -Parent)/cache/runtime-$Label" --missing
if($LASTEXITCODE){throw 'Missing-material fallback comparison failed'}
