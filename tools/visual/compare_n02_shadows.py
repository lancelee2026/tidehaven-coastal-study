"""Quantify N02 size-aware shadow penumbra widths, 1D linear profiles, and tier differences."""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path

os.environ.setdefault('OPENCV_IO_ENABLE_OPENEXR', '1')
import cv2
import numpy as np
from PIL import Image

from compare_te03 import encode, read_exr

# Fixed horizontal scanlines crossing the outer shadow edge of each occluder on the floor.
# Coordinates are (y_px, x_start_px, x_end_px) in 600x360 image space.
SCANLINES = {
    'raised_edge': (175, 290, 385),  # crosses right shadow edge of raised box (point/spot)
    'high_edge':   (202, 430, 520),  # crosses right shadow edge of high box (point/spot)
    'touch_edge':  (145, 220, 275),  # crosses right shadow edge near touch box contact
}
SUN_SCANLINES = {
    'raised_edge': (178, 315, 375),  # crosses right shadow edge of raised box under parallel sun
    'high_edge':   (198, 405, 465),  # crosses right shadow edge of high box under parallel sun
    'touch_edge':  (152, 248, 292),  # crosses right shadow edge near touch box contact under sun
}
LIT_ROIS = {
    'ground-left': (0.38, 0.62),
    'ground-middle': (0.50, 0.66),
    'ground-right': (0.61, 0.67),
}


def load_webgl(path, w=600, h=360):
    return np.fromfile(path, dtype='<f4').reshape(h, w, 4)[:, :, :3]


def penumbra_width_10_90(line):
    """Measure 10% -> 90% luminance transition width in pixels along a 1D scanline (umbra -> lit)."""
    lo = float(np.percentile(line[:10], 20))
    hi = float(np.percentile(line[-15:], 80))
    span = hi - lo
    if span < 1e-4:
        return {'lo': lo, 'hi': hi, 'widthPx': 0.0, 'x10': None, 'x90': None}
    norm = (line - lo) / span
    # Find last index <= 0.10 before crossing and first index >= 0.90 after crossing
    idx50 = int(np.argmax(norm >= 0.5))
    # Search backward from idx50 for 0.10, forward for 0.90
    x10 = float(idx50)
    for i in range(idx50, 0, -1):
        if norm[i - 1] <= 0.10 <= norm[i]:
            t = (0.10 - norm[i - 1]) / max(norm[i] - norm[i - 1], 1e-9)
            x10 = (i - 1) + t
            break
        elif norm[i] <= 0.10:
            x10 = float(i)
            break
    x90 = float(idx50)
    for i in range(idx50, len(norm)):
        if i > 0 and norm[i - 1] <= 0.90 <= norm[i]:
            t = (0.90 - norm[i - 1]) / max(norm[i] - norm[i - 1], 1e-9)
            x90 = (i - 1) + t
            break
        elif norm[i] >= 0.90:
            x90 = float(i)
            break
    return {
        'lo': round(float(lo), 6),
        'hi': round(float(hi), 6),
        'x10': round(float(x10), 2),
        'x90': round(float(x90), 2),
        'widthPx': round(float(max(0.0, x90 - x10)), 2),
        'profile': [round(float(v), 5) for v in line[::2]],
    }


def sample_lit(img):
    h, w = img.shape[:2]
    out = {}
    for name, (u, v) in LIT_ROIS.items():
        x, y = int(u * w), int(v * h)
        out[name] = round(float(img[y - 2:y + 3, x - 2:x + 3, 1].mean()), 6)
    return out


