#!/usr/bin/env python3
"""Draw the R01 planning plates from a frozen native survey. Requires NumPy and Pillow."""

import csv
import gzip
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
EVIDENCE = ROOT / "handoff/evidence/te-g23-r01-s1"
OUT = ROOT / "docs/engine/g23-r01"
WORLD = ROOT / "godot/assets/data/worlds"
BASE = json.loads((WORLD / "coastal_town_g23.json").read_text())
PLAN = json.loads((HERE / "proposal.json").read_text())
with gzip.open(EVIDENCE / "native-survey.json.gz", "rt") as stream:
    SURVEY = json.load(stream)

GRID = SURVEY["grid"]
BED = np.array(GRID["values_z_then_x"])
WATER = SURVEY["waterline_y"]
SPECS = {row["id"]: row for row in BASE["buildings"]}
ANCHORS = {r["id"]: r for r in SURVEY["semantic_points"]}
LEGACY = {
    "cottage": ("向潮坡小屋", "私人居住", "原门、猫锚点、固定设施与存档"),
    "cafe_wharf": ("海边咖啡馆", "公共餐饮", "cafe_wharf.entry / .rest；cafe_keeper 五个局部停靠点及门 ID"),
    "grocery_harbor": ("海边杂货铺", "兑换及家居", "grocery_harbor.entry / .counter；grocery_keeper 五个局部停靠点及门 ID；bay_fisher 避雨点"),
}
USES = {
    "residence": "住宅", "bakery": "面包房", "weaving": "织物铺",
    "storage": "仓房", "reading_room": "公共阅览", "tide_service": "公共潮讯",
    "repair": "修具", "fish_trade": "鱼铺", "craft": "手作",
    "eatery": "餐食", "provisions": "便民店", "rest_house": "公共休息",
    "harbor_workshop": "修具", "storehouse": "仓房", "textile_shop": "织物铺",
    "fish_shop": "鱼铺", "craft_studio": "手作", "repair_shop": "修理",
}
ROAD_OLD = {r["id"]: r for r in SURVEY["roads"]}
TOWN_ROADS = {"saltwind_commute", "residential_lane", "shore_walk", "saltwind_crossing", "south_court"}
FONT_PATH = "/System/Library/Fonts/Hiragino Sans GB.ttc"
BG, INK, MUTED = "#f4f1e8", "#172d31", "#516b68"
TEAL, BLUE, TOWN, MOVE, OLD = "#26584f", "#24637e", "#93704b", "#de7b45", "#994b56"


def font(size, bold=False):
    return ImageFont.truetype(FONT_PATH, size=size, index=int(bold))


def bed(x, z):
    gx, gz = np.asarray(x) - GRID["x_min"], np.asarray(z) - GRID["z_min"]
    ix = np.clip(np.floor(gx).astype(int), 0, BED.shape[1] - 2)
    iz = np.clip(np.floor(gz).astype(int), 0, BED.shape[0] - 2)
    u, v = np.clip(gx - ix, 0, 1), np.clip(gz - iz, 0, 1)
    y = (BED[iz, ix] * (1-u) + BED[iz, ix+1] * u) * (1-v)
    y += (BED[iz+1, ix] * (1-u) + BED[iz+1, ix+1] * u) * v
    return np.where((gx >= 0) & (gx < BED.shape[1]-1) & (gz >= 0) & (gz < BED.shape[0]-1), y, -45.0)


def place(local_xyz, origin, yaw):
    x, y, z = local_xyz
    c, s = math.cos(yaw), math.sin(yaw)
    return (origin[0] + c*x + s*z, origin[1] + y, origin[2] - s*x + c*z)


def poly(local_bounds, origin, yaw):
    lo, hi = local_bounds
    return [place((x, 0, z), origin, yaw)[::2]
            for x, z in [(lo[0], lo[2]), (hi[0], lo[2]), (hi[0], hi[2]), (lo[0], hi[2])]]


def bed_range(local_bounds, origin, yaw):
    lo, hi = local_bounds
    pts = np.array([place((a, 0, b), origin, yaw)
                    for a in np.linspace(lo[0], hi[0], 9) for b in np.linspace(lo[2], hi[2], 9)])
    ys = bed(pts[:, 0], pts[:, 2])
    return [float(ys.min()), float(ys.max())]


