"""Build the editable coastal study; run with Blender's background Python."""
import bpy, math, random, sys, json
from pathlib import Path
from mathutils import Vector, Quaternion
from mathutils.bvhtree import BVHTree
from math import sin,cos,pi
from collections import defaultdict
root=Path(__file__).resolve().parents[2];sys.path.insert(0,str(Path(__file__).parent))
from coast import height,shore,trail,surface_z,gx,gy,grid_z,xmin,xmax,ymin,ymax,nx,ny
from plan import west,east,south,north,width,depth,wall_t,floor,wall,ridge,elevations,door_x,door_width,door_height,eye,partition_x,bedroom_front,bed_door
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
rng=random.Random(916); U=rng.uniform
scene=bpy.context.scene;scene.unit_settings.system='METRIC'
choices=json.loads((root/'art/asset-selection.json').read_text())
# The authored floor plan and garden can still be rebuilt with the previous furniture.
interior_slots={
    'coffeeTable':('legacy-pegged-coffee-table','oak-shelf-tevy'),
    'bookcase':('legacy-window-bookcase','worn-bookcase-polyhaven'),
    'diningTable':('legacy-turned-dining-table','farmhouse-table-polyhaven'),
    'seaCurtains':('legacy-seaward-curtains','sea-open-linen'),
    'livingRug':('rug-tidal-stripe','rug-oushak','indigo-coastal-kilim'),
    'diningRug':('none','honey-braided-rug'),
    'bookcaseVine':('none','bookcase-vine'),
    'readingLamp':('none','pleated-birch-lamp'),
    'diningFlowers':('none','field-jug-tevy')
}
for slot,allowed in interior_slots.items():
    choices.setdefault(slot,allowed[0])
    if choices[slot] not in allowed:raise ValueError(f'Unknown asset for {slot}: {choices[slot]}')
for slot,allowed in {
    'diningChair':{'painted-wooden-chair-01','legacy-spindlebacks'},
    'frontDoorHandle':{'grab3d-door-handle','legacy-porch-pull'},
    'tidepoolRocks':{'coast-rocks-05-and-namaqualand-04','legacy-shore-rocks'},
}.items():
    if choices.get(slot) not in allowed:raise ValueError(f'Unknown selection for {slot}: {choices.get(slot)}')
assets=root/'web/assets';tex=root/'art/textures';V=Vector
def srgb(v):return ((v+.055)/1.055)**2.4 if v>.04045 else v/12.92
def rgb(s):return tuple(srgb(int(s[i:i+2],16)/255) for i in (0,2,4))
materials={};uvscale={}
def mat(name,color,texture=None,scale=1,normal=None,rough=.82):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*rgb(color),1)
    nodes=m.node_tree.nodes;link=m.node_tree.links.new
    bs=nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=rough;bs.inputs['Base Color'].default_value=m.diffuse_color
    if texture:
        im=nodes.new('ShaderNodeTexImage');im.image=bpy.data.images.load(str(tex/(texture+'.jpg')),check_existing=True)
        link(im.outputs['Color'],bs.inputs['Base Color'])
    if normal:
        im=nodes.new('ShaderNodeTexImage');im.image=bpy.data.images.load(str(tex/(normal+'.jpg')),check_existing=True);im.image.colorspace_settings.name='Non-Color'
        nm=nodes.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.37;link(im.outputs['Color'],nm.inputs['Color']);link(nm.outputs[0],bs.inputs['Normal'])
    if name in ('Vine','Petal','Meadow','Canopy','Blades','Bark','Crockery','Cliff','Spines'):
        node=nodes.new('ShaderNodeVertexColor');node.layer_name='Tint';link(node.outputs['Color'],bs.inputs['Base Color'])
    materials[name]=m;uvscale[name]=scale
