"""Place selected Blender asset collections without changing the originals or archived versions."""
from mathutils import Euler,Matrix
from statistics import median
def library_meshes(slug):
    path=root/'art/library'/slug/'v1/asset.blend'
    with bpy.data.libraries.load(str(path),link=False) as (available,loaded):
        if len(available.collections)!=1:raise ValueError(f'Expected one marked asset collection in {path}')
        loaded.collections=available.collections
    meshes=[o for o in loaded.collections[0].all_objects if o.type=='MESH']
    assert meshes,slug
    return meshes

def add_instance(objects,label,position,rotation,scale=1.0):
    transform=Matrix.Translation(V(position))@rotation.to_matrix().to_4x4()@Matrix.Scale(scale,4)
    placed=[]
    for template in objects:
        item=bpy.data.objects.new(label,template.data)
        scene.collection.objects.link(item)
        item.matrix_world=transform@template.matrix_world
        placed.append(item)
    return placed

def bounds(objects):
    return [o.matrix_world@V(p) for o in objects for p in o.bound_box]

if choices['diningChair']=='painted-wooden-chair-01':
    source_meshes=library_meshes(choices['diningChair'])
    chair_height=max(p.z for p in bounds(source_meshes))
    for x,y,yaw in dining_seats:
        chair_nodes=add_instance(source_meshes,'Furniture | library farmhouse chair',(x,y,floor),Euler((0,0,yaw)),.955/chair_height)
        bpy.context.view_layer.update()
        corners=bounds(chair_nodes)
        walk_blocks.append([min(p.x for p in corners),max(p.x for p in corners),min(p.y for p in corners),max(p.y for p in corners)])

if choices['frontDoorHandle']=='grab3d-door-handle':
    leaf=front_door_leaf
    axis_at=leaf.y+.413
    add_instance(library_meshes(choices['frontDoorHandle']),'Sash | fitted brass lever set',
                 (leaf.x,axis_at,floor+1.000),Euler((0,0,pi/2)))

def add_seated_rock(meshes,label,x,y,scale,yaw,embed,max_tilt):
    # Align the underside to several real ground samples, then sink the cut rim.
    slope_x=(h(x+.18,y)-h(x-.18,y))/.36
    slope_y=(h(x,y+.18)-h(x,y-.18))/.36
    normal=V((-max(-max_tilt,min(max_tilt,slope_x)),-max(-max_tilt,min(max_tilt,slope_y)),1))
    orientation=V((0,0,1)).rotation_difference(normal.normalized())@Quaternion((0,0,1),yaw)
    basis=orientation.to_matrix()
    rim=[]
    for obj in meshes:
        for vertex in obj.data.vertices:
            p=obj.matrix_world@vertex.co
            if p.z<.11:
                q=basis@(p*scale);rim.append(h(x+q.x,y+q.y)-q.z)
    if not rim:raise ValueError(f'Missing ground contact rim for {label}')
    z=median(rim)-embed
    group=add_instance(meshes,label,(x,y,z),orientation,scale)
    bpy.context.view_layer.update()
    box=bounds(group)
    top=max(p.z for p in box)
    if top-h(x,y)>.21:
        radius=[(max(p[i] for p in box)-min(p[i] for p in box))*.37 for i in range(2)]
        obstacles.append([x,y,*radius])

if choices['tidepoolRocks']=='coast-rocks-05-and-namaqualand-04':
    ledge=library_meshes('coast-rocks-05')
    boulder_meshes=library_meshes('namaqualand-boulder-04')
    add_seated_rock(ledge,'Rock garden | scan limestone ledge',4.02,-7.99,.59,.58,.055,.18)
    for x,y,scale,angle in [(2.98,-8.94,.29,-.48),(3.45,-9.44,.17,.54),(3.11,-7.06,.26,-1.41),
                            (4.40,-6.48,.32,1.05),(4.82,-6.76,.21,-.52),(3.82,-6.38,.14,.85),
                            (3.49,-7.58,.12,-.27)]:
        add_seated_rock(boulder_meshes,'Rock garden | scan weathered boulder',x,y,scale,angle,max(.041,scale*.24),.095)
