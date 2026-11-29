# Cosine-weighted local accessibility. Store neutral, direction-independent AO in glTF
# vertex colours, with the same occlusion for sun and storm. No daylight shadow is baked.
solid=[o for o in objs if o.name.startswith(('Structure','Furniture','Cabinet','Sash','Joinery','Pergola','Chimney'))]
verts=[];polys=[]
for o in solid:
    offs=len(verts);verts.extend(v.co.copy() for v in o.data.vertices);polys.extend([tuple(offs+i for i in p.vertices) for p in o.data.polygons])
tree=BVHTree.FromPolygons(verts,polys,all_triangles=False)
directions=[V((cos(j*2.39996)*math.sqrt(1-(.13+j*.11)**2),sin(j*2.39996)*math.sqrt(1-(.13+j*.11)**2),.13+j*.11)) for j in range(8)]
for o in solid:
    data=o.data
    if data.color_attributes or len(data.vertices)>16000:continue
    ao=data.color_attributes.new(name='Accessibility',type='FLOAT_COLOR',domain='POINT')
    colors=[]
    for v in data.vertices:
        n=v.normal.normalized();q=n.to_track_quat('Z','Y') if n.length else Quaternion()
        shadow=0
        for d in directions:
            _,_,idx,dist=tree.ray_cast(v.co+n*.026,q@d,1.45)
            if idx is not None:shadow+=1-dist/1.45
        value=1-.52*shadow/len(directions)
        colors.extend((value,value,value,1))
    ao.data.foreach_set('color',colors)
# Blender preview camera and native lights.
def native_light(name,typ,pos,energy,col,size):
    light=bpy.data.lights.new(name,typ);o=bpy.data.objects.new(name,light);scene.collection.objects.link(o);o.location=pos;light.energy=energy;light.color=col
    if typ=='AREA':light.shape='DISK';light.size=size
    if typ=='SUN':light.angle=.12;o.rotation_euler=(.52,-.55,-.36)
native_light('Late morning | sun','SUN',(12,-9,15),2.7,(1,.87,.72),1)
native_light('Open sea | bounced sky','AREA',(1,3,4.9),370,(.72,.84,1),4)
scene.world=bpy.data.worlds.new('Coastal daylight');scene.world.use_nodes=True
scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.6,.74,.9,1)
scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.48
scene.render.engine='CYCLES';scene.cycles.samples=24
positions={'A1':([6.6,-13.15,1.66],[2.68,2.5,1.42],49),'A2':([-3.01,-5.67,4.15],[-5.54,-.98,3.85],56),'B1':([-5.03,.92,4.27],[-.58,3.74,3.75],63),'C1':([-5.03,.92,4.27],[-.58,3.74,3.75],63),'V1':([-5.6,10.8,4.58],[-3.8,2.8,4.12],63)}
for name,(p,t,fov) in positions.items():
    cam=bpy.data.cameras.new(name);o=bpy.data.objects.new('Study camera '+name,cam);scene.collection.objects.link(o);o.location=p;o.rotation_euler=(V(t)-V(p)).to_track_quat('-Z','Y').to_euler();cam.lens=24
    if name=='A1':scene.camera=o
anchors={'door':[-6.48,0,floor],'shore_entry':[3,-11,float(height(3,-11))],'path_to_town':[-14,18,float(height(-14,18))],'dock_reserved':[12,19,0]}
for k,p in anchors.items():
    o=bpy.data.objects.new(k,None);scene.collection.objects.link(o);o.location=p;o.empty_display_size=.35
walk_blocks.extend([[-8.155,-7.845,-3.095,-2.785],[-4.255,-3.945,-3.095,-2.785],[-8.16,-7.84,-.50,-.18],[-4.26,-3.94,-.50,-.18],[-6.51,-1.42,6.435,7.33],[-9.16,-8.42,4.91,6.73],[-4.55,-1.30,-.60,-.10]])
(assets/'ground-height.bin').write_bytes(grid_z.astype('<f4').tobytes())
layout=dict(walls=[west,east,south,north],blocks=walk_blocks,panes=window_panes,eye=eye,bedDoor=[partition_x,sum(bed_door)/2],grid=[xmin,xmax,ymin,ymax,nx,ny],roots=roots,pilotAssets=choices)
(assets/'survey.json').write_text(json.dumps(dict(cameras=positions,anchors=anchors,obstacles=obstacles,layout=layout,coordinates='Blender XYZ, Z up, metres',floor=floor),indent=2,default=float))
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(root/'art/Tidehaven Cove.blend'),compress=True)
bpy.ops.export_scene.gltf(filepath=str(assets/'cove.glb'),export_format='GLB',export_apply=True,export_vertex_color='ACTIVE',export_extras=True,export_cameras=False,export_lights=False,export_image_format='AUTO')
