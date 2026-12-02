"""Compare pre-registered R13 linear RGBA32F WebGL captures against Cycles 32-bit EXRs.

Projects each pre-registered 3D worldPoint through the exact pinhole camera matrix
(identical in Three.js PerspectiveCamera and Blender Cycles vertical-FOV camera)
and reports EVERY ROI honestly without dropping or altering thresholds.
"""
import json
import math
import os
import sys
from pathlib import Path

os.environ['OPENCV_IO_ENABLE_OPENEXR'] = '1'
import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[2]


def luminance(rgb):
    return 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]


def project_point(world_pt, cam_pos, cam_look, fov_deg, width, height):
    """Exact Three.js PerspectiveCamera projection (right-handed, +Y up, -Z forward)."""
    eye = np.array(cam_pos, dtype=np.float64)
    target = np.array(cam_look, dtype=np.float64)
    up = np.array([0.0, 1.0, 0.0], dtype=np.float64)
    z_axis = eye - target
    z_axis /= np.linalg.norm(z_axis)
    x_axis = np.cross(up, z_axis)
    x_axis /= np.linalg.norm(x_axis)
    y_axis = np.cross(z_axis, x_axis)

    rel = np.array(world_pt, dtype=np.float64) - eye
    cx = float(np.dot(rel, x_axis))
    cy = float(np.dot(rel, y_axis))
    cz = float(np.dot(rel, z_axis))  # negative in front of camera
    if cz >= -0.055:
        return None
    f = 1.0 / math.tan(math.radians(fov_deg) * 0.5)
    aspect = width / height
    ndc_x = (cx * (f / aspect)) / (-cz)
    ndc_y = (cy * f) / (-cz)
    if abs(ndc_x) > 1.0 or abs(ndc_y) > 1.0:
        return None
    px = (ndc_x * 0.5 + 0.5) * width
    py = (0.5 - ndc_y * 0.5) * height  # top-down image row
    return (px, py, -cz)


def read_cycles_exr(path):
    arr = cv2.imread(str(path), cv2.IMREAD_UNCHANGED)
    if arr is None:
        raise FileNotFoundError(path)
    # OpenCV loads EXR as BGRA/BGR float32 top-down
    rgb = arr[..., [2, 1, 0]].astype(np.float64)
    return rgb


def read_webgl_rgba32f(path, width, height):
    raw = np.fromfile(path, dtype=np.float32).reshape(height, width, 4)
    # linear-capture.js already flips WebGL readback to top-down rows matching OpenEXR.
    return raw[:, :, :3].astype(np.float64)


def roi_stats(img, px, py, radius):
    h, w = img.shape[:2]
    x0 = max(0, int(round(px)) - radius)
    x1 = min(w, int(round(px)) + radius + 1)
    y0 = max(0, int(round(py)) - radius)
    y1 = min(h, int(round(py)) + radius + 1)
    patch = img[y0:y1, x0:x1]
    mean_rgb = patch.mean(axis=(0, 1))
    y_vals = luminance(patch)
    return {
        'box': [x0, y0, x1, y1],
        'rgb': [float(v) for v in mean_rgb],
        'y': float(y_vals.mean()),
        'yStd': float(y_vals.std()),
    }


