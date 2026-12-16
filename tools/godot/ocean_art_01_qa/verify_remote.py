"""In the filtered checkout only. Anonymous SHA-256 verification against pinned Git blobs."""
import concurrent.futures,hashlib,json,subprocess,sys,time,urllib.parse
from pathlib import Path

def git(*cmd):return subprocess.check_output(['git',*cmd])
def get_sha(ref):return git('rev-parse','--verify',ref+'^{commit}').decode().strip()
repo='lancelee2026/tidehaven-coastal-study'
assert git('remote','get-url','origin').decode().strip()=='https://github.com/'+repo+'.git'
first='2fe860220ee97c1820c37d8f71b960329be0a370'
head=get_sha(sys.argv[1])
assert head==first or get_sha(head+'^')==first
def verify(row):
    ref,path=row
    url='https://raw.githubusercontent.com/'+repo+'/'+ref+'/'+urllib.parse.quote(path)
    b=git('show',ref+':'+path)
    digest=hashlib.sha256(b).hexdigest()
    for pause in (0,2,6):
        time.sleep(pause)
        p=subprocess.run(['curl','-q','--silent','--show-error','--max-time','40','-w','%{http_code}',url],stdout=subprocess.PIPE)
        raw,status=p.stdout[:-3],p.stdout[-3:].decode(errors='replace')
        actual=hashlib.sha256(raw).hexdigest()
        ok=p.returncode==0 and status=='200' and raw==b
        if ok:break
    return dict(commit=ref,path=path,status=status,bytes=len(raw),expectedBytes=len(b),gitSHA256=digest,httpSHA256=actual,match=ok)
files=git('diff','--name-only','-z',head+'^',head).decode().strip('\0').split('\0')
paths=[(head,f) for f in files]
if head!=first:
    for f in ['AGENTS.md','godot/scripts/main.gd','godot/scripts/world_loader.gd','godot/shaders/coastal_ocean.gdshader',
              'godot/scripts/ocean_wave_contract.gd','godot/scripts/ocean_s2b.gd','godot/assets/reef/LICENSES.md',
              'handoff/screenshots/te-ocean-energy-01/04_ref_bluetime_72c124f_web.jpg','handoff/evidence/ocean-art-01/index.json',
              'handoff/evidence/ocean-art-01/raw/native_surface_on.run.json.gz','handoff/TE-OCEAN-ENERGY-01_RESUME.md']:
        paths.append((head,f))
with concurrent.futures.ThreadPoolExecutor(5) as ex:results=list(ex.map(verify,paths))
bad=[r['path'] for r in results if not r['match']]
with Path(sys.argv[2]).open('x') as fp:json.dump(dict(head=head,parent=get_sha(head+'^'),changed=len(files),verified=len(results)-len(bad),errors=bad,results=results),fp,indent=2)
print(head,'delta',len(files),'requests',len(results),'failed',bad)
sys.exit(bool(bad))
