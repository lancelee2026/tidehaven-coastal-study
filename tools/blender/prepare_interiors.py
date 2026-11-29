"""Mark provider furniture and the superseded pieces as standalone Blender assets."""
import json,sys
from pathlib import Path
import bpy,numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from prepare_pilots import empty,import_meshes,library,points,rigid,source,write_asset

def soften_palette(obj,slug):
    # Re-dye only the rug's albedo. Weave relief, normal, AO and roughness remain from the source.
    for m in obj.data.materials:
        bs=next((n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if not bs or not bs.inputs['Base Color'].is_linked:continue
        texture=next((n for n in m.node_tree.nodes if n.type=='TEX_IMAGE' and n.image.colorspace_settings.name=='sRGB'),None)
        if texture is None:continue
        original=texture.image;width,height=original.size
        pixels=np.empty(width*height*4,dtype=np.float32);original.pixels.foreach_get(pixels)
        pixels=pixels.reshape((-1,4))
        red,green,blue=pixels[:,:3].T.copy()
        light=np.clip((.21*red+.70*green+.09*blue),0,1)
        if slug=='wooden-table-02':
            pixels[:,:3]=np.clip(np.array([.53,.382,.249])+(light[:,None]-.39)*1.00,0,1)
        elif slug=='flatweave-kilim-rug':
            blue_yarn=(blue>red*.83)&(light<.57)
            crimson_yarn=(red>green*1.32)&(red>blue*1.35)
            cream=np.array([.80,.72,.60]);indigo=np.array([.34,.46,.55]);sand=np.array([.64,.56,.44])
            palette=np.where(crimson_yarn[:,None],cream,np.where(blue_yarn[:,None],indigo,sand))
            pixels[:,:3]=np.clip(palette+(light[:,None]-.30)*.29,0,1)
        else:
            pixels[:,:3]=np.clip(np.array([.68,.57,.42])+(light[:,None]-.29)*.59,0,1)
        regrade=bpy.data.images.new(slug+' coastal weave',width=width,height=height,alpha=True)
        regrade.colorspace_settings.name='sRGB';regrade.pixels.foreach_set(pixels.ravel());regrade.pack()
        texture.image=regrade

items={
    'oak-shelf-tevy':('coffee-table','decoded.glb','Oak coffee table with lower shelf'),
    'worn-bookcase-polyhaven':('wooden-bookshelf-worn','wooden_bookshelf_worn.gltf','Worn wooden bookcase'),
    'farmhouse-table-polyhaven':('wooden-table-02','wooden_table_02.gltf','Farmhouse dining table'),
    'indigo-coastal-kilim':('flatweave-kilim-rug','decoded.glb','Indigo and sand coastal kilim'),
    'honey-braided-rug':('braided-oval-rug','decoded.glb','Honey braided dining rug'),
    'sea-open-linen':('sheer-linen-curtains-open','decoded.glb','Drawn sheer linen curtains'),
    'bookcase-vine':('short-hanging-vine','decoded.glb','Short bookcase vine'),
    'pleated-birch-lamp':('table-lamp','decoded.glb','Pleated birch reading lamp'),
    'field-jug-tevy':('dried-flowers-in-jug','decoded.glb','Dried stems in stoneware jug'),
}
def prepare(ids=None):
    for asset_id,(slug,file,title) in items.items():
        if ids and asset_id not in ids:continue
        empty();objects=import_meshes(source/slug/file)
        if 'rug' in slug or slug=='wooden-table-02':
            for obj in objects:soften_palette(obj,slug)
        rigid(objects)
        write_asset(asset_id,title,objects)

def archive(baseline,fitted=False):
    legacy=[
        ('legacy-pegged-coffee-table','Archived pegged coffee table',('Furniture | pegged plank coffee table','Furniture | coffee table keepsakes')),
        ('legacy-window-bookcase','Archived window bookcase',('Cabinet | window library and linen drawers',)),
        ('legacy-turned-dining-table','Archived turned dining table and settings',('Furniture | turned oak dining suite','Furniture | dining table settings')),
        ('legacy-seaward-curtains','Archived first seaward curtains',('Curtains | Sea elevation',)),
    ]
    softgoods=[
        ('fitted-striped-table-runner','Fitted coastal striped dining runner',('Furniture | fitted dining runner',)),
        ('honey-flax-chaise-throw','Honey flax chaise throw',('Furniture | knitted throw on the chaise',)),
    ]
    for name,title,prefixes in softgoods if fitted else legacy:
        empty()
        with bpy.data.libraries.load(str(baseline),link=False) as (src,dst):
            dst.objects=[n for n in src.objects if n.startswith(prefixes)]
        meshes=[o for o in dst.objects if o is not None and o.type=='MESH']
        assert meshes,name
        for o in meshes:bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.update()
        # Archive the exact old surfaces, including the decorative bevels.
        depsgraph=bpy.context.evaluated_depsgraph_get()
        for o in meshes:
            if not o.modifiers:continue
            o.data=bpy.data.meshes.new_from_object(o.evaluated_get(depsgraph));o.modifiers.clear()
        rigid(meshes)
        write_asset(name,title,meshes)

args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
if args and args[0]=='--only':prepare(set(args[1:]))
elif args and args[0]=='--fitted':archive(Path(args[1]).resolve(),fitted=True)
elif args:archive(Path(args[0]).resolve())
else:prepare()
