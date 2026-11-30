"""Fit the A5 asset layer to the existing A3 house, then export it."""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from plan import floor, depth, wall, ridge
from prepare_pilots import import_meshes, rigid, select_subset, welded_components
from render_a3 import ROOT, locked_camera

ASSETS = ROOT/'web/assets'
LIBRARY = ROOT/'art/library/sources'
DECODED = ROOT/'web/conversion/a5-decoded'
EDITABLE = ROOT/'art/Tidehaven Cove A5 Interior.blend'
COLLECTION = 'A5 | editable game replacement layer'
RETIRED = (
    'Furniture | turned double bed', 'Furniture | bedside table', 'Furniture | bedside keepsakes',
    'Furniture | bedroom writing desk', 'Furniture | correspondence', 'Cabinet | linen armoire',
    'Joinery | woven pendants', 'Furniture | library farmhouse chair',
    'A3 | inset sink', 'A3 | worktops fitted',
)


def bounds(parts):
    points = [o.matrix_world@v.co for o in parts for v in o.data.vertices]
    return tuple(Vector(tuple(f(v[i] for v in points) for i in range(3))) for f in (min,max))


def move_to(object, collection):
    world = object.matrix_world.copy()
    collection.objects.link(object)
    for previous in list(object.users_collection):
        if previous != collection:
            previous.objects.unlink(object)
    object.parent = None
    object.matrix_world = world


def discard(objects):
    for obj in objects:
        bpy.data.objects.remove(obj, do_unlink=True)


def donor(slug, anchor=None):
    source = DECODED/(slug+'.glb')
    if slug == 'painted-wooden-nightstand':
        source = LIBRARY/slug/'painted_wooden_nightstand.gltf'
    if slug == 'table-lamp':
        source = LIBRARY/slug/'decoded.glb'
    objects = set(bpy.context.scene.objects)
    parts = [o for o in import_meshes(source) if o not in objects]
    if not parts:
        raise RuntimeError('Missing meshes in '+slug)
    rigid(parts, anchor=anchor)
    fresh = [o for o in bpy.context.scene.objects if o not in objects and o not in parts]
    discard(fresh)
    return parts


def place(parts, collection, label, at, scale=(1,1,1), yaw=0):
    transform = Matrix.Translation(at) @ Matrix.Rotation(yaw,4,'Z') @ Matrix.Diagonal((*scale,1))
    for obj in parts:
        move_to(obj, collection)
        # Three stores the exported node label in userData.name. Provider
        # extras with that key would hide the new label from contact shadows.
        if 'name' in obj:
            del obj['name']
        obj.name = 'A5 | '+label+' | '+obj.name
        obj.matrix_world = transform@obj.matrix_world
    bpy.context.view_layer.update()
    return parts


def principled(material):
    return next(n for n in material.node_tree.nodes if n.type=='BSDF_PRINCIPLED')


def base_texture(material):
    node = principled(material).inputs['Base Color']
    if not node.is_linked:
        raise RuntimeError('Missing diffuse map on '+material.name)
    source = node.links[0].from_node
    if source.type!='TEX_IMAGE':
        raise RuntimeError('Unexpected source diffuse node on '+material.name)
    return source


def recolor(material, name, color, dye=False):
    result = material.copy()
    result.name = name
    texture = base_texture(result)
    w,h = texture.image.size
    pixels = np.empty(w*h*4,dtype='f')
    texture.image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(h,w,4)
    rgb = pixels[:,:,:3]
    if dye:
        value=rgb@np.array((.2126,.7152,.0722),dtype='f')
        center=float(np.percentile(value[pixels[:,:,3]>.5],62))
        rgb[:] = (np.maximum(value,.002)/center)[:,:,None]**.82 * color
    else:
        rgb[:] *= color
    np.clip(pixels,0,1,out=pixels)
    replacement = bpy.data.images.new(name+' color',w,h,alpha=False)
    replacement.colorspace_settings.name = 'sRGB'
    replacement.pixels.foreach_set(pixels.reshape(-1))
    if max(w,h)>1024:
        ratio=1024/max(w,h)
        replacement.scale(round(w*ratio),round(h*ratio))
    replacement.pack()
    texture.image = replacement
    return result


def bed(collection):
    parts = donor('rumpled-single-bed', Vector((0,0,0)))
    cloth_color = {'duvet':(.34,.43,.48), 'throw':(.61,.59,.54)}
    for part in parts:
        key=part.name.split('.')[0]
        if key=='pillows':
            components=sorted(welded_components(part.data),
                              key=lambda g: np.mean([part.data.vertices[i].co.y for i in g]))
            if len(components)!=2:
                raise RuntimeError('Bed source must contain two separate pillows')
            for group, side in zip(components,(.38,-.39)):
                center=np.mean([part.data.vertices[i].co.x for i in group])
                for i in group:
                    point=part.data.vertices[i].co
                    point.x += side-center
                    point.y -= .048
                    if side < 0:
                        point.z=.465+(point.z-.465)*.70
        else:
            for v in part.data.vertices:
                x=v.co.x
                interior=max(-.48,min(.48,x))
                v.co.x=interior*1.78+(x-interior)*.76
        if key in cloth_color:
            mat=part.data.materials[0]
            part.data.materials[0]=recolor(mat,'A5 bed '+key,cloth_color[key],dye=True)
        part.data.update()
    place(parts,collection,'bed',(-11.04,5.70,floor),(1,1,1.13))


