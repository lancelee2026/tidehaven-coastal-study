import hashlib
import json
import os
import struct
from pathlib import Path

from PIL import Image, ImageChops, ImageOps

root = Path(__file__).resolve().parent
m = json.loads((root / "mpfb-direct-measurements.json").read_text())
roundtrip = json.loads((root / "mpfb-glb-roundtrip.json").read_text())
glb = root / "mpfb-dressed-proxy.glb"
raw = glb.read_bytes()
magic, version, size, length, chunk = struct.unpack_from("<4sIIII", raw)
assert (magic, version, size, chunk) == (b"glTF", 2, len(raw), 0x4e4f534a)
g = json.loads(raw[20:20+length])
shape = [n for n in g["nodes"] if "mesh" in n]
assert len(shape) == 5 and all(n.get("skin") == 0 for n in shape)
assert len(g["skins"]) == 1 and len(g["skins"][0]["joints"]) == roundtrip["bones"] == 53
assert all("translation" not in n and "rotation" not in n and "scale" not in n for n in shape)
assert all(n["name"] != "Icosphere" for n in g["nodes"])
primitives = [p for mesh in g["meshes"] for p in mesh["primitives"]]
assert all({"POSITION","NORMAL","TEXCOORD_0","JOINTS_0","WEIGHTS_0"} <= set(p["attributes"]) for p in primitives)
triangles = sum(g["accessors"][p["indices"]]["count"]//3 for p in primitives)
a = [g["accessors"][p["attributes"]["POSITION"]] for p in primitives]
# glTF exporter stores world-space positions with Y up and character front +Z in this file.
bbox = [
    [min(x["min"][0] for x in a), max(x["max"][0] for x in a)],
    [-max(x["max"][2] for x in a), -min(x["min"][2] for x in a)],
    [min(x["min"][1] for x in a), max(x["max"][1] for x in a)],
]
error = max(abs(x-y) for i,j in zip(bbox,m["dressed_bounds_m"]) for x,y in zip(i,j))
assert error < 0.001
assert roundtrip["bone_heads_max_axis_delta_m"] < 0.001
assert all(roundtrip["meshes"][node["name"]]["skinned"] for node in shape)

factory_importer = Path(os.environ["BLENDER_GLTF_IMPORTER_SOURCE"])
lines = factory_importer.read_text().splitlines()
(root/"blender-default-bone-helper-source.txt").write_text(
    f"{factory_importer}\n" + "".join(f"{i+1}: {lines[i]}\n" for i in range(148,173)))
images = {}
def get_im(name):
    p = root / "diagnostic-ortho" / (name + ".png")
    return p, Image.open(p).convert('RGB')

for name,v in m["views"].items():
    path, im = get_im(name)
    assert im.size == (640,640)
    background = im.getpixel((0,0))
    ch = ImageChops.difference(im,Image.new("RGB",im.size,background)).split()
    mask = ImageChops.lighter(ImageChops.lighter(ch[0],ch[1]),ch[2]).point(lambda x: 255 if x>4 else 0)
    bbox_px = mask.getbbox()
    extent = v["projected_bounds_normalized_lower_left"]
    expected = [extent[0][0]*640,(1-extent[1][1])*640,extent[0][1]*640,(1-extent[1][0])*640]
    assert max(abs(x-y) for x,y in zip(bbox_px,expected)) < 4
    border = [im.crop((0,0,640,24)),im.crop((0,616,640,640)),
              im.crop((0,0,24,640)),im.crop((616,0,640,640))]
    border_color_delta = max(max(abs(m-bg),abs(M-bg)) for p in border for (m,M),bg in zip(p.getextrema(), background))
    images[name] = {"sha256": hashlib.file_digest(path.open("rb"),"sha256").hexdigest(),
                    "portrait_bbox_px_threshold4": bbox_px, "projected_expected_px": expected,
                    "border_max_channel_difference": border_color_delta, "within_2_levels": border_color_delta <= 2, "background_rgb": background,
                    "resolution_px": list(im.size)}
left = get_im("left")[1]
right = get_im("right")[1]
flip_residual = ImageChops.difference(ImageOps.mirror(left),right)
# The camera matrices establish view provenance, and differences also have anatomical detail.
assert flip_residual.getbbox()
report = dict(file=glb.name, glb_sha256=hashlib.sha256(raw).hexdigest(), bytes=len(raw),
              glb_mesh_nodes=len(shape), skins=1, joints=53, triangles=triangles,
              images_embedded=len(g["images"]), bounds_xyz_m=bbox,
              bounds_max_axis_delta_m=error,
              blender_import_helper="Icosphere appears in Blender-created scene, absent from GLB; importer source adds it as a bone shape.",
              measured_images=images, mirrored_side_pixels_equal=False)
(root/"raw-glb-and-png-verification.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
