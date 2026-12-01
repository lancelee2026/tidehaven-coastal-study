"""Resize the coastal scans and restore the two original tree alpha maps."""
import argparse
import hashlib
from io import BytesIO
import json
from pathlib import Path
import struct
import subprocess
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT/'art/inputs/coast'
OUT = ROOT/'web/assets/outdoors-a8'
MASKS = {
    'island_tree_01':'f4341f147988dbe6b58d9ca841a8f0e4bcff25bc40d05f9877da82006d489c39',
    'island_tree_02':'f4341f147988dbe6b58d9ca841a8f0e4bcff25bc40d05f9877da82006d489c39',
}


def build():
    OUT.mkdir(exist_ok=True,parents=True)
    for src,dest in [('ground/leafy_grass_diff.jpg','grass'),
                     ('ground/coast_sand_01_diff.jpg','sand'),
                     ('ground/coast_sand_01_nor.jpg','sand-normal'),
                     ('rocky_trail.jpg','trail')]:
        image=Image.open(SOURCE/src).convert('RGB')
        image.resize((512,512),Image.Resampling.LANCZOS).save(
            OUT/(dest+'.jpg'),quality=86 if dest!='sand-normal' else 91,optimize=True)
    for tree,digest in MASKS.items():
        dst=OUT/(tree+'-cutout.png')
        if not dst.exists():
            url=f'https://dl.polyhaven.org/file/ph-assets/Models/png/1k/{tree}/{tree}_leaves_alpha_1k.png'
            dst.write_bytes(subprocess.check_output(['curl','-fsSL','--retry','2',url]))
        if hashlib.sha256(dst.read_bytes()).hexdigest()!=digest:
            raise ValueError(f'Unexpected alpha map digest: {tree}')


def compact_glb(path):
    """Use JPEG for opaque copies and share byte-identical texture payloads."""
    source=path.read_bytes()
    magic,version,length,json_size,chunk=struct.unpack_from('<4sIIII',source)
    if (magic,version,length,chunk)!=(b'glTF',2,len(source),0x4E4F534A):
        raise ValueError('Invalid A8 GLB header')
    data=json.loads(source[20:20+json_size])
    payload=memoryview(source)[28+json_size:]
    images={image['bufferView']:image for image in data['images']}
    output=bytearray()
    texture_offsets={}
    for i,view in enumerate(data['bufferViews']):
        start=view.get('byteOffset',0)
        raw=bytes(payload[start:start+view['byteLength']])
        image=images.get(i)
        if image and image['mimeType']=='image/png':
            with Image.open(BytesIO(raw)) as png:
                has_alpha='A' in png.getbands() and png.getchannel('A').getextrema()[0]<255
                if not has_alpha:
                    jpg=BytesIO()
                    png.convert('RGB').save(jpg,format='JPEG',quality=88,subsampling=0,optimize=True)
                    if jpg.tell()<len(raw):
                        raw=jpg.getvalue()
                        image['mimeType']='image/jpeg'
        digest=hashlib.sha256(raw).digest() if image else None
        if digest is not None and digest in texture_offsets:
            offset=texture_offsets[digest]
        else:
            offset=len(output)
            output.extend(raw)
            output.extend(b'\x00'*((-len(raw))%4))
            if digest is not None:
                texture_offsets[digest]=offset
        view.update(byteOffset=offset,byteLength=len(raw))
    data['buffers'][0]['byteLength']=len(output)
    metadata=json.dumps(data,separators=(',',':')).encode()
    metadata+=b' '*((-len(metadata))%4)
    header=struct.pack('<4sIIII',b'glTF',2,28+len(metadata)+len(output),len(metadata),0x4E4F534A)
    path.write_bytes(header+metadata+struct.pack('<II',len(output),0x004E4942)+output)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--compact',action='store_true',help='compact the staged runtime GLB')
    if parser.parse_args().compact:
        compact_glb(OUT/'plants.glb')
    else:
        build()
