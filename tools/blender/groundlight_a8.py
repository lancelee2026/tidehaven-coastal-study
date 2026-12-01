"""Bake A8 exterior ground visibility from the actual instances and leaf masks."""
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from coast import surface_z


def texture_upstream(socket):
    for link in socket.links:
        node=link.from_node
        if node.type=='TEX_IMAGE':
            return node.image
        for item in node.inputs:
            image=texture_upstream(item)
            if image is not None:
                return image
    return None


def cutout_faces(obj, mask, cutoff=.35):
    mesh = obj.data
    uv = mesh.uv_layers.active.uv
    leaf_slot = next(i for i,m in enumerate(mesh.materials) if m.name.endswith('_leaves'))
    h,w = mask.shape
    for face in mesh.polygons:
        if face.material_index==leaf_slot:
            # Test face corners and centre against the supplied leaf mask.
            coords = [uv[j].vector for j in face.loop_indices]
            coords.append(sum(coords,Vector((0,0)))/len(coords))
            if not any(mask[min(h-1,int((p.y%1)*h)),min(w-1,int((p.x%1)*w))]>cutoff for p in coords):
                continue
        yield face.vertices


def bake_ground_visibility(original, templates, placements, olives, forest, out):
    vertices,polygons=[],[]
    def add(mesh,matrix,faces=None):
        offset=len(vertices)
        vertices.extend(matrix@v.co for v in mesh.vertices)
        polygons.extend(tuple(offset+i for i in f) for f in (
            faces if faces is not None else (p.vertices for p in mesh.polygons)
        ))

    masks = {}
    for key in ('01','02'):
        p=out/f'island_tree_{key}-cutout.png'
        image=bpy.data.images.load(str(p),check_existing=True)
        w,h=image.size
        image.colorspace_settings.name='Non-Color'
        rgba=np.empty((h,w,4),dtype='f')
        image.pixels.foreach_get(rgba.ravel())
        masks[key]=rgba[:,:,0]
    olive=templates['olive-near']
    foliage=next(m for m in olive.data.materials if m.name.endswith('_leaves'))
    image=texture_upstream(foliage.node_tree.nodes.get('Principled BSDF').inputs['Alpha'])
    width,height=image.size
    alpha=np.empty((height,width,4),dtype='f')
    image.pixels.foreach_get(alpha.ravel())
    olive_faces=list(cutout_faces(olive,alpha[:,:,3],.76))
    for o in original:
        if o.type!='MESH':
            continue
        if o.name in forest:
            key=o.name.split('island_tree_')[1][:2]
            tree=forest[o.name]
            add(tree.data,o.matrix_world,cutout_faces(tree,masks[key]))
        elif o.name.startswith(('Structure |','Joinery |','Chimney','Pergola |',
                                'Rock garden | scan','Land | winding stone steps')):
            add(o.data,o.matrix_world)
    for matrix in olives.values():
        add(olive.data,matrix,olive_faces)
    for name in ('ledge','weathered'):
        for transform in placements[name]:
            add(templates[name].data,transform)
    tree=BVHTree.FromPolygons(vertices,polygons)
    w,h=512,820
    x,y=np.meshgrid(np.linspace(-34,34,w),np.linspace(-38,71,h))
    heights=surface_z(x,y)
    shadow=np.ones((h,w,4),dtype='f')
    rays=[Vector((12.5+dx,-16+dy,15)).normalized() for dx,dy in
          ((-1.16,.20),(.48,-.91),(.24,.68),(.81,.50),(-.34,-.43))]
    for j,i in zip(*np.nonzero((x>-26)&(x<32)&(y<65))):
        p=Vector((x[j,i],y[j,i],heights[j,i]+.048))
        visibility=sum(tree.ray_cast(p,d,35)[2] is None for d in rays)/len(rays)
        shadow[j,i,:3]=.47+.53*visibility
    image=bpy.data.images.new('A8 outdoor ground visibility',width=w,height=h,alpha=False)
    image.colorspace_settings.name='Non-Color'
    image.pixels.foreach_set(shadow.ravel())
    image.filepath_raw=str(out/'ground-sun.png')
    image.file_format='PNG'
    image.save()
