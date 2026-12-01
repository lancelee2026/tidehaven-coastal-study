"""Stage A8.7 planting and small fitted props over the unchanged A8 layout."""
import argparse
from collections import defaultdict
import json
import math
from pathlib import Path
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
from coast import shore, surface_z, trail
from detail_a85 import Details
from stage_a8 import encoded_transform, matrix
from render_a3 import configure, daylight, locked_camera

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / 'web/assets'
OUT = ASSETS / 'vegetation-a87'


def grass(d):
    materials = [d.material('meadow blades '+tone,c,.94) for tone,c in
                 [('new',(.116,.155,.046)),('mature',(.136,.163,.068)),('dry',(.186,.177,.092))]]
    rng = random.Random(84711)
    for i in range(3):
        for j in range(8+i*2):
            angle=rng.random()*math.tau
            side=Vector((math.cos(angle),math.sin(angle),0))
            direction=Vector((-side.y,side.x,0))
            base=direction*rng.uniform(-.063,.063)+side*rng.uniform(-.062,.062)
            height=rng.uniform(.053,.146)*(1+.16*i)
            bend=rng.uniform(.022,.135)
            width=rng.uniform(.005,.011)
            vertices=[];uv=[]
            for k in range(4):
                t=k/3
                p=base+Vector((0,0,height*(t-.24*t**4)))+direction*(bend*t*t)
                r=width*(1-t*.88)*(1-.19*math.sin(t*2.8))
                vertices.extend((p-side*r,p+side*r))
                uv.extend(((0,t),(1,t)))
            faces=[(k,k+1,k+3,k+2) for k in range(0,6,2)]
            d.surface('field grass '+str(i),materials[i],vertices,faces,[[uv[k] for k in f] for f in faces],True)


def placements(baseline):
    obstacles=baseline['obstacles']
    rng=random.Random(8701)
    result=defaultdict(list)
    def allowed(x,y):
        inside=(-13.25<x<.48 and -.50<y<7.81) or (-8.46<x<-3.62 and -3.19<y<.15)
        if inside or shore(y)-x<2.3 or surface_z(x,y)<1.10 or trail(x,y)<.62:
            return False
        return not any(((x-px)/(rx+.10))**2+((y-py)/(ry+.10))**2<1 for px,py,rx,ry in obstacles)
    zones=[(-24,9,-29,32,1.1),(-13,3,-16,1,4.10),(-9,-1,-7,-2.9,15.0),(-12,2,8,15,.62)]
    for x0,x1,y0,y1,density in zones:
        for j in range(int((x1-x0)*(y1-y0)*density)):
            x,y=rng.uniform(x0,x1),rng.uniform(y0,y1)
            patch=.62+.22*math.sin(x*1.06+y*.71)+.13*math.sin(y*2.81-x*.44)
            if rng.random()>patch or not allowed(x,y):
                continue
            for _ in range(rng.randrange(2,6)):
                a=x+rng.uniform(-.24,.24);b=y+rng.uniform(-.29,.29)
                if not allowed(a,b):continue
                kind=rng.choices(range(3),weights=(5,4,1))[0]
                scale=rng.uniform(.54,1.45)*(0.75 if trail(a,b)<.91 else 1.)
                t=matrix((a,b,float(surface_z(a,b))-.023),rng.random()*math.tau,(scale,scale,scale))
                result[str(kind)].append(encoded_transform(t))
    return result


