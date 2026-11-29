from pathlib import Path
from PIL import Image
import numpy as np
root=Path(__file__).resolve().parents[2]
names=['grass_medium_02','grass_bermuda_01','grass_medium_01','flower_gazania','flower_heliophila','dandelion_01']
atlas=Image.new('RGBA',(1536,1024))
for i,n in enumerate(names):
    im=Image.open(root/'art/herbarium'/f'{n}.png').convert('RGBA');bbox=im.getchannel('A').point(lambda a:255 if a>24 else 0).getbbox()
    im=im.crop(bbox);scale=min(496/im.width,488/im.height);im=im.resize((round(im.width*scale),round(im.height*scale)),Image.Resampling.LANCZOS)
    atlas.paste(im,((i%3)*512+(512-im.width)//2,(i//3)*512+502-im.height))
atlas.save(root/'art/textures/meadow-atlas.png')
