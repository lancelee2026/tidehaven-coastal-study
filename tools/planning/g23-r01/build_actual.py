#!/usr/bin/env python3
"""Produce the S2 site plan and relocation register from the native survey."""

import csv
import gzip
import json
import math
import numpy as np
from PIL import Image, ImageDraw

import build_plan as s1

EVIDENCE = s1.ROOT / "handoff/evidence/te-g23-r01-s2"
OUT = s1.OUT
with gzip.open(EVIDENCE / "native-survey.json.gz", "rt") as stream:
    native = json.load(stream)
assert native["grid"] == s1.GRID, "R01 site plan requires the unchanged surveyed terrain"
correction = json.loads((s1.WORLD / "coastal_town_g23_r01.json").read_text())

rows = []
for baseline in s1.BUILDINGS:
    id = baseline["id"]
    current = native["buildings"][id]
    origin, yaw = current["origin"], current["yaw"]
    old = baseline["old"]
    was_moved = id in correction["moves"]
    assert was_moved == (math.dist(origin,old) > 1.0), id
    bounds = baseline["outer"]
    if was_moved and id in ("cafe_wharf", "grocery_harbor"):
        foundation = next(shape for shape in current["enabled_box_shapes"]
                          if shape["surface"] == "floor" and
                          (shape["local_bounds_m"][1][0]-shape["local_bounds_m"][0][0]) > 7.5)
        bounds = [np.minimum(bounds[0],foundation["local_bounds_m"][0]).tolist(),
                  np.maximum(bounds[1],foundation["local_bounds_m"][1]).tolist()]
    old_entry_local = s1.place(np.array(baseline["entries"][0]) - np.array(old), (0,0,0), -baseline["yaw"][0])
    world_entry = s1.place(old_entry_local,origin,yaw)
    rows.append({"baseline":baseline,"origin":origin,"yaw":yaw,"entry":world_entry,
                 "envelope":s1.poly(bounds,origin,yaw),"moved":was_moved,"runtime":current})
assert len(rows)==26 and sum(row["moved"] for row in rows)==10

