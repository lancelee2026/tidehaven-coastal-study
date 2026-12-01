"""Fit the small household props, working firebox and range details."""
import math
from pathlib import Path
import random

import bpy
from mathutils import Matrix, Vector
from prepare_pilots import import_meshes, rigid, select_subset, welded_components

ROOT=Path(__file__).resolve().parents[2]
ART=ROOT/'web/assets/details-a85'
DONORS=ROOT/'web/conversion/a85-decoded'


def texture(material, name):
    nodes=material.node_tree.nodes
    tex=nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(ART/name),check_existing=True)
    material.node_tree.links.new(tex.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])


def load_parts(d,slug,label):
    original=set(bpy.context.scene.objects)
    parts=[o for o in import_meshes(DONORS/(slug+'.glb')) if o not in original]
    rigid(parts)
    for i,p in enumerate(parts):
        out=d.object(label+' '+str(i+1),p.data)
        bpy.data.objects.remove(p,do_unlink=True)
        yield out
    for o in list(set(bpy.context.scene.objects)-original):
        if o.type!='MESH':
            bpy.data.objects.remove(o,do_unlink=True)


def hearth(d):
    stone=d.reuse('Footing')
    socket=d.material('hearth firebrick',(.184,.119,.080),.93)
    liner=d.material('hearth soot',(.040,.027,.020),.95)
    iron=d.material('grate satin iron',(.043,.039,.034),.62,.48)
    ash=d.material('hearth ash',(.066,.056,.047),.95)
    coals=d.material('embers',(.133,.022,.006),.88)
    bs=coals.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Emission Color'].default_value=(.58,.072,.012,1)
    bs.inputs['Emission Strength'].default_value=.19
    prefix='Furniture | hearth and framed seascape · '
    d.retired.update({prefix+'Footing',prefix+'Glass lamp'})
    d.preserve(prefix+'Iron',lambda p:p.z>3.99)
    for y in (5.220,6.420):
        for j in range(5):
            z=2.807+j*.188
            d.box('fireplace dressing',stone,(-8.855,y,z),(.575,.420,.180),'Z',.011*(-1)**j)
    d.box('continuous hearth lintel',stone,(-8.855,5.82,3.716),(.574,1.63,.331))
    d.box('hearth flag',stone,(-8.693,5.82,2.734),(.890,1.141,.105))
    d.box('charcoal cavity back',liner,(-9.016,5.82,3.123),(.056,.737,.721))
    d.box('charcoal cavity ceiling',liner,(-8.788,5.82,3.478),(.424,.736,.051))
    for side in (-1,1):
        y=5.82+side*.376
        for course in range(5):
            z=2.840+course*.124
            for col in range(3):
                x=-9.016+col*.162+.019*(course%2)
                d.box('firebrick returns',socket if course<3 else liner,(x,y,z),(.156,.071,.116))
        d.box('cast entrance trim',iron,(-8.545,y,3.121),(.043,.056,.722))
        d.box('grate return',iron,(-8.809,5.82+side*.297,2.844),(.440,.034,.038))
    d.box('cast entrance trim',iron,(-8.545,5.82,3.490),(.043,.812,.055))
    d.box('ash between grate bars',ash,(-8.834,5.82,2.809),(.404,.601,.055))
    for k in range(6):
        y=5.564+k*.104
        d.rod('round grate bars',iron,(-9.020,y,2.847),(-8.627,y,2.847),.013,10)
    for x in (-8.993,-8.667):
        d.rod('round grate bars',iron,(x,5.54,2.857),(x,6.10,2.857),.014,10)
    logs=list(load_parts(d,'split-firewood-stack','charred split log'))
    for o in logs:
        groups=sorted(welded_components(o.data),key=len,reverse=True)
        valid=[g for g in groups if len(g)>=25]
        # Discard the top of the donor woodpile, to expose loose logs and air.
        keep={i for g in valid if sum(o.data.vertices[i].co.z for i in g)/len(g)<.29 for i in g}
        if keep and len(keep)<len(o.data.vertices):
            select_subset(o,keep.__contains__)
        o.matrix_world=Matrix.Translation((-8.827,5.82,2.842))@Matrix.Rotation(.24,4,'Z')@Matrix.Diagonal((.61,.89,.61,1))
        for m in o.data.materials:
            bs=m.node_tree.nodes.get('Principled BSDF')
            socket=bs.inputs['Base Color']
            if socket.is_linked:
                nodes=m.node_tree.nodes
                links=m.node_tree.links
                previous=socket.links[0].from_socket
                node=nodes.new('ShaderNodeMixRGB');node.blend_type='MULTIPLY'
                node.inputs[0].default_value=1
                node.inputs[2].default_value=(.29,.20,.145,1)
                links.new(previous,node.inputs[1]);links.new(node.outputs[0],socket)
    rng=random.Random(3481)
    for _ in range(88):
        s=rng.uniform(.011,.030)
        at=(rng.uniform(-8.998,-8.642),rng.uniform(5.55,6.084),rng.uniform(2.817,2.853))
        d.radial('individual coals',coals if rng.random()<.45 else ash,at,[(0,s*.59),(s*.29,s),(s*.71,s*.36)],6,cap=True)


