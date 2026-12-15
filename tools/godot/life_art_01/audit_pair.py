"""Independently compare active runtime material and rendering traces."""
import collections
import csv
import gzip
import json
import statistics
from pathlib import Path
import sys

DYNAMIC_PARAMS = {"waterline","solar_weight","sun_direction","tail_cycle","sim_time"}
NEW_SHADER = "res://shaders/reef_life_surface.gdshader"
G28_ORIGINAL_COLOR = {
    "PencilUrchin":"res://assets/reef/urchin_albedo_cc0.webp",
    "SandSeaStar":"res://assets/reef/star_albedo_cc0.webp",
    "PacificHerring":"res://assets/reef/herring-color.jpg",
}


def read(path):
    path=Path(path)
    raw=path.read_bytes()
    return json.loads(gzip.decompress(raw) if path.suffix==".gz" else raw)


def material(doc, key):
    row=doc["materials"].get(key,{})
    return {**row,"parameters":{k:v for k,v in row.get("parameters",{}).items() if k not in DYNAMIC_PARAMS}}


def signature(doc,node):
    return {"mesh":doc["meshes"][node["mesh"]],"count":node["instanceCount"],
            "surfaces":[[material(doc,k) for k in row] for row in node["surfaces"]],
            "range":node["range"],"instanceColors":node["instanceColors"]}


def quarry(doc, phase, zone):
    return doc["audit"][phase]["zones"][zone]


def compact_textures(row):
    return {k:v for k,v in row.get("parameters",{}).items() if isinstance(v,dict) and "source" in v}


def stat_delta(left, right):
    a,b=left["readings"],right["readings"]
    fields=("drawCalls","triangles","nodeCount","resourceCount","vramMiB")
    return {k:{"offMin":min(r[k] for r in a),"onMin":min(r[k] for r in b),
        "offMedian":statistics.median(r[k] for r in a),"onMedian":statistics.median(r[k] for r in b),
        "offMax":max(r[k] for r in a),"onMax":max(r[k] for r in b),
        "peakDelta":max(r[k] for r in b)-max(r[k] for r in a)} for k in fields}


def analyze(off,on,old,legacy,development_dir):
    targets=[]
    props=[]
    old_hold=quarry(old,"wreck","g28")
    for index,(before,after) in enumerate(zip(quarry(off,"wreck","g28"),quarry(on,"wreck","g28"),strict=True)):
        off_desc=signature(off,before); on_desc=signature(on,after)
        active=on_desc["surfaces"][0][-1]
        matching=off_desc["mesh"]==on_desc["mesh"] and off_desc["count"]==on_desc["count"]
        if active.get("shader")==NEW_SHADER:
            authored=on_desc["surfaces"][0][0]
            tex=compact_textures(active)
            targets.append({"index":index,"identity":after["path"],"meshSame":matching,"onVisibleTree":after["visible"],
                "motionAnchorStable":before["path"]==after["path"],"textures":tex,"authoredAlbedo":authored.get("albedo"),
                "originalG28Color":G28_ORIGINAL_COLOR[after["name"]],
                "restoredG28Albedo":G28_ORIGINAL_COLOR[after["name"]]==tex.get("body_color",{}).get("source"),
                "sourceMesh":on_desc["mesh"],"offMatchesHistorical":off_desc==signature(old,old_hold[index])})
        else:
            props.append({"identity":after["path"],"matchingGeometryAndBinding":off_desc==on_desc,
                          "shader":active.get("shader")})
    forage={}
    controls={}
    for zone in ("g26","g34b","a02","forage"):
        l=quarry(off,"reef-close",zone)
        r=quarry(on,"reef-close",zone)
        records=[]
        for before,after in zip(l,r):
            sig1,sig2=signature(off,before),signature(on,after)
            a,b=sig1["surfaces"][0][-1],sig2["surfaces"][0][-1]
            if b.get("shader")==NEW_SHADER:
                tex=compact_textures(b)
                forage.setdefault(after["name"],[]).append({"position":after["position"],"meshSame":sig1["mesh"]==sig2["mesh"],
                    "albedoPreserved":a.get("albedo")==tex.get("body_color"),
                    "normalPreserved":a.get("normal",{})==tex.get("normal_tex",{}),
                    "roughnessOff":a.get("roughness"),"roughnessOn":b["parameters"].get("roughness_val"),
                    "metallicOff":a.get("metallic"),"metallicOn":b["parameters"].get("metallic_val"),
                    "boundSamplers":tex})
            else:
                records.append({"node":after["name"],"same":sig1==sig2})
        controls[zone]={"offNodes":len(l),"onNodes":len(r),"nonTarget":len(records),
                        "differences":[row for row in records if not row["same"]]}
    pose_keys=("eye","look","fov","weather","exposure","depth","underwaterEnv","actualPlayerCamera","scuba")
    views={label:{"cameraKeysMatch":all(on["views"][label][k]==off["views"][label][k] for k in pose_keys),
                 "metrics":stat_delta(off["views"][label],on["views"][label])}
           for label in sorted(on["views"].keys() & off["views"].keys())}
    issues=read(development_dir/"species-matrix.json.gz")
    summary=list(csv.DictReader((development_dir/"species-summary.csv").open()))
    anchors=lambda d:sorted((x["id"],x["item"],x["pos"]) for x in d["audit"]["reef-close"]["forage"])
    fish_fields=("anchor","phase","speed","radiusX","radiusZ","scale","name")
    fish=lambda d:[[row[k] for k in fish_fields] for row in d["wreckAgents"]]
    return {"hold":{"affected":targets,"unchangedPropCandidates":props,"witness12":len(targets)==12,
             "witness77":len(props)==77 and all(r["matchingGeometryAndBinding"] for r in props),
             "fishMotionParametersSame":fish(off)==fish(on)},
            "nearReef":forage,"nearReefControls":controls,"forageAnchorsSame":anchors(off)==anchors(on),
            "frameVaryingUniformsExcludedFromMaterialIdentity":sorted(DYNAMIC_PARAMS),
            "legacyG34COff":{"candidateBindings":legacy["manifest"]["lifeBindings"],"checks":legacy["checks"]},
            "viewDeltas":views,"matrixAudit":{"definition":issues["censusMethod"],"variants":{k:len(v) for k,v in issues["variants"].items()},
             "summaryRows":len(summary),"mounted":sum(r["census"]=="MOUNTED_IN_CENSUS" for r in summary),
             "representativeRows":summary[:5],"historicalSource":issues["historicalSource"]}}


if __name__=="__main__":
    off,on,old,legacy,dev=sys.argv[1:]
    print(json.dumps(analyze(read(off),read(on),read(old),read(legacy),Path(dev)),ensure_ascii=False,indent=2))
