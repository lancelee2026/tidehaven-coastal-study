"""Bake in-place splits of the approved shoulders from the R0 Godot mesh export.

No package dependencies. The output stores XYZ, the matching original face IDs,
and a baseline face fingerprint, so a layout change cannot silently reuse the edits.
"""
import argparse
import gzip
import json
import math
from pathlib import Path

COAST = "coast_walk"
COMMUTE = "saltwind_commute"
SHOULDER = "/GradedVerge"
APPROVED = (2.4, 4.9, -8.35, -6.50)
COAST_BLEND = (2.44, 3.74, -8.33, -6.80)
LOWER_OVERLAP = (2.41, 2.57, -6.67, -6.51)
EPSILON = 1e-9


def rect(bounds):
    min_x, max_x, min_z, max_z = bounds
    return [lambda p: p[0] - min_x, lambda p: max_x - p[0],
            lambda p: p[2] - min_z, lambda p: max_z - p[2]]


def split(polygon, signed):
    inside, outside = [], []
    for start, end in zip(polygon, polygon[1:] + polygon[:1]):
        a, b = signed(start), signed(end)
        if a >= -EPSILON:
            inside.append(start)
        if a <= EPSILON:
            outside.append(start)
        if (a < -EPSILON and b > EPSILON) or (b < -EPSILON and a > EPSILON):
            crossing = tuple(v + (w - v) * a / (a - b) for v, w in zip(start, end))
            inside.append(crossing)
            outside.append(crossing)
    return inside, outside


def partition(polygon, planes):
    outside = []
    for plane in planes:
        polygon, remainder = split(polygon, plane)
        if len(remainder) >= 3:
            outside.append(remainder)
        if len(polygon) < 3:
            return [], outside
    return polygon, outside


def cross(a, b, p):
    return (b[0] - a[0]) * (p[2] - a[2]) - (b[2] - a[2]) * (p[0] - a[0])


def triangle_planes(vertices):
    side = math.copysign(1, cross(*vertices))
    return [lambda p, a=a, b=b: side * cross(a, b, p)
            for a, b in zip(vertices, vertices[1:] + vertices[:1])]


def deck_height(vertices, p):
    a, b, c = vertices
    denominator = cross(a, b, c)
    s = cross(b, c, p) / denominator
    t = cross(c, a, p) / denominator
    return s * a[1] + t * b[1] + (1 - s - t) * c[1]


def triangles(polygon):
    for i in range(1, len(polygon) - 1):
        a, b, c = polygon[0], polygon[i], polygon[i + 1]
        if abs(cross(a, b, c)) > 1e-8:
            yield [a, b, c]


def subdivide(polygon, splits):
    cells = [polygon]
    for plane in splits:
        next_cells = []
        for cell in cells:
            left, right = split(cell, plane)
            if len(left) >= 3:
                next_cells.append(left)
            if len(right) >= 3:
                next_cells.append(right)
        cells = next_cells
    return cells


def smooth(unit):
    t = min(1.0, max(0.0, unit))
    return t * t * (3.0 - 2.0 * t)


def shape(vertex):
    x, y, z, u = vertex
    a, b, c, d = COAST_BLEND
    fade = smooth(min((z - c) / .39, (d - z) / .26, (x - a) / .24, (b - x) / .24))
    shoulder_band = smooth((u - .025) / .125) * smooth((.66 - u) / .21)
    # Keep the inner shoulder's connection to the frozen coast deck (u = 0).
    return x, y - .066 * fade * shoulder_band, z, u


def project_into_deck(triangle, decks):
    remaining = [triangle]
    result = []
    for deck in decks:
        unmatched = []
        for polygon in remaining:
            overlap, rest = partition(polygon, triangle_planes(deck))
            if not list(triangles(overlap)):
                unmatched.append(polygon)
                continue
            unmatched.extend(rest)
            # The upper edge cuts at the true plane intersection, with the
            # original road as the only walkable support over the cut.
            kept, _ = split(overlap, lambda p: p[1] - deck_height(deck, p))
            result.extend(triangles(kept))
        remaining = unmatched
    for polygon in remaining:
        result.extend(triangles(polygon))
    return result


def source_faces(node):
    return {index: [(*xyz, uv[0]) for xyz, _normal, uv in corners]
            for index, corners in node["localTriangles"]}


def coast_patch(faces, decks):
    result = {}
    cuts = [lambda p: p[2] + 8.10, lambda p: p[3] - .17]
    for index, face in faces.items():
        if not all(c[0] < 4.08 for c in face):
            continue  # Edit only the landward shoulder, west of the coast deck.
        interior, exterior = partition(face, rect(COAST_BLEND))
        if not list(triangles(interior)):
            continue
        changed = [tri for cell in exterior for tri in triangles(cell)]
        for cell in subdivide(interior, cuts):
            for triangle in triangles([shape(v) for v in cell]):
                changed.extend(project_into_deck(triangle, decks))
        result[index] = changed
    return result


def lower_patch(faces, upper_faces):
    result = {}
    for index, face in faces.items():
        overlap, exterior = partition(face, rect(LOWER_OVERLAP))
        area = sum(abs(cross(*tri)) for tri in triangles(overlap))
        if area < EPSILON:
            continue
        covered = 0.0
        for upper in upper_faces.values():
            region, _ = partition(overlap, triangle_planes(upper))
            for tri in triangles(region):
                assert all(deck_height(upper, v) - v[1] > .045 for v in tri)
                covered += abs(cross(*tri))
        assert abs(covered - area) < 1e-7, (index, covered, area)
        result[index] = [tri for cell in exterior for tri in triangles(cell)]
    return result


def write_patch(path, meshes, patches):
    with path.open("w") as out:
        out.write("# Generated by tools/godot/env_art_01_r01/bake_shoulder.py from the R0 mesh survey.\n")
        out.write("# Each integer is an original GradedVerge triangle index. Each Vector3 is a replacement corner.\n")
        for key, road, patch in patches:
            out.write(f'const {key}_HASH := "{meshes[road + SHOULDER]["renderHash"]}"\n')
            out.write(f"const {key} := {{\n")
            for index, faces in patch.items():
                out.write(f"\t{index}: [\n")
                for face in faces:
                    for v in face:
                        x, y, z = v[:3]
                        out.write(f"\t\tVector3({x:.9f}, {y:.9f}, {z:.9f}),\n")
                out.write("\t],\n")
            out.write("}\n" if key == "COMMUTE" else "}\n\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    data = args.report.read_bytes()
    if args.report.suffix == ".gz":
        data = gzip.decompress(data)
    meshes = json.loads(data)["geometry"]["meshes"]
    coast = source_faces(meshes[COAST + SHOULDER])
    commute = source_faces(meshes[COMMUTE + SHOULDER])
    deck = source_faces(meshes[COMMUTE])
    allowed_decks = [deck[i] for i in (2, 3, 4, 5)]
    patches = [
        ("COAST", COAST, coast_patch(coast, allowed_decks)),
        ("COMMUTE", COMMUTE, lower_patch(commute, coast)),
    ]
    for key, road, patch in patches:
        assert patch
        for index, faces in patch.items():
            source = (coast if road == COAST else commute)[index]
            for face in faces:
                assert cross(*face) * cross(*source) > 0
                for p in face:
                    if abs(deck_height(source, p) - p[1]) > 1e-6:
                        assert all(edge(p) >= -EPSILON for edge in rect(APPROVED))
        print(key, "originals", len(patch), "replacements", sum(map(len, patch.values())))
    write_patch(args.output, meshes, patches)


if __name__ == "__main__":
    main()
