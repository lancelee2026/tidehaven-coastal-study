"""Retrieve pinned source dependencies directly from Poly Haven; verify every content hash."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import hashlib,json,subprocess
root=Path(__file__).resolve().parents[2];folder=root/'art/source'
def curl(url):return subprocess.check_output(['curl','-fsSL','--retry','2','--max-time','120',url])
def pull(job):
    path,record=job
    if path.is_file() and hashlib.md5(path.read_bytes()).hexdigest()==record['md5']:return
    data=curl(record['url']);assert hashlib.md5(data).hexdigest()==record['md5'],path
    path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(data)
for key in ['island_tree_02','island_tree_01']:
    meta=folder/(key+'.json');folder.mkdir(parents=True,exist_ok=True)
    if not meta.exists():meta.write_bytes(curl('https://api.polyhaven.com/files/'+key))
    src=json.loads(meta.read_text())['gltf']['1k']['gltf']
    jobs=[(folder/key/(key+'.gltf'),src)]+[(folder/key/p,v) for p,v in src['include'].items()]
    with ThreadPoolExecutor(max_workers=5) as pool:list(pool.map(pull,jobs))
