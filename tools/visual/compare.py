"""Compare actual sRGB Chrome frames with hand-annotated same-material reference pixels."""
from pathlib import Path
import argparse,json
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
root=Path(__file__).resolve().parents[2];out=root/'review'
spec=json.loads((root/'tools/visual/regions.json').read_text())
def read(p):return np.asarray(Image.open(p).convert('RGB'))
def maskpoly(shape,polys,normalized=False):
    h,w=shape[:2];im=Image.new('L',(w,h));pen=ImageDraw.Draw(im)
    for points in polys:pen.polygon([(round(x*w if normalized else x),round(y*h if normalized else y)) for x,y in points],fill=255)
    return np.asarray(im)>0
def lab(rgb):
    c=rgb.astype(float)/255;c=np.where(c>.04045,((c+.055)/1.055)**2.4,c/12.92)
    xyz=c@np.array([[.4124564,.2126729,.0193339],[.3575761,.7151522,.1191920],[.1804375,.0721750,.9503041]])/np.array([.95047,1,1.08883])
    f=np.where(xyz>216/24389,np.cbrt(xyz),xyz*841/108+4/29)
    return np.stack((116*f[:,1]-16,500*(f[:,0]-f[:,1]),200*(f[:,1]-f[:,2])),1)
def stats(im,mask,quantile=None):
    y=im.astype('f')@np.array([.213,.715,.072])
    if quantile:
        threshold=np.percentile(y[mask],80 if quantile=='bright' else 20)
        mask=mask&((y>=threshold) if quantile=='bright' else (y<=threshold))
    pix=im[mask]
    if len(pix)<15:raise ValueError('Insufficient visible material pixels')
    l=lab(pix);med=np.median(l,0);lo,hi=np.percentile(l[:,0],[10,90]);c=np.hypot(l[:,1],l[:,2])
    adjacent=mask[:,1:]&mask[:,:-1];edge=np.abs(np.diff(y,axis=1))[adjacent]
    lag=16;valid=mask[:,lag:]&mask[:,:-lag];left=y[:,lag:][valid];right=y[:,:-lag][valid]
    corr=float(np.corrcoef(left,right)[0,1]) if len(left)>30 and min(left.std(),right.std())>.001 else None
    return dict(n=int(len(pix)),Lab=med.round(3).tolist(),L10=round(lo,2),L90=round(hi,2),span=round(hi-lo,2),C=round(float(np.median(c)),2),clip=round(float((pix.min(axis=1)>=250).mean()),5),channelClip=round(float((pix.max(axis=1)>=250).mean()),5),dark=round(float((pix.max(axis=1)<13).mean()),5),edge=round(float(edge.mean()),3) if len(edge) else None,lag16=round(corr,3) if corr is not None else None)
def compare(view,path):
    d=spec[view];ref=read(root/'reference'/(d['file']+'.png'));img=read(path);ids=read(out/(view+'-mask.png'))[:,:,0]
    assert ids.shape==img.shape[:2] and list(ref.shape[:2][::-1])==d['size']
    regions={}
    for name,r in d['patches'].items():
        reference=stats(ref,maskpoly(ref.shape,r['p']),r.get('quantile'))
        mask=np.isin(ids,r['id'])
        if 'roi' in r:mask=mask&maskpoly(img.shape,[r['roi']],True)
        # One-pixel erosion excludes antialiasing mixtures at silhouettes.
        inner=np.asarray(Image.fromarray(np.uint8(mask)*255).filter(ImageFilter.MinFilter(3)))>0
        actual=stats(img,inner if inner.sum()>30 else mask,r.get('quantile'))
        delta=np.array(actual['Lab'])-np.array(reference['Lab'])
        errors=dict(deltaL=round(delta[0],2),deltaC=round(actual['C']-reference['C'],2),DE76=round(float(np.linalg.norm(delta)),2),spanDelta=round(actual['span']-reference['span'],2))
        regions[name]=dict(reference=reference,current=actual,error=errors)
    structure={}
    if 'coverage' in d:
        for n,polys in d['coverage'].items():
            target=maskpoly(ref.shape,polys).mean();current=np.isin(ids,[1] if n=='sky' else [2,3]).mean();structure[n]=dict(reference=round(target,4),current=round(current,4),percentagePointDelta=round((current-target)*100,2))
        a,b,goal=d['horizon'];cols=ids[:,int(a*ids.shape[1]):int(b*ids.shape[1])];samples=[np.nonzero(np.isin(col,[2,3]))[0][0]/ids.shape[0] for col in cols.T if np.isin(col,[2,3]).any()]
        structure['horizon']={'reference':goal,'current':round(float(np.median(samples)),4)}
    errors=[v['error'] for v in regions.values()]
    score=np.mean([e['DE76']+.18*abs(e['deltaL'])+.12*abs(e['spanDelta']) for e in errors])
    return dict(score=round(float(score),3),regions=regions,structure=structure)
parser=argparse.ArgumentParser();parser.add_argument('--select',action='store_true');args=parser.parse_args()
dest=out/'metrics.json';report=json.loads(dest.read_text()) if dest.exists() else {}
if args.select:
    options=json.loads((root/'tools/visual/search.json').read_text());batch=[]
    for i,params in enumerate(options):
        result=compare('A1',out/'candidates'/f'{i}.png')
        for name,v in result['regions'].items():v['changeFromBaselineDE76']=round(v['error']['DE76']-(batch[0]['regions'][name]['error']['DE76'] if batch else v['error']['DE76']),2)
        batch.append(dict(candidate=i,params=params,**result))
    best=min(batch,key=lambda v:v['score']);(root/'web/look.json').write_text(json.dumps(best['params'],indent=2)+'\n')
    report.update(baseline=batch[0]['score'],retained=best['candidate'],candidates=batch)
    print('A1 baseline / retained',batch[0]['score'],best['score'],best['params'])
else:
    report['final']={v:compare(v,out/(v+'.png')) for v in spec}
    print({k:v['score'] for k,v in report['final'].items()})
report['method']='D65 CIELAB, representative pixel-component median, ΔE76. Area estimates from exterior outline polygons. Lower colour error is diagnostic only.'
dest.write_text(json.dumps(report,indent=2,ensure_ascii=False,allow_nan=False)+'\n')
