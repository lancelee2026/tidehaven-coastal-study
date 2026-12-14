"""Restore the processed BlueTime meshes, with pinned provenance and separate texture channels."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "g26"))
from extract_bluetime_habitat_assets import decode_model, pack_glb, parse_ts_const

COMMIT = "72c124f6d396ff4caee53944c37db42bcc63d807"
ROOT = Path(__file__).resolve().parents[3]
REEF = "studies/reef-canyon/"
TEXTURES = REEF + "wildlife-textures/"
CC0 = "https://creativecommons.org/publicdomain/zero/1.0/"
CC_BY = "https://creativecommons.org/licenses/by/4.0/"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def unpack(model):
    if isinstance(model["vertices"], int):
        return decode_model(model)
    values = model["vertices"]
    scales = model.get("scales", [1] * 8)
    rows = [tuple(v / s for v, s in zip(values[i:i + 8], scales)) for i in range(0, len(values), 8)]
    return [r[:3] for r in rows], [r[3:6] for r in rows], [r[6:] for r in rows], model["indices"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("history", type=Path, help="Existing BlueTime checkout")
    parser.add_argument("--output", type=Path, help="Write candidate assets (default: metadata only)")
    args = parser.parse_args()
    blobs = {}

    def read(path):
        ref = f"{COMMIT}:apps/blue-hour/{path}"
        raw = subprocess.check_output(["git", "-C", args.history, "show", ref])
        blob = subprocess.check_output(["git", "-C", args.history, "rev-parse", ref], text=True).strip()
        blobs[path] = {"gitBlob": blob, "sha256": sha(raw), "bytes": len(raw)}
        return raw

    if args.output:
        args.output.mkdir(parents=True, exist_ok=True)
    audited_path = REEF + "audited-models.ts"
    audited = parse_ts_const(read(audited_path).decode(), "auditedModels")
    whale_path = "src/art/whale.ts"
    dolphin_path = REEF + "wildlife-assets.ts"
    original = json.loads(read("art-source/AUDITED_ASSET_SOURCES.json"))
    art = {"dolphin": (dolphin_path, parse_ts_const(read(dolphin_path).decode(), "dolphinModel"),
                       ["dolphin-color.jpg", "dolphin-normal.jpg"], 71906, 1.0,
                       {"creator": "Grab3D", "url": "https://grab3d.com/models/animals/dolphin/", "license": CC0, "aiAssisted": True}),
           "whale": (whale_path, parse_ts_const(read(whale_path).decode(), "whaleArt"),
                     ["public/assets/textures/whale.jpg"], None, .70,
                     {"creator": "Grab3D", "url": "https://grab3d.com/models/animals/humpback-whale/", "license": CC0, "aiAssisted": True}),
           "butterfly": (audited_path, audited["butterfly"], ["butterfly-color.png", "butterfly-normal.jpg"], 3688, .43,
                         {**original["butterfly"], "licenseUrl": CC_BY}),
           "abalone": (audited_path, audited["abalone"], ["abalone-color.jpg"], 714210, 1.0,
                       {**original["abalone"], "licenseUrl": CC0})}
    manifests = ["docs/ART_ASSETS.md", "art-source/dolphin/LICENSE.txt", "art-source/dolphin/source-manifest.json",
                 "art-source/models/whale.gltf-source.json", "art-source/models/whale.glb",
                 "art-source/models/whale-0.jpg", "art-source/models/whale-1.jpg", "art-source/dolphin/dolphin.glb",
                 "art-source/models/manifest.json", REEF+"AUDITED_MODELS.json", REEF+"WILDLIFE_ASSETS.json",
                 REEF+"sea-life.ts", REEF+"shallow-life.ts", REEF+"open-water.ts", REEF+"catch-log.ts",
                 REEF+"ecology.ts", "src/render.ts", "src/audio.ts", "src/simulation.ts"]
    sources = {path:read(path) for path in manifests}

    def glb_triangles(data):
        doc = json.loads(data[20:20 + int.from_bytes(data[12:16], "little")])
        return sum(doc["accessors"][p["indices"]]["count"] // 3 for m in doc["meshes"] for p in m["primitives"])

    rows = {}
    for name,(path,model,textures,faces,scale,license_info) in art.items():
        p,n,uv,idx = unpack(model)
        bounds = [[min(axis),max(axis)] for axis in zip(*p)]
        if name == "whale":
            faces = glb_triangles(sources["art-source/models/whale.glb"])
        row = {"geometryPath":path,"sourceFaces":faces,"runtimeTriangles":len(idx)//3,
               "runtimeVertices":len(p),"localBoundsM":bounds,
               "scale":scale,"typicalXYZM":[(b-a)*scale for a,b in bounds],"license":license_info,"textures":{}}
        for i,texture in enumerate(textures):
            rel = texture if texture.startswith("public/") else TEXTURES+texture
            raw = read(rel)
            channel = "color" if i == 0 else "normal"
            with Image.open(io.BytesIO(raw)) as source:
                source_size = source.size
                image = source.convert("RGB")
                image.thumbnail((1024,1024))
                row["textures"][channel] = {"path":rel,"sourcePx":source_size,"runtimePx":image.size,
                                             "colorSpace":"sRGB" if i == 0 else "linear"}
                if args.output:
                    image.save(args.output/f"{name}-{channel}.webp", lossless=i == 1, quality=90, method=6)
        if args.output:
            pack_glb(name, p,n,[(u,1-v) for u,v in uv],idx,args.output/f"{name}.glb")
            row["outputs"] = {f.name:{"bytes":f.stat().st_size,"sha256":sha(f.read_bytes())}
                              for f in sorted(args.output.glob(f"{name}[.-]*")) if f.suffix in {".glb",".webp"}}
        rows[name]=row
    rows["crab"] = {"source":original["crab"],"runtimeTriangles":5382,"retained":{},
                   "behaviorPath":REEF+"shallow-life.ts"}
    for name in ("mudflat-crab.glb","crab-color.webp","g21_provenance.json"):
        p=ROOT/"godot/assets/reef"/name
        if p.exists():
            rows["crab"]["retained"][name]={"bytes":p.stat().st_size,"sha256":sha(p.read_bytes())}
    print(json.dumps({"blueTime":COMMIT,"species":rows,"pinnedBlobs":blobs}, ensure_ascii=False,indent=2))

if __name__ == "__main__":
    main()