def road_points(road):
    return [p[::2] for p in road["points"]]


def segments(points):
    return zip(points, points[1:])


def closest(pt, roads):
    p = np.array(pt, float)
    best = (math.inf, None, None, None)
    for name, width, points in roads:
        for a, b in segments(points):
            a, b = np.array(a), np.array(b)
            delta = b - a
            t = np.clip((p - a) @ delta / (delta @ delta), 0, 1)
            tie = a + t * delta
            distance = float(np.linalg.norm(tie - p))
            if distance < best[0]:
                best = distance, name, tie.tolist(), width
    return best


def axes_gap(a, b):
    """Conservative separating-axis clearance for two oriented envelopes."""
    a, b = np.asarray(a), np.asarray(b)
    gaps = []
    for rectangle in (a, b):
        for edge in (rectangle[1] - rectangle[0], rectangle[3] - rectangle[0]):
            normal = edge / np.linalg.norm(edge)
            pa, pb = a @ normal, b @ normal
            gaps.append(max(pa.min() - pb.max(), pb.min() - pa.max()))
    return float(max(gaps))


def round_tree(value):
    if isinstance(value, dict):
        return {k: round_tree(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [round_tree(x) for x in value]
    if isinstance(value, (float, np.floating)):
        return round(float(value), 3)
    return value


town_roads = [(k, r["halfWidth"], road_points(r)) for k, r in ROAD_OLD.items() if k in TOWN_ROADS]
town_roads += [(k, 1.2, pts) for k, pts in PLAN["town_new_lanes"].items()]
old_roads = [(k, r["halfWidth"], road_points(r)) for k, r in ROAD_OLD.items()]
BUILDINGS = []
for key, rec in SURVEY["buildings"].items():
    if key not in LEGACY and key not in SPECS:
        continue
    spec = SPECS.get(key)
    old = rec["origin"]
    yaw = rec["yaw"]
    shapes = [s["local_bounds_m"] for s in rec["enabled_box_shapes"]
              if not (key == "cottage" and s["node"] == "Support_tabletop"
                      and s["local_bounds_m"][1][0] > 60)]
    if key == "cottage":
        # The cottage record contains detached outdoor retainers as well.
        # Only collision envelopes intersecting the house, porch and steps are counted here.
        shapes = [s for s in shapes if s[0][0] < 0.45 and s[1][0] > -13.15
                  and s[0][2] < 5.98 and s[1][2] > -7.75 and s[1][1] > 2.3]
    collision = (np.min([s[0] for s in shapes], axis=0).tolist(),
                 np.max([s[1] for s in shapes], axis=0).tolist())
    region = rec["region"]
    if spec:
        w, d = spec["size"]
        roof = [[-w/2-.27, collision[0][1], -d/2-.33],
                [w/2+.27, spec["wallHeight"] + spec["rise"] + .56, d/2+.55]]
    else:
        w = region["max"][0] - region["min"][0]
        d = region["max"][2] - region["min"][2]
        roof = [region["min"][:], region["max"][:]]
        roof[1][1] = region.get("rainRoofHeight", roof[1][1])
        overhang = region.get("rainRoofEaves", .3)
        for index in (0, 2):
            roof[0][index] -= overhang
            roof[1][index] += overhang
    envelope = [np.minimum(collision[0], roof[0]).tolist(), np.maximum(collision[1], roof[1]).tolist()]
    if key == "cottage":
        # The surveyed exterior steps extend out from the building collision boxes.
        envelope[1][2] = max(envelope[1][2], 5.83)
    footprint = [[-w/2, 0, -d/2], [w/2, 0, d/2]] if spec else [region["min"], region["max"]]
    old_poly = poly(envelope, old, yaw)
    move = PLAN["moves"].get(key)
    target_yaw = math.radians(move[2]) if move else yaw
    target_xz = move[:2] if move else old[::2]
    range_y = bed_range(envelope, [target_xz[0], 0, target_xz[1]], target_yaw)
    support_y = bed_range(footprint, [target_xz[0], 0, target_xz[1]], target_yaw)
    target_y = support_y[1] + (.10 if spec else .08) if move else old[1]
    target = [target_xz[0], target_y, target_xz[1]]
    new_poly = poly(envelope, target, target_yaw)
    if key in LEGACY:
        label, use, anchor = LEGACY[key]
        local_entry = ANCHORS[key + ".entry"]["local"]
        entry_type = "真实门"
    else:
        label = spec["label"]
        use = USES.get(spec["use"], spec["use"])
        if spec.get("interior"):
            local_entry = [0, .018, d/2-.14]
            entry_type = "真实门"
            anchor = "真实门洞、室内和固定物件"
            if key == "saltwind_tide_hall":
                anchor += "；bay_fisher / residentMarker、固定灯"
            else:
                anchor += "；原渔人停靠点对应新的镇内凹位（S2 定位）"
        else:
            local_entry = [0, 0, d/2]
            entry_type = "外观正面"
            anchor = "保留建筑稳定 ID 与立面，提议门前街道节点"
            if key in ("saltwind_fish_shop", "stone_steps_repair", "sea_glass_studio"):
                anchor += "；保留蓝图公共节点引用"
    old_entry, target_entry = place(local_entry, old, yaw), place(local_entry, target, target_yaw)
    # The network ties are planning centerlines; the actual threshold stays in its local template.
    old_front = place((local_entry[0], 0, envelope[1][2]+.3), old, yaw)
    target_front = place((local_entry[0], 0, envelope[1][2]+.3), target, target_yaw)
    old_tie = closest(old_front[::2], old_roads)[1:3]
    new_tie = closest(target_front[::2], town_roads if key != "cottage" else old_roads)[1:3]
    if key == "cottage":
        old_tie = new_tie = ("coast_walk", [-5.95, 4.12])
    elif key == "harbor_reading_room":
        old_tie = ("headland_promenade", spec["entry"][::2])
    elif key == "saltwind_tide_hall":
        old_tie = new_tie = ("saltwind_commute", [-30, -187])
    if move:
        zone, reason = move[3:5]
    elif key == "cottage":
        zone, reason = "私人小屋", "保留成熟小屋、院落、门窗、猫和私人海景"
    else:
        zone, reason = BASE["districts"][spec["district"]], "保留已建镇区原地块与功能"
    if not move:
        new_tie = old_tie
    BUILDINGS.append(dict(id=key, label=label, use=use, entry_type=entry_type, zone=zone,
                          moved=bool(move), old=old, target=target, yaw=[yaw, target_yaw], anchor=anchor,
                          footprint=[w, d], envelopes=[old_poly, new_poly], collision=collision,
                          outer=envelope, entries=[old_entry, target_entry], ties=[old_tie, new_tie],
                          existing_footing_bed_y=rec.get("footing_ground_y"), surveyed_lot_bed_y=range_y,
                          target_support_bottom=(range_y[0]-.2 if move else rec.get("footing_bottom_y")),
                          reason=reason))

BUILDINGS.sort(key=lambda b: (b["id"] != "cottage", not b["moved"], b["id"]))
BY_ID = {b["id"]: b for b in BUILDINGS}
for n, b in enumerate(BUILDINGS, 1):
    b["number"] = n

assert len(BUILDINGS) == 26 and sum(b["moved"] for b in BUILDINGS) == 10
assert len([b for b in BUILDINGS if b["entry_type"] == "真实门"]) == 5
assert sum(bool(spec.get("center")) for spec in SPECS.values()) == 15
assert len({spec["form"] for spec in SPECS.values()}) == 6

for b in (b for b in BUILDINGS if b["moved"]):
    envelope = b["envelopes"][1]
    min_gap, other = min((axes_gap(envelope, c["envelopes"][1]), c["id"]) for c in BUILDINGS if c != b)
    assert min_gap > 1.05, (b["id"], other, min_gap)
    assert b["surveyed_lot_bed_y"][0] > WATER + 5, b["id"]
    b["neighbor_clearance"] = [other, min_gap]
    # Town road clearance is the sampled centerline-to-oriented-rectangle lower margin
    # relative to the deck edge. Add a half-sample allowance for curvature/discretization.
    a, d, _, c = np.array(envelope)
    u, v = (d-a)/np.linalg.norm(d-a), (c-a)/np.linalg.norm(c-a)
    lengths = np.linalg.norm(d-a), np.linalg.norm(c-a)
    best = (math.inf, None)
    for name, width, line in town_roads:
        for p, q in segments(line):
            pts = np.linspace(p, q, math.ceil(math.dist(p, q)/.15)+1) - a
            pu, pv = pts @ u, pts @ v
            du = np.maximum(np.maximum(-pu, pu-lengths[0]), 0)
            dv = np.maximum(np.maximum(-pv, pv-lengths[1]), 0)
            best = min(best, (float(np.hypot(du, dv).min())-width-.075, name))
    assert best[0] > .08, (b["id"], best)
    b["road_edge_clearance"] = [best[1], best[0]]

existing_main = ROAD_OLD["saltwind_commute"]["points"]
exit_index = min(range(len(existing_main)), key=lambda i: math.dist(existing_main[i][::2], [-30, -187]))
gate_index = min(range(len(existing_main)), key=lambda i: math.dist(existing_main[i][::2], PLAN["town_gate_xz"]))
main_new_xz = PLAN["transit_link_xz"][:-1] + [item[::2] for item in existing_main[:exit_index]]
main_new_xz += PLAN["tide_hall_arrival_xz"]
walk_length = sum(math.dist(a, b) for a, b in segments(main_new_xz))
assert 200 <= walk_length <= 350
gate_length = sum(math.dist(a,b) for a,b in segments(PLAN["transit_link_xz"][:-1]
                  + [p[::2] for p in existing_main[:gate_index+1]]))
town_link_bed_range = []
for name, line in PLAN["town_new_lanes"].items():
    samples = np.concatenate([np.linspace(a, b, math.ceil(math.dist(a,b)/.4)+1) for a,b in segments(line)])
    ys = bed(samples[:,0], samples[:,1])
    steps = np.linalg.norm(np.diff(samples,axis=0),axis=1)
    changes = np.abs(np.diff(ys))
    raw_grade = (changes[steps > .01]/steps[steps > .01]).max()
    town_link_bed_range.append({"route":name,"length_m":sum(math.dist(a,b) for a,b in segments(line)),
                                "bed_y_min_max":[float(ys.min()),float(ys.max())],"max_raw_bed_slope":float(raw_grade)})


def put(draw, xy, value, size=21, color=INK, bold=False, anchor=None):
    draw.text(xy, value, fill=color, font=font(size, bold), anchor=anchor)


def title(draw, name, detail):
    put(draw, (40, 30), "海下拾光  /  G23-R01    S1 · 总平面决策", 20, TEAL, True)
    put(draw, (40, 58), name, 43, INK, True)
    put(draw, (42, 118), detail, 20, MUTED)


def map_panel(page, bounds, frame):
    x0, z0, x1, z1 = bounds
    px, py, scale = frame
    width, height = round((x1-x0)*scale), round((z1-z0)*scale)
    xx, zz = np.meshgrid(np.linspace(x0, x1, width), np.linspace(z0, z1, height))
    yy = bed(xx, zz)
    anchors = [-20, -3, WATER, .05, 2.5, 6, 11]
    palette = [(82,133,150), (129,171,171), (168,196,188), (221,212,179),
               (198,204,153), (167,190,143), (123,158,121)]
    rgb = np.stack([np.interp(yy, anchors, [c[i] for c in palette]) for i in range(3)], axis=-1)
    contours = (np.floor(yy/.999) != np.floor(np.roll(yy, 1, axis=0)/.999))
    contours |= (np.floor(yy/.999) != np.floor(np.roll(yy, 1, axis=1)/.999))
    contours[0,:] = contours[:,0] = False
    rgb[contours & (yy > WATER)] *= .89
    page.paste(Image.fromarray(np.uint8(rgb)), (px, py))
    drawing = ImageDraw.Draw(page)
    def t(pt):
        return (px + (pt[0]-x0)*scale, py + (pt[1]-z0)*scale)
    for x in range(math.ceil(x0/10)*10, x1+1, 10):
        a, b = t((x,z0)), t((x,z1))
        drawing.line([a,b], fill="#a5aea3", width=1)
        put(drawing, (a[0]+3, a[1]+3), str(x), 12)
    for z in range(math.ceil(z0/10)*10, z1+1, 10):
        a,b = t((x0,z)),t((x1,z))
        drawing.line([a,b], fill="#a5aea3", width=1)
        put(drawing, (a[0]+3,a[1]+3), str(z), 12)
    drawing.rectangle([px, py, px+width-1, py+height-1], outline=INK, width=1)
    return drawing, t


def line(draw, t, points, color, width, dash=False):
    points = list(map(t, points))
    if not dash:
        draw.line(points, fill=color, width=width, joint="curve")
        return
    for a,b in segments(points):
        size = math.dist(a,b)
        for start in range(0, int(size), 12):
            p,q = start/size,min(start+6,size)/size
            draw.line([(a[0]+(b[0]-a[0])*s,a[1]+(b[1]-a[1])*s) for s in (p,q)],
                      fill=color,width=width)


def dot(draw, at, label, fill, radius=10):
    x,y = at
    draw.ellipse((x-radius,y-radius,x+radius,y+radius), fill=fill, outline=BG, width=1)
    put(draw,(x,y),label, 11 if radius > 8 else 9, BG, True, "mm")


def label(draw, t, at, value, color=INK, size=16):
    x,y = t(at)
    draw.text((x,y),value,font=font(size,True),fill=color,stroke_width=3,stroke_fill=BG)


def scale_bar(draw, xy, metres, scale):
    x,y = xy
    for i,color in enumerate((INK,BG)):
        draw.rectangle([x+i*metres*scale/2,y,x+(i+1)*metres*scale/2,y+7],fill=color,outline=INK)
    put(draw,(x,y+11),f"0       {metres} m", 15)


def paint_buildings(draw, t, mode, numbers=False):
    for b in BUILDINGS:
        if mode == "home" and b["old"][2] < -80:
            continue
        if mode == "town" and b["target"][2] > -130:
            continue
        if mode == "home" and not b["moved"] and b["id"] != "cottage":
            continue
        if mode == "overview" and b["moved"]:
            draw.polygon(list(map(t,b["envelopes"][0])),outline=OLD,width=1)
        i = int(mode != "home")
        color = OLD if mode == "home" and b["moved"] else MOVE if b["moved"] else TEAL
        corners = list(map(t,b["envelopes"][i]))
        if mode == "home" and b["moved"]:
            draw.polygon(corners, outline=OLD, width=2)
        else:
            draw.polygon(corners,fill=color,outline=INK,width=1)
        if numbers:
            at = (b["old"] if mode == "home" else b["target"])[::2]
            dot(draw,t(at),f'{b["number"]:02}',color,11)
            if mode == "town" and b["moved"]:
                entry = b["entries"][1][::2]
                line(draw,t,[entry,b["ties"][1][1]],"#fff1bc",2)
                x,y = t(entry)
                draw.ellipse((x-3,y-3,x+3,y+3),fill="#fff1bc")


def make_plan():
    page = Image.new("RGB",(1500,1380),BG)
    draw = ImageDraw.Draw(page)
    title(draw,"从私人小屋到盐风街","G23 v3 原生高程底图  ·  1 m 采样 / 陆地等高距约 1 m  ·  X 东，-Z 北")
    overview = (-64,-238,36,22)
    d,t = map_panel(page,overview,(40,160,4.45))
    line(d,t,main_new_xz,TEAL,5)
    line(d,t,PLAN["berth_corridor_xz"],BLUE,3)
    line(d,t,PLAN["shore_walk_xz"],"#fff5c7",3,dash=True)
    line(d,t,[*PLAN["home_outline_xz"],PLAN["home_outline_xz"][0]],"#d6f2cf",2,dash=True)
    paint_buildings(d,t,"overview")
    label(d,t,(-24,-230),"盐风街 · 25 栋")
    label(d,t,(-37,-153),"进入镇区")
    label(d,t,(-31,-116),"风铃坡")
    label(d,t,(-23,-63),"自然过渡")
    label(d,t,(6,-24),"原泊位",BLUE)
    label(d,t,(-32,12),"私人小屋")
    scale_bar(d,(64,1258),20,4.45)
    put(d,(403,179),"↑ 北",19,INK,True)
    put(d,(526,164),"01  私人小屋与原泊位",29,INK,True)
    put(d,(526,203),"建议私人边界与港务清单由负责人确认",17,MUTED)
    a,u = map_panel(page,(-34,-48,38,21),(525,230,6.7))
    line(a,u,[*PLAN["home_outline_xz"],PLAN["home_outline_xz"][0]],"#f7ffe1",3,dash=True)
    line(a,u,PLAN["transit_link_xz"],TEAL,4)
    line(a,u,PLAN["berth_corridor_xz"],BLUE,4)
    line(a,u,PLAN["public_shore_branch_xz"],BLUE,2,dash=True)
    line(a,u,PLAN["shore_walk_xz"],"#fff0b6",4)
    paint_buildings(a,u,"home",True)
    for label_text,coord in [("自用小屋",[-12,13]),("自然潮岸",[7,8]),("原艇位",[19,-25]),
                             ("原灯塔",[14,-36]),("往风铃坡",[-29,-22])]:
        label(a,u,coord,label_text)
    lighthouse = SURVEY["transit"][0]["at"][::2]
    dot(a,u(lighthouse),"灯",BLUE,8)
    dot(a,u(SURVEY["transit"][2]["at"][::2]),"艇",BLUE,8)
    scale_bar(a,(550,656),10,6.7)
    put(a,(1045,235),"HOME",20,TEAL,True)
    for i,s in enumerate(["01 小屋及院落原地保留","黄线是自然潮岸和赶海接口","白虚线是私人边界提案","","COAST / HARBOR","","蓝实线保留自用泊位通路","蓝虚线保留灯塔观景支线","酒红空框是腾退的 10 栋旧址","","TRANSIT","","绿线是步行主线与未来骑行走廊","家门及泊位短支线保留步行尺度"]):
        put(a,(1045,268+i*29),s,17,MUTED, i in (4,10))
    put(a,(526,720),"02  盐风街镇区及北坊扩展",29,INK,True)
    put(a,(526,756),f"家门至潮讯站 {walk_length:.1f} m（平面设计线）  ·  至镇口 {gate_length:.1f} m",17,MUTED)
    e,v = map_panel(page,(-61,-233,1,-153),(525,787,6.5))
    for name,width,route in town_roads:
        if name == "saltwind_commute":
            route = [p for p in route if p[1] <= -153]
        line(e,v,route,TEAL if name=="saltwind_commute" else "#eeeacc",max(2,round(width*2.8)),
             dash=name in PLAN["town_new_lanes"])
    paint_buildings(e,v,"town",True)
    label(e,v,(-55,-227),"风铃里北巷")
    label(e,v,(-8,-229),"北坊")
    label(e,v,(-48,-156),"镇口")
    scale_bar(e,(544,1269),10,6.5)
    put(e,(960,788),"建筑编号对应迁移清单",22,INK,True)
    for i,b in enumerate(BUILDINGS[1:]):
        col,row = divmod(i,13)
        put(e,(960+260*col,831+31*row),f'{b["number"]:02}  {b["label"]}',17,MOVE if b["moved"] else TEAL)
    put(e,(960,1255),"橙色 · 迁入     深绿 · 保留     浅黄虚线 · 新支巷",17,INK,True)
    put(e,(42,1340),"测绘基线  5e73adbe / 2ee641be     |     标高基准  水线 Y = 0.034 m     |     S1 仅供负责人确认",18,MUTED)
    page.save(OUT/"site-plan.png",optimize=True)


def camera_rays(pose, width, height):
    origin, target = map(np.array, pose)
    forward = target - origin
    forward /= np.linalg.norm(forward)
    right = np.cross(forward, (0, 1, 0))
    right /= np.linalg.norm(right)
    up = np.cross(right, forward)
    xx, yy = np.meshgrid(np.linspace(-1, 1, width), np.linspace(1, -1, height))
    fov = math.tan(math.radians(SURVEY["fov_vertical_deg"])/2)
    rays = forward + xx[...,None] * right * fov * (width/height) + yy[...,None] * up * fov
    return origin, rays


def land_view(origin, rays):
    shape = rays.shape[:2]
    depth = np.full(shape, np.inf)
    pixels = np.tile(np.array([206,220,217],np.uint8), (*shape,1))
    for t in np.r_[np.arange(.15, 24, .38), np.arange(24, 76, 1), np.arange(76, 270, 2)]:
        py = origin[1] + t*rays[...,1]
        px, pz = origin[0] + t*rays[...,0], origin[2] + t*rays[...,2]
        terrain = bed(px,pz)
        mask = (t < depth) & (py <= np.maximum(WATER,terrain))
        if not mask.any():
            continue
        on_land = mask & (terrain > WATER)
        depth[mask] = t
        pixels[mask] = [107,156,176]
        factor = np.clip((terrain - bed(px+.7,pz-.5))*.15 + 1.0, .73, 1.12)
        factor *= 1.0 - np.clip(t/850,0,.3)
        pixels[on_land] = np.uint8(factor[on_land,None]*np.array([175,188,141]))
    return depth,pixels


def shape_depth(origin,rays,base,yaw,lo,hi):
    c,s = math.cos(yaw),math.sin(yaw)
    dx,dy,dz = origin - base
    o = np.array([c*dx-s*dz,dy,s*dx+c*dz])
    rx,ry,rz = np.moveaxis(rays,-1,0)
    vec = np.stack((c*rx-s*rz,ry,s*rx+c*rz),axis=-1)
    vec[np.abs(vec)<1e-9] = 1e-9
    a,b = (np.array(lo)-o)/vec,(np.array(hi)-o)/vec
    near = np.minimum(a,b).max(axis=-1)
    far = np.maximum(a,b).min(axis=-1)
    return np.where((near>=0) & (near<=far),near,np.inf)


def make_view_comparison():
    page = Image.new("RGB",(1470,1880),BG)
    draw = ImageDraw.Draw(page)
    title(draw,"小屋、海窗、露台与返港","左侧为当前 v3 Metal 实机固定机位  ·  右侧为同机位方案体块与实测地形")
    width,height = 672,378
    names = ["01  门口向外", "02  海窗", "03  露台向湾", "04  返港接近"]
    observations = {}
    for i,(name,pose) in enumerate(SURVEY["views"].items()):
        y = 155+i*421
        put(draw,(40,y),names[i],22,INK,True)
        put(draw,(756,y),"迁移后 · 分析示意",19,TEAL,True)
        with Image.open(EVIDENCE/(name+".jpg")) as actual:
            page.paste(actual.resize((width,height),Image.Resampling.LANCZOS),(40,y+31))
        origin,rays = camera_rays(pose,width,height)
        terrain_depth,pixels = land_view(origin,rays)
        observed = {}
        for version in (0,1):
            depth = terrain_depth.copy()
            color = pixels.copy()
            obj_map = np.zeros(rays.shape[:2],int)
            for b in BUILDINGS:
                if i in (0,1) and b["id"] == "cottage":
                    continue
                at = b["target"] if version else b["old"]
                lo,hi = [list(bounds) for bounds in b["outer"]]
                # Clip foundations for the height-and-visibility study.
                lo[1] = 2.45 if b["id"] == "cottage" else 0
                if b["id"] == "cottage":
                    lo[0], hi[0], hi[2] = -12.85, 0.0, 0.0
                distance = shape_depth(origin,rays,np.array(at),b["yaw"][version],lo,hi)
                mask = distance < depth
                depth[mask] = distance[mask]
                obj_map[mask] = b["number"]
                color[mask] = [221,123,69] if b["moved"] else [64,94,90]
            for id,at,lo,hi in [
                ("beacon",SURVEY["transit"][0]["at"],[-1.7,0,-1.7],[1.7,9.5,1.7]),
                ("wharf",[10.55,-.78,-23.8],[-4.00,0,-.5],[4.00,1.2,.5]),
                ("dinghy",SURVEY["transit"][2]["at"],[-1.35,-.38,-.55],[1.35,.48,.55]),
            ]:
                distance = shape_depth(origin,rays,np.array(at),0,lo,hi)
                mask = distance < depth
                depth[mask] = distance[mask]
                obj_map[mask] = 0
                color[mask] = [236,225,173] if id=="beacon" else [46,112,143]
            observed["proposed" if version else "current"] = {
                b["id"]: int(np.count_nonzero(obj_map == b["number"])) for b in BUILDINGS
                if b["id"]!="cottage" and np.any(obj_map == b["number"])
            }
            if version == 1:
                preview = Image.fromarray(color)
                annotation = ImageDraw.Draw(preview)
                put(annotation,(17,14),"规划体块   /   示意地表",17,INK,True)
                items = [("小屋 / 镇区保留体块","#405e5a"),("十栋迁入体块",MOVE),("灯塔 / 原泊位","#2e708f")]
                for n,(legend,fill) in enumerate(items):
                    annotation.rectangle((17,310+n*18,27,320+n*18),fill=fill)
                    put(annotation,(34,307+n*18),legend,13,INK)
                page.paste(preview,(756,y+31))
        observations[name] = observed
    put(draw,(42,1840),"体块分析省略门窗、植被、屋顶曲面、天气及原材质。右图用于判断用地与遮挡，实际体验在 S2 后由负责人试玩。",17,MUTED)
    page.save(OUT/"view-comparison.jpg",quality=91,subsampling=0,optimize=True)
    return observations


def xyz_string(values):
    return "(" + ", ".join(f"{value:.2f}" for value in values) + ")"


def write_inventory():
    with (OUT/"relocation.csv").open("w",newline="",encoding="utf-8-sig") as stream:
        writer=csv.writer(stream, lineterminator="\n")
        writer.writerow(["编号","稳定ID","名称","用途","动作","现状XYZ(m)","拟议XYZ(m)","现状+拟议朝向角(°)",
                         "入口或外观正面","现状门点XYZ(m)","拟议门点XYZ(m)","现状道路与XZ",
                         "拟议道路与XZ","锚点","本体宽深(m)","旧碰撞局部XYZ包络(m)",
                         "包含出挑的拟议外包矩形XZ(m)","拟议地块高程带(m)","拟议基础底Y(m)","分区","理由"])
        for b in BUILDINGS:
            writer.writerow([b["number"],b["id"],b["label"],b["use"],"迁移" if b["moved"] else "保留",
                             xyz_string(b["old"]),xyz_string(b["target"]),xyz_string(list(map(math.degrees,b["yaw"]))),
                             b["entry_type"],*map(xyz_string,b["entries"]),
                             *(f"{road} {xyz_string(xz)}" for road,xz in b["ties"]),b["anchor"],
                             xyz_string(b["footprint"])," ~ ".join(map(xyz_string,b["collision"])),
                             " ".join(map(xyz_string,b["envelopes"][1])),xyz_string(b["surveyed_lot_bed_y"]),
                             "" if b["target_support_bottom"] is None else f'{b["target_support_bottom"]:.2f}',
                             b["zone"],b["reason"]])
    lines = [
        "# R01 S1 · 26 栋迁移清单", "",
        "坐标为 X、Y、Z（单位 m），−Z 向北。粗体「迁移」表示 S1 提案。迁入标高由实测格网推定。",
        "「正面」仅定位外观建筑的临街面。真实门标注的是模板门点，街道接入另列。完整碰撞和朝向见 CSV。",
        "",
        "| 编号与建筑 | 稳定 ID | 用途 / 动作 | 现状 → 拟议 XYZ（m） | 入口与街道接入 | 分区、理由及继承锚点 |",
        "|---|---|---|---|---|---|",
    ]
    for b in BUILDINGS:
        moved = b["moved"]
        road,xz = b["ties"][1]
        end = f'{b["entry_type"]} {xyz_string(b["entries"][0])}'
        if moved:
            end += f' → {xyz_string(b["entries"][1])}'
        end += f'；{road} {xyz_string(xz)}'
        coords = xyz_string(b["old"])
        if moved:
            coords += " → " + xyz_string(b["target"])
        action = "**迁移**" if moved else "原地"
        lines.append(f'| {b["number"]:02} {b["label"]} | `{b["id"]}` | {b["use"]} / {action} | {coords} | '
                     f'{end} | {b["zone"]}，{b["reason"]}。{b["anchor"]} |')
    (OUT/"RELOCATION.md").write_text("\n".join(lines)+"\n")


if __name__ == "__main__":
    make_plan()
    observations = make_view_comparison()
    write_inventory()
    report = {
        "scope": "S1 analytical proposal on a frozen native 1 m survey; no new world loaded",
        "candidate_route_length_plan_m": walk_length, "route_to_town_gate_plan_m": gate_length,
        "candidate_route_xz": main_new_xz, "new_lanes_bed_profile":town_link_bed_range,
        "visibility_sample_pixels_by_building": observations, "buildings": BUILDINGS,
    }
    (EVIDENCE/"layout-analysis.json").write_text(json.dumps(round_tree(report),ensure_ascii=False,indent=2)+"\n")
