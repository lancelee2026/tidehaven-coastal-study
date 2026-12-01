"""Measure matched linear WebGL/Cycles fixtures and apply the shared display transform."""
import argparse
from hashlib import sha256
import json
import math
import os
from pathlib import Path

os.environ.setdefault('OPENCV_IO_ENABLE_OPENEXR', '1')

import cv2
import numpy as np
from PIL import Image
from measure_te02 import CAFE

CONFIG = Path(__file__).resolve().parents[2] / 'web/lab/calibration/scenes.json'
ALBEDO = .18

# Positions declared before the comparison. Exclude aperture, silhouettes and setup edges.
COMPLEX = {
    'cornell': {'back-left': [.43, .41], 'back-center': [.50, .43], 'back-right': [.58, .41], 'below-block': [.48, .74]},
    'shadows': {'ground-left': [.38, .62], 'ground-middle': [.50, .66], 'ground-right': [.61, .67]},
    'aperture': {'room-left': [.36, .62], 'room-right': [.64, .62], 'outside-floor': [.52, .79]},
    'transmission': {'clear-centre': [.24, .49], 'frost-centre': [.413, .49]},
}
COLOR = {
    'black': [0, 0, 0], 'linear-gray': [.18]*3, 'srgb-gray': [((128/255+.055)/1.055)**2.4]*3,
    'data-gray': [128/255]*3, 'white': [1]*3, 'hdr': [4, 2, .25],
}


def analytical(lights, rho):
    output = np.zeros(3)
    for light in lights:
        at = np.array(light['at'])
        r2 = np.dot(at, at)
        d = 1 if light['kind'] == 'sun' else r2
        shape = 1
        if light['kind'] == 'spot':
            axis = np.array(light.get('target', [0,0,0])) - at
            dot = np.dot(-at,axis)/(math.sqrt(r2)*np.linalg.norm(axis))
            outer = math.cos(light['angle'])
            inner = math.cos(light['angle']*(1-light.get('penumbra', .49)))
            t = np.clip((dot-outer)/(inner-outer),0,1)
            shape = t*t*(3-2*t)
        output += shape * np.array(light.get('color', [1]*3)) * light['strength'] * max(0, at[2]/math.sqrt(r2)) / d
    return output * rho / math.pi


def encode(rgb):
    x = np.maximum(rgb, 0)
    x = x / (1 + x)
    return np.rint(np.clip(np.where(x <= .0031308, 12.92*x, 1.055*x**(1/2.4)-.055)*255, 0, 255)).astype(np.uint8)


def points(data, samples):
    height, width = data.shape[:2]
    values = {}
    for name, (a, b) in samples.items():
        x = int(a*width)
        y = int(b*height)
        values[name] = data[y-2:y+3,x-2:x+3,:3].mean(axis=(0,1),dtype=np.float64)
    return values


def read_exr(path):
    image = cv2.imread(str(path), cv2.IMREAD_UNCHANGED)
    if image is None or image.dtype != np.float32:
        raise ValueError(f'EXR missing or undecodable: {path}')
    return image[:,:,[2,1,0]]


