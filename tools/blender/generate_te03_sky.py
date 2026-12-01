"""Generate reproducible relative radiance sky/ground maps, without a solar disk."""
import argparse
from hashlib import sha256
import json
import math
import os
from pathlib import Path

os.environ.setdefault('OPENCV_IO_ENABLE_OPENEXR', '1')
import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[2] / 'web/lab/calibration'


def build(root, config_path=None):
    config_file = Path(config_path) if config_path else (root / 'sky.json')
    config = json.loads(config_file.read_text())
    root = Path(root)
    root.mkdir(parents=True, exist_ok=True)
    width,height = config['resolution']
    sun = np.array(config['sunDirection'], dtype=float)
    sun /= np.linalg.norm(sun)
    phi = (np.arange(width) + .5) * (2*math.pi/width) - math.pi
    lat = math.pi/2 - (np.arange(height) + .5) * (math.pi/height)
    mu = np.sin(lat)[:,None]
    area = np.cos(lat)[:,None] * (2*math.pi/width) * (math.pi/height)
    horizontal = area * np.maximum(mu, 0)
    sky = mu > 0
    alignment = (np.cos(lat)[:,None]*np.cos(phi)[None,:]*sun[0] + mu*sun[1]
                 + np.cos(lat)[:,None]*np.sin(phi)[None,:]*sun[2])
    report = {'model':config,'modes':{}}
    for weather,source in config['modes'].items():
        if source['model'] == 'clear-relative':
            shape = .55 + .45*np.sqrt(np.maximum(mu,0)) + .50*np.maximum(alignment,0)**8
        elif source['model'] == 'cie-traditional-overcast':
            shape = np.broadcast_to((1 + 2*np.maximum(mu,0))/3, (height,width))
        elif source['model'] == 'uniform-moonless':
            shape = np.ones((height,width))
        else:
            raise ValueError('Unknown distribution: ' + source['model'])
        e_sky, e_sun = np.array(source['skyHorizontal']), np.array(source['sunNormal'])*sun[1]
        upper = shape[:,:,None] * (e_sky/(shape*horizontal).sum())
        ground = np.array(config['groundReflectance']) * (e_sky+e_sun)/math.pi
        rgb = np.where(sky[:,:,None], upper, ground)
        rgba = np.concatenate([rgb,np.ones((height,width,1))],axis=2).astype('<f2')
        stem = root/f'physical-{weather}'
        stem.with_suffix('.rgba16f').write_bytes(rgba.tobytes())
        if not cv2.imwrite(str(stem.with_suffix('.exr')), rgba[:,:,[2,1,0]].astype(np.float32)):
            raise RuntimeError('Could not write EXR')
        actual = (rgba[:,:,:3]*horizontal[:,:,None]).sum(axis=(0,1))
        if np.max(np.abs(actual/e_sky-1)) > .001:
            raise RuntimeError('Sky integral exceeds half-float tolerance')
        report['modes'][weather] = {
            'skyHorizontalFromMap':actual.tolist(), 'sunHorizontal':e_sun.tolist(), 'reflectedGround':ground.tolist(),
            'min':rgba[:,:,:3].min(axis=(0,1)).tolist(), 'max':rgba[:,:,:3].max(axis=(0,1)).tolist(),
            'sha256':{ext:sha256(stem.with_suffix(ext).read_bytes()).hexdigest() for ext in ('.rgba16f','.exr')},
        }
    (root/'sky-index.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config', type=Path, default=None)
    parser.add_argument('--out', type=Path, default=ROOT)
    args = parser.parse_args()
    build(args.out, args.config)