for args in [('Limewash','e2d4b9','plaster',1.5,'plaster-normal'),('Oak','c09162','oak',1.5,'timber-normal'),('Floor','c79970','floor',2.3),('Slate','56636a','slates',2.25),('Footing','918475','stonework',1.85),('Linen','cfba96','linen',.78,'linen-normal'),('Tapestry','af9378','rug',1),('Marine print','9e8664','picture',1),('Cabinet tile','e9d7b8','tiles',1),('Sea green','526955'),('Blue paint','769192'),('Ivory','e2d4b8'),('Warm wood','a67e57'),('Iron','4f4b40'),('Brass','bc9150'),('Stripes','567d8c'),('Roof lining','d8bd98'),('Ground','819047','coastal-ground',1),('Far meadow','89965e'),('Granite','948775','granite',1.8),('Glass lamp','ffc77b'),('Earthenware','b87958'),('Honey','cfa45d'),('Book blue','596d76'),('Book sage','83947d'),('Book rose','ab8067'),('Window light','eed8ae'),('Bark','806e50'),('Canopy','748147'),('Vine','4e813f'),('Blades','829047'),('Petal','fce3bd'),('Meadow','89a449'),('Spines','cba167'),('Crockery','a6b2a6'),('Cliff','857d67')]:mat(*args)
mat('Cabinet oak','c6a078','floor',1.15,None,.48)
mat('Sash oak','c6a078','floor',1.65,None,.58)
mat('Wood pegs','917951',rough=.66)
mat('Salt-dark granite','817e71','granite',1.8,None,.40)
mat('Patterned linen','d6c6af','floral',.55,'linen-normal',.88)
mat('Sprig cotton','e0cbb1','sprig-cotton',.71,'linen-normal',.89)
mat('Channel quilt','a7b6ab','shore-quilt',.73,'linen-normal',.87)
mat('Knitted wool','d2b291','weave',.42,'linen-normal',.96)
mat('Milk paint','c3c5b5',rough=.80)
mat('Meadow green','5e7351',rough=.72)
mat('Casement glass','b1c7c8',rough=.13)
pane=materials['Casement glass'].node_tree.nodes.get('Principled BSDF')
pane.inputs['Alpha'].default_value=.052
mat('Interior lime','e9dbca','plaster',1.35,'plaster-normal',.94)
mat('Weathered brass','9a8562',rough=.49)
# Solid structural materials have outward-facing polygons.
for name in ('Limewash','Interior lime','Cabinet oak','Sash oak','Slate','Floor','Footing','Oak','Sea green','Blue paint'):
    materials[name].use_backface_culling=True
# Semantic objects remain separate in Blender. Scene export is batched by material in the browser.
batches={};part='Studio'
def group(n):
    global part
    part=n
def mesh(m,verts,faces,uv=None,color=None,shade=False):
    key=(part,m)
    if key not in batches:batches[key]=[[],[],[],[],[]]
    vs,fs,us,cs,ss=batches[key];base=len(vs)
    vs.extend(tuple(v) for v in verts);fs.extend(tuple(i+base for i in f) for f in faces)
    for k,f in enumerate(faces):
        if uv is not None:us.extend(uv[k])
        else:us.extend((verts[i][0]/uvscale[m],verts[i][2]/uvscale[m]) for i in f)
    if color is not None:cs.extend([color]*len(verts))
    ss.extend([shade]*len(faces))
def box(m,c,dimensions,rot=None):
    x,y,z=[v*.5 for v in dimensions]
    local=[V((a*x,b*y,d*z)) for a,b,d in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
    faces=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    us=[]
    for ids in faces:
        w=(local[ids[1]]-local[ids[0]]).length/uvscale[m];h=(local[ids[3]]-local[ids[0]]).length/uvscale[m]
        if m in ('Oak','Cabinet oak','Sash oak') and h>w:
            us.append([(0,0),(0,w),(h,w),(h,0)]);continue
        if m in ('Marine print','Tapestry','Cabinet tile'):w=h=1
        us.append([(0,0),(w,0),(w,h),(0,h)])
    mesh(m,[(rot@v if rot else v)+V(c) for v in local],faces,us)
def bar(m,a,b,w,d=None):
    a,b=V(a),V(b);v=b-a
    box(m,(a+b)*.5,(w,d or w,v.length),v.to_track_quat('Z','Y'))
def rod(m,a,b,r1,r2=None,n=9,col=None):
    a,b=V(a),V(b);v=b-a
    if v.length<.0001:return
    q=v.to_track_quat('Z','Y');r2=r1 if r2 is None else r2
    vs=[p+q@V((cos(i*2*pi/n)*r,sin(i*2*pi/n)*r,0)) for p,r in ((a,r1),(b,r2)) for i in range(n)]
    fs=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]+[tuple(reversed(range(n))),tuple(range(n,n*2))]
    mesh(m,vs,fs,color=col,shade=True)
