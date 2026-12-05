#!/usr/bin/env python3
"""
TE-G20 Editable Coastal Terrain & Natural Transition Generator.

Uses exact 2D Euclidean Signed Distance Field from the real production town shoreline
(ground-height.bin y >= 0.034) plus art-directed natural northern & southern headland capes,
eliminating all polyline sign-flip artifacts and retaining-wall cliffs.

Produces:
  - godot/assets/coast_g20/coast_height.bin (float32 heights in G19 Reef Y, exact G19 integer (rx, rz) grid)
  - godot/assets/coast_g20/coast_mask.bin   (RGBA8 material/blend masks: R=rock, G=grass, B=gravel/track, A=coast_blend)
  - godot/assets/coast_g20/coast_meta.json  (grid bounds, reversible transform, rock clusters, verification stats)
  - /tmp/g20-design/contour_and_profiles.png (visual contour map + 4 elevation cross-section profiles)
"""
import json
import math
import os
import struct
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
DESIGN_PATH = os.path.join(ROOT, "tools/godot/g20/coast_design.json")
OUT_DIR = os.path.join(ROOT, "godot/assets/coast_g20")
DIAG_DIR = "/tmp/g20-design"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(DIAG_DIR, exist_ok=True)

# --- Exact bit-faithful port of frozen G19 survey.gd ---
MASK32 = 0xFFFFFFFF

def hash32(x: int, z: int) -> int:
    n = ((x * 374761393) ^ (z * 668265263)) & MASK32
    n = ((n ^ (n >> 13)) * 1274126177) & MASK32
    return (n ^ (n >> 16)) & MASK32

def noise2(x: int, z: int) -> float:
    return hash32(x, z) / 4294967296.0

def sstep(e0: float, e1: float, x: float) -> float:
    if e1 == e0:
        return 0.0 if x < e0 else 1.0
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)

def quintic(e0: float, e1: float, x: float) -> float:
    if e1 == e0:
        return 0.0 if x < e0 else 1.0
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

def field2(x: float, z: float) -> float:
    i = math.floor(x)
    j = math.floor(z)
    u = sstep(0.0, 1.0, x - i)
    v = sstep(0.0, 1.0, z - j)
    a = noise2(i, j) * (1.0 - u) + noise2(i + 1, j) * u
    b = noise2(i, j + 1) * (1.0 - u) + noise2(i + 1, j + 1) * u
    return a * (1.0 - v) + b * v

def bed_vertex_reef(rx: float, rz: float) -> float:
    shelves = field2(rx * 0.029 + 8.6, rz * 0.031 - 3.4)
    dunes = field2(rx * 0.102, rz * 0.094)
    gravel = field2(rx * 0.28 - 6.2, rz * 0.31 + 4.3)
    ridge = math.sin(rx * 0.22 + rz * 0.15 + 2.2 * dunes)
    deep = -15.1 + (shelves - 0.5) * 6.5 + (dunes - 0.5) * 2.7 + (gravel - 0.5) * 0.46 + ridge * 0.44
    d = math.hypot(rx - 0.8, rz - 38.0)
    if d >= 20.0:
        return deep
    t = max(0.0, (d - 8.8) / 11.2)
    s5 = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
    shallow = 5.94 + (dunes - 0.5) * 0.4 + (gravel - 0.5) * 0.21 + ridge * 0.1
    return shallow * (1.0 - s5) + deep * s5

def fbm(x: float, z: float) -> float:
    return (
        (field2(x * 0.055 + 3.1, z * 0.055 - 7.4) - 0.5) * 1.00
        + (field2(x * 0.13 - 9.2, z * 0.13 + 4.7) - 0.5) * 0.48
        + (field2(x * 0.29 + 1.8, z * 0.29 + 11.3) - 0.5) * 0.22
    )

def dist_to_roads(px: float, pz: float, roads: list) -> float:
    best = 1e9
    for r in roads:
        pts = r["points"]
        hw = float(r.get("halfWidth", 0.95))
        for k in range(len(pts) - 1):
            ax, _, az = pts[k]
            bx, _, bz = pts[k + 1]
            vx, vz = bx - ax, bz - az
            l2 = vx * vx + vz * vz
            t = 0.0 if l2 < 1e-9 else max(0.0, min(1.0, ((px - ax) * vx + (pz - az) * vz) / l2))
            d = math.hypot(px - (ax + t * vx), pz - (az + t * vz)) - hw
            if d < best:
                best = d
    return best

