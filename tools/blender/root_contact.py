"""Seat each scanned root skirt against the same ground triangles used for walking."""
import numpy as np
roots=[]
for o in list(scene.collection.objects):
    if o.get('range_variant')!='near':continue
    near_world=o.matrix_world
    sibling=next(q for q in scene.collection.objects if q.get('range_variant')=='distance' and (q.matrix_world.translation-near_world.translation).length<.001)
    def points(obj):
        values=np.empty(len(obj.data.vertices)*3,'f');obj.data.vertices.foreach_get('co',values)
        mm=np.asarray(obj.matrix_world);return values.reshape(-1,3)@mm[:3,:3].T+mm[:3,3]
    initial=points(o);base=initial[:,2].min()
    collar=initial[initial[:,2]<base+.145]
    center=np.median(collar[:,:2],axis=0)
    ref=float(surface_z(*center))
    for obj in (o,sibling):
        pts=points(obj);relative=pts[:,2]-base
        weight=1-np.clip((relative-.09)/.80,0,1)
        weight=weight*weight*(3-2*weight)
        # Cut rim is entirely below grade. The buttress above it keeps its relief.
        # Let the lower buttress spread along the slope before its terminal rim enters the soil.
        flare=1+.21*np.maximum(0,1-relative/.48)**2
        pts[:,:2]=center+(pts[:,:2]-center)*flare[:,None]
        target=surface_z(pts[:,0],pts[:,1])-.174+relative
        pts[:,2]+=ref-base-.06
        pts[:,2]+=(target-pts[:,2])*weight
        inv=np.asarray(obj.matrix_world.inverted())
        local=(pts@inv[:3,:3].T+inv[:3,3]).astype('f')
        obj.data=obj.data.copy();obj.data.vertices.foreach_set('co',local.reshape(-1));obj.data.update()
    final=points(o);rim=initial[:,2]-base
    exposed=final[rim<.13]
    largest=float(np.max(exposed[:,2]-surface_z(exposed[:,0],exposed[:,1])))
    if largest>.005:raise ValueError(('Root lip above slope',o.name,largest))
    radius=np.maximum(.19,(np.percentile(collar[:,:2],90,axis=0)-np.percentile(collar[:,:2],10,axis=0))*.40)
    obstacles.append([*center,*radius])
    roots.append(dict(tree=o.name,center=center.tolist(),highestRim=round(largest,4)))
