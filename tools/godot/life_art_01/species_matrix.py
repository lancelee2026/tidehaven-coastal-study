"""Summarize actual surface bindings from the supervised seven-phase census."""
import argparse
from collections import defaultdict
import csv
import gzip
import json
from pathlib import Path
import re


def read(path):
    data = path.read_bytes()
    return json.loads(gzip.decompress(data) if path.suffix == ".gz" else data)


REEF = "godot/assets/reef/"
G25 = REEF + "g25_sea_life_licenses.json"
G26 = REEF + "g26_reef_habitat_licenses.json"
HISTORY = [
    ("pacific-herring", "太平洋鲱鱼", "CC0", REEF + "LICENSES.md"),
    ("crown-conch", "冠螺", "Smithsonian CC0", REEF + "LICENSES.md"),
    ("spiky-cucumber", "刺参", "ffish.asia / floraZia CC0", REEF + "LICENSES.md"),
    ("scallop", "扇贝", "Tyler Jackson CC BY 4.0", REEF + "LICENSES.md"),
    ("mudflat-crab", "礁岸泥蟹", "ffish.asia / floraZia，按历史 CC BY 4.0 署名", REEF + "LICENSES.md"),
    ("moon-jelly", "海月水母", "项目原创 CC0", REEF + "LICENSES.md"),
    ("sea-turtle", "海龟", "Grab3D CC0", G25),
    ("common-octopus", "普通章鱼", "Innerscene CC0", G25),
    ("bubble-anemone", "泡尖海葵", "项目原创 CC0", G25),
    ("garden-eel", "斑点花园鳗", "项目原创 CC0", G25),
    ("blue-tang", "蓝吊", "World Fish CC0", G26),
    ("clownfish", "小丑鱼", "Grab3D CC0", G26),
    ("sand-star", "砂海星", "ffish.asia / floraZia CC0", G26),
    ("pencil-urchin", "铅笔海胆", "Emily Hauf / PRI CC0", G26),
    ("corals", "鹿角／脑珊瑚", "程序原创 CC0；历史扫描依各源 CC0 或 CC BY 4.0", REEF+"LICENSES.md"),
    ("plants", "鳗草与海带", "项目原创 CC0", REEF+"LICENSES.md"),
    ("dolphin", "宽吻海豚", "Grab3D CC0", REEF+"g34b/provenance.json"),
    ("whale", "座头鲸", "Grab3D CC0", REEF+"g34b/provenance.json"),
    ("copperband", "铜带蝶鱼", "Dsanchez13 CC BY 4.0", REEF+"g34b/provenance.json"),
    ("ezo-abalone", "皱纹盘鲍", "ffish.asia / floraZia CC0", REEF+"g34b/provenance.json"),
    ("associated", "历史配套体系", "按各来源", "docs/engine/CAPABILITY_REGISTER.md"),
]
EXTRA = [
    ("barnacles", "藤壶生态装饰", "项目原创 CC0", REEF+"LICENSES.md"),
    ("land-forage", "岸上可采螺、蛤与海玻璃摆件变体", "现行项目自有道具，未新增授权", "godot/assets/town/LICENSES.md"),
]
LOOKUP = {r[0]:r for r in HISTORY + EXTRA}
CATEGORIES = {
    "pacific-herring":"野生观察，残舱鱼为原有活动生态，无新增采集身份",
    "crown-conch":"原礁区采集 reef_conch；岸上道具单列",
    "spiky-cucumber":"原礁区采集 reef_cucumber",
    "scallop":"原礁区采集 reef_scallop；单个记录可能含上下两瓣",
    "mudflat-crab":"原 G21 感知及捕捉、G34-B 钻沙状态保留",
    "ezo-abalone":"G34-C 同一附岩观察、E 捕捞与原稳定 ID",
    "dolphin":"观察", "whale":"观察", "copperband":"观察",
    "plants":"植物和栖息地", "corals":"珊瑚栖息地", "barnacles":"装饰生态",
    "land-forage":"陆上可采道具，非活体；可能包含海玻璃",
}


