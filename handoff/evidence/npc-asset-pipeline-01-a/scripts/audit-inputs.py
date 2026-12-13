import hashlib
import json
import os
import struct
import subprocess
from pathlib import Path

out = Path(__file__).resolve().parent
project = Path(os.environ["TIDEHAVEN_PRODUCTION_TREE"])
downloads = Path(os.environ["NPC_INPUTS_DIR"])
image = downloads / "LaoChen_TPose_front.png"
data = image.read_bytes()
width, height = struct.unpack_from(">II", data, 16)
landmarks = dict(top_of_hair_y=19, chin_y_approx=100, boot_sole_y=582,
                 fingertips_x=[76, 539], apron_hem_y=[421, 424],
                 apparent_wrist_y=[144, 145])
span = landmarks["fingertips_x"][1] - landmarks["fingertips_x"][0]
height_pixels = landmarks["boot_sole_y"] - landmarks["top_of_hair_y"]
original = dict(file=str(image), sha256=hashlib.sha256(data).hexdigest(),
                dimensions_px=[width,height], landmarks_px=landmarks,
                method="Manual approximate reads on supplied front image; origin top-left; hair and boots included.",
                span_px=span, height_px=height_pixels, span_over_height=span/height_pixels,
                body_heights_per_head=height_pixels/(landmarks["chin_y_approx"]-landmarks["top_of_hair_y"]),
                occluded_or_unavailable=["hip joints", "knee centres", "crotch and inseam",
                                         "hand/foot depth", "other viewpoints", "physical height"],
                backdrop="Gray gradient, floor grid and contact shadow visible.")
residents_dir = project / "godot/assets/residents"
sources = json.loads((residents_dir / "sources.json").read_text())
rocketbox = {}
for name, source in sources.items():
    f = residents_dir / f"{name}.glb"
    raw = f.read_bytes()
    magic, version, length, chunk_length, chunk_type = struct.unpack_from("<4sIIII", raw)
    assert (magic, version, length, chunk_type) == (b"glTF",2,len(raw),0x4e4f534a)
    glb = json.loads(raw[20:20+chunk_length])
    triangles = 0
    for mesh in glb["meshes"]:
        for prim in mesh["primitives"]:
            assert prim.get("mode", 4) == 4
            count = glb["accessors"][prim.get("indices",prim["attributes"]["POSITION"])]["count"]
            triangles += count//3
    sha = hashlib.sha256(raw).hexdigest()
    rocketbox[name] = dict(runtime_sha256=sha, hash_matches_manifest=sha==source["runtimeSHA256"],
                          pinned_source=source["source"], bytes=len(raw), triangles=triangles,
                          skins=[len(s["joints"]) for s in glb["skins"]],
                          animations=[a["name"] for a in glb["animations"]])
    assert rocketbox[name]["hash_matches_manifest"]
scan_paths = json.loads(os.environ.get("NPC_OPTIONAL_LOCAL_PROBES_JSON", "[]"))
scan = {key: (sorted(p.name for p in Path(key).iterdir()) if Path(key).is_dir() else None)
        for key in scan_paths}
listeners = {}
for port in (8188, 8000):
    p = subprocess.run(["curl","--max-time","2","-sS",f"http://127.0.0.1:{port}/system_stats","-o","/dev/null"],
                       capture_output=True, text=True)
    listeners[port] = [p.returncode,p.stderr.strip()]
lora = Path(os.environ["NPC_LOCAL_LORA_FILE"])
with lora.open("rb") as f:
    metadata_size = struct.unpack("<Q", f.read(8))[0]
    assert metadata_size < 2**22
    keys = [k for k in json.loads(f.read(metadata_size)) if k!="__metadata__"]
output = dict(original_image=original, rocketbox=rocketbox, paths=scan,
              system_stats_probes=listeners, safetensors=dict(path=str(lora), tensor_count=len(keys), key_sample=keys[:10]),
              imagegen_api_fields=["prompt","num_last_images_to_include","referenced_image_paths","transparent_background"],
              generation_requests_made=0)
(out / "inputs-and-tools.json").write_text(json.dumps(output, ensure_ascii=False, indent=2)+"\n")
print(json.dumps(rocketbox, indent=2))
