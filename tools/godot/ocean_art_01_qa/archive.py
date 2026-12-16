"""Archive selected supervised triplets only, never slots or unrestricted images."""
from pathlib import Path
import hashlib,json,sys,gzip
from score import load,score
from itertools import groupby

def sha(b):return hashlib.sha256(b).hexdigest()
def put(file,data):
    with file.open('x') as f:json.dump(data,f,ensure_ascii=False,indent=2)
def archive(out,dirs):
    raw=out/'raw';raw.mkdir(exist_ok=True,parents=True)
    totals={};index={}
    for p in dirs:
        assert p.resolve().parent==Path('/tmp').resolve()
        d=load(p,'run'); m=d['manifest']; name=p.name.split('.')[0].removeprefix('oa01-l2-')
        assert name not in index and m['productionSourceSha']=='11f9ac060c4beb33ad23804d4b56cabf2d2fdda9'
        assert m['sessionPath']==str(p/'slot.json') and m['actualCamera'] and m['currentWorld']=='town'
        index[name]={'dir':str(p),'qaCommit':m['sourceSha'],'originalSHA256':{},'checks':d['checks']}
        for part in ('host','supervisor','run'):
            b=(p/(part+'.json')).read_bytes()
            index[name]['originalSHA256'][part]=sha(b)
            if part=='run' and 'isolated' in d:
                # Preserve checks and measured movements. Exclude save hashes, item/journal details and boat records.
                r=d['isolated']
                d['isolated']={k:r[k] for k in ['checks','surfaceMoveM','moveBetweenF5','moveBeforeF9']}
                d.pop('boatBeforeAfter',None)
                b=json.dumps(d,separators=(',',':')).encode()
                index[name]['minimized']='isolated and boatBeforeAfter omitted except checks and movement metrics'
            assert not any(s in b for s in (b'/Users/',b'BEGIN PRIVATE',b'ghp_',b'github_pat_',b'Bearer '))
            with (raw/(name+'.'+part+'.json.gz')).open('xb') as f:f.write(gzip.compress(b,mtime=0))
        totals[name]=score(raw/name)
        for i,w in enumerate(d['windows']):
            a=totals[name]['windows'][i]
            a['distanceM']=d.get('motion',{}).get('distanceM')
            a['entryTicksMs']=d['entryTicksMs']
            a['catSequence']=[k for k,g in groupby(d['route'],lambda x:x['cat'])]
            a['scene']={side:{k:w[side][k] for k in ['eye','direction','weather','hearth','fixtures','visibleLightsCount','activeShadowLightsCount','chunkActive','chunkLoads','chunkReleases','catState','waterMode','cameraUsesOverrideEnvironment']} for side in ['before','after']}
            a['tileRanges']={key:[min(r[key] for r in d['route']),max(r[key] for r in d['route'])] for key in ['active','visible','loaded','released','aboveFar','outcropShadows']}
            a['lateFrames']=[r for r in d['route'] if r['frameEnd'] in a['overIndices0']['50']]
    pairs={}
    for k in ['v09','surface','reef']:
        on,off=[totals[k+'-'+v]['windows'][0] for v in ['on','off']]
        pairs[k]={'ONminusOFF':{x:round(on[x]-off[x],5) for x in ['fps','meanMs','maxMs','powerMeanW','rssPeakMiB','gpuBusy','pairRateProxy']},
            'deltaNRms':{q:round(on['quantiles']['nr'][q]-off['quantiles']['nr'][q],4) for q in ['50','95','99']},
            'powerCategoryMatched':on['power']==off['power'] and len(on['power'])==1,
            'entryCatEqual':on['scene']['before']['catState']==off['scene']['before']['catState'],
            'bothNumericPass':all(v['absoluteNumbers']=='PASS_SCOPED' for v in [on,off])}
    put(out/'performance.json',{'pairs':pairs,'runs':totals})
    put(out/'provenance.json',index)
if __name__=='__main__':archive(Path(sys.argv[1]),list(map(Path,sys.argv[2:])))