def pottery(d):
    cup=d.material('warm stoneware cup',(.71,.66,.55),.26)
    glaze=d.material('celadon sea saucer',(.216,.392,.373),.28)
    denim=d.material('blue enamel cup',(.038,.115,.171),.23,.12)
    inside=d.material('warm white enamel liner',(.68,.727,.703),.22)
    rim=d.material('enamel rolled rim',(.064,.071,.072),.33,.42)
    liquid=d.material('crema and coffee',(.14,.058,.018),.22)
    texture(liquid,'coffee.jpg')
    basalt=d.material('polished pebble',(.075,.086,.088),.43)
    shell=d.material('shell calcite',(.58,.46,.34),.61)
    def handle(label,mat,center,dx,z0,z1,thick,angle):
        x,y,z=center
        for i in range(18):
            def point(n):
                u=math.pi*n/18
                reach=dx+.021*math.sin(u)
                return (x+reach*math.cos(angle),y+reach*math.sin(angle),z+z0+(z1-z0)*(.5+.5*math.cos(u)))
            d.rod(label,mat,point(i),point(i+1),thick,8)
    for index,(x,y,z,twist) in enumerate([(-3.33,3.68,3.162,-.60),(-5.83,4.47,3.482,.46),(-5.24,-1.47,3.483,1.72)]):
        label='cappuccino '+str(index+1)
        d.retired.add('Collected | cappuccino-cup-and-saucer'+('' if index==0 else f'.{2*index:03d}'))
        center=(x,y,z)
        d.radial(label,cup,center,[(0,.0275),(.006,.031),(.016,.036),(.044,.0425),(.061,.045),(.065,.044),
                 (.066,.042),(.062,.040),(.038,.0368),(.017,.028),(.013,.015),(.013,0)],48,cap=True)
        d.radial(label+' liquid',liquid,center,[(.055,.0395),(.0544,.035),(.0540,.001)],48,up=(0,0,1),flat_uv=True)
        handle(label,cup,center,.039,.019,.052,.0055,twist)
    for name in ('Furniture | living table tray · Celadon','Furniture | living table tray · Brushed glass'):
        d.retired.add(name)
    center=(-2.92,3.50,3.149)
    d.radial('glazed pebble dish',glaze,center,[(0,.044),(.005,.048),(.011,.066),(.028,.091),(.035,.092),
             (.036,.090),(.031,.084),(.017,.066),(.011,.038),(.011,0)],52,cap=True)
    for x,y,w,h,m in [(-2.943,3.515,.029,.022,basalt),(-2.887,3.478,.024,.015,shell)]:
        d.radial('pebble dish contents',m,(x,y,3.160),[(0,w*.70),(h*.40,w),(h,w*.36),(h,0)],24,cap=True)
    # One opaque enamel cup with a modeled interior floor seated on the desk.
    d.retired.add('A5 | enamel mug | mug_2')
    d.retired.add('Collected | open-book')
    desk=(-12.25,3.978,3.446)
    d.radial('desk enamel mug',denim,desk,[(0,.030),(.004,.035),(.009,.036),(.069,.037),(.076,.038)],48,cap=True)
    d.radial('desk enamel mug',rim,desk,[(.073,.0377),(.078,.0388),(.080,.0368),(.077,.0344),(.073,.0344)],48)
    d.radial('desk enamel mug',inside,desk,[(.075,.0348),(.043,.0338),(.015,.033),(.008,.027),(.008,0)],48)
    handle('desk cup handle',denim,desk,.034,.017,.060,.005,.28)


