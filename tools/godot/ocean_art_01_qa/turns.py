"""Diagnostic strata. No dropped frames or rescore of a trimmed window."""
from score import load, quant, avg
import sys,json,itertools
from pathlib import Path

def profile(p):
    d=load(p,'run')
    w=d['windows'][0];frames=w['rawFrameMs'];turns=d['turns'];route=d['route']
    buckets={i:[] for i in range(1,5)}
    def leg(ms):
        return next((k for k in reversed(turns) if k['atMs']-d['windowTicksMs']<=ms),turns[0])
    def group(ms):return (leg(ms)['legIndex']-1)%4+1
    events=[]
    for i,t in enumerate(itertools.accumulate(frames)):
        buckets[group(t)].append(frames[i])
        if frames[i]<=50:continue
        r=next(a for a in route if a['frameEnd']==i)
        rows=[a for a in route if abs(a['ms']-r['ms'])<=500]
        events.append(dict(frame0=i,ms=frames[i],turn=leg(t),sinceTurnMs=round(r['ms']+d['windowTicksMs']-leg(t)['atMs'],2),
           row=r,cpuRenderAtSample=d['timerCpuMs'][i+1],halfSecondEitherSide=rows))
    stats={}
    for key,times in buckets.items():
        rows=[v for v in route if group(v['ms'])==key]
        stats[key]=dict(n=len(times),p95=quant(times)['nr']['95'],overBudget=sum(x>23.012 for x in times),
            over100=sum(x>100 for x in times),routeSamples=len(rows),
            medianDraw=quant([v['counters']['drawCalls'] for v in rows])['nr']['50'],
            medianPrimitives=quant([v['counters']['triangles'] for v in rows])['nr']['50'])
    assert sum(v['n'] for v in stats.values())==len(frames)
    return dict(n=len(frames),aboveBudget=sum(x>23.012 for x in frames),allowedForNR=len(frames)//20,legs=stats,events=events,
       counterCaveat='200 ms and slow frames. Renderer counters are asynchronous, not exact pass attribution.')
if __name__=='__main__':print(json.dumps({Path(p).name:profile(p) for p in sys.argv[1:]},indent=2))