def spun(m,c,profile,n=24,col=None):
    x,y,z=c;vs=[];fs=[]
    for h,r in profile:
        for j in range(n):vs.append((x+r*cos(2*pi*j/n),y+r*sin(2*pi*j/n),z+h))
    for k in range(len(profile)-1):
        for j in range(n):fs.append((k*n+j,k*n+(j+1)%n,(k+1)*n+(j+1)%n,(k+1)*n+j))
    fs+= [tuple(reversed(range(n))),tuple(range((len(profile)-1)*n,len(profile)*n))]
    mesh(m,vs,fs,color=col,shade=True)
def sheet(m,rows,cols,fun,uvfun=None,col=None):
    vs=[fun(i/cols,j/rows) for j in range(rows+1) for i in range(cols+1)]
    fs=[(j*(cols+1)+i,j*(cols+1)+i+1,(j+1)*(cols+1)+i+1,(j+1)*(cols+1)+i) for j in range(rows) for i in range(cols)]
    uvs=[tuple((uvfun or (lambda u,v:(u,v)))((k%(cols+1))/cols,(k//(cols+1))/rows) for k in f) for f in fs]
    mesh(m,vs,fs,uvs,color=col,shade=True)
def model_objects():
    made=[]
    for (label,m),(vs,fs,uv,cs,ss) in batches.items():
        data=bpy.data.meshes.new(label+' '+m);data.from_pydata(vs,[],fs);data.update()
        layer=data.uv_layers.new(name='UVMap');import numpy as np
        layer.uv.foreach_set('vector',np.asarray(uv,dtype='f').reshape(-1))
        data.polygons.foreach_set('use_smooth',ss)
        if cs:
            layer=data.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT');layer.data.foreach_set('color',np.asarray(cs,dtype='f').reshape(-1))
        obj=bpy.data.objects.new(label+' · '+m,data);scene.collection.objects.link(obj);data.materials.append(materials[m]);made.append(obj)
        if label=='Furniture | fitted dining runner' and m=='Deck stripe':
            cloth=obj.modifiers.new('Woven textile and finished underside','SOLIDIFY');cloth.thickness=.0017;cloth.offset=-.4
        if label.startswith(('Joinery','Cabinet','Sash','Pergola','Furniture','Structure')) and m in ('Oak','Sea green','Blue paint','Ivory','Warm wood','Floor','Brass','Sash oak','Cabinet oak','Warm oak','Painted dresser','Worn oak','Porcelain'):
            mod=obj.modifiers.new('Soft milled edges','BEVEL');mod.width=.012;mod.segments=2
            mod=obj.modifiers.new('Face weighted normals','WEIGHTED_NORMAL')
    batches.clear()
    return made
def loadscript(name):exec(compile((Path(__file__).parent/name).read_text(),name,'exec'),globals())
loadscript('living_joinery.py')
loadscript('architecture.py')
loadscript('residence.py')
loadscript('living_styling.py')
loadscript('garden.py')
objs=model_objects()
loadscript('fittings.py')
loadscript('sofa_textiles.py')
loadscript('place_pilot_assets.py')
loadscript('interior_a.py')
bpy.context.view_layer.update()
loadscript('tree_lod.py')
loadscript('root_contact.py')
loadscript('occlusion.py')
loadscript('finish.py')
