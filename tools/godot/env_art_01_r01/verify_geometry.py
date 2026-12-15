"""Compare actual Godot mesh and collision traces from the isolated R01 runs."""
import json
import math
import sys
from collections import defaultdict
from pathlib import Path

from shapely.geometry import Point, Polygon, box
from shapely import get_coordinates
from shapely.ops import unary_union


def triangles(node):
    return [[tuple(vertex[0]) for vertex in tri] for _, tri in node["localTriangles"]]


def footprint(tri):
    return Polygon([(x, z) for x, _, z in tri])


def y_at(tri, x, z):
    (ax, ay, az), (bx, by, bz), (cx, cy, cz) = tri
    det = (bx-ax)*(cz-az)-(cx-ax)*(bz-az)
    wb = ((x-ax)*(cz-az)-(z-az)*(cx-ax))/det
    wc = ((bx-ax)*(z-az)-(bz-az)*(x-ax))/det
    return ay+wb*(by-ay)+wc*(cy-ay)


def sample_set(before, after, draw):
    rows = []
    max_error, missing, outsider = 0, 0, 0
    for (x,z,old), (_,_,new) in zip(before,after,strict=True):
        query = Point(x,z)
        for hit in new:
            name = next((k for k in draw if k.endswith("/GradedVerge") and k+"/" in hit["body"]), None)
            if name is None:
                continue
            visible = [y_at(t,x,z) for t,p in draw[name] if p.distance(query) < 1e-5]
            if visible:
                max_error = max(max_error,min(abs(y-hit["at"][1]) for y in visible))
            else:
                missing += 1
        if old and new:
            delta = new[0]["at"][1]-old[0]["at"][1]
            rows.append(delta)
            if x <= 2.4 or x >= 4.9 or z <= -8.35 or z >= -6.5:
                outsider = max(outsider,abs(delta))
    return {"points":len(before),"lostTopHits":sum(bool(a[2]) and not b[2] for a,b in zip(before,after)),
            "fewerLayerHits":sum(len(a[2])>len(b[2]) for a,b in zip(before,after)),
            "largestSurfaceDropM":-min(rows,default=0),"maxExternalOrBoundaryChangeM":outsider,
            "maxMeshRayHeightErrorM":max_error,"shoulderRayHitsWithoutMeshProjection":missing,
            "maxRaySlopeDegrees":max((math.degrees(math.acos(max(-1,min(1,h["normal"][1]))))
                for _,_,hits in after for h in hits), default=None)}


def topology(old, new):
    keys = {tuple(sorted(t)) for t in old}
    changed = [t for t in new if tuple(sorted(t)) not in keys]
    shapes = [footprint(t) for t in changed]
    edges = defaultdict(list)
    for tri in changed:
        for p,q in zip(tri,tri[1:]+tri[:1]):
            order = sorted(((p[0],p[2],p[1]),(q[0],q[2],q[1])))
            edges[tuple(tuple(round(v,5) for v in pt[:2]) for pt in order)].append([pt[-1] for pt in order])
    duplicate = len(new)-len({tuple(sorted(t)) for t in new})
    new_faces = {tuple(sorted(t)) for t in changed}
    new_polygons = [(t,footprint(t)) for t in new]
    overlaps = [pa.intersection(pb).area for i,(a,pa) in enumerate(new_polygons)
                for b,pb in new_polygons[i+1:]
                if tuple(sorted(a)) in new_faces or tuple(sorted(b)) in new_faces]
    min_area = min((p.area for p in shapes),default=None)
    inverted = sum((q[0]-p[0])*(r[2]-p[2])-(q[2]-p[2])*(r[0]-p[0]) <= 0 for p,q,r in changed)
    return {"changedTriangleCount":len(changed),"identicalTriangleDuplicates":duplicate,
            "minChangedProjectedAreaM2":min_area,"maxSameBodyProjectedOverlapM2":max(overlaps,default=0),"nonUpwardNewFaces":inverted,
            "maxCoincidentEdgeEndpointDeltaM":max((abs(a-b) for lists in edges.values() if len(lists)==2
                for a,b in zip(*lists)),default=0),
            "triangleAreaOutsideEnvelopeM2":unary_union(shapes).difference(box(2.4,-8.35,4.9,-6.5)).area}


