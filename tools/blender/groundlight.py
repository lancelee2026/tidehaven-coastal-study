"""Bake four soft visibility samples into the ground UV layout from the actual saved scene."""
import bpy,numpy as np
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import sys
root=Path(__file__).resolve().parents[2];sys.path.insert(0,str(Path(__file__).parent));from coast import height
verts=[];polys=[]
for o in bpy.context.scene.objects:
    if o.type!='MESH' or o.name.startswith(('Distance','Land |','Meadow','Hydrangeas','Garden | ribbon','Landmark','Headland','Furniture','Collected','Cabinet')):continue
    if o.name.startswith('Coastal trees') or o.name.startswith(('Structure','Joinery','Chimney','Rock garden','Pergola','Botanical','Roses')):
        start=len(verts);verts.extend(o.matrix_world@v.co for v in o.data.vertices);polys.extend(tuple(start+i for i in p.vertices) for p in o.data.polygons)
tree=BVHTree.FromPolygons(verts,polys);w,h=512,820
x=np.linspace(-34,34,w);y=np.linspace(-38,71,h);X,Y=np.meshgrid(x,y);Z=height(X,Y)
out=np.ones((h,w,4),'f')
directions=[Vector((12.5+a,-16+b,15)).normalized() for a,b in [(-.72,.18),(.37,-.66),(.21,.56)]]
for j in range(h):
    for i in range(w):
        if X[j,i]>29 or X[j,i]<-24 or Y[j,i]>52:continue
        p=(float(X[j,i]),float(Y[j,i]),float(Z[j,i])+.05)
        vis=sum(tree.ray_cast(p,d,34)[2] is None for d in directions)/3
        out[j,i,:3]=.43+vis*.57
im=bpy.data.images.new('Ground sun visibility',width=w,height=h,alpha=False);im.colorspace_settings.name='Non-Color';im.pixels.foreach_set(out.ravel());im.filepath_raw=str(root/'web/assets/ground-sun.png');im.file_format='PNG';im.save()
