"""Build a second, distance-only mesh from the imported coastal trees inside the editable source file."""
for obj in list(scene.collection.objects):
    if not obj.name.startswith('Coastal trees'):continue
    for existing in [obj.data]:
        key=existing.name+' | distance'
        lod=bpy.data.meshes.get(key)
        if lod is None:
            tmp=obj.copy();scene.collection.objects.link(tmp)
            mod=tmp.modifiers.new('Far foliage','DECIMATE');mod.ratio=.26
            lod=bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()));lod.name=key
            bpy.data.objects.remove(tmp,do_unlink=True)
        far=bpy.data.objects.new('Distance '+obj.name,lod);scene.collection.objects.link(far)
        far.matrix_world=obj.matrix_world.copy();far['range_variant']='distance';obj['range_variant']='near'
        # Meshes are kept in a separate library at export time; Blender opens on the full-detail scene.
        far.hide_render=True;far.hide_set(True)