def select_group(obj, keep_group):
    ids=set()
    for section in welded_components(obj.data):
        points=[obj.data.vertices[i].co for i in section]
        if keep_group(points):
            ids.update(section)
    if not ids:
        raise RuntimeError('Empty donor selection in '+obj.name)
    select_subset(obj,ids.__contains__)


def desk(collection):
    parts = donor('scholars-writing-desk',Vector((0,0,0)))
    body = next(o for o in parts if 'desk_candle_mesh' in o.name)
    discard([o for o in parts if o!=body])
    def desk_body(points):
        horizontal=max(max(p[i] for p in points)-min(p[i] for p in points) for i in (0,1))
        return min(p.z for p in points)<.755 or horizontal>.46
    select_group(body,desk_body)
    place([body],collection,'writing desk',(-12.27,3.66,floor),yaw=math.pi/2)
    place(donor('wooden-chair'),collection,'desk chair',(-11.65,3.63,floor),yaw=-math.pi/2-.13)
    place(donor('open-book'),collection,'open book',(-12.21,3.57,floor+.764),yaw=1.39)
    place(donor('blue-enamel-mug'),collection,'enamel mug',(-12.25,3.96,floor+.764),yaw=-.45)


def mark_bulb(object, profile):
    mat=object.data.materials[0].copy()
    mat.name='A5 light '+profile
    object.data.materials[0]=mat
    node=principled(mat)
    node.inputs['Emission Strength'].default_value=0
    node.inputs['Emission Color'].default_value=(.96,.83,.66,1)


def bedside(collection):
    parts=place(donor('painted-wooden-nightstand'),collection,'nightstand',(-12.28,6.25,floor),yaw=.07)
    top=bounds(parts)[1].z
    lamp=donor('table-lamp',Vector((0,0,0)))
    bulb=next(o for o in lamp if o.name.startswith('bulb'))
    body=next(o for o in lamp if o!=bulb)
    select_group(body,lambda pts: min(v.y for v in pts)<.17 and max(v.y for v in pts)<.37)
    shade=body.data.materials[0].copy()
    shade.name='A5 bedside linen'
    body.data.materials.append(shade)
    for poly in body.data.polygons:
        if all(body.data.vertices[i].co.z>.285 and body.data.vertices[i].co.xy.length>.062 for i in poly.vertices):
            poly.material_index=1
    mark_bulb(bulb,'bedside')
    place(lamp,collection,'bedside lamp',(-12.34,6.28,top),(.90,.83,.91),yaw=1.10)
    return bulb_center(bulb)


def bulb_center(object):
    lo,hi=bounds([object])
    x,y,z=(lo+hi)*.5
    return [round(x,4),round(z,4),round(-y,4)]


def pendant(collection, model, label, xy, mount, rim, width):
    parts=donor(model,Vector((0,0,0)))
    bulb=next(o for o in parts if 'pendant_lamp_' in o.name)
    drop=mount + bounds(parts)[0].z - rim
    for part in parts:
        for v in part.data.vertices:
            cord=max(0,min(1,(-v.co.z-.053)/.64))
            v.co.z -= drop*cord
            v.co.x *= width
            v.co.y *= width
        part.data.update()
    mark_bulb(bulb,label)
    place(parts,collection,label+' pendant',(*xy,mount))
    return bulb_center(bulb)


def clone(original, collection, label, mesh=None):
    obj=bpy.data.objects.new('A5 | '+label,mesh if mesh is not None else original.data.copy())
    collection.objects.link(obj)
    obj.matrix_world=original.matrix_world.copy()
    return obj


def chairs(collection, retired):
    chairs=[o for o in retired if o.name.startswith('Furniture | library farmhouse chair')]
    if len(chairs)!=4:
        raise RuntimeError('Expected four original chairs')
    mesh=chairs[0].data.copy()
    mesh.materials[0]=recolor(chairs[0].data.materials[0],'A5 chalk-painted dining chair',(.92,.875,.79))
    for i, original in enumerate(chairs,1):
        clone(original,collection,'dining chair '+str(i),mesh)


