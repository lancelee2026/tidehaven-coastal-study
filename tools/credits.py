"""Validate source metadata for the exact scans, textures and furnishings used here."""
import concurrent.futures,json,subprocess
from pathlib import Path
root=Path(__file__).resolve().parents[1]
models='mantel_clock_01 book_encyclopedia_set_01 Rockingchair_01 ceramic_vase_02 vintage_oil_lamp wicker_basket_01 antique_ceramic_vase_01 searsia_lucida fern_02 shrub_sorrel_01 island_tree_02 island_tree_01 grass_medium_02 grass_bermuda_01 grass_medium_01 flower_gazania flower_heliophila dandelion_01'.split()
textures='fabric_pattern_05 white_plaster_02 wood_table_worn oak_wood_planks rough_linen knitted_fleece roof_slates_03 coast_land_rocks_01 leafy_grass coast_sand_01 rocky_trail kloofendal_48d_partly_cloudy_puresky'.split()
props='corner-sofa open-book cappuccino-cup-and-saucer blue-enamel-coffee-pot potted-houseplant folded-wool-throw'.split()
def fetch(url):return subprocess.check_output(['curl','-fsSL','--retry','2','--max-time','30',url])
def check(key):
    if key in props:
        url='https://tevy.dev/models/'+key
        assert 'cc0' in fetch(url).decode().lower()
        return dict(asset=key,author='tevy',url=url,license='CC0 1.0',modification='Decoded local mesh/texture assets into editable Blender meshes, resized and arranged. Sofa fabric re-dyed.')
    meta=json.loads(fetch('https://api.polyhaven.com/info/'+key))
    return dict(asset=key,author=', '.join(meta['authors']),url='https://polyhaven.com/a/'+key,license='CC0 1.0',modification=('Edited placement and mesh density; plant portraits baked locally for grass atlas.' if key in models else 'Resampled and colour-graded for the new materials and sky.'))
with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:records=list(pool.map(check,models+textures+props))
records.extend([
dict(asset='fieldstone, oushak, delft',author='OpenAI ImageGen, Northlight Watch House artwork',url='art/inputs/northlight/credits/assets.json',license='Project generated artwork, reused under project owner authorization',modification='Converted to JPEG and UV mapped.'),
dict(asset='Northeaster',author='Winslow Homer / The Metropolitan Museum of Art',url='https://www.metmuseum.org/art/collection/search/11130',license='Public domain / The Met Open Access',modification='Used as framed print.'),
dict(asset='Three.js 0.185.1',author='Three.js authors',url='https://github.com/mrdoob/three.js',license='MIT, see web/vendor/LICENSE',modification='Selected runtime modules.'),
dict(asset='A / B / C',author='User-supplied concept images',url='reference/',license='Local visual comparison only; outside web root.',modification='Polygon annotations only.'),
dict(asset='Architecture, intertidal terrain, meadow placement, custom flowers, cloth, lighting, water, weather and controller',author='HS09-T01.6 project',url='tools/blender/',license='New project work',modification='Authored in this study.')
])
(root/'art/credits.json').write_text(json.dumps(records,indent=2,ensure_ascii=False)+'\n')