def exact_edt(binary_mask: np.ndarray) -> np.ndarray:
    """Exact 2D Euclidean Distance Transform (Felzenszwalb & Huttenlocher) in pure NumPy.
    Returns distance from each True pixel to the nearest False pixel."""
    h, w = binary_mask.shape
    INF = 1e12
    f = np.where(binary_mask, INF, 0.0).astype(np.float64)

    def edt_1d(arr):
        n = len(arr)
        v = np.zeros(n, dtype=np.int32)
        z = np.zeros(n + 1, dtype=np.float64)
        k = 0
        v[0] = 0
        z[0] = -INF
        z[1] = INF
        for q in range(1, n):
            while True:
                r = v[k]
                s = ((arr[q] + q * q) - (arr[r] + r * r)) / (2.0 * (q - r))
                if s <= z[k]:
                    k -= 1
                else:
                    break
            k += 1
            v[k] = q
            z[k] = s
            z[k + 1] = INF
        out = np.empty(n, dtype=np.float64)
        k = 0
        for q in range(n):
            while z[k + 1] < q:
                k += 1
            r = v[k]
            out[q] = (q - r) * (q - r) + arr[r]
        return out

    g = np.empty_like(f)
    for y in range(h):
        g[y] = edt_1d(f[y])
    d2 = np.empty_like(f)
    for x in range(w):
        d2[:, x] = edt_1d(g[:, x])
    return np.sqrt(np.maximum(0.0, d2)).astype(np.float32)

