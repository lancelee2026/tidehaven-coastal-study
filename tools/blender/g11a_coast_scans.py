"""Rebuild the two onshore A8 scans from the inherited CC0 glTF sources."""
from collections import defaultdict
from pathlib import Path
import sys

if not (len(sys.argv) > 1 and sys.argv[1] == "--pack"):
    import bmesh
    import bpy
    from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
FILES = (
    ("coast-rocks-05", "coast_rocks_05", "Ledge", 3200, (4.026, 3.748, 1.323)),
    ("namaqualand-boulder-04", "namaqualand_boulder_04", "Boulder", 2700, (2.522, 2.480, 1.879)),
)


def close_surface_gaps(mesh):
    """Weld texture seams and fill small closed interior boundaries. Leave scan bases open."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.000015)
    z_min = min(vert.co.z for vert in bm.verts)
    z_max = max(vert.co.z for vert in bm.verts)
    edges = {edge for edge in bm.edges if edge.is_boundary}
    neighbors = defaultdict(list)
    for edge in edges:
        for vert in edge.verts:
            neighbors[vert].append(edge)

    holes = 0
    while edges:
        part = [edges.pop()]
        for edge in part:
            for vert in edge.verts:
                for neighbor in neighbors[vert]:
                    if neighbor in edges:
                        edges.remove(neighbor)
                        part.append(neighbor)
        points = {vert for edge in part for vert in edge.verts}
        if len(part) < 3 or len(part) > 64 or not all(len(neighbors[v]) == 2 for v in points):
            continue
        if min(v.co.z for v in points) < z_min + (z_max - z_min) * 0.16:
            continue
        fill = bmesh.ops.holes_fill(bm, edges=part, sides=64)
        holes += len(fill["faces"])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    return holes


def rebuild(source, label, budget, dimensions):
    existing = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(source))
    imported = set(bpy.data.objects) - existing
    obj, = [item for item in imported if item.type == "MESH"]
    mesh = obj.data.copy()
    mesh.transform(obj.matrix_world)
    for item in imported:
        bpy.data.objects.remove(item, do_unlink=True)
    holes = close_surface_gaps(mesh)
    lo = Vector(tuple(min(v.co[axis] for v in mesh.vertices) for axis in range(3)))
    hi = Vector(tuple(max(v.co[axis] for v in mesh.vertices) for axis in range(3)))
    origin = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    for vert in mesh.vertices:
        for axis in range(3):
            vert.co[axis] = (vert.co[axis] - origin[axis]) * dimensions[axis] / (hi[axis] - lo[axis])
    obj = bpy.data.objects.new(label, mesh)
    bpy.context.collection.objects.link(obj)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    if len(mesh.polygons) > budget:
        reduce_mesh = obj.modifiers.new("Preserve coastal silhouette", "DECIMATE")
        reduce_mesh.ratio = budget / len(mesh.polygons)
        bpy.ops.object.modifier_apply(modifier=reduce_mesh.name)
    for face in obj.data.polygons:
        face.use_smooth = True
    close_surface_gaps(obj.data)
    obj.select_set(False)
    obj.data.calc_loop_triangles()
    print(f"{label}: {len(obj.data.loop_triangles)} triangles, {holes} source surface fills")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    sources = Path(args[0]) if args else ROOT / "art/library/sources"
    output = Path(args[1]) if len(args) > 1 else Path("/tmp/tidehaven-coast-scans-master.glb")
    import tempfile
    for directory, name, label, budget, dimensions in FILES:
        rebuild(sources / directory / f"{name}.gltf", label, budget, dimensions)
    with tempfile.TemporaryDirectory(prefix="tidehaven-coast-maps-") as scratch:
        for material in bpy.data.materials:
            if material.node_tree is None:
                continue
            for node in material.node_tree.nodes:
                if node.type != "TEX_IMAGE" or node.image is None:
                    continue
                image = node.image
                width, height = image.size
                image.scale(round(width * 1024 / max(width, height)), round(height * 1024 / max(width, height)))
                file = Path(scratch) / (Path(image.name).stem + ".png")
                image.filepath_raw = str(file)
                image.file_format = "PNG"
                image.save()
                clean = bpy.data.images.load(str(file), check_existing=True)
                clean.colorspace_settings.name = image.colorspace_settings.name
                clean.pack()
                node.image = clean
        bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_image_format="AUTO")



def pack(master, output):
    """Keep geometry intact and store standard 1K lossless map data."""
    import io
    import json
    import struct
    from PIL import Image

    raw = master.read_bytes()
    length, = struct.unpack_from("<I", raw, 12)
    metadata = json.loads(raw[20:20 + length])
    source = memoryview(raw)[28 + length:]
    textures = {image["bufferView"]: image for image in metadata["images"]}
    buffer = bytearray()
    for index, view in enumerate(metadata["bufferViews"]):
        start = view.get("byteOffset", 0)
        stream = source[start:start + view["byteLength"]]
        if index in textures:
            with Image.open(io.BytesIO(stream)) as image:
                image = image.convert("RGB")
                image.thumbnail((1024, 1024), Image.Resampling.LANCZOS)
                encoded = io.BytesIO()
                image.save(encoded, format="PNG", optimize=True)
                stream = encoded.getvalue()
            textures[index]["mimeType"] = "image/png"
        view["byteOffset"] = len(buffer)
        view["byteLength"] = len(stream)
        buffer.extend(stream)
        buffer.extend(b"\0" * (-len(buffer) % 4))
    metadata["buffers"][0]["byteLength"] = len(buffer)
    document = json.dumps(metadata, separators=(",", ":")).encode("utf-8")
    document += b" " * (-len(document) % 4)
    with output.open("wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(document) + len(buffer)))
        file.write(struct.pack("<I4s", len(document), b"JSON"))
        file.write(document)
        file.write(struct.pack("<I4s", len(buffer), b"BIN\0"))
        file.write(buffer)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--pack":
        pack(Path(sys.argv[2]), ROOT / "godot/assets/town/g11a-coast-scans.glb")
    else:
        main()
