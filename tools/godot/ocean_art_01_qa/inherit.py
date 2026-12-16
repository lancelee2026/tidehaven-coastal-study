"""Read-only audit of pinned production, development archive and prior isolated runs."""
import json,hashlib,gzip,subprocess
from pathlib import Path
pub='../.hs09-github-snapshot'
def git(*args,cwd='.'):return subprocess.check_output(['git',*args],cwd=cwd)
def rev(spec,cwd='.'):return git('rev-parse',spec,cwd=cwd).decode().strip()
def sha(b):return hashlib.sha256(b).hexdigest()
dev='123010e4c8b9feb6a55659a1d5231e7d0eb74c7f'
prod='11f9ac060c4beb33ad23804d4b56cabf2d2fdda9'
base='8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf'
old='473df3822a494d2b8b3e25f64319b7d0c3b7fdf2'
first='2fe860220ee97c1820c37d8f71b960329be0a370'
parent='0296d6c20f1ddc6149a0e090f701776409ab3262'
for a,b in zip([old,base,prod,dev],[base,prod,dev,'HEAD']):git('merge-base','--is-ancestor',a,b)
assert rev(first+'^',pub)==parent
out={'localChain':[old,base,prod,dev],'publicChain':[parent,first],'trees':{},'production':{},'archive':{},'intermediate':[],'binding':{}}
for path in ['godot','tools/godot/ocean_art_01','handoff/evidence/ocean-art-01','godot/assets/reef/LICENSES.md','art','experiments','reference','web']:
    a=rev(dev+':'+path)
    if path=='art':
        assert not git('diff','--name-only',dev,'--','art',':(exclude)art/QUALITY_BACKLOG.md')
    else:
        assert rev('HEAD:'+path)==a and not git('diff','--name-only',dev,'--',path)
    out['trees'][path]=a
assert rev(prod+':godot')==rev(dev+':godot')
assert rev(base+':godot/assets/reef/LICENSES.md')==out['trees']['godot/assets/reef/LICENSES.md']
out['firstDiffFiles']=len(git('diff','--name-only',parent,first,cwd=pub).splitlines())
changes=git('diff','--numstat',base,prod)
assert changes==git('diff','--numstat',parent,first,'--','godot',cwd=pub)
for line in changes.decode().splitlines():
    add,drop,path=line.split('\t')
    assert rev(prod+':'+path)==rev(first+':'+path,pub) and rev(base+':'+path)==rev(parent+':'+path,pub)
    out['production'][path]=[int(add),int(drop),rev(base+':'+path),rev(prod+':'+path)]
    if path.endswith('gdshader'):
        def vertex(commit):return git('show',commit+':'+path).split(b'void vertex()',1)[1].split(b'void fragment()',1)[0]
        assert vertex(base)==vertex(prod)
        out['vertexSHA256']=sha(b'void vertex()'+vertex(prod))
p=Path('handoff/evidence/ocean-art-01')
i=json.loads((p/'index.json').read_bytes())
for run in i['formalRuns']:
    name=run['id']
    for key,info in run['rawArchives'].items():
        b=Path(info['path']).read_bytes()
        assert sha(b)==info['sha256'] and sha(gzip.decompress(b))==info['rawSha256']
        assert b==git('show',first+':'+info['path'],cwd=pub)
    def part(k):return json.loads(gzip.decompress((p/'raw'/(name+'.'+k+'.json.gz')).read_bytes()))
    d=part('run');s=part('supervisor');h=part('host');m=d['manifest']
    assert m['pid']==h['pid']==s['gamePid'] and s['gameBirth']
    out['archive'][name]={'checks':len(d['checks']),'gameExit':s['gameExit'],'loggerExit':s['loggerExit'],'stop':s['stop'],'production':m['productionSourceSha'],'actualWorld':m['worldIdentity']['appCurrentWorld'],'errors':d['manifestErrors']}
    if 'oceanAudit' in d:
        o=d['oceanAudit'];u=o['oceanUniforms']
        out['binding'][name]={'s2b':u['s2b_optics_weight'],'fft':u['s2b_fft_weight'],'oa01':u['oa01_optics_weight'],'la01':o['la01Bound'],'la02':o['la02Status'],'la03':o['seaArtA02La03'],'g34c':m['g34cEnabled'],'splash':o['seaArtA03']['rockSplashMode']}
for entry in i['intermediateAndFailedRuns']:
    root=Path(entry['dir'])
    files={f.name:sha(f.read_bytes()) for f in [root/x for x in ['host.json','run.json','supervisor.json','abort']] if f.is_file()}
    out['intermediate'].append(dict(id=root.name,status=entry['status'],present=root.is_dir(),files=files))
print(json.dumps(out,ensure_ascii=False,indent=2))
