"""Measure fixed encoded display-space JPEG patches across TE01, TE02 and Cycles."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageStat

# Normalized image coordinates in web/assets/te02/views.json. Keep off trim and edges.
LAB = {
    'lab-day': {
        'interior_shadow_wall': (.438, .496, .478, .56),
        'portal_outer_gravel': (.555, .55, .579, .68),
        'portal_inner_sun_floor': (.635, .783, .681, .807),
        'interior_shadow_floor': (.643, .902, .696, .937),
    },
    'lab-night': {
        'indirect_wall': (.105, .40, .179, .457),
        'direct_wall': (.779, .408, .81, .458),
    },
    'lab-window': {
        'side_wall': (.173, .43, .245, .49),
        'window_side_floor': (.346, .912, .388, .947),
    },
}
CAFE = {
    'counter_front': (.25, .627, .315, .685),
    'chair_back': (.557, .831, .568, .856),
    'indoor_floor': (.114, .813, .15, .843),
    'out_of_cone_wall': (.113, .288, .183, .34),
}
REGIONS = {
    **LAB,
    'lab-sealed': LAB['lab-window'],
    'lab-direct': LAB['lab-night'],
    'lab-indirect': LAB['lab-night'],
    'lab-fixtures-off': LAB['lab-night'],
    **{f'cafe-{weather}': CAFE for weather in ('day', 'overcast', 'night', 'rotated')},
}


def measure(path, box):
    with Image.open(path) as image:
        x1, y1, x2, y2 = box
        patch = (round(x1*image.width), round(y1*image.height),
                 round(x2*image.width), round(y2*image.height))
        rgb = ImageStat.Stat(image.convert('RGB').crop(patch)).mean
    luma = sum(c * w for c, w in zip(rgb, (.2126, .7152, .0722)))
    return {'rgb': [round(v, 2) for v in rgb], 'luma': round(luma, 2)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('runtime', type=Path, help='Browser output with TE01 and TE02 JPEGs')
    parser.add_argument('reference', type=Path, help='Corrected Cycles references')
    args = parser.parse_args()
    results = {}
    for view, patches in REGIONS.items():
        files = {'te01': args.runtime/f'te01-{view}.jpg',
                 'te02': args.runtime/f'webgl-{view}.jpg',
                 'cycles': args.reference/f'cycles-{view}.jpg'}
        results[view] = {}
        for patch, box in patches.items():
            results[view][patch] = {
                'xyxy': box,
                **{mode: measure(path, box) for mode, path in files.items() if path.is_file()},
            }
    print(json.dumps({'units': 'JPEG encoded RGB and BT.709 luma, range 0–255',
                      'views': results}, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