def main():
    cycles_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path('/tmp/r13-cycles')
    webgl_dir = Path(sys.argv[2]) if len(sys.argv) > 2 else Path('/tmp/r13-webgl')
    out_json = Path(sys.argv[3]) if len(sys.argv) > 3 else Path('docs/engine/R13-LINEAR-COMPARISON.json')

    prereg = json.loads((ROOT / 'docs/engine/R13-PREREGISTRATION.json').read_text())
    min_y = prereg['thresholds']['f03MeaningfulLuminanceMinY']
    rel_line = prereg['thresholds']['f03RelativeErrorObservationLine']

    views = {}
    all_meaningful = []
    out_of_line = []
    dark_rois = []

    for cam in prereg['cameras']:
        w, h = cam['width'], cam['height']
        for weather in cam['weathers']:
            tag = f"{cam['id']}-{weather}"
            cyc = read_cycles_exr(cycles_dir / f"cycles-{tag}.exr")
            wgl = read_webgl_rgba32f(webgl_dir / f"webgl-{tag}.rgba32f", w, h)

            cyc_y_all = luminance(cyc)
            wgl_y_all = luminance(wgl)

            roi_rows = []
            for roi in cam['rois']:
                proj = project_point(roi['worldPoint'], cam['pos'], cam['lookAt'], cam['fov'], w, h)
                if proj is None:
                    roi_rows.append({
                        'id': roi['id'],
                        'category': roi['category'],
                        'worldPoint': roi['worldPoint'],
                        'status': 'OUT_OF_FRUSTUM',
                    })
                    continue
                px, py, depth = proj
                c_st = roi_stats(cyc, px, py, roi['boxRadiusPx'])
                g_st = roi_stats(wgl, px, py, roi['boxRadiusPx'])
                abs_diff = g_st['y'] - c_st['y']
                meaningful = c_st['y'] >= min_y
                rel_err = abs(abs_diff) / c_st['y'] if meaningful else None
                within_line = (rel_err <= rel_line) if meaningful else None
                row = {
                    'id': roi['id'],
                    'category': roi['category'],
                    'worldPoint': roi['worldPoint'],
                    'projectedPx': [round(px, 1), round(py, 1)],
                    'depthM': round(depth, 3),
                    'cyclesY': round(c_st['y'], 6),
                    'webglY': round(g_st['y'], 6),
                    'cyclesRGB': [round(v, 5) for v in c_st['rgb']],
                    'webglRGB': [round(v, 5) for v in g_st['rgb']],
                    'absDiffY': round(abs_diff, 6),
                    'meaningful': meaningful,
                    'relErr': round(rel_err, 4) if rel_err is not None else None,
                    'within30Pct': within_line,
                }
                roi_rows.append(row)
                if meaningful:
                    all_meaningful.append({'view': tag, **row})
                    if not within_line:
                        out_of_line.append({'view': tag, **row})
                else:
                    dark_rois.append({'view': tag, **row})

            views[tag] = {
                'layout': cam['layout'],
                'weather': weather,
                'wholeFrame': {
                    'cyclesMeanY': round(float(cyc_y_all.mean()), 6),
                    'webglMeanY': round(float(wgl_y_all.mean()), 6),
                    'cyclesP50P95': [round(float(np.percentile(cyc_y_all, 50)), 6), round(float(np.percentile(cyc_y_all, 95)), 6)],
                    'webglP50P95': [round(float(np.percentile(wgl_y_all, 50)), 6), round(float(np.percentile(wgl_y_all, 95)), 6)],
                },
                'rois': roi_rows,
            }

    rel_vals = [r['relErr'] for r in all_meaningful]
    summary = {
        'totalViews': len(views),
        'totalRois': len(all_meaningful) + len(dark_rois),
        'meaningfulRoisCount': len(all_meaningful),
        'darkRoisCount': len(dark_rois),
        'within30PctCount': len(all_meaningful) - len(out_of_line),
        'over30PctCount': len(out_of_line),
        'medianRelErrMeaningful': round(float(np.median(rel_vals)), 4) if rel_vals else None,
        'meanRelErrMeaningful': round(float(np.mean(rel_vals)), 4) if rel_vals else None,
        'maxRelErrMeaningful': round(float(np.max(rel_vals)), 4) if rel_vals else None,
        'over30PctDetails': out_of_line,
        'darkRoisDetails': dark_rois,
    }

    payload = {'summary': summary, 'views': views}
    out_path = out_json if out_json.is_absolute() else ROOT / out_json
    out_path.write_text(json.dumps(payload, indent=2) + '\n')
    print(json.dumps(summary, indent=2))


if __name__ == '__main__':
    main()
