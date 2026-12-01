"""Editable metre-scale café components and variants, using Blender's glTF exporter."""
from pathlib import Path
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'web/assets/te01'
ART = ROOT / 'art/inputs/northlight/art'
ASSETS = ROOT / 'web/assets'
B = bpy.context
catalog = {}

def texture(path, limit=576):
    image=bpy.data.images.load(str(path),check_existing=True)
    if max(image.size)>limit:
        ratio=limit/max(image.size)
        image.scale(*(max(1,round(v*ratio)) for v in image.size))
        image.pack()
    return image


def to_blender(p):
    return (p[0], -p[2], p[1])


def surface(name, rgb, roughness, metal=0, tile=None, normal=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree.nodes
    bs = n.get('Principled BSDF')
    bs.inputs['Base Color'].default_value = (*rgb, 1)
    bs.inputs['Roughness'].default_value = roughness
    bs.inputs['Metallic'].default_value = metal
    if tile:
        tex = n.new('ShaderNodeTexImage')
        tex.image = texture(tile)
        m.node_tree.links.new(tex.outputs['Color'], bs.inputs['Base Color'])
    if normal:
        tex = n.new('ShaderNodeTexImage')
        tex.image = texture(normal)
        tex.image.colorspace_settings.name = 'Non-Color'
        bump = n.new('ShaderNodeNormalMap')
        bump.inputs['Strength'].default_value = .30
        m.node_tree.links.new(tex.outputs['Color'], bump.inputs['Color'])
        m.node_tree.links.new(bump.outputs[0], bs.inputs['Normal'])
    return m


def group(asset_id, role, pack='kit'):
    obj = bpy.data.objects.new(asset_id, None)
    B.scene.collection.objects.link(obj)
    obj['assetId'] = asset_id
    catalog[asset_id] = {'pack': pack, 'purpose': role}
    return obj


def style(obj, parent, m, kind='opaque', bevel=0):
    obj.parent = parent
    obj['materialClass'] = kind
    for slot in list(obj.data.materials):
        if slot:
            raise RuntimeError('Expected new part with no previous material')
    obj.data.materials.append(m)
    if bevel:
        mod = obj.modifiers.new('Rounded manufacturing edges', 'BEVEL')
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = 'ANGLE'
        mod = obj.modifiers.new('Weighted face normals', 'WEIGHTED_NORMAL')
        mod.keep_sharp = True
    return obj


def box(g, name, m, point, size, bevel=.008, kind='opaque', tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=to_blender(point))
    o = B.object
    o.name = name
    o.dimensions = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    for face in o.data.polygons:
        normal = face.normal
        axes = [i for i in range(3) if i != max(range(3), key=lambda j: abs(normal[j]))]
        for li in face.loop_indices:
            v = o.data.vertices[o.data.loops[li].vertex_index].co
            o.data.uv_layers.active.data[li].uv = (v[axes[0]] * .8, v[axes[1]] * .8)
    o.rotation_euler.x = tilt
    return style(o, g, m, kind, bevel)


def round_part(g, name, m, x, z, profile, kind='opaque'):
    segments = 32
    points = [to_blender((x+r*math.cos(i*math.tau/segments), y, z+r*math.sin(i*math.tau/segments)))
              for y,r in profile for i in range(segments)]
    faces = []
    for j in range(len(profile)-1):
        for i in range(segments):
            k=(i+1)%segments
            a=j*segments
            faces.append((a+i,a+k,a+k+segments,a+i+segments))
    faces.extend([tuple(reversed(range(segments))),tuple(range(len(points)-segments,len(points)))])
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(points,[],faces)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    for f in mesh.polygons:f.use_smooth=len(f.vertices)==4
    o=bpy.data.objects.new(name,mesh); B.scene.collection.objects.link(o)
    return style(o,g,m,kind)


def shell():
    M = {}
    M['plaster']=surface('Chalk and lime render',(.82,.77,.66),.93, normal=ART/'plaster-n.webp')
    M['cutstone']=surface('Honed limestone',(.62,.56,.44),.86, tile=ART/'fieldstone.webp')
    M['wood']=surface('Oiled oak',(.63,.45,.28),.57, tile=ART/'floor-c.webp',normal=ART/'timber-n.webp')
    M['beam']=surface('Dark roof oak',(.35,.23,.13),.68,tile=ART/'timber-c.webp',normal=ART/'timber-n.webp')
    M['paint']=surface('Deep bay green joinery',(.07,.15,.131),.59)
    M['paint2']=surface('Cabinet inset',(.115,.211,.176),.55)
    M['clay']=surface('Fired orange roof tiles',(.43,.145,.071),.82)
    M['clay2']=surface('Fired tile dark variation',(.296,.084,.041),.88)
    M['brass']=surface('Aged brass',(.47,.31,.14),.40,.73)
    M['nickel']=surface('Brushed nickel',(.46,.49,.48),.29,.76)
    M['opal']=surface('Opal glass envelope',(.87,.78,.61),.24)
    M['glass']=surface('Clear greengrey window glass',(.67,.84,.82),.14)
    bs=M['glass'].node_tree.nodes.get('Principled BSDF')
    bs.inputs['Transmission Weight'].default_value=.96
    bs.inputs['IOR'].default_value=1.47
    M['canvas']=surface('Heavy striped linen',(.76,.68,.55),.89,tile=ART/'linen-c.webp',normal=ART/'linen-n.webp')
    M['blue']=surface('Glazed navy stoneware tiles',(.046,.100,.138),.36)

    wall=group('coastal_lime_wall','2.4 m wall bay with dressed stone skirt')
    box(wall,'Lime wall',M['plaster'],(0,1.56,0),(2.4,3.12,.24),.012)
    box(wall,'Exterior dressed footing',M['cutstone'],(0,.18,.12),(2.4,.35,.075),.014)
    box(wall,'Interior skirting',M['wood'],(0,.11,-.128),(2.4,.18,.027),.005)

    def opening(asset,door):
        g=group(asset,'Open café entrance' if door else 'Sea-facing timber casement bay')
        bottom=.0 if door else .73
        top=2.49 if door else 2.57
        inner=.62 if door else .99
        box(g,'Lime lintel',M['plaster'],(0,(3.12+top)*.5,0),(2.4,3.12-top,.24))
        for sign in (-1,1):
            w=1.2-inner
            box(g,'Lime pier',M['plaster'],(sign*(inner+w*.5),top*.5,0),(w,top,.24))
            box(g,'Wood jamb',M['paint'],(sign*(inner-.033),(bottom+top)*.5,0),(.066,top-bottom,.205))
            box(g,'Dressed footing',M['cutstone'],(sign*(inner+w*.5),.18,.129),(w,.35,.075))
        box(g,'Timber header',M['paint'],(0,top-.036,0),(inner*2,.072,.18))
        if door:
            box(g,'Stone threshold',M['cutstone'],(0,.016,0),(1.25,.032,.36))
            # Leaf is held open into the room. Its jamb, not the leaf, defines the passage.
            hinge=bpy.data.objects.new('Door hinge',None);B.scene.collection.objects.link(hinge)
            hinge.parent=g;hinge.location=to_blender((-.594,0,-.04));hinge.rotation_euler.z=math.radians(83)
            box(hinge,'Painted door',M['paint'],(.583,1.19,0),(1.166,2.355,.065),.013)
            for y,h in ((.54,.79),(1.63,1.07)):
                for z in (-.037,.037):
                    box(hinge,'Inset door board',M['paint2'],(.58,y,z),(.916,h,.010))
            for z in (-.053,.053):
                box(hinge,'Brass handle',M['brass'],(1.04,1.04,z),(.14,.035,.04))
        else:
            box(g,'Lime apron',M['plaster'],(0,bottom*.5,0),(inner*2,bottom,.24))
            box(g,'Stone cill',M['cutstone'],(0,bottom,0),(2.10,.082,.34),.016)
            for x in (-inner*.5,inner*.5):
                box(g,'Window glazing',M['glass'],(x,1.66,0),(inner-.056,1.74,.012),0,'glass')
            for x in (-.51,0,.51):
                box(g,'Casement stile',M['paint'],(x,1.65,0),(.039,1.76,.085))
            for y in (.782,1.89,2.51):
                box(g,'Casement rail',M['paint'],(0,y,0),(inner*1.96,.041,.085))
        return g
    opening('coastal_window_bay',False)
    opening('coastal_entry_bay',True)

    floor=group('coastal_oak_floor','2.4 m reversible floor module')
    box(floor,'Floor substrate',M['beam'],(0,-.081,0),(2.4,.146,2.4),.004)
    for i in range(8):
        z=-1.05+.30*i
        lengths=(.88,1.52) if i%2 else (1.54,.86)
        x=-1.2
        for length in lengths:
            box(floor,'Planed floorboard',M['wood'],(x+length*.5,-.015,z),(length-.005,.030,.295),.003)
            x+=length

    slab=group('coastal_stone_paving','2.4 m porch paving module')
    for row in range(4):
        for col in range(4):
            x=(col-1.5)*.60; z=(row-1.5)*.60
            box(slab,'Stone paver',M['cutstone'],(x,-.024,z),(.585,.052,.585),.010)

    roof=group('coastal_roof_bay','2.4 m bay, 5.34 m roof span, terracotta and oak')
    rise=.335
    for side in (-1,1):
        tilt=math.atan(rise)*side
        for row in range(12):
            z=(row+.6)*.221*side
            y=3.12+rise*(2.67-abs(z))
            box(roof,'Roof course',M['clay2' if row%5==2 else 'clay'],(0,y,z),(2.416,.051,.262),.008,tilt=tilt)
            for col in range(7):
                x=(col-3)*.345
                box(roof,'Tile batten ridge',M['clay2' if (col+row)%5==1 else 'clay'],(x,y+.040,z),(.066,.059,.279),.016,tilt=tilt)
        z=side*1.32
        for x in (-.79,0,.79):
            box(roof,'Oak rafter',M['beam'],(x,3.03+rise*(2.65-abs(z)),z),(.085,.13,2.83),.010,tilt=tilt)
        box(roof,'Fascia and concealed gutter',M['paint'],(0,3.078,side*2.70),(2.40,.16,.089),.012)
    box(roof,'Lapped ridge cap',M['clay'],(0,4.054,0),(2.415,.116,.145),.025)
    for y in (3.04,):
        box(roof,'Collar beam',M['beam'],(0,y,0),(.119,.15,4.73),.012)

    gable=group('coastal_pitched_gable','Infills the roof pitch at the end of a two-bay wall')
    verts=[to_blender(v) for v in [(-.114,3.10,-2.42),(-.114,3.10,2.42),(-.114,4.00,0),(.114,3.10,-2.42),(.114,3.10,2.42),(.114,4.00,0)]]
    mesh=bpy.data.meshes.new('Triangular rendered gable')
    mesh.from_pydata(verts,[],[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)])
    obj=bpy.data.objects.new(mesh.name,mesh);B.scene.collection.objects.link(obj)
    style(obj,gable,M['plaster'],bevel=.01)

    shade=group('coastal_porch_shade','Timber porch bay with exhibition-grade terracotta canopy')
    for x in (-1.13,1.13):
        box(shade,'Square oak column',M['beam'],(x,1.315,1),(.127,2.52,.13),.010)
        box(shade,'Stone post socket',M['cutstone'],(x,.095,1),(.229,.19,.22),.021)
    for z,y in ((-.29,2.82),(1.,2.615)):
        box(shade,'Porch header',M['beam'],(0,y,z),(2.41,.145,.16),.012)
    for x in (-.95,-.48,0,.48,.95):
        box(shade,'Canopy joist',M['beam'],(x,2.73,.38),(.07,.11,1.77),.01,tilt=.145)
    for j in range(7):
        z=-.32+j*.236
        box(shade,'Porch tile course',M['clay2' if j%4==0 else 'clay'],(0,2.93-.15*(z+.40),z),(2.43,.06,.27),.012,tilt=.147)

    bar=group('cafe_service_counter','2.35 m order counter with inset tiled face and clean surface')
    box(bar,'Paneled cabinet body',M['paint'],(0,.495,0),(2.36,.93,.78),.021)
    box(bar,'Raised end grain oak top',M['wood'],(0,1.005,0),(2.49,.10,.91),.024)
    box(bar,'Plinth and toe kick',M['beam'],(0,.09,.015),(2.24,.17,.72),.016)
    for row in range(4):
        for col in range(11):
            box(bar,'Glazed naval tile',M['blue'],((col-5)*.195,.295+row*.138,.398),(.184,.128,.029),.009)
    box(bar,'Brass counter foot rail',M['brass'],(0,.21,.51),(2.13,.034,.037),.008)
    for x in (-.98,.98):
        box(bar,'Fixing bracket',M['brass'],(x,.203,.46),(.034,.035,.14),.006)

    table=group('cafe_bistro_table','Two-person bistro table, 72 cm top')
    round_part(table,'Cast pedestal base',M['paint'],0,0,[(0,.22),(.035,.22),(.07,.181),(.095,.137),(.21,.039),(.70,.044)])
    round_part(table,'Rounded oak top',M['wood'],0,0,[(.703,.334),(.724,.366),(.74,.369),(.758,.352)])

    bench=group('cafe_window_bench','Window bench with a warm fabric seat')
    box(bench,'Painted bench base',M['paint'],(0,.206,0),(1.78,.38,.51),.030)
    box(bench,'Seat plinth',M['wood'],(0,.415,0),(1.87,.066,.56),.022)
    box(bench,'Continuous linen seat',M['canvas'],(0,.481,0),(1.79,.082,.49),.029,'fabric')

    light=group('coastal_opal_pendant','Enamel pendant, origin at the bulb')
    round_part(light,'Spun steel shell',M['paint'],0,0,[(.025,.235),(.051,.235),(.10,.201),(.184,.092),(.209,.067),(.230,.040)])
    round_part(light,'Opal globe',M['opal'],0,0,[(-.085,.019),(-.070,.067),(-.035,.084),(.025,.079),(.065,.041)],'emissive')
    round_part(light,'Stem and cup',M['brass'],0,0,[(.222,.035),(.275,.026),(.289,.014),(.718,.014),(.72,.042)])

    stone=group('coastal_gravel_terrain','Archival coastal sand tile for common grounds')
    m=surface('Light coast path aggregate',(.56,.47,.33),.94,tile=ROOT/'art/inputs/coast/rocky_trail.jpg')
    box(stone,'Packed gravel',m,(0,-.075,0),(1,.12,1),0)

    return list(catalog)