def contact(base,new):
    # Orthographic field in the same world coordinates as the two shaders.
    # Channels retain foot occlusion in shade and in rain independently of sun.
    w,h=768,1024
    x=np.linspace(-34,34,w)
    y=np.linspace(-38,71,h)
    field=np.zeros((h,w),dtype='float32')
    def add(px,py,rx,ry,strength):
        i0,i1=np.searchsorted(x,[px-2.8*rx,px+2.8*rx],side='left')
        j0,j1=np.searchsorted(y,[py-2.8*ry,py+2.8*ry],side='left')
        if i1<=i0 or j1<=j0:return
        g=np.exp(-(((x[None,i0:i1]-px)/rx)**2+((y[j0:j1,None]-py)/ry)**2)*1.15)*strength
        target=field[j0:j1,i0:i1]
        target[:]=1-(1-target)*(1-g)
    for group,layouts in base['instances'].items():
        radii={'hydrangea':(.37,.32,.55),'lavender':(.27,.28,.36),'daisies':(.22,.24,.29),
               'low-shrub':(.43,.40,.38),'grass-a':(.14,.14,.20),'grass-b':(.17,.17,.22),'grass-mat':(.09,.10,.12)}
        if group not in radii:continue
        rx,ry,amount=radii[group]
        for m in layouts:
            if group=='daisies' and m[13]>float(surface_z(m[12],-m[14]))+.16:continue
            scale=math.hypot(m[0],m[2])
            add(m[12],-m[14],rx*scale,ry*scale,amount)
    for rows in new.values():
        for m in rows:
            add(m[12],-m[14],.087,.093,.12)
    for x0,y0,rx,ry in base['obstacles']:
        add(x0,y0,max(.075,rx*.93),max(.073,ry*.93),.40)
    for x0,y0 in [(-8.,-3.32),(-4.10,-3.35),(-3.82,-2.8),(-7.93,-3.12)]:
        add(x0,y0,.26,.26,.40)
    sun=bpy.data.images.load(str(ASSETS/'outdoors-a8/ground-sun.png'),check_existing=True)
    sun.colorspace_settings.name='Non-Color'
    sun.scale(w,h)
    pixels=np.ones((h,w,4),dtype='float32')
    sun.pixels.foreach_get(pixels.ravel())
    pixels[:,:,1]=1-field*.59
    light=bpy.data.images.new('A8.7 sun and contact',w,h,alpha=False)
    light.colorspace_settings.name='Non-Color'
    light.pixels.foreach_set(pixels.ravel())
    light.filepath_raw=str(OUT/'ground-light.png')
    light.file_format='PNG'
    light.save()


def leaf(d, label, material, stem, angle, size, oval=True):
    along=Vector((math.cos(angle),math.sin(angle),.43)).normalized()
    cross=Vector((-along.y,along.x,0)).normalized()
    tip=stem+along*size+Vector((0,0,-size*.18))
    d.rod(label+' petiole',material,stem,stem+along*size*.25,.0025,6)
    base=stem+along*size*.21
    vertices=[base]
    uv=[(.5,0)]
    rings=5
    for i in range(1,rings):
        t=i/rings
        center=base.lerp(tip,t)+Vector((0,0,size*.22*math.sin(t*math.pi)))
        width=(.24 if oval else .27)*size*math.sin(t*math.pi)**.78
        if not oval:width*=.83+.32*math.cos((t-.42)*math.tau*1.47)
        vertices.extend((center-cross*width-Vector((0,0,width*.28)),center,center+cross*width-Vector((0,0,width*.21))))
        uv.extend(((0,t),(.5,t),(1,t)))
    vertices.append(tip)
    uv.append((.5,1.))
    end=len(vertices)-1
    faces=[(0,1,2),(0,2,3)]
    for i in range(1,rings-1):
        a=1+(i-1)*3
        faces.extend(((a,a+3,a+4,a+1),(a+1,a+4,a+5,a+2)))
    faces.extend(((end-3,end,end-2),(end-2,end,end-1)))
    d.surface(label,material,vertices,faces,[[uv[i] for i in f] for f in faces],True)