def readable_books(d):
    pages=d.material('printed cotton paper',(.72,.65,.52),.91)
    texture(pages,'pages.jpg')
    paper=d.material('paper page edges',(.645,.598,.483),.92)
    linen=d.material('linen book cover',(.108,.169,.155),.82)
    for label,x,y,z,yaw,size in [('study open book',-12.21,3.56,3.445,1.39,1.),
                                ('living open book',-3.19,3.30,3.149,-.23,1.04),
                                ('window reading notes',-2.46,.473,3.260,.81,.83)]:
        def at(a,b,h):
            return (x+size*(a*math.cos(yaw)-b*math.sin(yaw)),y+size*(a*math.sin(yaw)+b*math.cos(yaw)),z+h)
        d.box(label,linen,at(0,0,.005),(.320*size,.231*size,.010),'Z',yaw)
        d.box(label,paper,at(0,0,.011),(.302*size,.218*size,.013),'Z',yaw)
        nu,nv=30,12
        coords=[];faces=[];uv=[]
        for j in range(nv+1):
            for i in range(nu+1):
                s=i/nu*2-1; v=j/nv
                lift=.021*math.sin(abs(s)*math.pi*.92)+.013*max(0,s)**2*math.sin(v*math.pi)
                coords.append(at(s*.152,(v-.5)*.110*2,.012+lift))
        for j in range(nv):
            for i in range(nu):
                k=j*(nu+1)+i
                faces.append((k,k+1,k+nu+2,k+nu+1))
                uv.append([(i/nu,j/nv),((i+1)/nu,j/nv),((i+1)/nu,(j+1)/nv),(i/nu,(j+1)/nv)])
        d.surface(label,pages,coords,faces,uv,True)
    d.retired.update({'Collected | open-book.001','A5 | open book | book_open'})
    d.retired.update(name for name in d.original if name.startswith('Collected | open bookcase volume set'))
    for i,(slug,y,z,yaw,scale) in enumerate([
        ('book-row-with-leaning-book',.49,3.122,-1.63,1.00),('upright-book-row',.84,3.122,-1.54,.92),
        ('upright-book-row',.60,3.755,-1.57,1.01),('book-row-with-leaning-book',.92,3.755,-1.45,.81),
        ('book-row-with-leaning-book',.48,4.539,-1.62,1.01)]):
        for o in load_parts(d,slug,'shelf collection '+str(i+1)):
            o.matrix_world=Matrix.Translation((-.351,y,z))@Matrix.Rotation(yaw,4,'Z')@Matrix.Scale(scale,4)


def range_details(d):
    grate=d.material('cast iron ring grates',(.055,.050,.042),.77,.14)
    steel=d.material('brushed trim steel',(.32,.31,.282),.41,.75)
    ports=d.material('burner gas ports',(.013,.012,.010),.82,.15)
    letters=d.material('oven control marks',(.125,.109,.089),.81)
    d.retired.update(k for k in d.original if k.startswith('A3 | range | Cast pan support'))
    for x in (-3.14,-2.82):
        for y in (6.73,7.04):
            d.radial('oven cast supporting rings',grate,(x,y,3.586),[(0,.128),(.028,.129),(.028,.113),(0,.110),(0,.128)],48)
            for i in range(4):
                a=i*math.pi/2+math.pi*.25
                at=(x+.096*math.cos(a),y+.096*math.sin(a),3.621)
                d.box('oven raised pan supports',grate,at,(.105,.021,.024),'Z',a)
                foot=(x+.116*math.cos(a),y+.116*math.sin(a),3.579)
                d.box('oven grate feet',grate,foot,(.026,.018,.019),'Z',a)
            for i in range(20):
                a=i*math.tau/20
                at=(x+.054*math.cos(a),y+.054*math.sin(a),3.588)
                d.box('burner port detail',ports,at,(.010,.0035,.008),'Z',a)
    for x in [-2.98+.107*i for i in range(-2,3)]:
        for i in range(7):
            a=(.14+i/6*.72)*math.pi
            d.box('controlled knob tick marks',letters,(x+.037*math.cos(a),6.559,3.484+.037*math.sin(a)),
                  (.004,.0025,.0017),'Y',-a)
    for x in (-3.21,-2.75):
        d.box('brushed border of oven port',steel,(x,6.544,3.115),(.009,.008,.358))
    for z in (2.936,3.291):
        d.box('brushed border of oven port',steel,(-2.98,6.544,z),(.463,.008,.007))
    # The installed A3 range was height-fitted by 1.095 about the floor.
    # Map the added parts through that same fit, including fascia markings.
    prefixes=('oven ','burner ','controlled knob ','brushed border ')
    for (label,_),(vertices,_,_,_) in d.batches.items():
        if label.startswith(prefixes):
            vertices[:]=[(x,y,2.68+(z-2.68)*1.095) for x,y,z in vertices]