def comparable(browser, cycles, output, groups):
    cfg = json.loads(CONFIG.read_text())
    report = json.loads((browser/'browser.json').read_text())
    w, h = cfg['resolution']
    result = {'format': report['format'], 'device': report, 'relativeTolerance': cfg['relativeTolerance'],
              'absoluteTolerance': cfg['absoluteTolerance'], 'colorTolerance': cfg['colorTolerance'], 'views': {}}
    failures = []
    for group, definition in cfg['scenes'].items():
        if groups and group not in groups:
            continue
        for case, lights in definition['cases'].items():
            view = f'{group}-{case}'
            wb = browser/f'webgl-{view}.rgba32f'
            cy = cycles/f'cycles-{view}.exr'
            first = np.fromfile(wb, dtype='<f4').reshape(h,w,4)[:,:,:3]
            second = read_exr(cy)
            if second.shape != first.shape or not (np.isfinite(first).all() and np.isfinite(second).all()):
                raise ValueError(f'Nonfinite or mismatched readback for {view}')
            wbDisplay = np.asarray(Image.open(browser/f'webgl-{view}.png').convert('RGB'))
            difference = np.abs(wbDisplay.astype(int) - encode(first).astype(int))
            if difference.max() > 1:
                failures.append(f'{view}: WebGL shared display differs from independent Python conversion')
            Image.fromarray(encode(second)).save(output/f'cycles-{view}-shared.png')
            locations = report['views'][view].copy()
            locations.update(COMPLEX.get(group, {}))
            r1, r2 = points(first, locations), points(second, locations)
            expected = {}
            if group == 'analytic':
                expected['centre'] = analytical(lights, 1 if case == 'white-hdr' else ALBEDO)
            elif group == 'color':
                expected = COLOR
            row = {'webglSHA256': sha256(wb.read_bytes()).hexdigest(), 'cyclesSHA256': sha256(cy.read_bytes()).hexdigest(),
                   'sharedDisplayMaxCodeDifference': int(difference.max()), 'samples': {}}
            for key, position in locations.items():
                item = {'uv': position, 'webgl': r1[key].tolist(), 'cycles': r2[key].tolist()}
                if key in expected:
                    target = np.asarray(expected[key])
                    abs_tol = cfg['colorTolerance'] if group == 'color' else cfg['absoluteTolerance']
                    rel_tol = 0 if group == 'color' else cfg['relativeTolerance']
                    allowed = np.where(abs(target)<1e-5, abs_tol, np.maximum(abs_tol if group=='color' else 0, np.abs(target)*rel_tol))
                    item['expected'] = target.tolist()
                    item['maxAbsError'] = {k: float(np.max(np.abs(v-target))) for k,v in [('webgl',r1[key]),('cycles',r2[key])]}
                    for name, actual in [('webgl',r1[key]),('cycles',r2[key])]:
                        if (np.abs(actual-target) > allowed).any():
                            failures.append(view + '/' + key + '/' + name)
                row['samples'][key] = item
            result['views'][view] = row
    if 'analytic-sum' in result['views']:
        result['linearity'] = {}
        for name in ('webgl','cycles'):
            a,b,combined = [np.array(result['views']['analytic-'+v]['samples']['centre'][name]) for v in ('source-a','source-b','sum')]
            err = float(np.max(np.abs(combined-a-b) / np.maximum(np.abs(combined), cfg['absoluteTolerance'])))
            result['linearity'][name] = err
            if err > cfg['relativeTolerance']:
                failures.append('light superposition/' + name)
    if 'shadows-small' in result['views']:
        result['shadowRadiusChange'] = {}
        for name in ('webgl','cycles'):
            def load(case):
                if name == 'cycles':
                    return read_exr(cycles/f'cycles-shadows-{case}.exr')
                return np.fromfile(browser/f'webgl-shadows-{case}.rgba32f',dtype='<f4').reshape(h,w,4)[:,:,:3]
            changes = np.abs(load('large')-load('small'))
            result['shadowRadiusChange'][name] = {
                'perChannelMeanAbs':changes.mean(axis=(0,1),dtype=np.float64).tolist(),
                'pixelFractionAbove001':float((changes.max(axis=2)>.01).mean()),
            }
    if 'matrix-furnace' in result['views']:
        result['whiteFurnace'] = {}
        for name in ('webgl','cycles'):
            view = result['views']['matrix-furnace']['samples']
            mirror = view['mirror'][name]
            if np.max(np.abs(np.asarray(mirror)-.7))>.005:
                failures.append('white furnace mirror / '+name)
            result['whiteFurnace'][name] = {
                'mirror':mirror, 'maxAcrossSphereCentres':float(max(max(x[name]) for x in view.values()))
            }
    result['failures'] = failures
    return result


def compare_cafe(browser, cycles, output):
    result = {'resolution':[960,540],
              'limitations':['legacy photographed sky and TE02 light field','no rain or fog',
                 'runtime wet roughness and screen-space transmission differ from Cycles'],
              'views':{}}
    coef = np.array([.2126,.7152,.0722])
    for mode in ('day','overcast','night'):
        key = 'cafe-' + mode
        a = browser/f'webgl-{key}.rgba32f'
        b = cycles/f'cycles-{key}.exr'
        live = np.fromfile(a,dtype='<f4').reshape(540,960,4)[:,:,:3]
        reference = read_exr(b)
        if reference.shape != live.shape:
            raise ValueError('Camera resolution mismatch: ' + key)
        Image.fromarray(encode(reference)).save(output/f'cycles-{key}-shared.png')
        record = {'rawSHA256': {'webgl':sha256(a.read_bytes()).hexdigest(), 'cycles':sha256(b.read_bytes()).hexdigest()},
                  'regions':{}}
        for region, coords in CAFE.items():
            x1,y1,x2,y2 = [round(p*n) for p,n in zip(coords,(960,540,960,540))]
            values = {engine: data[y1:y2,x1:x2].mean(axis=(0,1),dtype=np.float64)
                      for engine,data in [('webgl',live),('cycles',reference)]}
            record['regions'][region] = {'xyxy':coords,
              **{engine:{'rgb':rgb.tolist(),'Y':float(rgb @ coef)} for engine,rgb in values.items()}}
        result['views'][key] = record
    (output/'cafe-linear.json').write_text(json.dumps(result,indent=2)+'\n')
    print('Cafe linear blocks:',len(result['views']))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('browser', type=Path)
    parser.add_argument('cycles', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--scenes', nargs='+')
    parser.add_argument('--cafe',action='store_true')
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    if args.cafe:
        compare_cafe(args.browser,args.cycles,args.output)
        return
    report = comparable(args.browser, args.cycles, args.output, args.scenes)
    (args.output/'linear.json').write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
    print('Measurements:', len(report['views']), 'Failures:', report['failures'])
    raise SystemExit(bool(report['failures']))


if __name__ == '__main__':
    main()