def draw_map():
    canvas = Image.new("RGB", (1460,1310),s1.BG)
    draw = ImageDraw.Draw(canvas)
    s1.put(draw,(44,30),"海下拾光  /  G23-R01 · S2 施工",22,s1.TEAL,True)
    s1.put(draw,(44,65),"私人小屋、风铃坡与盐风街",42,s1.INK,True)
    s1.put(draw,(46,123),"Godot 原生装配坐标 · 等高距约 1 m · X 东，-Z 北",20,s1.MUTED)
    overview = (-64,-237,35,22)
    d, to = s1.map_panel(canvas,overview,(44,167,4.25))
    for road in native["roads"]:
        style = s1.TEAL if road["id"]=="saltwind_commute" else "#f5edcc"
        s1.line(d,to,s1.road_points(road),style,4 if style==s1.TEAL else 2)
    for row in rows:
        d.polygon(list(map(to,row["envelope"])),fill=s1.MOVE if row["moved"] else s1.TEAL,outline=s1.INK)
    s1.line(d,to,[*s1.PLAN["home_outline_xz"],s1.PLAN["home_outline_xz"][0]],"#f7ffe1",3,True)
    s1.line(d,to,s1.PLAN["berth_corridor_xz"],s1.BLUE,3)
    s1.line(d,to,s1.PLAN["shore_walk_xz"],"#fff0b6",3)
    s1.label(d,to,(0,-226),"盐风街")
    s1.label(d,to,(-35,-149),"镇口渐入")
    s1.label(d,to,(-30,-114),"风铃坡")
    s1.label(d,to,(-26,-62),"自然通勤")
    s1.label(d,to,(14,-26),"原泊位",s1.BLUE)
    s1.label(d,to,(-23,11),"私人小屋")
    s1.scale_bar(d,(64,1217),20,4.25)
    s1.put(d,(403,184),"↑ 北",17,s1.INK,True)

    s1.put(d,(505,165),"01  小屋与自用泊位",27,s1.INK,True)
    d,u = s1.map_panel(canvas,(-28,-45,31,19),(505,205,6.5))
    for road in native["roads"]:
        points = [pt for pt in s1.road_points(road) if -44 <= pt[1] <= 19 and -28 <= pt[0] <= 31]
        if len(points)>1:
            style = s1.TEAL if road["id"]=="saltwind_commute" else "#f6edcc"
            s1.line(d,u,points,style,3)
    s1.line(d,u,[*s1.PLAN["home_outline_xz"],s1.PLAN["home_outline_xz"][0]],"#f7ffe1",2,True)
    s1.line(d,u,s1.PLAN["berth_corridor_xz"],s1.BLUE,3)
    for at,tag in [(native["transit"][0]["at"],"灯"),(native["transit"][2]["at"],"艇")]:
        s1.dot(d,u(at[::2]),tag,s1.BLUE)
    d.polygon(list(map(u,rows[0]["envelope"])),fill=s1.TEAL,outline=s1.INK)
    s1.scale_bar(d,(530,570),10,6.5)
    for i,line in enumerate(["院落与小屋保持原址","白色虚线是 36 × 29 m 私人规划范围","蓝线连接原栈桥及艇位","灯塔保留，近家不再有商业和住宅群","","原旧址的基础、旧读室支路和商牌退役"]):
        s1.put(d,(928,225+i*35),line,18,s1.MUTED)
    s1.put(d,(505,642),"02  现行盐风街装配",27,s1.INK,True)
    d,v = s1.map_panel(canvas,(-60,-232,-1,-153),(505,683,6.9))
    for road in native["roads"]:
        points = [pt for pt in s1.road_points(road) if -232 <= pt[1] <= -153]
        if len(points)>1:
            style = s1.TEAL if road["id"]=="saltwind_commute" else "#f6edcc"
            s1.line(d,v,points,style,max(3,round(road["halfWidth"]*3)))
    for row in rows[1:]:
        base = row["baseline"]
        color = s1.MOVE if row["moved"] else s1.TEAL
        d.polygon(list(map(v,row["envelope"])),fill=color,outline=s1.INK)
        s1.dot(d,v(row["origin"][::2]),f'{base["number"]:02}',color,10)
        spec=correction["moves"].get(base["id"],{})
        if "approach" in spec:
            s1.line(d,v,[row["entry"][::2],spec["approach"]["at"][::2]],"#fff0b6",2)
    s1.scale_bar(d,(519,1190),10,6.9)
    s1.label(d,v,(-53,-229),"北坊")
    s1.label(d,v,(-48,-155),"镇口")
    s1.put(d,(941,690),"橙色 · 迁入   深绿 · 原地保留",17,s1.INK,True)
    for i,row in enumerate(rows[1:]):
        number, label = row["baseline"]["number"],row["baseline"]["label"]
        col, y = divmod(i,13)
        s1.put(d,(941+231*col,733+y*30),f"{number:02}  {label}",17,s1.MOVE if row["moved"] else s1.TEAL)
    s1.put(d,(44,1270),"色带与等高线来自 1 m 原生地表格网，编号对应竣工清单",18,s1.MUTED)
    canvas.save(OUT/"actual-site-plan.png",optimize=True)

def write_register():
    output = ["# R01 S2 · 原生装配建筑清单", "",
              "本表记录 Godot S2 场景实际装配。X、Y、Z 为米，−Z 向北。近家小屋唯一，盐风街 25 栋。",
              "旧点来自冻结 G23 v3 测绘。三个受影响公共室内使用稳定门点，外观建筑以临街面记录。", "",
              "| 编号、建筑和稳定 ID | 动作 | v3 XYZ → S2 XYZ（m） | S2 偏航（°） | S2 门或正面 XYZ（m） |",
              "|---|---|---|---|---|"]
    with (OUT/"actual-relocation.csv").open("w",newline="",encoding="utf-8-sig") as stream:
        writer=csv.writer(stream,lineterminator="\n")
        writer.writerow(["编号","稳定 ID","建筑","动作","v3 XYZ (m)","S2 XYZ (m)","S2 yaw (deg)",
                         "S2 门或正面 XYZ (m)","实际包络 XZ (m)","G23 基础最低 Y (m)"])
        for row in rows:
            b=row["baseline"]
            action="迁入盐风街" if row["moved"] else "原地保留"
            old,final,door=[s1.xyz_string(vec) for vec in (b["old"],row["origin"],row["entry"])]
            yaw=f'{math.degrees(row["yaw"]):.1f}'
            writer.writerow([b["number"],b["id"],b["label"],action,old,final,yaw,door,
                             " ".join(map(s1.xyz_string,row["envelope"])),row["runtime"].get("footing_bottom_y","")])
            output.append(f'| {b["number"]:02} {b["label"]} / {b["id"]} | {action} | {old} → {final} | {yaw} | {door} |')
    (OUT/"ACTUAL-RELOCATION.md").write_text("\n".join(output)+"\n")

if __name__ == "__main__":
    draw_map()
    write_register()
