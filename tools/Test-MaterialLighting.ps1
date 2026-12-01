# MAT-STYLE-001, OpenAI Codex, 2026-09-24. Isolated albedo-preservation regression.
param([string]$Label='material-lighting', [ValidateSet('Debug','Release')][string]$Configuration='Release', [switch]$CheckOnly)
$ErrorActionPreference='Stop'
function Frames([int]$n=20){1..$n|ForEach-Object{if($_%8 -eq 0){'dev_competitive checkpoint'};'wait'}}
$steps=@('developer 1','con_notify 0','con_notifytime 0','scr_centertime 0','viewsize 120','scr_newhud 0','show_fps 0','crosshair 0','r_drawviewmodel 0','gl_polyblend 0','r_fastsky 1','r_fastturb 0','gl_flashblend 0','r_dynamic 0','r_cv_shadows 0','r_cv_maplights 0','r_cv_ao 0','r_cv_bloom 0','gl_outline 0','gl_detail 0','r_cv_waterrefract 0','r_cv_waterreflect 0','r_cv_normal 0','r_cv_depthmode 0','r_cv_pbr 0','r_cv_environment 0','r_cv_specular 0','r_cv_mirrors 0','r_cv_enable 1','r_cv_detail 1','r_cv_contrast 1.5','r_cv_saturation 0','r_cv_light 2','r_cv_lightmix 1','r_cv_worldlight 1','r_cv_modellight 1','r_cv_shadow .1','r_cv_midtone .825','r_cv_highlight 1.275','r_cv_bands 8','r_cv_softness 1','r_cv_warmth .2','r_cv_tint 0','r_cv_rim 0','vid_framebuffer_multisample 0','vid_framebuffer_fxaa 0')+(Frames 80)+@('dev_competitive photo freeze','dev_competitive photo camera 480.0625 48.0625 46.0938 0 90 0')
$records=@();$shot=0
foreach($map in @('e1m1','dm4','dm6')) {
 if($map -ne 'e1m1'){$steps+=@("map $map")+(Frames 80)+@('dev_competitive photo freeze')}
 $camera=switch($map){e1m1{'480.0625 48.0625 46.0938 0 90 0'} dm4{'-64 512 -274 0 270 0'} dm6{'232 -1512 62 0 180 0'}}
 $steps+=@("dev_competitive photo camera $camera")
foreach($hdr in @(0,1)) {
 $steps+=@("r_cv_hdr $hdr",'vid_restart')+(Frames)
 foreach($style in @(0,1)) {
  foreach($materials in @(0,1)) {
   $name="$map-hdr$hdr-style$style-materials$materials"
   $steps+=@("echo MATERIAL_LIGHTING_CASE $name","r_cv_enable $style","r_cv_materials $materials")+(Frames)+@('screenshot')
   $records+=@{name=$name;map=$map;hdr=$hdr;style=$style;materials=$materials;shot=('ezquake{0:d3}.png' -f $shot)};$shot++
  }
 }
}
}
if(!$CheckOnly){
& "$PSScriptRoot/Test-VulkanRuntime.ps1" -Label $Label -Configuration $Configuration -TimeoutSeconds 180 -GameLibrary "$env:EZQUAKE_GAME_DIR/qw/qwprogs.dll" -BeforeMap @('sv_cheats 1') -ExtraArguments @('-visual-tests') -Commands $steps -PrepareProfile {
 param($p)
 '// Isolated fixture.' | Set-Content -Encoding ascii "$p/qw/server.cfg"
 $records | ConvertTo-Json | Set-Content -Encoding utf8 "$p/material-lighting-cases.json"
}
}
$profile="$(Split-Path $PSScriptRoot -Parent)/cache/runtime-$Label"
@'
import json, sys, hashlib, re
from pathlib import Path
import numpy as np
from PIL import Image
p=Path(sys.argv[1]); cases=json.loads((p/'material-lighting-cases.json').read_text(encoding='utf-8-sig'))
log=(p/'qw/qconsole.log').read_text(errors='replace')
assert 'CODEX_SMOKE_COMPLETE' in log and not re.search(r'VUID-|Validation Error|VK_ERROR_DEVICE_LOST',log), 'Incomplete or invalid rendering run'
for name in ('e1m1','dm4','dm6'):
    assert re.search(r'MATERIAL_MAP loaded=[1-9]\d* textures=\d+ world=maps/'+name+r'\.bsp',log), 'Missing material coverage: '+name
results=[]
for a,b in zip(cases[::2],cases[1::2]):
    left=np.array(Image.open(p/'qw'/a['shot']).convert('RGB')).astype(int)
    right=np.array(Image.open(p/'qw'/b['shot']).convert('RGB')).astype(int)
    # DM6's valid unstyled baked corridor is dark (std ~7); require visible
    # detail over a substantial area rather than rejecting low-key lighting.
    assert left.max()>32 and np.std(left)>4 and np.mean(left.max(axis=2)>8)>.1, 'Invalid scene fixture: '+a['name']
    diff=np.abs(left-right)
    results.append(dict(map=a['map'],hdr=a['hdr'],style=a['style'],changedPixels=int(np.any(diff,axis=2).sum()),maxDifference=int(diff.max()),meanDifference=float(diff.mean())))
report=dict(author='OpenAI Codex',date='2026-09-24',comparisons=results,
            screenshots={c['name']:hashlib.sha256((p/'qw'/c['shot']).read_bytes()).hexdigest() for c in cases})
(p/'material-lighting-results.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(results,indent=2))
assert all(r['maxDifference']<=1 and r['meanDifference']<0.01 for r in results), 'Neutral materials changed the underlying texture/lighting response'
'@ | & python - $profile
if($LASTEXITCODE){throw 'Material lighting preservation failed'}
Write-Output 'PASS: neutral surface materials preserve texture and styled lighting in SDR/HDR.'
