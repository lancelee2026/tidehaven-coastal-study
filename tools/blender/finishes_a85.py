"""Reconstruct local base colours and paint one coherent liquid/page atlas."""
from io import BytesIO
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT=Path(__file__).resolve().parents[2]
ASSETS=ROOT/'web/assets'
OUT=ASSETS/'details-a85'


def source_atlas(material):
    b=(ASSETS/'a5-interior.glb').read_bytes()
    size=struct.unpack_from('<I',b,12)[0]
    doc=json.loads(b[20:20+size])
    m=next(m for m in doc['materials'] if m['name']==material)
    texture=m['pbrMetallicRoughness']['baseColorTexture']['index']
    image=doc['images'][doc['textures'][texture]['source']]
    view=doc['bufferViews'][image['bufferView']]
    start=28+size+view.get('byteOffset',0)
    return Image.open(BytesIO(b[start:start+view['byteLength']])).convert('RGB')


def restore_albedo():
    for label in ('frame','sheet'):
        source=source_atlas(label)
        source.thumbnail((1024,1024),Image.Resampling.LANCZOS)
        rgb=np.asarray(source,dtype=np.float32)/255
        y=rgb@np.array([.2126,.7152,.0722])
        mask=y>.14
        h,w=y.shape
        if label=='frame':
            # Each vertical UV strip carries a distinct piece of timber.
            # Recover its local unoccluded albedo without flattening grain.
            target=np.copy(y)
            for x in range(w):
                spans=np.where(np.diff(np.r_[False,mask[:,x],False]))[0]
                for lo,hi in zip(spans[::2],spans[1::2]):
                    if hi-lo>55:
                        q=np.quantile(y[lo:hi,x],.78)
                        target[lo:hi,x]=q
            low=np.asarray(Image.fromarray((y*255).astype('uint8')).filter(
                ImageFilter.GaussianBlur(9)),dtype=float)/255
            correction=np.clip(target-low-.035,0,.31)*.89
            gain=1+correction/np.maximum(.16,y)
        else:
            # Only the authored face of the draped sheet, excluding island
            # borders and the underside. Retain small details and normal map.
            u,v=np.meshgrid(np.arange(w)/w,np.arange(h)/h)
            region=(u>.382)&(u<.775)&(v>.177)
            image=Image.fromarray((y*255).astype('uint8'))
            low=np.asarray(image.filter(ImageFilter.GaussianBlur(10)),dtype=float)/255
            gain=1+np.clip((.743-low)*.95,0,.41)*region/np.maximum(.16,y)
        result=np.where(mask[:,:,None],rgb*gain[:,:,None],rgb)
        Image.fromarray((np.clip(result,0,1)*255).astype('uint8')).save(
            OUT/('bed-'+label+'.jpg'),quality=92,subsampling=0,optimize=True)


def coffee():
    n=512
    x,y=np.meshgrid(np.linspace(-1,1,n),np.linspace(-1,1,n))
    r=np.sqrt(x*x+y*y)
    a=np.arctan2(y,x)
    cream_ring=np.exp(-((r-(.91+.013*np.sin(a*9)+.008*np.sin(a*19)))/.061)**2)
    foam=np.zeros_like(r)
    for i in range(7):
        v=-.50+i*.135
        width=.435-.025*i
        for sign in (-1,1):
            x0=sign*(.091+.026*np.cos(i*.9))
            dx=x-x0
            dy=y-v+sign*.52*dx
            d=(dx/width)**2+(dy/(.093+.002*i))**2
            foam=np.maximum(foam,np.clip((1-d)*7,0,1)*(.66+.032*i))
    spear=np.exp(-((x-.012*np.sin(y*5))/.023)**2)*np.clip((.66-np.abs(y+.015))*16,0,1)
    grain=np.sin(x*99+y*173)*np.sin(x*139-y*77)
    milk=np.clip((foam*.91+spear*.57)*(1-r*.12)+cream_ring*.23,0,.88)
    expanse=np.array([102,48,24],dtype=float)+(grain*.9+.7*np.sin(a*16)*r+.6*np.sin(r*48))[:,:,None]*[4,3,1]
    crema=np.array([224,190,135],dtype=float)
    out=expanse*(1-milk[:,:,None])+crema*milk[:,:,None]
    Image.fromarray(np.uint8(np.clip(out,0,255))).save(OUT/'coffee.jpg',quality=94,subsampling=0,optimize=True)


def pages():
    im=Image.new('RGB',(1024,676),(223,210,182))
    d=ImageDraw.Draw(im)
    fonts=['/System/Library/Fonts/Supplemental/Georgia.ttf','/System/Library/Fonts/Supplemental/Times New Roman.ttf']
    family=next((font for font in fonts if Path(font).is_file()),None)
    def font(size):
        return ImageFont.truetype(family,size) if family else ImageFont.load_default(size=size)
    notes=[
        ("A morning at the cove",[
            "Below the house the tide leaves a thin line",
            "of salt and broken shell. By the steps the",
            "sand is warmer than the water.",
            "",
            "Two gulls waited on the black rock. Beyond",
            "them a small sail crossed the gap and was",
            "gone before the kettle came to a boil.",
            "",
            "The wind turned after breakfast. I shut the",
            "west casement and moved the chair into",
            "the patch of sun beside the shelves."]),
        ("After the rain",[
            "The rain eased near evening. From the",
            "window the bay looked almost still, until",
            "a low wave came folding over the stones.",
            "",
            "I left the porch lamp on a little longer.",
            "The shade made a small circle of light",
            "across the boards. The rest of the garden",
            "was quiet.",
            "",
            "Tomorrow: bring in the dry wood and",
            "finish the book by the window."])
    ]
    for index,(title,lines) in enumerate(notes):
        x=51+index*511
        d.text((x,52),'COAST NOTES',fill=(103,91,71),font=font(15))
        d.line((x,83,x+383,83),fill=(169,149,114),width=1)
        d.text((x,118),title,fill=(58,49,40),font=font(29))
        for j,line in enumerate(lines):
            d.text((x,200+j*28),line,fill=(74,65,52),font=font(17))
        d.text((x+355,613),str(18+index),fill=(106,91,70),font=font(16))
    im.save(OUT/'pages.jpg',quality=93,subsampling=0,optimize=True)


if __name__=='__main__':
    OUT.mkdir(parents=True,exist_ok=True)
    restore_albedo()
    coffee()
    pages()
