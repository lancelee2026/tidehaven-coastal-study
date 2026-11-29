from pathlib import Path
from PIL import Image
import numpy as np
from coast import shore,height,trail,smooth,xmin,xmax,ymin,ymax
root=Path(__file__).resolve().parents[2]
out=root/'art/textures';out.mkdir(exist_ok=True)
local=root/'art/inputs/northlight/art'
scans=root/'art/inputs/coast'
def convert(file,name,size=1024):
    im=Image.open(file).convert('RGB');im.thumbnail((size,size));im.save(out/(name+'.jpg'),quality=93)
for name,src in {'floral':'floral-c','oak':'timber-c','floor':'floor-c','linen':'linen-c','plaster':'plaster-c','stonework':'fieldstone','rug':'oushak','weave':'wool','weave-normal':'wool-n','picture':'northeaster','tiles':'delft','timber-normal':'timber-n','linen-normal':'linen-n','plaster-normal':'plaster-n'}.items():convert(local/(src+'.webp'),name)
convert(scans/'roof_slates_03.jpg','slates')
convert(scans/'coast_land_rocks_01.jpg','granite')
convert(scans/'ground/coast_sand_01_nor.jpg','sand-normal')
def raster(name):
    im=Image.open(scans/name).convert('RGB').resize((768,768))
    return np.asarray(im,dtype='float32')/255
grass=raster('ground/leafy_grass_diff.jpg');sand=raster('ground/coast_sand_01_diff.jpg');track=raster('rocky_trail.jpg')
def sample(tex,x,y,f):
    return tex[(y*768*f).astype(int)%768,(x*768*f).astype(int)%768]
def blend(a,b,t):return a+(b-a)*t[...,None]
# Texel positions correspond to the GLB's top-view UV, increasing V to north.
size=4096
texture_width=round(size*(xmax-xmin)/68)
xs=np.linspace(xmin,xmax,texture_width,dtype='float32')[None,:]
result=np.empty((size,texture_width,3),dtype='uint8')
for row in range(0,size,48):
    ys=np.linspace(71,-38,size,dtype='float32')[row:row+48,None]
    x,y=np.broadcast_arrays(xs,ys)
    noise=.34*np.sin(1.4*x+.4*y)+.30*np.sin(.9*y-.68*x)+.14*np.sin(4.4*x+1.5*y)+.06*np.sin(13*y)
    d=shore(y)-x;h=height(x,y)
    turf=blend(sample(grass,x,y,.39),sample(grass,-y,x,.17),np.full_like(x,.30))
    turf=turf*np.array([.77,1.065,.74])+.018
    se=sample(sand,x,y,.42)*np.array([1.03,.98,.91])+.19
    se*= (.75+.25*smooth(-.35,2.1,d))[...,None]
    grassmask=smooth(2.65,4.25,d+noise+1.15*np.sin(y*.63))
    # The hook is continuous with the seabed. Let the wet toe break into rock and turf.
    head=smooth(33,38,y)*(1-smooth(65,71,y))*smooth(0,12,x)
    grassmask=grassmask*(1-head)+head*smooth(.51,1.66,h+noise*.37)
    strand=sample(track,x+.24*np.sin(y*.54),y,.38)*np.array([1.01,1.02,.94])+.105
    se=blend(se,strand,head*smooth(-.38,.65,h))
    col=blend(se,turf,grassmask)
    dirt=.34+sample(track,x,y,.46)*.55
    path=(1-smooth(.37,1.03,trail(x,y)+noise*.34))*smooth(1,3.5,d)
    col=blend(col,dirt*np.array([1.06,.96,.81]),path)
    large=.97+.065*np.sin(.39*x+.27*y)+.035*np.sin(.42*y-.13*x)
    result[row:row+len(ys)]=(np.clip(col*large[...,None],0,1)*255).astype('uint8')
Image.fromarray(result).save(out/'coastal-ground.jpg',quality=94)

# Convert scan values to the weathered honey oak and pale salt granite of this cove.
for name,target in [('oak',[168,129,90]),('granite',[145,138,124]),('linen',[212,201,181])]:
    p=out/(name+'.jpg');im=np.asarray(Image.open(p).convert('RGB'),dtype=float)
    avg=im.mean(axis=(0,1));im=np.array(target)+(im-avg)*(.79 if name=='granite' else .85)
    Image.fromarray(np.uint8(np.clip(im,0,255))).save(p,quality=94)
