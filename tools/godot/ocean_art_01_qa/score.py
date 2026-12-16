"""Offline only. Read either a supervised directory or its gzip triplet. JSON to stdout."""
from pathlib import Path
import gzip,json,sys,math,statistics,itertools

def load(base,part):
    p=Path(base)
    if p.is_dir():return json.loads((p/(part+'.json')).read_bytes())
    return json.loads(gzip.decompress(Path(str(p)+'.'+part+'.json.gz').read_bytes()))

def quant(a):
    b=sorted(a)
    return {k:{str(q):b[idx(len(b)*q)] for q in (50,95,99)} for k,idx in
            [('floor',lambda x:x//100),('nr',lambda x:(x-1)//100)]}
def avg(seq):
    a=[x for x in seq if x is not None]
    return round(statistics.mean(a),4) if a else None

def score(base):
    d,h,s=[load(base,p) for p in ['run','host','supervisor']]
    assert d['manifest']['pid']==h['pid']==s['gamePid'] and s['gameBirth']
    host=h['samples']
    out={'supervisor':s,'runtimeErrors':d['manifestErrors'],'checks':len(d['checks']),
         'failed':[k for k,v in d['checks'].items() if v is not True],
         'observedProcessUnix':[host[0]['unixSec'],host[-1]['unixSec']],
         'processNominalStart':host[0]['thermalState']=='nominal','windows':[]}
    for w in d['windows']:
        x=w['rawFrameMs'];n=len(x);sec=round(math.fsum(x)/1000,6)
        assert n and min(x)>0 and abs(sec-w['secs'])<.00001
        q=quant(x);a=w['startUnix'];b=w['endUnix']
        u=[z for z in host if a<=z['unixSec']<=b]
        pre=[z for z in host if z['unixSec']<=a][-1]; seq=[pre]+[z for z in u if z!=pre]
        post=next((z for z in host if z['unixSec']>=b),None)
        residency={}
        for z,next_t in zip(seq,[r['unixSec'] for r in seq[1:]]+[b]):
            key=z['thermalState']
            residency[key]=round(residency.get(key,0)+next_t-max(a,z['unixSec']),4)
        timeline=[[round(z['unixSec']-a,3),z['thermalState'],z['systemLoadApiW']] for z in u]
        target=15 if 'v09' in w['label'] else (45 if 'surface' in w['label'] else 30)
        t=list(itertools.accumulate(x))
        turns=d.get('turns',d.get('oa01TurnTrace',[])) if target==45 else []
        start=d.get('windowTicksMs',d.get('surfaceMotion',{}).get('initialAtMs'))
        legs={};tails={}
        for i,dt in enumerate(x):
            r={}
            if turns:
                leg=[k for k in turns if k['atMs']-start<=t[i]]
                if leg:
                    k=leg[-1];r={'leg':k['legIndex'],'offsetMs':round(t[i]+start-k['atMs'],2)}
                    legs.setdefault(str(1+(k['legIndex']-1)%4),[]).append(dt)
            if dt>33.333: tails[i]={'endSec':round(t[i]/1000,4),'ms':dt,**r}
        gap=max(y['unixSec']-z['unixSec'] for y,z in zip(seq[1:]+([post] if post else []),seq))
        passed=n/sec>=45 and max(v['95'] for v in q.values())<=23.012
        def series(key): return [z.get(key) for z in u]
        over={str(th):[i for i,dt in enumerate(x) if dt>th] for th in (33.333,50,100)}
        fft=w['after']['ocean']['dispatchCount']-w['before']['ocean']['dispatchCount']
        out['windows'].append(dict(label=w['label'],unix=[a,b],warmFromFirstSample=round(a-host[0]['unixSec'],3),
           n=n,seconds=sec,wallSeconds=round(b-a,5),fps=round(n/sec,5),meanMs=round(sec*1000/n,5),quantiles=q,maxMs=max(x),
           overIndices0=over,tail=tails,absoluteNumbers='PASS_SCOPED' if passed and sec>=target else 'FAIL',screenOnly=target==15,
           entry=[round(pre['unixSec']-a,3),pre['thermalState'],pre['powerMode']],sampleOffsetsStateLoadW=timeline,
           firstFairSec=next((v[0] for v in timeline if v[1]=='fair'),None),holdLastStateSeconds=residency,
           postSec=round(post['unixSec']-b,3) if post else None,maxGap=round(gap,3),power=sorted(set(series('powerMode'))),
           powerMeanW=avg(series('systemLoadApiW')),gpuBusy=avg([z['deviceGpuBusy'].get('devicePct') for z in u]),
           rssPeakMiB=max(series('godotRssMiB')),cpuMeanPct=avg(series('godotCpuPct')),cpuRender=w['cpuRenderMs'],gpuRender=w['gpuRenderMs'],
           fftDispatchDelta=fft,pairRateProxy=round(fft/2/(b-a),3),final=w['finalCounters'],
           legStats={k:{'frames':len(v),'p95':quant(v)['nr']['95'],'over100':sum(z>100 for z in v)} for k,v in legs.items()},
           alerts=[z['tSec'] for z in host if z['pmsetThermWarn']!=False or z['thermalState'] not in ['nominal','fair']]))
    return out

if __name__=='__main__':print(json.dumps({Path(f).name:score(f) for f in sys.argv[1:]},indent=2))
