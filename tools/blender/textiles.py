"""A small, original block-printed sprig repeat and hand-stitched indigo coverlet."""
from PIL import Image,ImageDraw
from pathlib import Path
import math,random,numpy as np
root=Path(__file__).resolve().parents[2];out=root/'art/textures';size=768
def cotton(name,im):
    a=np.asarray(im,dtype=float);y,x=np.mgrid[:size,:size]
    grain=np.random.default_rng(116).normal(0,1.4,(size,size))
    weave=2.3*np.sin(x*math.pi*.5)+1.7*np.cos(y*math.pi*.5)+grain
    Image.fromarray(np.uint8(np.clip(a+weave[:,:,None],0,255))).save(out/(name+'.jpg'),quality=94)
im=Image.new('RGB',(size,size),(221,202,167));d=ImageDraw.Draw(im)
for j in range(-1,8):
    for i in range(-1,8):
        cx=i*128+(j%2)*64;cy=j*128
        d.line([(cx-15,cy+25),(cx-2,cy+6),(cx+9,cy-5),(cx+17,cy-28)],fill=(118,132,108),width=3)
        for t in range(4):
            xx=cx-9+t*7;yy=cy+13-t*10
            for side in [-1,1]:
                d.polygon([(xx,yy),(xx+side*4,yy-8),(xx+side*13,yy-12),(xx+side*10,yy-4)],fill=(125,146,123))
        for t in range(5):
            a=t*2*math.pi/5;xx=cx+17+math.cos(a)*5;yy=cy-26+math.sin(a)*5
            d.ellipse((xx-4,yy-3,xx+4,yy+3),fill=(170,119,111))
        d.ellipse((cx+15,cy-28,cx+20,cy-23),fill=(198,155,83))
cotton('sprig-cotton',im)
im=Image.new('RGB',(size,size),(129,153,157));d=ImageDraw.Draw(im)
for j in range(0,size,96):
    d.rectangle((0,j+13,size,j+19),fill=(181,189,174));d.rectangle((0,j+23,size,j+26),fill=(80,111,123))
    for i in range(0,size,12):
        d.line((i,j+39,i+5,j+39),fill=(206,207,184),width=2)
        d.line((i,j+76,i+5,j+76),fill=(96,125,132),width=2)
cotton('shore-quilt',im)

# Yarn beds for the handwoven blue rug and flax knit throw.
rng=np.random.default_rng(716)
y,x=np.mgrid[:1024,:1024]
blue=np.array([99,123,139]);wheat=np.array([179,157,127]);ivory=np.array([195,177,149])
def woven_image(name,bands):
    yarn=2.8*np.sin(x*1.8)+2.3*np.cos(y*2.5)+((x//3+y//3)%2)*4.
    rgb=np.asarray(bands,dtype=float)+np.repeat(yarn[:,:,None],3,axis=2)
    rgb+=rng.normal(0,3,(1024,1024,1))
    Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(out/(name+'.jpg'),quality=96)
dist=np.minimum(y,1023-y)/1024
stage=np.where(dist<.032,2,np.where(dist<.063,0,np.where(dist<.079,1,np.where(dist<.115,0,2))))
stage=np.where((dist>.115)&((y+23)%127<19),0,stage)
woven_image('tidal-rug',np.array([blue,wheat,ivory])[stage])
phase=x*.108+np.sin(y*.17+x*.105)*.47
loops=(np.cos(phase)+1)*5.6+np.sin(y*.32-np.sin(phase)*.92)*4.8
woven_image('flax-knit',np.full((1024,1024,3),(206.,184.,151.))+loops[:,:,None])
# Tint the same authored woven texture with dyed yarn bands for the runner and bolster.
stri=np.where((x//128)%2==0,192,np.where(x%128<26,184,123))
woven_image('deck-stripe',np.stack((stri*.95+8,stri*.76+37,stri*.64+59),axis=-1))
im=Image.new('RGB',(size,size),(221,204,173));d=ImageDraw.Draw(im);rr=random.Random(744)
def stitch(points,thick):d.line(points,fill=(69,107,129),width=thick,joint='curve')
def sea_fan(x,y,length,angle,depth):
    mid=(x+math.cos(angle)*length*.53,y+math.sin(angle)*length*.53)
    tip=(x+math.cos(angle+.15)*length,y+math.sin(angle+.15)*length)
    stitch([(x,y),mid,tip],max(2,depth*3))
    if depth>0:
        for sign in (-1,1):
            sea_fan(*mid,length*rr.uniform(.40,.68),angle+sign*rr.uniform(.42,.86),depth-1)
        sea_fan(*tip,length*.47,angle+rr.uniform(-.37,.30),depth-1)
sea_fan(384,640,245,-math.pi/2,4)
cotton('sea-fan',im)
