"""Fetch and verify the pinned source files for the three candidate assets."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import hashlib,json,subprocess
root=Path(__file__).resolve().parents[2]/'art/library/sources'
user_agent='TidehavenCoastalStudy/1.0'
referer='https://github.com/lancelee2026/tidehaven-coastal-study'
def fetch(url):
    return subprocess.check_output(['curl','-fsSL','--retry','2','--max-time','90','-A',user_agent,'-e',referer,url])
def save_pinned(path,entry):
    if path.exists() and hashlib.md5(path.read_bytes()).hexdigest()==entry['md5']:return
    data=fetch(entry['url'])
    if hashlib.md5(data).hexdigest()!=entry['md5']:raise ValueError(f'Source digest mismatch: {path.name}')
    path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(data)
def poly(asset):
    folder=root/asset.replace('_','-');folder.mkdir(parents=True,exist_ok=True)
    manifest=folder/'provider.json'
    if not manifest.exists():
        meta=json.loads(fetch('https://api.polyhaven.com/files/'+asset))
        info=json.loads(fetch('https://api.polyhaven.com/info/'+asset))
        manifest.write_text(json.dumps(dict(author=info['authors'],name=info['name'],model=meta['gltf']['2k']['gltf']),indent=2)+'\n')
    ref=json.loads(manifest.read_text())['model']
    for filename,entry in [(asset+'.gltf',ref),*ref['include'].items()]:
        save_pinned(folder/filename,entry)
with ThreadPoolExecutor(max_workers=3) as work:
    list(work.map(poly,['painted_wooden_chair_01','coast_rocks_05','namaqualand_boulder_04']))
folder=root/'grab3d-door-handle';folder.mkdir(parents=True,exist_ok=True)
record=json.loads((folder/'provider.json').read_text())
glb=folder/'door-handle.glb'
if not glb.exists():glb.write_bytes(fetch(record['download']))
assert hashlib.sha256(glb.read_bytes()).hexdigest()==record['sha256'],'Door source digest mismatch'
