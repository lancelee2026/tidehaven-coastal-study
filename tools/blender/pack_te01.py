"""Bind the archived edge-padded olive atlas and compact the published packs."""
import json
from pathlib import Path
import struct

from surfaces_a8 import compact_glb

ROOT = Path(__file__).resolve().parents[2] / 'web/assets'
OUT = ROOT / 'te01'


def prepare_olive(path):
    src = path.read_bytes()
    n = struct.unpack_from('<I', src, 12)[0]
    gltf = json.loads(src[20:20+n])
    blob = src[28+n:]
    payload = bytearray()
    replacements = {}
    for mat in gltf['materials']:
        name = mat.get('name','')
        if mat.get('extras',{}).get('materialClass')!='foliage' or not name.startswith('olive_leaves'):
            continue
        base = mat['pbrMetallicRoughness']
        base['roughnessFactor'] = .78
        base['metallicFactor'] = 0
        mat.setdefault('extensions',{}).setdefault('KHR_materials_specular',{})['specularFactor'] = .31
        if 'KHR_materials_specular' not in gltf.setdefault('extensionsUsed',[]):
            gltf['extensionsUsed'].append('KHR_materials_specular')
        tex = gltf['textures'][base['baseColorTexture']['index']]
        image = gltf['images'][tex['source']]
        image.update(mimeType='image/png')
        lod = 'mid' if 'lod1' in name else 'near'
        replacements[image['bufferView']] = (ROOT/'vegetation-a87'/f'olive-{lod}.png').read_bytes()
    if len(replacements)!=2:
        raise ValueError('Expected two published olive leaf atlases')
    for i,view in enumerate(gltf['bufferViews']):
        start = view.get('byteOffset',0)
        raw = replacements.get(i,blob[start:start+view['byteLength']])
        view.update(byteOffset=len(payload),byteLength=len(raw))
        payload.extend(raw)
        payload.extend(bytes((-len(payload))%4))
    gltf['buffers'][0]['byteLength']=len(payload)
    metadata=json.dumps(gltf,separators=(',',':')).encode()
    metadata+=b' '*((-len(metadata))%4)
    header=struct.pack('<4sIIII',b'glTF',2,28+len(metadata)+len(payload),len(metadata),0x4E4F534A)
    path.write_bytes(header+metadata+struct.pack('<II',len(payload),0x004E4942)+payload)


if __name__=='__main__':
    prepare_olive(OUT/'props.glb')
    for path in (OUT/'kit.glb',OUT/'props.glb'):
        compact_glb(path)
        print(path.name,path.stat().st_size)
