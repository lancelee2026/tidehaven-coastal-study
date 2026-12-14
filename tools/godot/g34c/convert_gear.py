"""Extract the approved single tank from two audited CC0 originals in Blender."""
import argparse
import hashlib
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

SOURCE_HASHES = {
    "scuba-tank-rack.glb": "394008b977f69d5efdf34d721c37a17f744cc6f8ca8a8e6f538c915a2e53b3f2",
    "dive-mask.glb": "d23c0439b3c732af4aeac381fda36efcb678cb44cac3e7cc3a25eb22452b8d5d",
}
# Sorted by rounded world bounds and vertex count, the green tank, boot,
# straps, valve, regulator, the two hoses and gauge from the audited original.
TANK_PARTS = {39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 62, 64}


def mesh_from_tank(obj):
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=0.00003)
    remaining = set(mesh.verts)
    parts = []
    while remaining:
        queue = [remaining.pop()]
        component = []
        while queue:
            vertex = queue.pop()
            component.append(vertex)
            for edge in vertex.link_edges:
                neighbor = edge.other_vert(vertex)
                if neighbor in remaining:
                    remaining.remove(neighbor)
                    queue.append(neighbor)
        points = [obj.matrix_world @ v.co for v in component]
        low = tuple(round(min(p[i] for p in points), 3) for i in range(3))
        high = tuple(round(max(p[i] for p in points), 3) for i in range(3))
        parts.append((low, high, len(component), component))
    assert len(parts) == 78
    parts.sort(key=lambda row: row[:3])
    discarded = [v for i, row in enumerate(parts) if i not in TANK_PARTS for v in row[-1]]
    bmesh.ops.delete(mesh, geom=discarded, context="VERTS")
    for vertex in mesh.verts:
        x, y, z = obj.matrix_world @ vertex.co
        vertex.co = Vector((x - .202, (y + .16) * .75, (z - .097) * .94))
    result = bpy.data.meshes.new("Single tank and regulator")
    mesh.to_mesh(result)
    mesh.free()
    for material in obj.data.materials:
        result.materials.append(material)
    tank = bpy.data.objects.new("TankAndRegulator", result)
    bpy.context.scene.collection.objects.link(tank)


def mesh_from_mask(obj, extent):
    matrix = obj.matrix_world.copy()
    obj.parent = None
    obj.matrix_world.identity()
    for vertex in obj.data.vertices:
        x, y, z = matrix @ vertex.co
        vertex.co = Vector(((x-extent[0])*.49-.12, (y-extent[1])*.49-.10, (z-extent[2])*.49+.016))
    obj.name = "MaskLens" if "glass" in obj.name else "MaskBody"


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("sources", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args(sys.argv[sys.argv.index("--") + 1:])
    for name, digest in SOURCE_HASHES.items():
        assert hashlib.sha256((args.sources / name).read_bytes()).hexdigest() == digest, name
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(args.sources / "scuba-tank-rack.glb"))
    original = list(bpy.context.scene.objects)
    mesh_from_tank(next(obj for obj in original if obj.type=="MESH"))
    for obj in original:
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=str(args.sources / "dive-mask.glb"))
    masks = [obj for obj in bpy.context.selected_objects if obj.type == "MESH"]
    if len(masks) != 2:
        masks = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name.startswith("dive-mask")]
    assert len(masks) == 2
    points = [obj.matrix_world @ Vector(corner) for obj in masks for corner in obj.bound_box]
    extent = [(min(p[i] for p in points)+max(p[i] for p in points))*.5 for i in range(2)]
    extent.append(min(p.z for p in points))
    for obj in masks:
        mesh_from_mask(obj, extent)
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.export_scene.gltf(filepath=str(args.output), export_format="GLB", export_image_format="JPEG",
                             export_animations=False, export_yup=True)

if __name__ == "__main__":
    main()
