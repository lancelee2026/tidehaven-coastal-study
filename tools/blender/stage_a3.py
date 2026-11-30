"""Compose a linked A scene and isolated A3 replacement layer in Blender."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from a3_assets import BASELINE, CANDIDATE, PLACEMENTS, retired_layer
from render_a3 import configure, daylight, locked_camera, offline_water
from mathutils import Matrix

# Reuse A's materials, UV-box primitives, bevels, and kitchen joinery only.
building = Path(__file__).with_name('build.py')
prefix, marker, _ = building.read_text().partition("loadscript('living_joinery.py')")
if not marker:
    raise RuntimeError("The A kitchen build entry point has changed")
exec(compile(prefix, str(building), 'exec'))
loadscript('living_joinery.py')

for slot, expected in PLACEMENTS.items():
    if choices.get(slot) != expected:
        raise ValueError(f'Unexpected A3 asset selection: {slot}')

base = bpy.data.collections.new('A | linked architecture and accepted props')
overlay = bpy.data.collections.new('A3 | editable game replacement layer')
scene.collection.children.link(base)
scene.collection.children.link(overlay)
with bpy.data.libraries.load(str(BASELINE), link=True) as (original, loaded):
    loaded.objects = original.objects
removed = []
for obj in loaded.objects:
    if obj.type != 'MESH':
        continue
    if retired_layer(obj):
        removed.append(obj.name)
    else:
        base.objects.link(obj)
if not removed:
    raise RuntimeError('No baseline meshes were identified for replacement')

# The cabinet run has the same external dimensions. Only the appliance bay
# and the basin opening are fitted to the provider meshes.
kitchen_joinery(range_bay=3, sink_bays=(1,2))
kitchen_shelves(styled=False)
group('A3 | range fillers and cabinet trim')
cx = -2.98
gap = .634
for a,b in ((cx-.495,cx-gap/2),(cx+gap/2,cx+.495)):
    x=(a+b)/2
    box('Painted dresser',(x,6.91,floor+.475),(b-a-.006,.70,.80))
    box('Cabinet recess',(x,6.61,floor+.057),(b-a-.008,.106,.114))
    box('Blue paint',(x,6.526,floor+.479),(b-a-.016,.042,.765))

group('A3 | worktops fitted around sink and range')
for a,b in [(-6.485,-5.09),(-3.89,cx-gap/2),(cx+gap/2,-1.435)]:
    box('Cabinet oak',((a+b)/2,6.89,floor+.919),(b-a,.86,.10))
# The source worktop is open at the basin and 615 mm deep. These two
# matching rails extend the assembly to the run's existing 860 mm depth.
for a,b in [(6.46,6.575),(7.19,7.32)]:
    box('Cabinet oak',(-4.49,(a+b)/2,floor+.949),(1.20,b-a,.040))
for obj in model_objects():
    scene.collection.objects.unlink(obj)
    overlay.objects.link(obj)

loaded_assets = {}
def parts(slot, prefixes=()):
    if slot not in loaded_assets:
        path=root/'art/library'/choices[slot]/'v1/asset.blend'
        with bpy.data.libraries.load(str(path),link=False) as (original, target):
            if len(original.collections)!=1:
                raise ValueError(f'Expected one editable asset collection in {path}')
            target.collections=original.collections
        loaded_assets[slot]=list(target.collections[0].all_objects)
    return [o for o in loaded_assets[slot] if not prefixes or o.name.startswith(prefixes)]


def stage(slot,label,xyz,scale=(1,1,1),yaw=0,subset=(),recenter=False):
    sources=parts(slot,subset)
    if not sources:
        raise ValueError(f'Empty asset subset for {slot}: {subset}')
    anchor=V((0,0,0))
    if recenter:
        corners=[o.matrix_world@V(p) for o in sources for p in o.bound_box]
        lo=[min(v[i] for v in corners) for i in range(3)]
        hi=[max(v[i] for v in corners) for i in range(3)]
        anchor=V(((lo[0]+hi[0])/2,(lo[1]+hi[1])/2,lo[2]))
    transform=Matrix.Translation(V(xyz))@Matrix.Rotation(yaw,4,'Z')@Matrix.Diagonal((*scale,1))@Matrix.Translation(-anchor)
    placed=[]
    for original in sources:
        ob=bpy.data.objects.new('A3 | '+label+' | '+original.name,original.data)
        ob['asset_id']=choices[slot]
        overlay.objects.link(ob)
        ob.matrix_world=transform@original.matrix_world
        placed.append(ob)
    return placed


stage('kitchenRange','range',(-2.98,6.889,floor),(1,1,1.095))
stage('kitchenSink','inset sink',(-4.49,6.89,floor+.969))
stage('kitchenKettle','dome kettle',(-5.45,6.79,floor+.972),(.95,)*3,-.54)
stage('kitchenBoard','pine board',(-2.12,6.70,floor+.970),(1,)*3,.18)
stage('kitchenPlant','counter aspidistra',(-1.64,6.67,floor+.971),(.53,)*3,-.63,recenter=True)
stage('livingBookStack','bookcase reading stack',(-.343,.80,floor+.960*2.30/2.063+.004),(1.18,)*3,-1.37)

# Each ceramic set is centered independently; pot and lid remain together.
tea='kitchenTeaSet'
stage(tea,'teapot on middle shelf',(-1.90,7.039,floor+1.999),(1,)*3,-.53,('tea_set_01_teapot',),True)
stage(tea,'sugar bowl on middle shelf',(-1.50,7.035,floor+1.999),(1,)*3,.14,('tea_set_01_sugar',),True)
stage(tea,'plate on lower shelf',(-.92,7.05,floor+1.49),(1,)*3,.19,('tea_set_01_plate_large_square',),True)
stage(tea,'cup saucer on counter',(-2.31,7.08,floor+.970),(1,)*3,.20,('tea_set_01_saucer_circular_03',),True)
stage(tea,'cup on saucer',(-2.31,7.08,floor+.979),(1,)*3,-.53,('tea_set_01_cup_small_01',),True)
bpy.context.view_layer.update()

# Set up the art direction on the full editable scene before game export.
locked_camera(scene)
daylight(scene)
offline_water()
configure(scene)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(CANDIDATE), compress=True, relative_remap=True)
review = dict(removeNodes=sorted(removed), activeAssets=PLACEMENTS, total=len(overlay.objects))
(assets/'a3-interior.json').write_text(json.dumps(review,ensure_ascii=False,indent=2)+'\n')
print('A3 staging:',len(base.objects),'linked meshes,',len(overlay.objects),'replacement meshes,',len(removed),'retired nodes')
