"""Synthetic reflectance masks in an isolated test profile, never shipped as Quake art."""
from pathlib import Path
import sys,zipfile,io
from PIL import Image
import numpy as np
p=Path(sys.argv[1]);z=zipfile.ZipFile(p/'qw/ezv-materials-local.pk3')
for n in z.namelist():
 if not n.endswith('_props.png'):continue
 a=np.asarray(Image.open(io.BytesIO(z.read(n))).convert('RGBA')).copy();a[:,:,0]=220;a[:,:,1]=140;a[:,:,2]=255;a[:,:,3]|=8
 dest=p/'qw'/n;dest.parent.mkdir(parents=True,exist_ok=True);Image.fromarray(a).save(dest)
for name in ['player_0','player_0_0','backpack_0']:
 d=p/'qw/materials/models';d.mkdir(parents=True,exist_ok=True)
 h,w=64,64;y,x=np.mgrid[:h,:w];nx=.4*np.sin(x*.4);ny=.4*np.cos(y*.3);nz=np.sqrt(1-nx*nx-ny*ny)
 a=np.dstack((nx*.5+.5,ny*.5+.5,nz*.5+.5,(np.sin(x*.4)+1)*.5));Image.fromarray(np.rint(a*255).astype(np.uint8)).save(d/(name+'_nh.png'))
 Image.new('RGBA',(64,64),(220,100,255,3)).save(d/(name+'_props.png'))