def unchanged_surface_outside(old, new):
    envelope = box(2.4,-8.35,4.9,-6.5)
    before = [(t,footprint(t).difference(envelope)) for t in old if footprint(t).area > 0]
    after = [(t,footprint(t).difference(envelope)) for t in new if footprint(t).area > 0]
    before = [(t,p) for t,p in before if p.area > 1e-12]
    after = [(t,p) for t,p in after if p.area > 1e-12]
    old_union = unary_union([p for _,p in before])
    new_union = unary_union([p for _,p in after])
    height_delta = 0.0
    for current,current_polygon in after:
        for prior,prior_polygon in before:
            overlap = current_polygon.intersection(prior_polygon)
            if overlap.area > 1e-12:
                for x,z in get_coordinates(overlap):
                    height_delta = max(height_delta,abs(y_at(current,x,z)-y_at(prior,x,z)))
    return {"projectedSymmetricDifferenceM2":old_union.symmetric_difference(new_union).area,
            "maxHeightDeltaAtOutsideIntersectionVerticesM":height_delta}


def t_junction_check(mesh):
    vertices = set(p for tri in mesh for p in tri)
    edges = {tuple(sorted((a,b))) for tri in mesh for a,b in zip(tri,tri[1:]+tri[:1])}
    count = 0
    delta = 0.0
    for a,b in edges:
        dx, dz = b[0]-a[0], b[2]-a[2]
        length2 = dx*dx+dz*dz
        if length2 < 1e-12:
            continue
        for x,y,z in vertices:
            u = ((x-a[0])*dx+(z-a[2])*dz)/length2
            if 1e-4 < u < 1-1e-4 and math.hypot(x-a[0]-u*dx,z-a[2]-u*dz)<2e-6:
                count += 1
                delta = max(delta,abs(y-a[1]-u*(b[1]-a[1])))
    return {"projectedTJunctionContacts":count,"maxHeightDeltaM":delta}


def vertex_channels(node):
    points = defaultdict(list)
    for _, face in node["localTriangles"]:
        for position, normal, uv in face:
            points[tuple(round(x,5) for x in position)].append((normal,uv))
    return {"maxUvDeltaAtCoincidentVertices":max((math.dist(a[1],b[1]) for group in points.values() for a in group for b in group),default=0),
            "maxNormalDeltaAtCoincidentVertices":max((math.dist(a[0],b[0]) for group in points.values() for a in group for b in group),default=0)}


def run(before, after, a0, historic):
    old=before["geometry"]["meshes"]
    new=after["geometry"]["meshes"]
    draw={name:[(tri,footprint(tri)) for tri in triangles(node) if footprint(tri).area > 0] for name,node in new.items()}
    commute="saltwind_commute/GradedVerge"
    coast="coast_walk/GradedVerge"
    union=lambda tris:unary_union([footprint(t) for t in tris])
    removed=union(triangles(old[commute])).difference(union(triangles(new[commute])))
    under=union(triangles(new[coast]))
    coverage=removed.difference(under)
    output={"geometry":{}, "saltwindDeletedProjectionM2":removed.area,"uncoveredByFinalCoastShoulderM2":coverage.area,
            "uncoveredBounds":list(coverage.bounds) if not coverage.is_empty else [],
            "sampleSets":{k:sample_set(before["geometry"][k],after["geometry"][k],draw)
                for k in ("grid63","dense336","border50mm","saltwindSeam8mm")},
            "structures":after["geometry"]["mountTopology"],
            "protectedComparable":{k:before["protection"][k]==after["protection"][k] for k in ("boat","rock","flora")},
            "rollbackAgainstFrozen611":{k:old[k]["renderHash"]==historic["geometry"]["meshes"][k]["renderHash"]
                                      and old[k]["collisionHash"]==historic["geometry"]["meshes"][k]["collisionHash"]
                                      for k in old}}
    for name in old:
        matched = new[name]["renderHash"] == new[name]["collisionHash"]
        output["geometry"][name]={"visualCollisionHashEqual":matched,"beforeFaces":old[name]["faces"],"afterFaces":new[name]["faces"],
            "navPolygonsUnchanged":old[name]["navigationPolygonsHash"]==new[name]["navigationPolygonsHash"],
            "geometryUnchanged":old[name]["renderHash"]==new[name]["renderHash"],
            "a0ShoulderGeometryEqual":old[name]["renderHash"]==a0["geometry"]["meshes"][name]["renderHash"],
            "a0Material":a0["geometry"]["meshes"][name]["material"],"onMaterial":new[name]["material"],
            **topology(triangles(old[name]),triangles(new[name])),
            "outsideSurface":unchanged_surface_outside(triangles(old[name]),triangles(new[name])),
            "oldTJunctions":t_junction_check(triangles(old[name])),
            "newTJunctions":t_junction_check(triangles(new[name])),
            "oldChannels":vertex_channels(old[name]),"newChannels":vertex_channels(new[name])}
    return output


if __name__ == "__main__":
    files = [json.loads(Path(path).read_bytes()) for path in sys.argv[1:]]
    print(json.dumps(run(*files),indent=2))
