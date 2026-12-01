"""Download and build an optional LOCAL material overlay; never replace diffuse/game assets.
Codex, 2026-09-24. Requires Pillow and numpy. GPL-2.0-or-later (script only).
Third-party images retain their authorship and terms; not bundled by release scripts.
"""
from pathlib import Path
import argparse, hashlib, io, json, urllib.request, zipfile
import numpy as np
from PIL import Image

SOURCES = [
 ('tex-hemebond-v0.6.pk3','https://github.com/hemebond/quake-textures/releases/download/v0.6/tex-hemebond-v0.6.pk3','a9567b6bca59387eaaeabe125ba5327749261d39d201344b45dff468d80881f9'),
 ('rtlights_hemebond_v1.0.2.pk3','https://github.com/hemebond/quake-rtlights/releases/download/v1.0.2/rtlights_hemebond_v1.0.2.pk3','4e45b664549dbaccd68fa8d496b8380a87354d78b1ff78e451b56adff31b1762'),
 ('dikhololo_night.jpg','https://dl.polyhaven.org/file/ph-assets/HDRIs/extra/Tonemapped%20JPG/dikhololo_night.jpg','731f85f826c34ccfcc991412e8c19e6892a843e90f41e422cccdb10168018eb2')]

def sha(data): return hashlib.sha256(data).hexdigest()
def acquire(cache, item):
 name,url,digest=item;dest=cache/name
 if not dest.exists():
  print('Downloading',name,flush=True)
  with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'ezQuake-Vulkan material preparation'}),timeout=60) as r: data=r.read(64*1024*1024+1)
  if len(data)>64*1024*1024: raise ValueError('Download exceeds material preparation size limit')
  if digest and sha(data)!=digest: raise ValueError('Source checksum mismatch: '+name)
  dest.write_bytes(data)
 data=dest.read_bytes()
 if digest and sha(data)!=digest: raise ValueError('Cached checksum mismatch: '+name)
 return dest,dict(file=name,url=url,sha256=sha(data),bytes=len(data))

def png(a):
 b=io.BytesIO();Image.fromarray(a).save(b,format='PNG');return b.getvalue()
def install(game,name,entries,manifest):
 dest=game/'qw'/name;dest.parent.mkdir(parents=True,exist_ok=True)
 entries['MATERIALS-NOTICE.json']=json.dumps(manifest,indent=2).encode()
 out=io.BytesIO()
 with zipfile.ZipFile(out,'w',compression=zipfile.ZIP_DEFLATED) as z:
  for path,data in sorted(entries.items()):
   info=zipfile.ZipInfo(path,(2026,9,24,0,0,0));info.compress_type=zipfile.ZIP_DEFLATED;z.writestr(info,data)
 data=out.getvalue()
 if dest.exists() and dest.read_bytes()!=data:
  old=dest.read_bytes();backup=dest.with_name(dest.name+'.'+sha(old)[:12]+'.bak')
  if not backup.exists():backup.write_bytes(old)
 tmp=dest.with_suffix('.tmp');tmp.write_bytes(data);tmp.replace(dest)
 return dict(file=name,sha256=sha(data),bytes=len(data),entries=len(entries))