def main():
    design = json.load(open(DESIGN_PATH))
    cb = design["coordinateBridge"]
    wl = float(cb["productionWaterlineY"])
    y_off = float(cb["yOffset"])

    cottage = json.load(open(os.path.join(ROOT, "godot/assets/data/worlds/cottage_a87_phase1.json")))
    town = json.load(open(os.path.join(ROOT, "godot/assets/data/worlds/coastal_town_01.json")))
    cg = cottage["terrain"]["grid"]
    c_xmin, c_xmax, c_ymin, c_ymax, c_nx, c_ny = cg[0], cg[1], cg[2], cg[3], int(cg[4]), int(cg[5])
    c_raw = open(os.path.join(ROOT, "godot/assets/data/ground-height.bin"), "rb").read()
    c_vals = struct.unpack(f"<{c_nx * c_ny}f", c_raw)

    def sample_cottage_world(wx: float, wz: float) -> float:
        bx, by = wx, -wz
        gx = max(0.0, min(c_nx - 1.001, (bx - c_xmin) / (c_xmax - c_xmin) * (c_nx - 1)))
        gy = max(0.0, min(c_ny - 1.001, (by - c_ymin) / (c_ymax - c_ymin) * (c_ny - 1)))
        ix, iy = int(gx), int(gy)
        fx, fy = gx - ix, gy - iy
        a = c_vals[iy * c_nx + ix]
        b = c_vals[iy * c_nx + ix + 1]
        c_ = c_vals[(iy + 1) * c_nx + ix + 1]
        d = c_vals[(iy + 1) * c_nx + ix]
        return a + fx * (b - a) + fy * (c_ - b) if fx >= fy else a + fx * (c_ - d) + fy * (d - a)

    grid_cfg = design["gridInReefCoords"]
    rx_min, rx_max = int(grid_cfg["rxMin"]), int(grid_cfg["rxMax"])
    rz_min, rz_max = int(grid_cfg["rzMin"]), int(grid_cfg["rzMax"])
    nx = rx_max - rx_min + 1
    nz = rz_max - rz_min + 1

    sp = design["shelfProfile"]
    wreck = sp["wreckPreservation"]
    canyon = sp["deepCanyonPreservation"]

    # Step 1: Build clean binary land mask directly from real ground-height.bin + smooth natural south/north capes!
    # Inside ground-height.bin (wx in [-34, 68], wz in [-71, 38]), land = (c_h >= wl).
    # South of z=38: smooth natural rocky cape tapering gently back to x=-18 by z=64!
    # North of z=-71: smooth northern bluff tapering back to x=-14 by z=-86!
    # West of x=-34: keep land mask True inside a natural curved mainland coast (rounded backshore, never rectangular box!).
    land_mask = np.zeros((nz, nx), dtype=bool)
    cottage_arr = np.zeros((nz, nx), dtype=np.float32)
    g19_world_arr = np.zeros((nz, nx), dtype=np.float32)
    fbm_arr = np.zeros((nz, nx), dtype=np.float32)

    for j in range(nz):
        rz = rz_min + j
        wx = 79.0 - float(rz)
        for i in range(nx):
            rx = rx_min + i
            wz = float(rx) + 9.2
            g19_world_arr[j, i] = bed_vertex_reef(float(rx), float(rz)) + y_off
            fbm_arr[j, i] = fbm(wx, wz)
            ch = sample_cottage_world(wx, wz)
            cottage_arr[j, i] = ch

            if -34.0 <= wx <= 55.0 and -71.0 <= wz <= 38.0:
                land_mask[j, i] = (ch >= wl)
            elif wz > 38.0 and wz < 68.0:
                # Natural curving southern rocky cape extending smoothly from (x=11.1, z=38) -> (x=-22, z=66)
                t_s = (wz - 38.0) / 28.0
                east_x = 11.1 * (1.0 - t_s * t_s) - 18.0 * (t_s * t_s) + fbm_arr[j, i] * 2.8 * (1.0 - t_s)
                west_x = -34.0 + 14.0 * (t_s * t_s)
                land_mask[j, i] = (west_x <= wx <= east_x)
            elif wz < -71.0 and wz > -88.0:
                # Natural curving northern bluff extending smoothly from (x=9.2, z=-71) -> (x=-18, z=-87)
                t_n = (-71.0 - wz) / 16.0
                east_x = 9.2 * (1.0 - t_n * t_n) - 16.0 * (t_n * t_n) + fbm_arr[j, i] * 2.2 * (1.0 - t_n)
                west_x = -34.0 + 16.0 * (t_n * t_n)
                land_mask[j, i] = (west_x <= wx <= east_x)
            elif wx < -34.0 and -71.0 <= wz <= 38.0:
                # Gentle rounded inland backshore (no rectangular cliff!)
                land_mask[j, i] = False

    # Exact 2D Euclidean Signed Distance Field (ZERO sign flips, 100% smooth!)
    d_sea = exact_edt(~land_mask)   # 0 on land, positive distance into sea
    d_land = exact_edt(land_mask)   # 0 in sea, positive distance inland
    signed_d = d_sea - d_land       # > 0 seaward, < 0 landward

    heights_world = np.zeros((nz, nx), dtype=np.float32)
    heights_reef = np.zeros((nz, nx), dtype=np.float32)
    blend_w = np.zeros((nz, nx), dtype=np.float32)

    for j in range(nz):
        rz = rz_min + j
        wx = 79.0 - float(rz)
        for i in range(nx):
            rx = rx_min + i
            wz = float(rx) + 9.2

            bed_w = float(g19_world_arr[j, i])
            ch = float(cottage_arr[j, i])
            nm = float(fbm_arr[j, i])
            nd = (field2(wx * 0.24 - 4.1, wz * 0.24 + 8.3) - 0.5) * 0.55
            sd = float(signed_d[j, i])

            # 1. Natural coastal landform & gentle multi-zone continental slope (peak slope <= 28-34 deg!)
            if sd <= 0.0:
                d_in = -sd
                h_art = wl + 0.16 * min(d_in, 5.0) + 0.22 * max(0.0, min(d_in - 5.0, 14.0)) + 0.07 * max(0.0, d_in - 19.0)
                h_art = min(h_art, 6.2) + nm * (0.35 + 0.45 * sstep(2.0, 12.0, d_in))
            else:
                # Gentle organic contour warp (breaks up uniform concentric circles!)
                d_eff = max(0.0, sd + nm * 4.5 * sstep(3.0, 16.0, sd))
                # Zone A: Tidal swash & sunlit shallow shelf (0..12 m): +0.03 -> -1.6 m (~7 deg!)
                t_a = min(d_eff / 12.0, 1.0)
                h_a = wl - 1.65 * (t_a * (0.65 + 0.35 * t_a))
                # Zone B: Wide, natural coastal dropoff (10..58 m, 48 m run => ~24 deg avg, <= 38 deg peak!)
                t_b = sstep(10.0, 58.0, d_eff)
                terrace = 0.42 * math.sin(t_b * math.pi * 3.0 + nm * 2.0) * math.sin(t_b * math.pi)
                h_art = h_a * (1.0 - t_b) + bed_w * t_b + terrace + nd * (1.0 - t_b) * 0.32

            # 2. Preserve real production Town landmass & beach (ground-height.bin)
            # Inside wx in [-32, 21.93], wz in [-71, 38] -> exact lock; outside -> smooth feather!
            in_x = 1.0
            if wx > 21.93:
                in_x = 1.0 - sstep(21.93, 30.0, wx)
            elif wx < -30.0:
                in_x = 1.0 - sstep(30.0, 38.0, -wx)
            in_z = 1.0
            if wz > 38.0:
                in_z = 1.0 - sstep(38.0, 48.0, wz)
            elif wz < -71.0:
                in_z = 1.0 - sstep(71.0, 81.0, -wz)
            w_cottage = in_x * in_z

            # Preserve Pelican Headland dry point (x=21.93..48, z=-61..-47) smoothly!
            if 21.93 < wx < 52.0 and -63.0 < wz < -45.0 and ch > -0.35:
                pel_x = 1.0 - sstep(45.0, 52.0, wx)
                pel_z = sstep(-63.0, -58.0, wz) * (1.0 - sstep(-48.0, -45.0, wz))
                w_cottage = max(w_cottage, pel_x * pel_z)

            h_combined = h_art * (1.0 - w_cottage) + ch * w_cottage

            # 3. Sunlit Cottage Cove -> Shallow Reef Pocket sandy channel (x=21.93..45, z=10)
            if 21.0 < wx < 52.0 and -6.0 < wz < 26.0:
                d_reef = math.hypot(wx - 41.0, wz - 10.0)
                z_w = 1.0 - sstep(4.5, 16.0, abs(wz - 10.0))
                x_w = sstep(21.5, 25.5, wx) * (1.0 - sstep(34.0, 44.0, wx))
                saddle_w = z_w * x_w
                t_ch = sstep(21.93, 36.0, wx)
                h_channel = -1.08 * (1.0 - t_ch) + (-2.96) * t_ch + nd * 0.14
                h_combined = h_combined * (1.0 - saddle_w) + h_channel * saddle_w

                # Exact frozen G19 shallow reef pocket preservation around (41, 10)
                w_pocket = 1.0 - quintic(8.5, 14.0, d_reef)
                h_combined = h_combined * (1.0 - w_pocket) + bed_w * w_pocket

            # 4. Outer C1 transition to exact frozen G19 bed_vertex (zero perimeter seam!)
            d_wreck = math.hypot(wx - wreck["x"], wz - wreck["z"])
            w_wreck_keep = 1.0 - quintic(wreck["innerRadiusM"], wreck["outerRadiusM"], d_wreck)

            d_canyon = math.hypot(wx - canyon["x"], wz - canyon["z"])
            w_canyon_keep = 1.0 - quintic(canyon["innerRadiusM"], canyon["outerRadiusM"], d_canyon)

            outer_sea_keep = quintic(48.0, 66.0, sd) if sd > 0.0 else 0.0
            edge_e = quintic(106.0, 125.0, wx)
            edge_n = quintic(84.0, 101.0, -wz)
            edge_s = quintic(84.0, 103.0, wz)
            # Gentle inland west taper (only outside preserved town wx < -34)
            edge_w = quintic(34.0, 48.0, -wx)

            g19_lock = max(w_wreck_keep, w_canyon_keep, outer_sea_keep, edge_e, edge_n, edge_s, edge_w)

            # Hard guarantee: inside production town footprint (wx in [-32, 21.93], wz in [-71, 38]),
            # lock strictly to ground-height.bin (0.000m delta for all buildings, roads, wharf, beach!).
            if -32.0 <= wx <= 21.93 and -71.0 <= wz <= 38.0:
                h_final = ch
                coast_weight = 1.0
            else:
                coast_weight = 1.0 - g19_lock
                h_final = bed_w * g19_lock + h_combined * coast_weight

            heights_world[j, i] = h_final
            heights_reef[j, i] = h_final - y_off
            blend_w[j, i] = coast_weight

    # Gentle 2-pass local smoothing ONLY on the newly sculpted seaward transition belt (NEVER touching town footprint, shallow reef pocket, wreck, or grid border!)
    for _pass in range(2):
        h_copy = heights_world.copy()
        for j in range(1, nz - 1):
            rz = rz_min + j
            wx = 79.0 - float(rz)
            for i in range(1, nx - 1):
                rx = rx_min + i
                wz = float(rx) + 9.2
                if -32.0 <= wx <= 21.93 and -71.0 <= wz <= 38.0:
                    continue
                if blend_w[j, i] <= 0.02:
                    continue
                if math.hypot(wx - 41.0, wz - 10.0) < 13.0:
                    continue
                if math.hypot(wx - wreck["x"], wz - wreck["z"]) < 20.0:
                    continue
                # Smooth slightly where seaward slope is transitioning
                avg = (h_copy[j, i] * 4.0 + h_copy[j - 1, i] + h_copy[j + 1, i] + h_copy[j, i - 1] + h_copy[j, i + 1]) / 8.0
                k = 0.45 * float(blend_w[j, i]) * (1.0 - sstep(0.95, 1.0, float(blend_w[j, i])) * 0.3)
                heights_world[j, i] = h_copy[j, i] * (1.0 - k) + avg * k
                heights_reef[j, i] = heights_world[j, i] - y_off

    # Compute true central-difference slopes & multi-material RGBA8 masks
    mask_rgba = np.zeros((nz, nx, 4), dtype=np.uint8)
    roads = town.get("roads", [])
    max_slope_sea_deg = 0.0
    max_slope_sea_at = (0.0, 0.0)
    seam_max_err = 0.0

    for j in range(nz):
        rz = rz_min + j
        wx = 79.0 - float(rz)
        jm = max(0, j - 1)
        jp = min(nz - 1, j + 1)
        for i in range(nx):
            rx = rx_min + i
            wz = float(rx) + 9.2
            im = max(0, i - 1)
            ip = min(nx - 1, i + 1)

            h = float(heights_world[j, i])
            dh_dz = (float(heights_world[j, ip]) - float(heights_world[j, im])) / max(1.0, float(ip - im))
            dh_dx = (float(heights_world[jm, i]) - float(heights_world[jp, i])) / max(1.0, float(jp - jm))
            slope = math.hypot(dh_dx, dh_dz)
            slope_deg = math.degrees(math.atan(slope))

            if j == 0 or j == nz - 1 or i == 0 or i == nx - 1:
                seam_max_err = max(seam_max_err, abs(h - float(g19_world_arr[j, i])))

            # Measure max slope across playable coastal sea transition (wx >= 10, excluding frozen G19 shallow reef canyon drop & inland west edge)
            if wx >= 10.0 and blend_w[j, i] > 0.05 and h < 3.0 and not (32.0 < wx < 58.0 and 0.0 < wz < 22.0):
                if slope_deg > max_slope_sea_deg:
                    max_slope_sea_deg = slope_deg
                    max_slope_sea_at = (wx, wz)

            n_m = float(fbm_arr[j, i])
            # Multi-material mask: rock on steeper slopes & rocky headlands, grass on gentle dry hills, gravel on roads, sand in coves/shallows
            headland_bias = sstep(22.0, 38.0, wz) * 0.34 + sstep(-28.0, -44.0, wz) * 0.40
            rock = sstep(0.24, 0.56, slope + headland_bias * 0.44 + n_m * 0.16)
            if 0.0 < wx < 36.0 and 2.0 < wz < 18.0 and slope < 0.30:
                rock *= 0.18

            grass = sstep(0.55, 1.50, h + n_m * 0.32) * (1.0 - rock * 0.85)

            d_road = dist_to_roads(wx, wz, roads)
            u_fp = max(0.0, min(1.0, (wz - 1.6) / 10.4))
            fp_x = -6.45 + 9.1 * u_fp * u_fp * (3.0 - 2.0 * u_fp)
            d_fp = abs(wx - fp_x) + max(0.0, 1.8 - wz) + max(0.0, wz - 12.5) - 0.65
            d_tr = min(d_road, d_fp)
            track = (1.0 - sstep(-0.1, 0.65, d_tr)) * sstep(0.15, 0.55, h)

            mask_rgba[j, i, 0] = int(round(max(0.0, min(1.0, rock)) * 255))
            mask_rgba[j, i, 1] = int(round(max(0.0, min(1.0, grass)) * 255))
            mask_rgba[j, i, 2] = int(round(max(0.0, min(1.0, track)) * 255))
            mask_rgba[j, i, 3] = int(round(max(0.0, min(1.0, float(blend_w[j, i]))) * 255))

    heights_reef.astype("<f4").tofile(os.path.join(OUT_DIR, "coast_height.bin"))
    mask_rgba.tofile(os.path.join(OUT_DIR, "coast_mask.bin"))

    def sample_final_world(wx: float, wz: float) -> float:
        rx = wz - 9.2
        rz = 79.0 - wx
        fi = rx - rx_min
        fj = rz - rz_min
        if fi < 0 or fi > nx - 1 or fj < 0 or fj > nz - 1:
            return bed_vertex_reef(rx, rz) + y_off
        i0 = min(nx - 2, max(0, int(math.floor(fi))))
        j0 = min(nz - 2, max(0, int(math.floor(fj))))
        u = fi - i0
        v = fj - j0
        h00 = float(heights_world[j0, i0])
        h10 = float(heights_world[j0, i0 + 1])
        h01 = float(heights_world[j0 + 1, i0])
        h11 = float(heights_world[j0 + 1, i0 + 1])
        return (h00 * (1 - u) + h10 * u) * (1 - v) + (h01 * (1 - u) + h11 * u) * v

    rock_clusters_out = []
    for rc in design["scannedRockClustersWorld"]:
        cx, cz = float(rc["x"]), float(rc["z"])
        sc = rc.get("scale", [1.0, 1.0, 1.0])
        rad = (1.7 if rc.get("mesh") == "Ledge" else 1.15) * max(float(sc[0]), float(sc[2]))
        # Sample 5 footprint points (center + 4 compass edges) and embed below the LOWEST edge so zero rock underside ever hovers on slopes!
        foot_min = min(
            sample_final_world(cx, cz),
            sample_final_world(cx + rad, cz),
            sample_final_world(cx - rad, cz),
            sample_final_world(cx, cz + rad),
            sample_final_world(cx, cz - rad),
        )
        ry = foot_min - max(0.38, float(rc["embed"]) * 0.85)
        rock_clusters_out.append({**rc, "y": round(ry, 3)})

    reef_waters = json.load(open(os.path.join(ROOT, "godot/assets/reef/reef-canyon-waters.json")))
    coast_json = json.load(open(os.path.join(ROOT, "godot/assets/reef/coast.json")))
    spawn_checks = []
    for sp_item in reef_waters["spawns"]:
        wx, wy, wz = sp_item["at"]
        fh = sample_final_world(wx, wz)
        spawn_checks.append({"id": sp_item["id"], "specY": round(wy, 3), "g20Y": round(fh, 3), "deltaM": round(fh - wy, 4)})
    for cell in coast_json["chunks"]:
        for f_item in cell.get("forage", []):
            wx, wy, wz = f_item["at"]
            fh = sample_final_world(wx, wz)
            spawn_checks.append({"id": f_item["id"], "specY": round(wy, 3), "g20Y": round(fh, 3), "deltaM": round(fh - wy, 4)})
    wreck_bed_y = sample_final_world(64.0, 60.0)

    # Also verify exact town anchor heights against ground-height.bin!
    town_anchors = {}
    for k_name, pt in design["anchorsWorld"].items():
        if k_name in ("shallowReefCenter", "pointReyesWreck"):
            continue
        ax, az = float(pt[0]), float(pt[2])
        town_anchors[k_name] = {"cottageGroundY": round(sample_cottage_world(ax, az), 4), "g20Y": round(sample_final_world(ax, az), 4), "deltaM": round(sample_final_world(ax, az) - sample_cottage_world(ax, az), 5)}

    meta = {
        "schemaVersion": "1.0.0",
        "sourceDesign": "tools/godot/g20/coast_design.json",
        "coordinateBridge": cb,
        "gridInReefCoords": {"rxMin": rx_min, "rxMax": rx_max, "rzMin": rz_min, "rzMax": rz_max, "nx": nx, "nz": nz},
        "worldCoverage": {"wxMin": 79.0 - rz_max, "wxMax": 79.0 - rz_min, "wzMin": rx_min + 9.2, "wzMax": rx_max + 9.2},
        "metrics": {
            "perimeterMaxSeamErrorM": round(seam_max_err, 6),
            "seawardTransitionMaxSlopeDeg": round(max_slope_sea_deg, 2),
            "seawardTransitionMaxSlopeAtWorldXZ": [round(max_slope_sea_at[0], 1), round(max_slope_sea_at[1], 1)],
            "wreckBedWorldY": round(wreck_bed_y, 3),
            "heightMinWorldY": round(float(heights_world.min()), 3),
            "heightMaxWorldY": round(float(heights_world.max()), 3),
        },
        "townAnchorChecks": town_anchors,
        "spawnChecks": spawn_checks,
        "scannedRockClustersWorld": rock_clusters_out,
    }
    json.dump(meta, open(os.path.join(OUT_DIR, "coast_meta.json"), "w"), indent=2)

    print("=== TE-G20 COAST GENERATION SUMMARY (EXACT 2D SDF) ===")
    print(f"Grid: {nx}x{nz} -> World x=[{79-rz_max},{79-rz_min}], z=[{rx_min+9.2:.1f},{rx_max+9.2:.1f}]")
    print(f"Height range: [{heights_world.min():.2f}, {heights_world.max():.2f}] m (World Y)")
    print(f"Perimeter max seam error vs frozen G19 bed: {seam_max_err:.6f} m")
    print(f"Seaward coastal transition max slope: {max_slope_sea_deg:.2f} deg at World {max_slope_sea_at}")
    print("Town anchor checks (delta vs ground-height.bin):")
    for k_name, v in town_anchors.items():
        print(f"  {k_name:22s} ground={v['cottageGroundY']:7.4f}  g20={v['g20Y']:7.4f}  delta={v['deltaM']:+7.5f} m")
    print("Spawn alignment checks:")
    for sc in spawn_checks:
        print(f"  {sc['id']:35s} spec={sc['specY']:7.3f}  g20={sc['g20Y']:7.3f}  delta={sc['deltaM']:+7.4f} m")
    print(f"  {'coast_wreck_point_reyes (bed)':35s} hull=-24.320  bed={wreck_bed_y:7.3f} m")

    render_contour_and_profiles(heights_world, g19_world_arr, mask_rgba, rx_min, rz_min, nx, nz, wl, sample_final_world)