def import_group(file, asset_id, role, predicate, category, *, scale=1., yaw=0, replacement=None):
    before=set(B.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(ASSETS/file))
    new=sorted(set(B.scene.objects)-before,key=lambda o:o.name)
    selected=[o for o in new if o.type=='MESH' and predicate(o)]
    if not selected:
        raise RuntimeError(f'No source mesh for {asset_id} from {file}')
    points=[o.matrix_world@Vector(corner) for o in selected for corner in o.bound_box]
    lo,hi=([func(p[i] for p in points) for i in range(3)] for func in (min,max))
    base=Vector(((lo[0]+hi[0])*.5,(lo[1]+hi[1])*.5,lo[2]))
    g=group(asset_id,role,'props')
    for o in selected:
        data=o.data.copy()
        data.transform(o.matrix_world)
        data.transform(Matrix.Translation(-base))
        if replacement is not None:
            data.materials.clear()
            data.materials.append(replacement)
        copy=bpy.data.objects.new(o.name+' isolated',data)
        B.scene.collection.objects.link(copy)
        copy.parent=g
        copy.scale=(scale,)*3
        copy.rotation_euler.z=yaw
        if category=='mixedOlive':
            for m in data.materials:
                foliage='leaves' in m.name
                m['materialClass']='foliage' if foliage else 'opaque'
                if not foliage:
                    bs=m.node_tree.nodes.get('Principled BSDF')
                    # Restrict the previous cracked donor texture to the lab A/B
                    # geometry. Use the archived A8.7 corrected bark swatch.
                    tex=m.node_tree.nodes.new('ShaderNodeTexImage')
                    tex.image=texture(ASSETS/'vegetation-a87/bark.jpg')
                    m.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
        else:
            copy['materialClass']=category(o) if callable(category) else category
        for m in data.materials:
            for n in m.node_tree.nodes:
                if n.type=='TEX_IMAGE' and n.image and max(n.image.size)>768:
                    img=n.image
                    ratio=768/max(img.size)
                    img.scale(*(max(1,round(v*ratio)) for v in img.size))
                    img.pack()
    for o in reversed(new):
        bpy.data.objects.remove(o,do_unlink=True)
    return g


