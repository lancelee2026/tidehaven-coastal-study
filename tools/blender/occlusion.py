"""Ray-bake a neutral floor accessibility texture through the furnished Blender scene."""
import numpy as np
from mathutils import Matrix
geometry=[];faces=[]
for ob in scene.collection.objects:
    if ob.type!='MESH' or ob.name.startswith(('Land','Rock','Meadow','Landmark','Coastal trees','Botanical','Garden','Wind-pruned','Roses','Hydrangeas','Furniture | library indigo kilim','Furniture | library braided dining rug')):continue
    meshdata=ob.data;off=len(geometry)
    geometry.extend(ob.matrix_world@v.co for v in meshdata.vertices)
    faces.extend([tuple(off+i for i in p.vertices) for p in meshdata.polygons])
roomtree=BVHTree.FromPolygons(geometry,faces)
size=128;values=np.ones((size,size,4),dtype='float32')
rr=random.Random(601);directions=[]
for i in range(28):
    z=(i+.5)/28;angle=i*2.399963
    directions.append(V((math.sqrt(1-z*z)*cos(angle),math.sqrt(1-z*z)*sin(angle),z)))
for j in range(size):
    for i in range(size):
        p=V((west+(i+.5)*width/size,south+(j+.5)*depth/size,floor+.023))
        total=0
        for direction in directions:
            _,_,idx,d=roomtree.ray_cast(p,direction,2.15)
            if idx is not None:total+=(1-d/2.15)**1.45
        values[j,i,:3]=1-.68*total/len(directions)
im=bpy.data.images.new('Baked floor accessibility',width=size,height=size,alpha=False);im.colorspace_settings.name='Non-Color'
im.pixels.foreach_set(values.reshape(-1));im.filepath_raw=str(assets/'floor-ao.png');im.file_format='PNG';im.save()
# Terrain accessibility from ground-contact footprints, sampled into the exported mesh.
groundobj=next(o for o in objs if o.name.startswith('Land | cove'))
coords=np.empty(len(groundobj.data.vertices)*3,np.float32);groundobj.data.vertices.foreach_get('co',coords);coords=coords.reshape(-1,3)
ao=np.ones(len(coords))
for x,y,rx,ry in obstacles:
    dist=((coords[:,0]-x)/(rx+.42))**2+((coords[:,1]-y)/(ry+.42))**2
    ao=np.minimum(ao,1-.42*np.exp(-1.35*dist))
attr=groundobj.data.color_attributes.new(name='Contact',type='FLOAT_COLOR',domain='POINT')
attr.data.foreach_set('color',np.column_stack([ao,ao,ao,np.ones_like(ao)]).astype('f').ravel())
