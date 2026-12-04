#!/usr/bin/env python3
"""Extract the licensed G07 herring and bake the historical tail wave into two morphs."""
import argparse
import json
import math
import struct
from pathlib import Path


def extract(source, output):
    blob = source.read_bytes()
    size = struct.unpack_from("<I", blob, 12)[0]
    original = json.loads(blob[20:20 + size])
    binary = memoryview(blob)[28 + size:]
    school = next(node for node in original["nodes"] if node["name"] == "School_0")
    primitive = original["meshes"][school["mesh"]]["primitives"][0]
    payload = bytearray()
    views = []
    accessors = []

    def accessor(raw, metadata, target):
        offset = len(payload)
        payload.extend(raw)
        payload.extend(bytes(-len(payload) % 4))
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(raw), "target": target})
        accessors.append(dict(metadata, bufferView=len(views)-1, byteOffset=0))
        return len(accessors)-1

    def copy(index):
        spec = original["accessors"][index]
        view = original["bufferViews"][spec["bufferView"]]
        start = view.get("byteOffset", 0)
        assert spec.get("byteOffset", 0) == 0 and "byteStride" not in view
        raw = binary[start:start + view["byteLength"]]
        return accessor(raw, {k: v for k, v in spec.items() if k != "bufferView"}, view["target"]), raw

    attributes = {}
    positions = normals = None
    for name, old_index in primitive["attributes"].items():
        attributes[name], raw = copy(old_index)
        if name == "POSITION":
            positions = list(struct.iter_unpack("<fff", raw))
        if name == "NORMAL":
            normals = list(struct.iter_unpack("<fff", raw))
    assert positions and normals and len(positions) == len(normals)
    indices, _ = copy(primitive["indices"])
    morphs = []
    for offset in (0.0, math.pi / 2.0):
        vertex_deltas, normal_deltas = [], []
        for (x, _, _), (nx, ny, nz) in zip(positions, normals):
            # Positive X points to the head. The stroke ramps along the tail.
            tail = max(0.0, -x)
            taper = tail ** 1.25
            wave = 7.1 * x + offset
            displacement = 0.20 * taper * math.sin(wave)
            slope = 0.20 * (-1.25 * tail ** .25 * math.sin(wave) + taper * 7.1 * math.cos(wave))
            vertex_deltas.append((0.0, 0.0, displacement))
            normal_deltas.append((-slope * nz, 0.0, 0.0))
        target = {}
        for name, values in (("POSITION", vertex_deltas), ("NORMAL", normal_deltas)):
            raw = b"".join(struct.pack("<fff", *vec) for vec in values)
            metadata = {"componentType": 5126, "count": len(values), "type": "VEC3"}
            if name == "POSITION":
                per_axis = list(zip(*values))
                metadata.update(min=[min(v) for v in per_axis], max=[max(v) for v in per_axis])
            target[name] = accessor(raw, metadata, 34962)
        morphs.append(target)

    pbr = original["materials"][primitive["material"]].copy()
    pbr = json.loads(json.dumps(pbr))
    pbr["pbrMetallicRoughness"]["baseColorTexture"]["index"] = 0
    # Silvery scales use the common specular/environment response.
    pbr["pbrMetallicRoughness"]["roughnessFactor"] = 0.42
    pbr["pbrMetallicRoughness"]["metallicFactor"] = 0.18
    gltf = {
        "asset": {"version": "2.0", "generator": "Tidehaven G15 licensed herring conversion"},
        "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [{"name": "PacificHerring", "mesh": 0}],
        "meshes": [{"name": "PacificHerring", "weights": [0, 0], "extras": {"targetNames": ["StrokeSin", "StrokeCos"]},
                    "primitives": [{"attributes": attributes, "indices": indices, "material": 0, "targets": morphs}]}],
        "materials": [pbr], "images": [{"uri": "herring-color.jpg"}],
        "textures": [{"source": 0}], "bufferViews": views, "accessors": accessors,
        "buffers": [{"byteLength": len(payload)}],
    }
    header = json.dumps(gltf, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    output.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(header) + len(payload))
                       + struct.pack("<I4s", len(header), b"JSON") + header
                       + struct.pack("<I4s", len(payload), b"BIN\x00") + payload)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("old_pack", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    extract(args.old_pack, args.output)
