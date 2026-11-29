from mathutils import Matrix
# Import actual source geometry once, keep linked editable Blender meshes.
def read_asset(path,variant=None):
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    all_objects=list(set(bpy.data.objects)-before)
    selected=[o for o in all_objects if o.type=='MESH' and (variant is None or variant in o.name)]
    if not selected:raise ValueError((path,[o.name for o in all_objects]))
    pieces=[]
    for o in selected:
        if len(o.data.polygons)>4500:
            mod=o.modifiers.new('Realtime silhouette budget','DECIMATE')
            mod.ratio=min(1,(45000 if 'island_tree' in str(path) else 3900 if 'searsia' in str(path) else 7200)/len(o.data.polygons))
            evaluated=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
            meshdata=bpy.data.meshes.new_from_object(evaluated)
        else:meshdata=o.data.copy()
        meshdata.transform(o.matrix_world);pieces.append(meshdata)
    for o in all_objects:bpy.data.objects.remove(o,do_unlink=True)
    bounds=[v.co for data in pieces for v in data.vertices];lo=V([min(p[i] for p in bounds) for i in range(3)]);hi=V([max(p[i] for p in bounds) for i in range(3)])
    for data in pieces:data.transform(Matrix.Translation(V((-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z))))
    return pieces,hi-lo
def place(asset,label,x,y,z,size,axis=2,yaw=0):
    pieces,dims=asset
    placed=[]
    for meshdata in pieces:
        o=bpy.data.objects.new(label,meshdata);scene.collection.objects.link(o)
        o.location=(x,y,z);o.rotation_euler.z=yaw;o.scale=(size/dims[axis],)*3
        placed.append(o)
    if any(tag in label for tag in ('sofa','Rockingchair','wicker_basket','armchair')) and z<floor+.10:
        bpy.context.view_layer.update()
        bounds=[obj.matrix_world@V(c) for obj in placed for c in obj.bound_box]
        walk_blocks.append([min(p.x for p in bounds),max(p.x for p in bounds),min(p.y for p in bounds),max(p.y for p in bounds)])
coffee_edited=choices['coffeeTable']=='oak-shelf-tevy'
coffee_flowers=(-2.89,3.93) if coffee_edited else (-2.69,3.66)
cabinet_edited=choices['bookcase']=='worn-bookcase-polyhaven'
public=root/'art/inputs/northlight/models'
for name,placements in {
 'mantel_clock_01':[(-8.82,5.91,floor+1.374,.29,-pi/2)],
 'book_encyclopedia_set_01':[(-10.50,.56,floor+.651,.20,-.35)],
 'Rockingchair_01':[(-7.58,-1.71,floor,1.13,-.41),(-2.19,5.69,floor,1.11,-2.13),(-11.65,1.11,floor,1.13,1.99)],
 'ceramic_vase_02':[(*coffee_flowers,floor+.47,.25,.7),(-1.06,7.01,floor+2.455,.25,.0)],
 'vintage_oil_lamp':[(-3.42,4.045,floor+.467,.20,0) if coffee_edited else (-3.46,4.13,floor+.467,.20,0),(-.43,.98,floor+1.429,.205,0) if cabinet_edited else (-.43,.91,floor+1.902,.205,0)],
 'wicker_basket_01':[(-1.19,1.37,floor,.23,.10) if coffee_edited else (-3.14,3.93,floor+.135,.19,.10),(-7.53,6.45,floor,.46,-.21)],
 'antique_ceramic_vase_01':[(-5.89,6.87,floor+.97,.36,0)]}.items():
    asset=read_asset(public/(name+'.glb'))
    for x,y,z,s,an in placements:place(asset,'Collected | '+name,x,y,z,s,2,an)
# Scanned low shrubs frame the trees. Only sources are reused; planting beds are newly laid out.
veg=root/'art/inputs/coast/veg'
for name,variant,n,rr in [('searsia_lucida','_b_',23,(.65,1.48)),('fern_02',None,17,(.32,.76)),('shrub_sorrel_01',None,16,(.15,.39))]:
    path=next((veg/name).glob('*.gltf'))
    info=json.loads(path.read_text())
    if variant is None:variant=next((o['name'] for o in info['nodes'] if 'mesh' in o),None)
    asset=read_asset(path,variant)
    for i in range(n):
        cx,cy=rng.choice([(2.3,7.8),(-9,-3),(-9.6,6),(-3.2,-.7),(-5,-7.9),(2.5,15),(-11.5,-12),(-6.7,10.6),(4.3,24)])
        x,y=cx+rng.gauss(0,.93),cy+rng.gauss(0,.72)
        if clear(x,y):place(asset,'Botanical | '+name,x,y,h(x,y)-.025,U(*rr),2,U(-pi,pi))
# Scanned mature maritime trees: linked instances, with a separate silhouette budget.
for name,layout in {
'island_tree_02':[(-10.6,-4.9,6.3,.32),(-2.6,-15.0,5.1,-1.45),(3.1,9.2,5.35,1.24),(3.5,17,3.8,-.8),(-16.9,10.65,5.9,2.3),(-14,-19,5.7,.4),(5,29.5,3.8,1.4),(-10,42,5.0,-1)],
'island_tree_01':[(-16.71,1.7,7.13,-.94),(-9,15,5.7,.84),(-16,-8,6.8,1.71),(-15,-28,6.2,-.6),(-7.3,29,4.8,1.2)]}.items():
    asset=read_asset(root/'art/source'/name/(name+'.gltf'))
    for x,y,s,an in layout:
        place(asset,'Coastal trees | '+name,x,y,h(x,y)-.04,s,2,an)
props=root/'art/source/props'
for name,layout in {
'coastal-sofa':[(-1.40,3.72,floor,2.66,0,-1.51)],
'open-book':[(-12.25,3.93,floor+.787,.34,0,.91),(-3.19,3.30,floor+.469,.44,0,-.23) if coffee_edited else (-3.18,3.22,floor+.481,.44,0,-.34)],
'cappuccino-cup-and-saucer':[(-3.33,3.68,floor+.469,.17,0,-.15) if coffee_edited else (-3.47,3.73,floor+.48,.17,0,-.15),(-5.83,4.47,floor+.789,.20,0,1.42),(-5.24,-1.47,floor+.79,.17,0,-.35)],
'blue-enamel-coffee-pot':[(-3.40,6.93,floor+.999,.29,2,.3)],
'potted-houseplant':[(-12.2,3.17,floor+.787,.31,2,-.5),(-.35,.94,floor+2.301,.40,2,.3) if cabinet_edited else (-.35,.72,floor+2.821,.40,2,.3),(-1.70,6.85,floor+.974,.53,2,1.1),(-2.08,-.33,floor+.75,.40,2,1.1)],
'folded-wool-throw':[(-10.30,2.62,floor+1.946,.64,0,-.07)]}.items():
    asset=read_asset(props/(name+'.glb'))
    for x,y,z,s,axis,rot in layout:place(asset,'Collected | '+name,x,y,z,s,axis,rot)
