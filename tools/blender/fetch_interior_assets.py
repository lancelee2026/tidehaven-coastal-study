"""Download the pinned CC0 sources used by interior collection A."""
import hashlib,json,subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

root=Path(__file__).resolve().parents[2]/'art/library/sources'
poly_models=('wooden_bookshelf_worn','wooden_table_02')
tevy_models=('coffee-table','braided-oval-rug','flatweave-kilim-rug','sheer-linen-curtains-open','short-hanging-vine','table-lamp','dried-flowers-in-jug')
def fetch(url):
    return subprocess.check_output(['curl','-fsSL','--retry','2','--max-time','90',
        '-A','TidehavenCoastalStudy/1.0','-e','https://github.com/lancelee2026/tidehaven-coastal-study',url])
def save(path,url,checksum=None,algorithm='sha256'):
    data=path.read_bytes() if path.is_file() else fetch(url)
    actual=hashlib.new(algorithm,data).hexdigest()
    if checksum is not None and actual!=checksum:raise ValueError(f'Source digest mismatch: {path}')
    if not path.exists():
        path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(data)
    return actual
def poly(id):
    slug=id.replace('_','-');folder=root/slug;folder.mkdir(exist_ok=True,parents=True);path=folder/'provider.json'
    if not path.exists():
        info=json.loads(fetch('https://api.polyhaven.com/info/'+id))
        record=json.loads(fetch('https://api.polyhaven.com/files/'+id))['gltf']['2k']['gltf']
        path.write_text(json.dumps(dict(author=info['authors'],name=info['name'],model=record),indent=2)+'\n')
    entry=json.loads(path.read_text())['model']
    for name,file in [(id+'.gltf',entry),*entry['include'].items()]:
        save(folder/name,file['url'],file['md5'],'md5')
def tevy(id):
    folder=root/id;folder.mkdir(exist_ok=True,parents=True);path=folder/'provider.json'
    src='https://tevy.dev/models/'+id
    url=src+'/v1/lod0.glb'
    if path.exists():
        record=json.loads(path.read_text());save(folder/'source.glb',record['download'],record['sha256'])
    else:
        page=fetch(src).decode()
        if 'cc0' not in page.lower() or url not in page:raise ValueError(f'Unverified v1/CC0 for {id}')
        digest=save(folder/'source.glb',url)
        path.write_text(json.dumps(dict(author='tevy',license='CC0 1.0',source=src,download=url,sha256=digest),indent=2)+'\n')
if __name__=='__main__':
    with ThreadPoolExecutor(max_workers=4) as pool:
        for task in [*(pool.submit(poly,id) for id in poly_models),*(pool.submit(tevy,id) for id in tevy_models)]:task.result()
