"""Isolate selected professional assets and archive the displaced A layers."""
import sys
from pathlib import Path
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from a3_assets import ARCHIVES, BASELINE, SOURCES, retired_layer
from prepare_pilots import empty,import_meshes,library,rigid,select_subset,source,write_asset


def prepare():
    for asset, (slug, file, title) in SOURCES.items():
        if (library/asset/'v1/asset.blend').exists():
            continue
        empty()
        pieces = import_meshes(source/slug/file)
        anchor = None
        if asset == 'tevy-kitchen-sink-inset':
            body = next(o for o in pieces if o.name.startswith('sink_unit_body'))
            keep = {v.index for v in body.data.vertices if (body.matrix_world@v.co).z >= .721}
            select_subset(body, keep.__contains__)
            pieces = [body]
            anchor = Vector((0,0,.90))
        if asset == 'innerscene-ivory-range':
            anchor = Vector((0,0,0))
        rigid(pieces, anchor=anchor)
        write_asset(asset,title,pieces)


def archive():
    for asset, title in ARCHIVES.items():
        if (library/asset/'v1/asset.blend').exists():
            continue
        empty()
        with bpy.data.libraries.load(str(BASELINE),link=False) as (available,loaded):
            loaded.objects=[name for name in available.objects if name.startswith(('Cabinet |','Collected |'))]
        parts=[o for o in loaded.objects if o.type=='MESH' and retired_layer(o)==asset]
        if not parts:
            raise RuntimeError(f'Archive {asset} has no matching geometry')
        for part in parts:
            bpy.context.scene.collection.objects.link(part)
        bpy.context.view_layer.update()
        depsgraph=bpy.context.evaluated_depsgraph_get()
        for part in parts:
            if part.modifiers:
                part.data=bpy.data.meshes.new_from_object(part.evaluated_get(depsgraph))
                part.modifiers.clear()
        rigid(parts)
        write_asset(asset,title,parts)


prepare()
archive()