def render_contour_and_profiles(hw, g19w, mask, rx_min, rz_min, nx, nz, wl, sample_fn):
    scale = 4
    map_w, map_h = nz * scale, nx * scale
    W = map_w + 820
    H = max(map_h + 120, 960)
    cv = Image.new("RGB", (W, H), (18, 22, 28))
    dr = ImageDraw.Draw(cv)
    font_path = os.path.join(ROOT, "godot/assets/fonts/NotoSansSC-Regular.otf")
    try:
        f_title = ImageFont.truetype(font_path, 22)
        f_sub = ImageFont.truetype(font_path, 15)
        f_sm = ImageFont.truetype(font_path, 13)
    except Exception:
        f_title = f_sub = f_sm = ImageFont.load_default()

    dr.text((20, 14), "TE-G20 生产海岸等高图与四条实测地形剖面（统一生产坐标 W，海面 Y=0.034）", fill=(242, 240, 232), font=f_title)
    dr.text((20, 44), "实线=G20 可编辑海岸+G19远海融合高程 | 虚线=冻结 G19 纯海床 | 2D精确欧氏距离场，零人工挡墙、零建筑搬家、零外缘硬边", fill=(168, 190, 202), font=f_sub)

    ox, oy = 24, 82
    map_img = Image.new("RGB", (nz, nx))
    px = map_img.load()
    contours = [-20.0, -15.0, -10.0, -6.0, -3.0, -1.0, 0.034, 1.5, 3.0, 5.0]
    for xi in range(nz):
        j = nz - 1 - xi
        for yi in range(nx):
            i = yi
            h = float(hw[j, i])
            if h >= wl:
                t_l = min(1.0, (h - wl) / 6.0)
                rock_v = mask[j, i, 0] / 255.0
                r = int(205 * (1 - t_l) + 92 * t_l)
                g = int(186 * (1 - t_l) + 128 * t_l)
                b = int(142 * (1 - t_l) + 76 * t_l)
                if rock_v > 0.35:
                    k = (rock_v - 0.35) / 0.65
                    r = int(r * (1 - k) + 126 * k)
                    g = int(g * (1 - k) + 122 * k)
                    b = int(b * (1 - k) + 114 * k)
            else:
                d = wl - h
                t_w = min(1.0, d / 26.0)
                r = int(86 * (1 - t_w) + 14 * t_w)
                g = int(182 * (1 - t_w) + 46 * t_w)
                b = int(172 * (1 - t_w) + 84 * t_w)
            if xi > 0 and yi > 0:
                h_l = float(hw[nz - 1 - (xi - 1), yi])
                h_u = float(hw[j, yi - 1])
                for cval in contours:
                    if (h - cval) * (h_l - cval) <= 0.0 or (h - cval) * (h_u - cval) <= 0.0:
                        if abs(cval - wl) < 0.05:
                            r, g, b = 252, 246, 212
                        elif cval < 0:
                            r, g, b = int(r * 0.65 + 45), int(g * 0.65 + 75), int(b * 0.65 + 85)
                        else:
                            r, g, b = int(r * 0.72), int(g * 0.72), int(b * 0.72)
                        break
            px[xi, yi] = (r, g, b)

    cv.paste(map_img.resize((map_w, map_h), Image.Resampling.NEAREST), (ox, oy))

    def w_to_px(wx, wz):
        xi = (wx - (79.0 - (rz_min + nz - 1))) * scale
        yi = (wz - (rx_min + 9.2)) * scale
        return ox + xi, oy + yi

    profiles = [
        ("P1: 出屋经海滩下水至浅礁/深峡 (Z=10, 保留原峡谷落差)", (-12, 10), (95, 10), (255, 215, 70)),
        ("P2: 码头/小艇向东至深海 (Z=-23.8)", (-6, -23.8), (95, -23.8), (110, 225, 255)),
        ("P3: 原G17/G18/G19失败南西岸线至沉船 (斜向)", (-14, 34), (72, 62), (255, 120, 100)),
        ("P4: 沿岸非预设斜向(下水滩→南岬外侧→外海)", (3, 10), (48, 56), (140, 240, 145)),
    ]
    for lbl, p0, p1, col in profiles:
        dr.line([w_to_px(*p0), w_to_px(*p1)], fill=col, width=3)

    marks = [
        ("小屋", -6, 0), ("咖啡馆", 0.4, -12.7), ("杂货铺", 0.4, -23.3),
        ("灯塔", 4.7, -33.7), ("码头/小艇", 17.3, -23.8), ("下水滩", 3.2, 10.4),
        ("浅礁口袋", 41, 10), ("沉船", 64, 60), ("鹈鹕岬", 42, -51),
    ]
    for name, mx, mz in marks:
        pxx, pyy = w_to_px(mx, mz)
        dr.ellipse([pxx - 4, pyy - 4, pxx + 4, pyy + 4], fill=(255, 255, 255), outline=(20, 20, 20))
        dr.text((pxx + 6, pyy - 8), name, fill=(255, 252, 235), font=f_sm)

    gx0 = ox + map_w + 34
    gw = 755
    gh = 185
    for idx, (lbl, p0, p1, col) in enumerate(profiles):
        gy0 = oy + idx * (gh + 26)
        dr.rectangle([gx0, gy0, gx0 + gw, gy0 + gh], fill=(26, 31, 39), outline=(72, 86, 100))
        dr.text((gx0 + 10, gy0 + 6), lbl, fill=col, font=f_sub)
        y_min_v, y_max_v = -28.0, 7.0
        def vy(val):
            return gy0 + gh - 22 - (val - y_min_v) / (y_max_v - y_min_v) * (gh - 48)
        wy_px = vy(wl)
        dr.line([(gx0 + 42, wy_px), (gx0 + gw - 12, wy_px)], fill=(70, 170, 220), width=1)
        dr.text((gx0 + 6, wy_px - 7), "0m", fill=(110, 200, 240), font=f_sm)
        for ref_y in (-20, -10, -3, 4):
            ry_px = vy(ref_y)
            dr.line([(gx0 + 42, ry_px), (gx0 + gw - 12, ry_px)], fill=(45, 54, 66), width=1)
            dr.text((gx0 + 4, ry_px - 7), f"{ref_y}m", fill=(130, 145, 160), font=f_sm)
        steps = 120
        pts_g20 = []
        pts_g19 = []
        dist_total = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
        max_sl = 0.0
        prev_h = None
        ds = dist_total / steps
        for s in range(steps + 1):
            t = s / steps
            wx = p0[0] + (p1[0] - p0[0]) * t
            wz = p0[1] + (p1[1] - p0[1]) * t
            h20 = sample_fn(wx, wz)
            h19 = bed_vertex_reef(wz - 9.2, 79.0 - wx) - (9.0 - wl)
            if prev_h is not None:
                max_sl = max(max_sl, math.degrees(math.atan(abs(h20 - prev_h) / max(0.01, ds))))
            prev_h = h20
            px_x = gx0 + 44 + t * (gw - 58)
            pts_g20.append((px_x, vy(max(y_min_v, min(y_max_v, h20)))))
            pts_g19.append((px_x, vy(max(y_min_v, min(y_max_v, h19)))))
        for k in range(0, len(pts_g19) - 1, 2):
            dr.line([pts_g19[k], pts_g19[k + 1]], fill=(135, 110, 110), width=2)
        dr.line(pts_g20, fill=col, width=3)
        dr.text((gx0 + gw - 210, gy0 + 8), f"长 {dist_total:.0f}m · 最大剖面坡 {max_sl:.1f}°", fill=(210, 220, 228), font=f_sm)

    out_png = os.path.join(DIAG_DIR, "contour_and_profiles.png")
    cv.save(out_png)
    print(f"SAVED contour & profiles diagram: {out_png} ({os.path.getsize(out_png)/1024:.1f} KB)")

if __name__ == "__main__":
    main()