def main():
 ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--game-dir',type=Path,required=True);ap.add_argument('--cache',type=Path,required=True)
 ap.add_argument('--overrides',type=Path,help='JSON texture name to explicit roughness/metalness/specular constants (0..1)')
 ap.add_argument('--material-dir',type=Path,help='Optional authored sidecars: <texture>_normal.png, _height.png, _roughness.png, _metalness.png, _specular.png or _orm.png; models/<skin> supported')
 args=ap.parse_args();args.cache.mkdir(parents=True,exist_ok=True)
 sources=[acquire(args.cache,s) for s in SOURCES]
 manifest=dict(schema=1,prepared_by='OpenAI Codex tools/Prepare-Materials.py',sources=[s[1] for s in sources],
  authors=['Hemebond and upstream contributors (see source repositories)','Greg Zaal / Poly Haven: Dikhololo Night, CC0'],
  scope='Local optional sidecars only. No Quake/nQuake diffuse textures or game data copied. Hemebond redistribution permission not established; excluded from public releases.',
  conversion='Normal RGB / height A; properties R specular mask, G roughness, B metalness, A flags. Height-derived normals use periodic central differences. Legacy gloss is a specular mask, not measured roughness. Environment is resized CC0 tone-mapped panorama, not full HDR lighting.')
 overrides=json.loads(args.overrides.read_text()) if args.overrides else {}
 entries={};records=[]
 with zipfile.ZipFile(sources[0][0]) as z:
  files={Path(n).with_suffix('').as_posix():n for n in z.namelist() if Path(n).suffix.lower() in ('.jpg','.png','.tga')}
  names=sorted({n.rsplit('_',1)[0] for n in files if n.endswith(('_bump','_norm','_gloss'))})
  for name in names:
   maps={suffix:Image.open(io.BytesIO(z.read(files[name+'_'+suffix]))).copy() for suffix in ('bump','norm','gloss') if name+'_'+suffix in files}
   size=maps.get('norm',maps.get('bump',maps.get('gloss'))).size
   height=np.asarray(maps['bump'].convert('L').resize(size),dtype=np.float32)/255 if 'bump' in maps else np.full((size[1],size[0]),.5,dtype=np.float32)
   flags=1|(2 if 'bump' in maps and float(np.ptp(height))>0 else 0)
   if 'norm' in maps: normal=np.asarray(maps['norm'].convert('RGB').resize(size))
   else:
    dx=(np.roll(height,-1,1)-np.roll(height,1,1))*2;dy=(np.roll(height,-1,0)-np.roll(height,1,0))*2
    n=np.stack((-dx,-dy,np.ones_like(height)),axis=-1);n/=np.linalg.norm(n,axis=-1,keepdims=True);normal=np.clip((n*.5+.5)*255,0,255).astype(np.uint8)
   nh=np.dstack((normal,np.rint(height*255).astype(np.uint8)))
   prop=np.empty_like(nh);prop[:]=[255,166,0,flags]
   if 'gloss' in maps:prop[:,:,0]=np.asarray(maps['gloss'].convert('L').resize(size))
   local=name.removeprefix('textures/');override=overrides.get(local,{})
   for key,channel in [('specular',0),('roughness',1),('metalness',2)]:
    if key in override:
     value=override[key]
     if not isinstance(value,(int,float)) or not 0<=value<=1:raise ValueError('Invalid material override '+local)
     prop[:,:,channel]=round(value*255)
   if override.get('mirror',False):prop[:,:,3]|=8
   entries['materials/'+local+'_nh.png']=png(nh);entries['materials/'+local+'_props.png']=png(prop)
   records.append(dict(texture=local,maps=list(maps),height=bool(flags&2),override=override))
 if args.material_dir:
  suffixes=('normal','height','roughness','metalness','specular','orm')
  names={f.relative_to(args.material_dir).as_posix().rsplit('_',1)[0] for f in args.material_dir.rglob('*.png') if f.stem.rsplit('_',1)[-1] in suffixes}
  for local in sorted(names):
   images={s:Image.open(args.material_dir/(local+'_'+s+'.png')).copy() for s in suffixes if (args.material_dir/(local+'_'+s+'.png')).exists()}
   size=next(iter(images.values())).size
   normal=np.asarray(images['normal'].convert('RGB').resize(size)) if 'normal' in images else np.full((size[1],size[0],3),[128,128,255],dtype=np.uint8)
   height=np.asarray(images['height'].convert('L').resize(size)) if 'height' in images else np.full((size[1],size[0]),128,dtype=np.uint8)
   if 'height' in images and 'normal' not in images:
    h=height.astype(np.float32)/255;dx=(np.roll(h,-1,1)-np.roll(h,1,1))*2;dy=(np.roll(h,-1,0)-np.roll(h,1,0))*2
    n=np.stack((-dx,-dy,np.ones_like(h)),axis=-1);n/=np.linalg.norm(n,axis=-1,keepdims=True);normal=np.rint((n*.5+.5)*255).astype(np.uint8)
   props=np.empty((size[1],size[0],4),dtype=np.uint8);props[:]=[255,166,0,1|(2 if 'height' in images else 0)]
   if 'orm' in images:
    orm=np.asarray(images['orm'].convert('RGB').resize(size));props[:,:,1:3]=orm[:,:,1:3]
   for key,channel in [('specular',0),('roughness',1),('metalness',2)]:
    if key in images:props[:,:,channel]=np.asarray(images[key].convert('L').resize(size))
    if key in overrides.get(local,{}):props[:,:,channel]=round(max(0,min(1,overrides[local][key]))*255)
   if overrides.get(local,{}).get('mirror',False):props[:,:,3]|=8
   entries['materials/'+local+'_nh.png']=png(np.dstack((normal,height)));entries['materials/'+local+'_props.png']=png(props)
   records.append(dict(texture=local,maps=list(images),height='height' in images,override=overrides.get(local,{}),source='authored local sidecars'))
 environment=Image.open(sources[2][0]).convert('RGB').resize((1024,512),Image.Resampling.LANCZOS)
 entries['materials/environment.png']=png(np.asarray(environment));manifest['materials']=records
 outputs=[install(args.game_dir,'ezv-materials-local.pk3',entries,manifest)]
 with zipfile.ZipFile(sources[1][0]) as z:
  lights={n:z.read(n) for n in z.namelist() if n.startswith('maps/') and n.endswith('.rtlights')}
  lights.update({n:z.read(n) for n in z.namelist() if 'readme' in n.lower()})
  # DarkPlaces rt/lf/ft/bk/up/dn -> OpenGL cube face convention.
  # Format reference: DarkPlaces gl_rmain.c suffix table / Image_CopyMux.
  cube_names=sorted({n[:-6] for n in z.namelist() if n.startswith('cubemaps/') and n.endswith('rt.tga')})
  if len(cube_names)>32:raise ValueError('Cookie atlas limit is 32')
  rows=1
  while rows<len(cube_names):rows*=2
  atlas=Image.new('RGB',(1024,128*rows),'white')
  transforms=[('rt',True,False,True),('lf',False,True,True),('ft',True,True,False),('bk',False,False,False),('up',True,False,True),('dn',True,False,True)]
  for row,name in enumerate(cube_names):
   for face,(suffix,flipx,flipy,diagonal) in enumerate(transforms):
    key=name+suffix+'.tga'
    image=Image.open(io.BytesIO(z.read(key))).convert('RGB') if key in z.namelist() else Image.new('RGB',(128,128))
    if flipx:image=image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    if flipy:image=image.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    if diagonal:image=image.transpose(Image.Transpose.TRANSPOSE)
    atlas.paste(image.resize((128,128),Image.Resampling.LANCZOS),(face*128,row*128))
  lights['materials/light-cookies.png']=png(np.asarray(atlas))
  lights['materials/light-cookies.txt']=('\n'.join(cube_names)+'\n').encode()
  manifest['cookie_atlas']=dict(count=len(cube_names),face_size=128,columns=8,rows=rows,reference='https://github.com/DarkPlacesEngine/darkplaces/blob/master/gl_rmain.c')
 outputs.append(install(args.game_dir,'ezv-rtlights-local.pk3',lights,{k:v for k,v in manifest.items() if k!='materials'}))
 report=dict(materials=len(records),height_maps=sum(r['height'] for r in records),lights=len([n for n in lights if n.endswith('.rtlights')]),outputs=outputs,sources=manifest['sources'])
 (args.cache/'installed-materials.json').write_text(json.dumps(report,indent=2)+'\n')
 print(json.dumps(report,indent=2))
if __name__=='__main__':main()