def props():
    import_group('a5-interior.glb','shared_cove_chair','Cove dining chair fit for all dining scenes',
                 lambda o:o.name=='A5 | dining chair 1','opaque',yaw=-.43)
    before=set(B.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(ASSETS/'cove.glb'))
    incoming=set(B.scene.objects)-before
    material=next(o for o in incoming if o.name=='Rock garden | scan limestone ledge').data.materials[0]
    for o in incoming:bpy.data.objects.remove(o,do_unlink=True)
    import_group('outdoors-a8/plants.glb','shared_coastal_rock','A8 budgeted coastal scan with matching source PBR maps',
                 lambda o:o.name=='A8 ledge','opaque',scale=.71,replacement=material)
    import_group('a5-interior.glb','shared_cove_linen','Draped cove throw for the lab sample',
                 lambda o:o.name=='A5 | bed | throw','fabric',scale=.60)
    import_group('vegetation-a87/plants-props.glb','shared_cove_aspidistra','A87 fitted pot with separate soil and leaves',
                 lambda o:o.name.startswith('A87 | outer window'),
                 lambda o:'foliage' if 'foliage' in o.name else 'opaque')
    import_group('details-a85/details.glb','shared_cove_stoneware','Cove stoneware and coffee sample',
                 lambda o:(o.name.startswith('A85 | cappuccino 1 ') or o.name.startswith('A85 | cappuccino 1 ·')),'opaque')
    import_group('outdoors-a8/plants.glb','shared_cove_grass','Existing coastal grass test cluster',
                 lambda o:o.name=='A8 grass-a','foliage')
    for name,suffix in [('shared_cove_olive_near','near'),('shared_cove_olive_mid','mid')]:
        import_group('outdoors-a8/plants.glb',name,'Cove olive LOD used for installation and material comparison',
                     lambda o:o.name=='A8 olive-'+suffix,'mixedOlive',scale=.50)