def classify(zone, name, path, src, shader):
    if zone == "forage":
        if "/Forage_" in path or "coastal_forage_props" in src:
            return "land-forage"
        for label, key in [("conch","crown-conch"),("cucumber","spiky-cucumber"),("scallop","scallop")]:
            if name.lower() == label:
                return key
    if name.startswith("abalone_") or "/g34b_abalone" in path.lower():
        return "ezo-abalone"
    if name.startswith("butterfly_"):
        return "copperband"
    if name.startswith(("whale_","dolphin_")):
        return name.split("_")[0]
    if "herring" in (name+src+shader).lower() or (zone=="reef-legacy" and name.startswith("School_")):
        return "pacific-herring"
    if re.search("sandstar|sandseastar|sand_star",name+src,re.I):
        return "sand-star"
    if re.search("pencil.?urchin",name+src,re.I):
        return "pencil-urchin"
    for key, pattern in [
        ("mudflat-crab","reef_crab|mudflat-crab"),
        ("moon-jelly","moon_jelly"),
        ("sea-turtle","reef_turtle"),
        ("common-octopus","reef_octopus"),
        ("bubble-anemone","reef_anemone"),
        ("garden-eel","reef_eel|reef_burrow"),
        ("blue-tang","BlueTangSchools"),
        ("clownfish","ClownfishClusters"),
        ("barnacles","Barnacles"),
        ("plants","reef_foliage|Seagrass|Kelp"),
        ("corals","Coral|reef_brain_coral"),
    ]:
        if re.search(pattern,name+shader,re.I):
            return key
    if zone=="reef-legacy" and name.startswith("Plant_"):
        return "corals" if shader=="branching" else "plants"
    return ""


def semantic(material):
    if material.get("class")=="StandardMaterial3D":
        return {"albedo":"sRGB","normal":"linear tangent if enabled","roughnessTexture":"linear",
                "metallicTexture":"linear","ao":"linear","uv":"Godot UV + authored transform"}
    name=material.get("shader","")
    if not name.startswith("res://"):
        return {}
    path=Path("godot")/name.removeprefix("res://")
    if not path.is_file():
        return {}
    shader=path.read_text()
    return {"sampling":{m[0]:("sRGB" if "source_color" in m[1] else "linear/data")
             for m in re.findall(r"uniform sampler2D (\w+)\s*([^;]*);",shader)},
            "opticsInclude":"reef_optics.gdshaderinc" in shader,
            "transmissionCall":"reef_water_transmission(" in shader,
            "uv":"Runtime UV; shader with optional authored V flip" if ("flip_v" in shader or "1.0 - UV.y" in shader or
                "1.0-UV.y" in shader) else "Runtime Godot UV / procedural coordinates as declared",
            "renderMode":re.findall(r"render_mode ([^;]+);",shader)[:1]}


def label_for(node):
    name=node["name"]
    if name.startswith("@"):
        return name.split("@")[1]
    return re.sub(r"_?\d+$","",name)


def status(key, zone, material, visible):
    shader=material.get("shader","")
    if (key=="pacific-herring" or key in ("sand-star","pencil-urchin")) and zone=="g28":
        return "A03_WRONG_PROP_OVERRIDE" if "wreck_barnacle_prop" in shader else "RESTORED_TEXTURE_AND_OPTICS"
    if key in ("crown-conch","spiky-cucumber") and zone=="forage":
        return "TEXTURE_BOUND_NO_REEF_OPTICS" if not shader else "PRESERVED_TEXTURE_WITH_REEF_OPTICS"
    return "CONTROL_OR_INHERITED" if visible else "MOUNTED_NOT_VISIBLE"


