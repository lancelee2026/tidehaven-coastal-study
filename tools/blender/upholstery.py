"""Re-dye the decoded fabric photographs before Blender imports the GLB."""
import json,struct,io
from pathlib import Path
from PIL import Image
import numpy as np
root=Path(__file__).resolve().parents[2];src=root/'art/source/props/corner-sofa.glb'
f=io.BytesIO(src.read_bytes());f.seek(12);n,_=struct.unpack('<II',f.read(8));j=json.loads(f.read(n));n,_=struct.unpack('<II',f.read(8));data=bytearray(f.read(n))
for material in j['materials']:
    target={'sofa_fabric':[195,180,156],'sofa_velvet':[105,145,159],'sofa_herringbone':[158,164,148]}.get(material['name'])
    if not target:continue
    idx=material['pbrMetallicRoughness']['baseColorTexture']['index'];image=j['images'][j['textures'][idx]['source']];view=j['bufferViews'][image['bufferView']]
    start=view.get('byteOffset',0);im=Image.open(io.BytesIO(data[start:start+view['byteLength']])).convert('RGB')
    a=np.array(im,dtype=float);lum=a@np.array([.24,.62,.14]);median=np.median(lum[lum>16])
    recolor=np.uint8(np.clip(np.array(target)+(lum-median)[:,:,None]*.72,0,255));out=io.BytesIO();Image.fromarray(recolor).save(out,format='JPEG',quality=94)
    while len(data)%4:data.append(0)
    image['bufferView']=len(j['bufferViews']);image['mimeType']='image/jpeg';j['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=len(out.getvalue())));data.extend(out.getvalue())
while len(data)%4:data.append(0)
j['buffers'][0]['byteLength']=len(data);raw=json.dumps(j,separators=(',',':')).encode();raw+=b' '*((-len(raw))%4)
dst=src.with_name('coastal-sofa.glb');dst.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(raw)+len(data),len(raw),0x4e4f534a)+raw+struct.pack('<II',len(data),0x004e4942)+data)