def worktop_surface(collection, material):
    # Same height as the original appliance rim. Use a single cutout in the
    # long slab instead of several small, differently textured sink rails.
    left=(-6.485,-3.297)
    right=(-2.663,-1.435)
    y=(6.46,7.32)
    z=(floor+.869,floor+.969)

    def box(name, x, y, z):
        bpy.ops.mesh.primitive_cube_add(size=1,location=tuple((a+b)/2 for a,b in (x,y,z)))
        obj=bpy.context.object
        obj.dimensions=tuple(b-a for a,b in (x,y,z))
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        obj.name=name
        return obj

    for index, x in enumerate((left,right)):
        slab=box('worktop',x,y,z)
        if not index:
            cutter=box('sink cutout',(-4.891,-4.089),(6.648,7.100),(3.46,3.76))
            mod=slab.modifiers.new('Fitted sink cutout','BOOLEAN')
            mod.operation='DIFFERENCE';mod.object=cutter
            bpy.context.view_layer.objects.active=slab
            bpy.ops.object.modifier_apply(modifier=mod.name)
            discard([cutter])
        bevel=slab.modifiers.new('Oiled board eased edges','BEVEL')
        bevel.width=.003;bevel.segments=2
        bpy.context.view_layer.objects.active=slab
        bpy.ops.object.modifier_apply(modifier=bevel.name)
        uv=slab.data.uv_layers.active
        for face in slab.data.polygons:
            for i in face.loop_indices:
                point=slab.matrix_world@slab.data.vertices[slab.data.loops[i].vertex_index].co
                if abs(face.normal.z)<.25 and abs(face.normal.x)>abs(face.normal.y):
                    uv.data[i].uv=(point.y-6.46, (point.z-z[0])*2.6)
                else:
                    uv.data[i].uv=((point.x-left[0])*.59,
                                    (point.y-6.46+(point.z-z[0])*.42)*1.17)
        slab.data.materials.clear()
        slab.data.materials.append(material)
        for face in slab.data.polygons:
            face.material_index=0
        slab.name='A5 | worktop '+('sink cut' if not index else 'range end')
        move_to(slab,collection)


def kitchen(collection, retired):
    source=next(o for o in retired if o.name.startswith('A3 | inset sink'))
    sink=clone(source,collection,'inset sink | steel and mixer')
    def metals(points):
        # Sink bowl, drainboard and faucet are separate welded components in
        # the source mesh. Lose only the wood rails packaged with the inset.
        pts=[sink.matrix_world@p for p in points]
        lo=Vector(tuple(min(p[i] for p in pts) for i in range(3)))
        hi=Vector(tuple(max(p[i] for p in pts) for i in range(3)))
        return (lo.z<3.50 and hi.z-lo.z>.10) or hi.z>3.68
    select_group(sink,metals)
    old=next(o for o in retired if o.name.startswith('A3 | worktops fitted'))
    material=old.data.materials[0].copy()
    material.name='A5 continuous oiled oak'
    worktop_surface(collection,material)
    toaster=donor('cream-two-slice-toaster')
    for part in toaster:
        principled(part.data.materials[0]).inputs['Transmission Weight'].default_value=0
    place(toaster,collection,'toaster',(-5.96,7.02,floor+.969),yaw=-.12)


def stage():
    scene=bpy.context.scene
    retired=[o for o in scene.objects if o.type=='MESH' and o.name.startswith(RETIRED)]
    for prefix in RETIRED:
        if not any(o.name.startswith(prefix) for o in retired):
            raise RuntimeError('Could not locate A3 source '+prefix)
    names=sorted(o.name for o in retired)
    collection=bpy.data.collections.new(COLLECTION)
    scene.collection.children.link(collection)
    collection.asset_mark()
    bed(collection)
    desk(collection)
    bedside_point=bedside(collection)
    place(donor('cupboard'),collection,'cabin cupboard',(-10.32,2.59,floor),(1.15,1.08,1.07),math.pi)
    chairs(collection,retired)
    kitchen(collection,retired)
    mount=floor+ridge-(4.64-depth/2)*(ridge-wall)/(depth/2)-.04
    dining=pendant(collection,'dome-pendant-lamp','dining',(-6.30,4.64),mount,5.03,1.14)
    porch=pendant(collection,'green-enamel-pendant-lamp','porch',(-5,-1.55),5.45,4.76,1.0)
    for obj in retired:
        for parent in list(obj.users_collection):
            if parent.library is None:
                parent.objects.unlink(obj)
    result={'removeNodes':names,'fixtures':{'dining':dining,'porch':porch,'bedside':bedside_point},
            'source':'Tidehaven Cove A3.blend'}
    return collection,result


def export(collection, selection):
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.file.pack_all()
    bpy.data.libraries.write(str(EDITABLE),{collection},compress=True,path_remap='RELATIVE_ALL')
    bpy.ops.object.select_all(action='DESELECT')
    for item in collection.objects:
        item.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(ASSETS/'a5-interior.glb'),export_format='GLB',
        use_selection=True,export_apply=True,export_vertex_color='ACTIVE',export_extras=True,
        export_cameras=False,export_lights=False,export_image_format='JPEG',export_jpeg_quality=88)
    (ASSETS/'a5-interior.json').write_text(json.dumps(selection,indent=2,ensure_ascii=False)+'\n')


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preview',type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    collection,selection=stage()
    export(collection,selection)
    if args.preview:
        folder=args.preview.resolve()
        folder.mkdir(parents=True,exist_ok=True)
        from bake_a41 import add_west_apertures
        scene=bpy.context.scene
        add_west_apertures(scene)
        scene.cycles.samples=14
        scene.render.resolution_percentage=42
        for pose in ('10_bedroom','06_kitchen_details','09_room_transition'):
            locked_camera(scene,pose)
            scene.render.filepath=str(folder/(pose+'.jpg'))
            bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    main()
