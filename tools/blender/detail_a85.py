"""Small mesh and material builders for the surveyed A8.5 details."""
import math
import bpy
import bmesh
from mathutils import Matrix, Vector
from mathutils.geometry import normal


class Details:
    def __init__(self, scene, original):
        self.scene=scene
        self.original=original
        self.collection=bpy.data.collections.new('A8.5 | fitted details')
        scene.collection.children.link(self.collection)
        self.retired=set()
        self.batches={}
        self.reused=set()

    def material(self,name,color,roughness=.7,metallic=0.):
        mat=bpy.data.materials.new('A85 '+name)
        mat.use_nodes=True
        bs=mat.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=(*color,1)
        bs.inputs['Roughness'].default_value=roughness
        bs.inputs['Metallic'].default_value=metallic
        return mat

    def reuse(self,name):
        mat=next(m for o in self.original.values() for m in o.data.materials if m and m.name==name)
        self.reused.add(mat)
        return mat

    def object(self,label,mesh):
        o=bpy.data.objects.new('A85 | '+label,mesh)
        self.collection.objects.link(o)
        return o

    def surface(self,label,material,vertices,faces,uv=None,smooth=False):
        key=(label,material)
        points,polys,coords,flags=self.batches.setdefault(key,([],[],[],[]))
        start=len(points)
        points.extend(vertices)
        for i,f in enumerate(faces):
            face=tuple(start+j for j in f)
            polys.append(face)
            flags.append(smooth)
            if uv is not None:
                coords.extend(uv[i])
            else:
                n=normal([Vector(vertices[k]) for k in f])
                drop=max(range(3),key=lambda a:abs(n[a]))
                a,b=[axis for axis in range(3) if axis!=drop]
                coords.extend((vertices[k][a]*1.36,vertices[k][b]*1.36) for k in f)

    def box(self,label,mat,at,dim,axis=None,angle=0.):
        translation=Matrix.Translation(Vector(at))
        rotation=Matrix.Rotation(angle,4,axis) if axis else Matrix.Identity(4)
        m=translation@rotation@Matrix.Diagonal((*[d*.5 for d in dim],1))
        v=[m@Vector((x,y,z)) for z in (-1,1) for y in (-1,1) for x in (-1,1)]
        self.surface(label,mat,v,[(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)])

    def radial(self,label,mat,center,rings,segments=40,up=(0,0,1),flat_uv=False,cap=False):
        origin=Vector(center)
        basis=Vector(up).normalized().to_track_quat('Z','Y')
        vertices=[origin+basis@Vector((r*math.cos(2*math.pi*i/segments),r*math.sin(2*math.pi*i/segments),h))
                  for h,r in rings for i in range(segments)]
        faces=[]; uv=[]
        max_radius=max(r for _,r in rings)
        for j in range(len(rings)-1):
            for i in range(segments):
                n=(i+1)%segments
                f=(j*segments+i,j*segments+n,(j+1)*segments+n,(j+1)*segments+i)
                faces.append(f)
                if flat_uv:
                    uv.append([tuple(.5+c/max_radius*.49 for c in ((basis.inverted()@(vertices[k]-origin)).xy)) for k in f])
                else:
                    uv.append([(i/segments,j/(len(rings)-1)),((i+1)/segments,j/(len(rings)-1)),
                               ((i+1)/segments,(j+1)/(len(rings)-1)),(i/segments,(j+1)/(len(rings)-1))])
        self.surface(label,mat,vertices,faces,uv,smooth=True)
        if cap:
            self.surface(label,mat,vertices,[tuple(reversed(range(segments)))])

    def rod(self,label,mat,a,b,r,segments=12):
        vector=Vector(b)-Vector(a)
        self.radial(label,mat,a,[(0.,r),(vector.length,r)],segments,vector,cap=True)

    def preserve(self,name,keep):
        o=self.original[name]
        self.retired.add(name)
        mesh=o.data.copy()
        bm=bmesh.new()
        bm.from_mesh(mesh)
        mm=o.matrix_world
        gone=[f for f in bm.faces if not keep(mm@f.calc_center_median())]
        bmesh.ops.delete(bm,geom=gone,context='FACES')
        if not bm.faces:
            bm.free()
            return
        bm.to_mesh(mesh)
        bm.free()
        new=self.object('retained '+name,mesh)
        new.matrix_world=mm
        self.reused.update(m for m in mesh.materials if m)

    def finish(self):
        outputs=[]
        for (label,material),(vertices,faces,coords,flags) in self.batches.items():
            mesh=bpy.data.meshes.new(label)
            mesh.from_pydata(vertices,[],faces)
            mesh.polygons.foreach_set('use_smooth',flags)
            uv=mesh.uv_layers.new()
            uv.uv.foreach_set('vector',[v for p in coords for v in p])
            mesh.materials.append(material)
            mesh.update()
            outputs.append(self.object(label+' · '+material.name,mesh))
        return outputs