def photographed_leaf(material):
    nodes=material.node_tree.nodes
    tex=nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(OUT/'leaf-detail.jpg'),check_existing=True)
    material.node_tree.links.new(tex.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
    return material


def ivy(d):
    wood=d.material('ivy old stems',(.118,.080,.034),.92)
    leaves=[d.material('ivy leaf '+str(i),c,.81) for i,c in enumerate([(.066,.123,.039),(.086,.148,.044),(.135,.181,.050)])]
    for m in leaves:photographed_leaf(m)
    rng=random.Random(86598)
    for x0 in (-8.01,-4.085):
        for i in range(2):
            last=Vector((x0+(.14 if i else -.12),-3.19,2.62))
            for k in range(1,29-i*7):
                t=k/27
                x=x0+(-.060 if i else .081)+.074*math.sin(t*13.8+i*.7)
                y=-3.013-.086*math.sin(t*9.1+i)**2
                if t>.86:
                    t2=(t-.86)/.18
                    x+=(-1 if i else 1)*t2*.52
                    y+=t2*.11
                p=Vector((x,y,2.62+2.83*t))
                d.rod('ivy attached cane',wood,last,p,.010-.006*t,6)
                angle=rng.uniform(-3.0,-.16)
                leaf(d,'ivy exposed leaves',rng.choice(leaves),p,angle,rng.uniform(.082,.135),False)
                if k%3==0:leaf(d,'ivy exposed leaves',rng.choice(leaves),p,angle+.92,.11,False)
                last=p


def pots_and_fruit(d):
    soil=d.material('soil and dried mulch',(.072,.047,.025),.98)
    glaze=d.material('green grey pot',(.123,.181,.157),.58)
    pale=d.material('flax ceramic pot',(.390,.350,.269),.64)
    stem=d.material('aspidistra stems',(.102,.154,.040),.86)
    green=[d.material('aspidistra leaf '+str(i),c,.73) for i,c in enumerate([(.079,.136,.042),(.104,.159,.045),(.057,.110,.031)])]
    for m in green:photographed_leaf(m)
    rng=random.Random(87049)
    for label,(x,y,z),s,tone in [
        ('desk',(-12.22,3.19,3.446),.83,pale),
        ('outer window',(-2.00,-.36,3.420),.84,glaze),
        ('upper library',(-.355,.945,4.979),.71,glaze),
    ]:
        center=(x,y,z)
        d.radial(label+' planted pot',tone,center,[(s*a,s*b) for a,b in
            [(0,.057),(.008,.072),(.024,.080),(.128,.101),(.147,.106),(.148,.093),(.131,.090),(.053,.065),(.029,.051),(.029,0)]],34,cap=True)
        d.radial(label+' soil',soil,center,[(s*.128,s*.091),(s*.139,s*.063),(s*.142,0)],26,flat_uv=True)
        for i in range(12):
            a=i*2.399+rng.uniform(-.29,.3)
            low=Vector((x,y,z+s*.136))
            p=low+Vector((s*.079*math.cos(a),s*.079*math.sin(a),s*rng.uniform(.09,.22)))
            d.rod(label+' growing stems',stem,low,p,s*.0038,6)
            leaf(d,label+' foliage',green[i%3],p,a,s*rng.uniform(.106,.206))
    for x,y in [(-3.82,-2.8),(-2.30,-.48),(-7.93,-3.12),(.50,.50)]:
        z=float(surface_z(x,y))+.338
        d.radial('pergola pot soil',soil,(x,y,z),[(0,.116),(.006,.110),(.009,0)],32,flat_uv=True)
    apple=[d.material('orchard apple '+str(i),c,.48) for i,c in enumerate([(.35,.085,.032),(.41,.237,.052),(.43,.113,.039),(.315,.239,.079)])]
    wood=d.material('fruit calyx and stems',(.137,.085,.029),.77)
    for i,(x,y,zc) in enumerate([(-6.355,4.595,3.551),(-6.261,4.617,3.554),(-6.232,4.539,3.551),(-6.323,4.527,3.550),(-6.282,4.558,3.610)]):
        radius=[.043,.045,.037,.037,.039][i]
        rings,steps=18,32
        coords=[]
        for j in range(rings+1):
            t=j*math.pi/rings
            for k in range(steps):
                a=k*math.tau/steps
                lobe=1+.07*math.cos(a*5+.4*i)*(.4+.6*abs(math.cos(t)))+.028*math.sin(a*3+i)
                r=radius*max(.001,math.sin(t))*lobe*(1+.14*math.cos(t))
                z=zc+radius*(.89*math.cos(t)-.20*max(0.,math.cos(t))**15)
                coords.append((x+r*math.cos(a),y+r*math.sin(a)*.92,z))
        faces=[(j*steps+k,(j+1)*steps+k,(j+1)*steps+(k+1)%steps,j*steps+(k+1)%steps) for j in range(rings) for k in range(steps)]
        d.surface('orchard fruit',apple[i%4],coords,faces,smooth=True)
        d.rod('fruit stems',wood,(x,y,zc+radius*.665),(x+.009,y+.007,zc+radius*.665+.012),.00185,7)


def legacy_canopies(scene,baseline,d):
    # The scanned trunks and upper branches are useful. Old decimation
    # changed their leaf-card triangles, so resample the photographed crown
    # next to sound wood, and make the new leaf clusters grow from it.
    twig=d.material('canopy twigs',(.112,.091,.048),.94)
    blade=photographed_leaf(d.material('ivy leaf maritime crown',(.09,.15,.05),.91))
    last=Vector((0,0,0))
    for j in range(1,7):
        t=j/6
        stem=Vector((.063*t*t,.022*math.sin(t*3),.61*t))
        d.rod('legacy canopy spray',twig,last,stem,.012*(1-.78*t),6)
        angle=math.tau*.39*j
        leaf(d,'legacy canopy spray',blade,stem,angle,.20*(1-.40*t))
        if j%2==0:leaf(d,'legacy canopy spray',blade,stem,angle+2.8,.15)
        last=stem

    rng=random.Random(8798)
    result={}
    for o in sorted(scene.objects,key=lambda o:o.name):
        if o.get('range_variant')!='near' or o.name in baseline['oliveReplacements']:
            continue
        vertices=[o.matrix_world@v.co for v in o.data.vertices]
        foliage=next(i for i,m in enumerate(o.data.materials) if m.name.endswith('_leaves'))
        wood={i for f in o.data.polygons if f.material_index!=foliage for i in f.vertices}
        kd=KDTree(len(wood))
        for i in sorted(wood):kd.insert(vertices[i],i)
        kd.balance()
        original=list(f for f in o.data.polygons if f.material_index==foliage)
        rng.shuffle(original)
        cells=set()
        result[o.name]=items=[]
        for f in original:
            tip=o.matrix_world@f.center
            start,index,distance=kd.find(tip)
            if not .10<distance<.88:continue
            cell=tuple(math.floor(x/.275) for x in tip)
            if cell in cells:continue
            cells.add(cell)
            vector=tip-start
            length=min(1.38,max(.38,(distance+.09)/.61))
            rot=vector.to_track_quat('Z','Y').to_matrix().to_4x4()
            roll=Matrix.Rotation(rng.random()*math.tau,4,'Z')
            scale=rng.uniform(.64,1.11)
            xform=Matrix.Translation(start)@rot@roll@Matrix.Diagonal((scale,scale,length,1))
            items.append(encoded_transform(xform))
            if len(items)>=330:break
        print(o.name,'supported canopy sprays',len(items),flush=True)
    return result


def preview_olive(scene,baseline,destination):
    before=set(scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(ASSETS/'outdoors-a8/plants.glb'))
    imported=set(scene.objects)-before
    olive=next(o for o in imported if o.name=='A8 olive-near')
    for obj in imported:
        obj.hide_render=obj!=olive
    for m in olive.data.materials:
        nodes=m.node_tree.nodes
        shader=nodes.get('Principled BSDF')
        color=shader.inputs['Base Color']
        tex=nodes.new('ShaderNodeTexImage')
        if 'leaves' in m.name:
            tex.image=bpy.data.images.load(str(OUT/'olive-near.png'),check_existing=True)
            m.node_tree.links.new(tex.outputs['Alpha'],shader.inputs['Alpha'])
        else:
            tex.image=bpy.data.images.load(str(OUT/'bark.jpg'),check_existing=True)
            tex.projection='BOX'
            tex.projection_blend=.38
            geometry=nodes.new('ShaderNodeNewGeometry')
            scale=nodes.new('ShaderNodeVectorMath')
            scale.operation='MULTIPLY'
            scale.inputs[1].default_value=(1.52,1.52,1.18)
            m.node_tree.links.new(geometry.outputs['Position'],scale.inputs[0])
            m.node_tree.links.new(scale.outputs['Vector'],tex.inputs['Vector'])
        m.node_tree.links.new(tex.outputs['Color'],color)
    site=baseline['oliveReplacements']['Coastal trees | island_tree_02']
    basis=Matrix.Rotation(-math.pi/2,4,'X')
    affine=Matrix([site[i:i+4] for i in range(0,16,4)]).transposed()
    olive.matrix_world=basis.inverted()@affine@basis
    for o in before:
        if o.name in baseline['oliveReplacements']:
            o.hide_render=True
    locked_camera(scene,'25_olive_bark_day')
    scene.render.filepath=str(destination/'olive-bark.jpg')
    bpy.ops.render.render(write_still=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preview',type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    scene=bpy.context.scene
    baseline=json.loads((ASSETS/'outdoors-a8/layer.json').read_text())
    OUT.mkdir(parents=True,exist_ok=True)
    original={o.name:o for o in scene.objects if o.type=='MESH'}
    d=Details(scene,original)
    grass(d);ivy(d);pots_and_fruit(d)
    canopies=legacy_canopies(scene,baseline,d)
    parts=d.finish()
    for o in parts:
        o.name=o.name.replace('A85 | ','A87 | ',1)
        # GLTF copies this exact name into userData for instancing.
        for m in o.data.materials:
            if m.name.startswith('A85 '):m.name='A87 '+m.name[4:]
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts:o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/'plants-props.glb'),export_format='GLB',use_selection=True,
                              export_cameras=False,export_lights=False)
    new=placements(baseline)
    (OUT/'layout.json').write_text(json.dumps({'grass':new,'canopies':canopies},separators=(',',':'))+'\n')
    contact(baseline,new)
    if args.preview:
        configure(scene);daylight(scene)
        args.preview.mkdir(parents=True,exist_ok=True)
        for o in original.values():
            if o.name.startswith(('Hydrangeas |','Meadow |','Roses |','Garden | ribbon','Joinery | window seat and ledge · Stripes')) or o.name in {'Garden pots · Petal','Garden pots · Meadow','Collected | folded-wool-throw'}:
                o.hide_render=True
        for name,rows in new.items():
            template=next(o for o in parts if o.name.startswith('A87 | field grass '+name+' ·'))
            for m in rows:
                if m[14]<2.7 or m[14]>11.:continue
                basis=Matrix.Rotation(-math.pi/2,4,'X')
                item=template.copy();scene.collection.objects.link(item)
                temp=Matrix([m[i:i+4] for i in range(0,16,4)]).transposed()
                item.matrix_world=basis.inverted()@temp@basis
            template.hide_render=True
        for template in parts:
            if template.name.startswith('A87 | legacy canopy spray'):
                template.hide_render=True
        locked_camera(scene,'15_garden_close')
        scene.cycles.samples=24
        scene.render.resolution_percentage=42
        scene.render.image_settings.file_format='JPEG'
        scene.render.filepath=str(args.preview/'pergola.jpg')
        bpy.ops.render.render(write_still=True)
        preview_olive(scene,baseline,args.preview)


if __name__=='__main__':
    main()
