"""Prepare alpha-safe plant atlases and reuse the archived CC0 bark scan."""
from io import BytesIO
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / 'web/assets'
OUT = ASSETS / 'vegetation-a87'
DECODED = ROOT / 'web/conversion/a87-decoded'


def textures(path, part):
    data = path.read_bytes()
    size = struct.unpack_from('<I', data, 12)[0]
    gltf = json.loads(data[20:20+size])
    buffer = memoryview(data)[28+size:]
    outputs = {}
    for material in gltf['materials']:
        name = material['name']
        if not part(name):
            continue
        idx = material['pbrMetallicRoughness']['baseColorTexture']['index']
        image = gltf['images'][gltf['textures'][idx]['source']]
        view = gltf['bufferViews'][image['bufferView']]
        start = view.get('byteOffset', 0)
        outputs[name] = Image.open(BytesIO(buffer[start:start+view['byteLength']])).convert('RGBA')
    return outputs


def edge_safe(image, mask=None):
    """Pull low-alpha RGB from adjacent opaque leaves before making mipmaps."""
    rgb = np.asarray(image.convert('RGB')).copy()
    a = np.asarray(mask if mask is not None else image.getchannel('A'))
    weight = (a >= 220).astype('float32')
    for radius in (2, 5, 11, 23):
        missing = weight == 0
        # Box averages of premultiplied RGB and of the mask. Do not wrap
        # between atlas edges: they contain unrelated leaf sprays.
        alpha = np.asarray(Image.fromarray((weight*255).astype('uint8')).filter(ImageFilter.BoxBlur(radius)), dtype='float32')
        fill = missing & (alpha > 9)
        for i in range(3):
            band = Image.fromarray((rgb[:,:,i]*weight).astype('uint8'))
            colour = np.asarray(band.filter(ImageFilter.BoxBlur(radius)), dtype='float32')
            rgb[:,:,i][fill] = np.clip(colour[fill]*255/alpha[fill], 0, 255).astype('uint8')
        weight[fill] = 1
    median = np.median(rgb[a>=220], axis=0)
    rgb[weight==0] = median
    out = np.dstack((rgb, a))
    return Image.fromarray(out)


def bark():
    source = ROOT / 'art/source/island_tree_02/textures/island_tree_02_branches_diff_1k.jpg'
    base = Image.open(source).convert('RGB').resize((640,640),Image.Resampling.LANCZOS)
    # Cross-fade the short outer strip so planar projections tile on long
    # branches while preserving the centre of the scanned bark.
    pixels = np.asarray(base,dtype='float32')
    for axis in (0,1):
        pixels = np.moveaxis(pixels,axis,0)
        for i in range(36):
            a = pixels[i].copy()
            b = pixels[-1-i].copy()
            blend = .5 * (1-i/36)**2
            pixels[i] = a+(b-a)*blend
            pixels[-1-i] = b+(a-b)*blend
        pixels = np.moveaxis(pixels,0,axis)
    Image.fromarray(np.uint8(pixels)).save(OUT/'bark.jpg',quality=89,optimize=True)


def leaf_detail(leaves,mask):
    # Unwrap one of the photographed leaves into a rectangular texture.
    # UVs follow the midrib and margins of the fitted leaf mesh.
    rgba=np.asarray(leaves.convert('RGB'))
    a=np.asarray(mask)
    h,w=a.shape
    x0,x1=int(w*.19),int(w*.39)
    valid_rows=[y for y in range(int(h*.055),int(h*.475)) if np.count_nonzero(a[y,x0:x1]>224)>24]
    out=np.zeros((192,160,3),dtype='uint8')
    for i,image_row in enumerate(np.linspace(min(valid_rows),max(valid_rows),192)):
        y=min(valid_rows,key=lambda row:abs(row-image_row))
        span=np.flatnonzero(a[y,x0:x1]>224)+x0
        columns=np.linspace(span[2],span[-3],160,dtype=int)
        out[i]=rgba[y,columns]
    Image.fromarray(out).save(OUT/'leaf-detail.jpg',quality=90,optimize=True)


def main():
    OUT.mkdir(exist_ok=True,parents=True)
    for src,dst in [('olive-tree','olive-near'),('olive-tree-lod1','olive-mid')]:
        images = textures(DECODED/(src+'.glb'),lambda m: 'olive_leaves' in m)
        image, = images.values()
        edge_safe(image).save(OUT/(dst+'.png'),optimize=True)
    # The archived Poly Haven trees share the same photographed leaves and mask.
    material='island_tree_01_leaves'
    source=ROOT/f'art/source/island_tree_01/textures/{material}_diff_1k.jpg'
    leaves=Image.open(source).convert('RGBA')
    mask=Image.open(ASSETS/'outdoors-a8/island_tree_01-cutout.png').convert('L')
    if leaves.size!=mask.size:
        mask=mask.resize(leaves.size,Image.Resampling.BILINEAR)
    edge_safe(leaves,mask).save(OUT/'tree-leaves.png',optimize=True)
    leaf_detail(leaves,mask)
    bark()


if __name__ == '__main__':
    main()
