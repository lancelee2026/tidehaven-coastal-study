"""Prepare matched, compact sRGB panoramas from two Poly Haven CC0 skies."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / 'web/assets/coast-a7'
OVERCAST = 'https://dl.polyhaven.org/file/ph-assets/HDRIs/extra/Tonemapped%20JPG/kloofendal_overcast_puresky.jpg'
OVERCAST_SHA256 = '8c43b53c187c8b2fa7c492fb2c40743f1d460fb47935456ea701c740a35d4ce7'
SIZE = (2048, 1024)


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def panorama(source, profile, direction, storm):
    w, h = SIZE
    image = np.asarray(Image.open(source).convert('RGB').resize(SIZE, Image.Resampling.LANCZOS)) / 255
    source_elevation = np.pi * (.5 - (np.arange(h)+.5)/h)
    azimuth = (np.arange(w)+.5)/w

    if storm:
        # Rotate the brighter overcast bank toward the offshore wind.
        azimuth += .57 - (.5 + np.arctan2(profile['wind'][1], profile['wind'][0])/(2*np.pi))
        elevation = np.maximum(0, source_elevation * .83 + .03)
    else:
        # The captured sun sits around 48° up, azimuth U=.596. Register it
        # to the existing light used by the room bakes without tilting the horizon.
        x, y, z = direction
        u = .5 + np.arctan2(z, x)/(2*np.pi)
        v = np.arctan2(y, np.hypot(x, z))
        azimuth += .596-u
        elevation = np.interp(source_elevation, [0, v, np.pi/2], [0, np.deg2rad(48), np.pi/2])

    xs = (azimuth * w - .5) % w
    ys = np.clip((.5-elevation/np.pi)*h-.5, 0, h-1)
    i, j = xs.astype(int), ys.astype(int)
    horizontal = image[:,i,:]*(1-(xs-i))[None,:,None] + image[:,(i+1)%w,:]*(xs-i)[None,:,None]
    photo = horizontal[j,:,:]*(1-(ys-j))[:,None,None] + horizontal[np.minimum(j+1,h-1),:,:]*(ys-j)[:,None,None]
    linear = np.where(photo<=.04045, photo/12.92, ((photo+.055)/1.055)**2.4)
    y = linear @ np.array([.2126,.7152,.0722])
    horizon = np.asarray(profile['horizon'])
    if storm:
        cloud = .015 + .090 * smooth(.09,.59,y)
        sky = cloud[:,:,None] * np.array([.83,1.,1.24])
    else:
        sky = (.86*linear + .11*y[:,:,None])*np.array([1.02,1.045,1.09]) + [.012,.018,.022]
    # Retain real variation in the clouds while giving the lowest few
    # degrees the same airlight as the sea and terrain.
    upper = smooth(.006, .152 if storm else .112, source_elevation)[:,None,None]
    lower = 1.-.77*smooth(-.015,.85,-source_elevation)[:,None,None]
    color = sky*upper + horizon*lower*(1-upper)
    encoded = np.where(color<=.0031308,color*12.92,1.055*np.maximum(0,color)**(1/2.4)-.055)
    Image.fromarray(np.round(np.clip(encoded,0,1)*255).astype(np.uint8)).save(
        OUTPUT/profile['sky'], quality=92, subsampling=0, optimize=True
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('overcast', type=Path, help='Local source path, downloaded here if absent')
    args = parser.parse_args()
    if not args.overcast.is_file():
        subprocess.run(['curl','-fsSL',OVERCAST,'-o',str(args.overcast)], check=True)
    if hashlib.sha256(args.overcast.read_bytes()).hexdigest()!=OVERCAST_SHA256:
        raise SystemExit('Kloofendal overcast source digest differs')
    profiles = json.loads((OUTPUT/'weather.json').read_text())
    panorama(ROOT/'art/source/kloofendal.jpg',profiles['day'],profiles['sunDirection'],False)
    panorama(args.overcast,profiles['storm'],profiles['sunDirection'],True)


if __name__=='__main__':
    main()