def summarize(run):
    variants={}
    for phase, phase_data in run["audit"].items():
        for zone, meshes in phase_data["zones"].items():
            for node in meshes:
                asset=run["meshes"][node["mesh"]]
                for index, bindings in enumerate(node["surfaces"]):
                    original, per_surface, active=(run["materials"].get(x,{}) for x in bindings)
                    shader=active.get("shader",active.get("name",""))
                    key=classify(zone,node["name"],node["path"],asset["source"],shader)
                    if not key:
                        continue
                    identity=(key,zone,label_for(node),asset["source"],asset["name"],index,
                              json.dumps(active,sort_keys=True),json.dumps(original,sort_keys=True),json.dumps(per_surface,sort_keys=True))
                    if identity not in variants:
                        ref=LOOKUP[key]
                        variants[identity]={"group":key,"species":ref[1],"rights":ref[2],"licenseFile":ref[3],"region":zone,
                            "variant":label_for(node),"asset":asset["source"] or ("reef-canyon-specimens.glb, restored conch tangents" if key=="crown-conch" else "Runtime procedural mesh"),
                            "mesh":asset["name"],"class":asset["class"],"surface":index,"channels":asset["surfaceArrays"][index],
                            "blendShapes":asset["blendShapes"],"distanceCullingMeters":node["range"],
                            "authored":original,"surfaceOverride":per_surface,"active":active,
                            "nodeOverride":run["materials"].get(node["override"],{}),"mapSemantics":semantic(active),
                            "observationalOrHarvestIdentity":CATEGORIES.get(key,"Existing ecological observation"),
                            "perPhase":{},"instancePathExamples":[],"forageSiteIDs":[],"visible":False}
                    row=variants[identity]
                    sample=row["perPhase"].setdefault(phase,{"bound":0,"visibleFlags":0})
                    sample["bound"]+=node["instanceCount"]
                    sample["visibleFlags"]+=node["instanceCount"] if node["visible"] else 0
                    row["visible"] |= node["visible"]
                    if len(row["instancePathExamples"]) < 4 and node["path"] not in row["instancePathExamples"]:
                        row["instancePathExamples"].append(node["path"])
                    if zone=="forage":
                        for item in phase_data["forage"]:
                            if ("/"+item["id"]+"/" in node["path"] or "/Forage_"+item["id"]+"/" in node["path"]) and item["id"] not in row["forageSiteIDs"]:
                                row["forageSiteIDs"].append(item["id"])
    for row in variants.values():
        row["finding"]=status(row["group"],row["region"],row["active"],row["visible"])
        if row["group"]=="pacific-herring" and row["region"]=="reef-legacy" and row["variant"].startswith("School"):
            row["finding"]="HIDDEN_G07_BAKED_SCHOOL_REPLACED_BY_LIVE_SCHOOL"
        row["maxVisibleInstanceFlags"]=max(x["visibleFlags"] for x in row["perPhase"].values())
    return list(variants.values())


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("off",type=Path)
    p.add_argument("on",type=Path)
    p.add_argument("folder",type=Path)
    args=p.parse_args()
    old,new=read(args.off),read(args.on)
    sets={"off":summarize(old),"on":summarize(new)}
    rows=[]
    for key,species,rights,source in HISTORY+EXTRA:
        off=[x for x in sets["off"] if x["group"]==key]
        on=[x for x in sets["on"] if x["group"]==key]
        condition=("MOUNTED_IN_CENSUS" if on else "SEPARATE_COMPANION_SYSTEM_NOT_A_SPECIES" if key=="associated" else "NOT_COVERED")
        rows.append({"group":key,"name":species,"rights":rights,"licenseSource":source,
                     "census":condition,"offSurfaceVariants":len(off),"onSurfaceVariants":len(on),
                     "seenZones":sorted({r["region"] for r in on})})
    out=args.folder
    data={"source":new["manifest"]["productionSourceSha"],"historicalSource":"bluetime@72c124f6d396ff4caee53944c37db42bcc63d807",
          "historicalTable":"docs/engine/CAPABILITY_REGISTER.md § TE-OCEAN-ENERGY-01 marine inheritance",
          "censusMethod":"Surface variants, not unique biological species or draws. Visible is Godot is_visible_in_tree, not occlusion/frustum proof. Batches retain authored instance counts. Phase counts must not be added across samples; different groups may represent multiple surfaces of one animal.",
          "provenanceBoundary":"Inspect current per-variant source and the linked license originals. Implicit physics, unmounted old fallback sectors, staging outside sampled stream cells and historic actions are not promoted to runtime verification.",
          "historicalReconciliation":rows,"variants":sets}
    (out/"species-matrix.json.gz").write_bytes(gzip.compress((json.dumps(data,ensure_ascii=False,indent=2)+"\n").encode(),mtime=0))
    with (out/"species-summary.csv").open("w",newline="") as f:
        writer=csv.DictWriter(f,lineterminator="\n",fieldnames=["group","name","rights","licenseSource","census","offSurfaceVariants","onSurfaceVariants","seenZones"])
        writer.writeheader()
        writer.writerows(rows)
    print(json.dumps({"historicalGroups":len(HISTORY),"mountedGroups":sum(r["census"]=="MOUNTED_IN_CENSUS" for r in rows),
                      "offVariants":len(sets["off"]),"onVariants":len(sets["on"])},ensure_ascii=False))


if __name__=="__main__":
    main()