def pair_diff(a, b):
    d = np.abs(a - b)
    return {
        'meanAbsG': round(float(d[:, :, 1].mean()), 6),
        'pixelFractionAbove001': round(float((d.max(axis=2) > 0.01).mean()), 6),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path)
    parser.add_argument('--json', type=Path, required=True)
    args = parser.parse_args()
    folder = args.folder

    cases = [
        'point-r0025', 'point-r012', 'point-r032', 'point-r045',
        'spot-r002', 'spot-r024',
        'sun-r0009', 'sun-r010',
    ]
    report = {'cases': {}, 'pairs': {}, 'tiers': {}}
    wb_imgs, cy_imgs = {}, {}
    for c in cases:
        wb_path = folder / f'webgl-{c}.rgba32f'
        cy_path = folder / f'cycles-{c}.exr'
        wb = load_webgl(wb_path)
        cy = read_exr(cy_path)
        wb_imgs[c], cy_imgs[c] = wb, cy
        Image.fromarray(encode(cy)).save(folder / f'cycles-{c}-shared.png')

        scans = {}
        active_lines = SUN_SCANLINES if c.startswith('sun-') else SCANLINES
        for sname, (y, x0, x1) in active_lines.items():
            # Average 3 rows (y-1..y+1) to reduce single-row MC/IGN noise while preserving edge slope
            w_line = wb[y - 1:y + 2, x0:x1, 1].mean(axis=0)
            c_line = cy[y - 1:y + 2, x0:x1, 1].mean(axis=0)
            scans[sname] = {
                'webgl': penumbra_width_10_90(w_line),
                'cycles': penumbra_width_10_90(c_line),
            }
        report['cases'][c] = {
            'webglSHA256': sha256(wb_path.read_bytes()).hexdigest(),
            'cyclesSHA256': sha256(cy_path.read_bytes()).hexdigest(),
            'litGround': {'webgl': sample_lit(wb), 'cycles': sample_lit(cy)},
            'scanlines': scans,
        }

    for label, a, b in [
        ('point_0025_to_012', 'point-r0025', 'point-r012'),
        ('point_0025_to_032', 'point-r0025', 'point-r032'),
        ('point_0025_to_045', 'point-r0025', 'point-r045'),
        ('spot_002_to_024', 'spot-r002', 'spot-r024'),
        ('sun_0009_to_010', 'sun-r0009', 'sun-r010'),
    ]:
        report['pairs'][label] = {
            'webgl': pair_diff(wb_imgs[a], wb_imgs[b]),
            'cycles': pair_diff(cy_imgs[a], cy_imgs[b]),
        }

    # Tier comparison on point-r032 (default capture uses medium)
    ref_cy = cy_imgs['point-r032']
    for tier in ('high', 'medium', 'low', 'hard'):
        wb = wb_imgs['point-r032'] if tier == 'medium' else load_webgl(folder / f'webgl-point-r032-{tier}.rgba32f')
        y, x0, x1 = SCANLINES['high_edge']
        line = wb[y - 1:y + 2, x0:x1, 1].mean(axis=0)
        report['tiers'][tier] = {
            'highEdgeWidthPx': penumbra_width_10_90(line)['widthPx'],
            'diffVsCyclesMeanAbsG': round(float(np.abs(wb[:, :, 1] - ref_cy[:, :, 1]).mean()), 6),
            'diffVsSmall': pair_diff(wb_imgs['point-r0025'], wb),
        }

    args.json.write_text(json.dumps(report, indent=2) + '\n')
    print("=== N02 SIZE-AWARE SHADOW SUMMARY ===")
    for k, v in report['pairs'].items():
        print(f"  {k:20s} | WebGL >0.01: {v['webgl']['pixelFractionAbove001']*100:5.2f}% | Cycles >0.01: {v['cycles']['pixelFractionAbove001']*100:5.2f}%")
    print("\n=== PENUMBRA WIDTH 10%->90% (px) ON RAISED vs HIGH ===")
    for c in cases:
        s = report['cases'][c]['scanlines']
        print(f"  {c:12s} | raised: WB {s['raised_edge']['webgl']['widthPx']:5.2f} / CY {s['raised_edge']['cycles']['widthPx']:5.2f} | high: WB {s['high_edge']['webgl']['widthPx']:5.2f} / CY {s['high_edge']['cycles']['widthPx']:5.2f}")
    print("\n=== QUALITY TIERS ON point-r032 ===")
    for t, v in report['tiers'].items():
        print(f"  {t:8s} | highEdgeWidthPx={v['highEdgeWidthPx']:5.2f} | diffVsCycles={v['diffVsCyclesMeanAbsG']:.6f} | diffVsSmall>0.01={v['diffVsSmall']['pixelFractionAbove001']*100:.2f}%")


if __name__ == '__main__':
    main()
