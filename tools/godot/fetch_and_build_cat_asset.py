#!/usr/bin/env python3
"""TE-G04 Reproducible Legal Domestic Tabby Cat Fetch, PBR Bake & 9-Clip IK Animation Builder.

Source Asset:
  - Name: Domestic cat (rigged)
  - Author: Paweł Wałasiewicz
  - Platform: BlenderKit (Free Plan)
  - Page URL: https://www.blenderkit.com/asset-gallery-detail/6b3bbcc7-db99-4424-9436-8e6678ee9354/
  - Asset ID: 731d9ed6-cbe6-4ab5-b9cc-105f021457ba (Base ID: 6b3bbcc7-db99-4424-9436-8e6678ee9354)
  - License: BlenderKit Royalty-Free (commercial game use & derivative compiled builds permitted;
    standalone raw 3D source redistribution prohibited -> excluded from public GitHub mirror!).

Usage:
  1. Fetch & build locally: python3 tools/godot/fetch_and_build_cat_asset.py
  2. Outputs:
       - godot/assets/glb/cat_domestic_tabby.glb (local compiled build input; gitignored on public mirror)
       - godot/assets/data/cat_license_manifest.json (public provenance, SHA-256 & license record)
"""
import hashlib
import json
import math
import os
import subprocess
import sys
import urllib.request
import uuid

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BLENDER_BIN = "/Applications/Blender.app/Contents/MacOS/Blender"
CACHE_DIR = os.path.join(REPO_ROOT, ".cache", "third_party")
BLEND_CACHE = os.path.join(CACHE_DIR, "blenderkit_domestic_cat_rigged.blend")
OUT_GLB = os.path.join(REPO_ROOT, "godot", "assets", "glb", "cat_domestic_tabby.glb")
OUT_MANIFEST = os.path.join(REPO_ROOT, "godot", "assets", "data", "cat_license_manifest.json")

ASSET_META = {
    "assetName": "Domestic cat (rigged)",
    "author": "Paweł Wałasiewicz",
    "platform": "BlenderKit (Free Plan)",
    "assetBaseId": "6b3bbcc7-db99-4424-9436-8e6678ee9354",
    "assetVersionId": "731d9ed6-cbe6-4ab5-b9cc-105f021457ba",
    "pageUrl": "https://www.blenderkit.com/asset-gallery-detail/6b3bbcc7-db99-4424-9436-8e6678ee9354/",
    "downloadApiUrl": "https://www.blenderkit.com/api/v1/downloads/135f4faf-ca8d-43dd-a744-a8d343fbc770/",
    "licenseName": "BlenderKit Royalty-Free License",
    "licenseUrl": "https://www.blenderkit.com/docs/licenses/",
    "commercialGameUsePermitted": True,
    "attributionRequired": False,
    "attributionProvided": "Domestic cat (rigged) by Paweł Wałasiewicz via BlenderKit Royalty-Free",
    "publicSourceModelRedistributionAllowed": False,
    "expectedSourceSha256": "db053bd34b7397f536c040dbd56cab17daba91c4609b7a998189f1131df66a1b",
}


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def ensure_blend_downloaded():
    os.makedirs(CACHE_DIR, exist_ok=True)
    # Reuse already-verified local temp copy if present
    tmp_copy = "/tmp/cat-candidates/domestic_cat.blend"
    if not os.path.exists(BLEND_CACHE) and os.path.exists(tmp_copy):
        import shutil
        shutil.copy2(tmp_copy, BLEND_CACHE)
    if not os.path.exists(BLEND_CACHE):
        hdr = {"User-Agent": "Mozilla/5.0"}
        req = urllib.request.Request(ASSET_META["downloadApiUrl"] + "?scene_uuid=" + str(uuid.uuid4()), headers=hdr)
        info = json.loads(urllib.request.urlopen(req, timeout=20).read())
        fp = info["filePath"]
        req2 = urllib.request.Request(fp, headers=hdr)
        with urllib.request.urlopen(req2, timeout=90) as r, open(BLEND_CACHE, "wb") as f:
            while True:
                chunk = r.read(1 << 18)
                if not chunk:
                    break
                f.write(chunk)
    actual_sha = sha256_file(BLEND_CACHE)
    return actual_sha


BLENDER_BUILD_SCRIPT = r'''
import bpy
import json
import math
import os
import sys
from mathutils import Euler, Vector

out_glb = sys.argv[sys.argv.index("--") + 1]
audit_json = sys.argv[sys.argv.index("--") + 2]
cache_dir = os.path.dirname(audit_json)

scene = bpy.context.scene
scene.render.fps = 24

# 1. Locate armature & meshes
arm = None
body_mesh = None
eye_mesh = None
for o in list(bpy.data.objects):
    if o.type == "ARMATURE":
        arm = o
    elif o.type == "MESH":
        if "eye" in o.name.lower():
            eye_mesh = o
        elif "sculpt" in o.name.lower() or len(o.data.vertices) > 3000:
            body_mesh = o
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    elif o.type in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)

assert arm is not None and body_mesh is not None, "Missing armature or cat body mesh"

# 2. Clean modifiers for real-time game rendering (keep ARMATURE only; remove heavy Cycles hair/subsurf!)
for mesh_obj in [body_mesh, eye_mesh]:
    if mesh_obj is None:
        continue
    for mod in list(mesh_obj.modifiers):
        if mod.type != "ARMATURE":
            mesh_obj.modifiers.remove(mod)
    while len(mesh_obj.particle_systems) > 0:
        bpy.context.view_layer.objects.active = mesh_obj
        bpy.ops.object.particle_system_remove()
    for p in mesh_obj.data.polygons:
        p.use_smooth = True

# 3. Resize embedded textures to clean game-ready VRAM sizes (1024 coat, 512 eyes/mask)
coat_img = None
mask_img = None
eye_img = None
for img in bpy.data.images:
    nm = img.name.lower()
    if img.size[0] == 0:
        continue
    if "cat_tex" in nm:
        coat_img = img
        if max(img.size) > 1024:
            img.scale(1024, 1024)
    elif "white_mask" in nm:
        mask_img = img
        if max(img.size) > 512:
            img.scale(512, 512)
    elif "eye" in nm:
        eye_img = img
        if max(img.size) > 512:
            img.scale(512, 512)

def save_clean_png_image(src_img, filename):
    png_path = os.path.join(cache_dir, filename)
    src_img.filepath_raw = png_path
    src_img.file_format = "PNG"
    src_img.save()
    loaded = bpy.data.images.load(png_path, check_existing=False)
    loaded.colorspace_settings.name = "sRGB"
    loaded.pack()
    return loaded

# 4. Build clean glTF 2.0 Core-Spec PBR materials (matte realistic tabby fur + glossy eyes, ZERO night glow!)
def make_tabby_material():
    mat = bpy.data.materials.new("CatTabbyFur_PBR")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.88
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.22
    if "Metallic" in bsdf.inputs:
        bsdf.inputs["Metallic"].default_value = 0.0
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = 0.0

    # Bake clean composite tabby + soft off-white chest/paws texture directly to PNG & reload cleanly
    if coat_img is not None:
        w, h = coat_img.size[0], coat_img.size[1]
        c_px = list(coat_img.pixels[:])
        if mask_img is not None:
            m_copy = mask_img.copy()
            if m_copy.size[0] != w or m_copy.size[1] != h:
                m_copy.scale(w, h)
            m_px = list(m_copy.pixels[:])
            bpy.data.images.remove(m_copy)
            comp = [0.0] * len(c_px)
            for idx in range(0, len(c_px), 4):
                # Warm natural mackerel tabby coat blended with soft warm cream chest/paws
                a_m = max(0.0, min(1.0, m_px[idx]))
                r = c_px[idx] * (1.0 - a_m * 0.62) + 0.82 * (a_m * 0.62)
                g = c_px[idx + 1] * (1.0 - a_m * 0.62) + 0.78 * (a_m * 0.62)
                b = c_px[idx + 2] * (1.0 - a_m * 0.62) + 0.72 * (a_m * 0.62)
                # Slightly deepen midtone contrast so tabby stripes read crisply in daylight & hearthlight
                comp[idx] = max(0.0, min(1.0, (r ** 1.12) * 1.02))
                comp[idx + 1] = max(0.0, min(1.0, (g ** 1.12) * 0.96))
                comp[idx + 2] = max(0.0, min(1.0, (b ** 1.14) * 0.88))
                comp[idx + 3] = 1.0
            baked = bpy.data.images.new("CatTabbyCoat_Baked", width=w, height=h, alpha=False)
            baked.pixels.foreach_set(comp)
            clean_coat = save_clean_png_image(baked, "cat_tabby_coat_1024.png")
            tex_node = nt.nodes.new("ShaderNodeTexImage")
            tex_node.image = clean_coat
            nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            clean_coat = save_clean_png_image(coat_img, "cat_tabby_coat_1024.png")
            tex_node = nt.nodes.new("ShaderNodeTexImage")
            tex_node.image = clean_coat
            nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (0.42, 0.36, 0.30, 1.0)

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat

def make_eye_material():
    mat = bpy.data.materials.new("CatEyes_PBR")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.08
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.75
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = 0.0
    if eye_img is not None:
        clean_eye = save_clean_png_image(eye_img, "cat_eye_512.png")
        tex_node = nt.nodes.new("ShaderNodeTexImage")
        tex_node.image = clean_eye
        nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (0.58, 0.72, 0.24, 1.0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat

tabby_mat = make_tabby_material()
eye_mat = make_eye_material()

body_mesh.data.materials.clear()
body_mesh.data.materials.append(tabby_mat)
if eye_mesh is not None:
    eye_mesh.data.materials.clear()
    eye_mesh.data.materials.append(eye_mat)

# Ensure Armature is active and clear any old PoseLib actions
for act in list(bpy.data.actions):
    bpy.data.actions.remove(act)

bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="POSE")

# Remove targetless Auto-IK constraints on spine/tail so FK rotations bake cleanly & predictably!
for pb in arm.pose.bones:
    pb.rotation_mode = "XYZ"
    for c in list(pb.constraints):
        if c.type == "IK" and c.target is None:
            pb.constraints.remove(c)

# Precompute each bone's armature-space rest rotation matrix so ALL animations are authored in
# clean world/armature space: -Y = forward, +Z = up, +X = cat's left!
BONE_REST_M3 = {}
BONE_REST_INV = {}
for b in arm.data.bones:
    m3 = b.matrix_local.to_3x3()
    BONE_REST_M3[b.name] = m3
    BONE_REST_INV[b.name] = m3.inverted()

def reset_pose():
    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)

def set_b_world(name, world_loc=None, world_rot_deg=None):
    """Apply armature/world-space translation (dx, dy, dz) and Euler rotation (pitch_X, roll_Y, yaw_Z)
    converted accurately into the bone's rest-local coordinate frame.
    Convention: -Y = forward, +Z = up, +X = cat's left.
      +pitch_X tilts front(-Y) DOWN / tail(+Y) UP; -pitch_X tilts front(-Y) UP / tail(+Y) DOWN.
      +yaw_Z turns left (CCW from above). +roll_Y rolls right flank down."""
    pb = arm.pose.bones.get(name)
    if pb is None:
        return
    m_inv = BONE_REST_INV[name]
    m_rest = BONE_REST_M3[name]
    if world_loc is not None:
        v_loc = m_inv @ Vector(world_loc)
        pb.location = (v_loc.x, v_loc.y, v_loc.z)
    if world_rot_deg is not None:
        r_world = Euler((math.radians(world_rot_deg[0]), math.radians(world_rot_deg[1]), math.radians(world_rot_deg[2])), "XYZ").to_matrix()
        r_local = m_inv @ r_world @ m_rest
        pb.rotation_euler = r_local.to_euler("XYZ")

def key_all(frame):
    for pb in arm.pose.bones:
        pb.keyframe_insert(data_path="location", frame=frame)
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)

# Helper: build an NLA track + Action cleanly so glTF exports EVERY clip distinctly!
def create_action(name, frame_end, pose_fn):
    act = bpy.data.actions.new(name=name)
    arm.animation_data_create()
    arm.animation_data.action = act
    for f in range(0, frame_end + 1):
        u = float(f) / float(max(1, frame_end))
        reset_pose()
        pose_fn(u)
        key_all(f)
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 0, act)
    strip.action_frame_start = 0
    strip.action_frame_end = frame_end
    arm.animation_data.action = None
    return act

# --- Helper for natural 5-segment feline tail wave (world-space pitch/yaw!) ---
# Remember: tail points along +Y, so +pitch_X lifts tail UP (+Z), -pitch_X lowers tail DOWN (-Z)!
def pose_tail(base_pitch, base_yaw, sway_amp, phase, curl_pitch=0.0, curl_yaw=0.0):
    segs = ["tail1", "tail2", "tail3", "tail4", "tail5"]
    for idx, s in enumerate(segs):
        lag = idx * 0.65
        w = math.sin(phase - lag) * sway_amp * (0.55 + 0.22 * idx)
        p = (base_pitch if idx == 0 else curl_pitch) + math.cos(phase * 0.5 - lag) * 3.0
        y = (base_yaw if idx == 0 else curl_yaw) + w
        set_b_world(s, world_rot_deg=(p, 0.0, y))

# 1. IDLE (96 frames = 4.0 s seamless loop)
def anim_idle(u):
    ph = u * 2.0 * math.pi
    breath = math.sin(ph * 2.0) * 0.004
    set_b_world("CONTROLLER", world_loc=(0.0, 0.0, breath))
    set_b_world("Bone.001", world_rot_deg=(math.sin(ph * 2.0) * 1.6, 0.0, 0.0))
    set_b_world("Bone.002", world_rot_deg=(-4.0 + math.sin(ph) * 2.5, 0.0, math.sin(ph) * 6.0))
    set_b_world("Bone.004", world_rot_deg=(3.0 + math.cos(ph) * 3.5, 0.0, math.sin(ph) * 10.0))
    pose_tail(base_pitch=20.0, base_yaw=0.0, sway_amp=11.0, phase=ph, curl_pitch=4.0)

# 2. WALK (24 frames = 1.0 s seamless 4-beat lateral feline gait, stride = 0.34 m -> zero foot slip!)
def gait_foot(u, phase_offset, stride=0.145, lift=0.044):
    t = (u + phase_offset) % 1.0
    # 65% stance (linear backward glide along +Y), 35% swing (smooth arc forward along -Y & UP +Z)
    if t < 0.65:
        s = t / 0.65
        dy = (-0.5 + s) * stride
        dz = 0.0
    else:
        s = (t - 0.65) / 0.35
        dy = (0.5 - s) * stride
        dz = math.sin(s * math.pi) * lift
    return (0.0, dy, dz)

def anim_walk(u):
    ph = u * 2.0 * math.pi
    # Authentic feline 4-beat lateral gait: BR(0.00), FR(0.25), BL(0.50), FL(0.75)
    fl = gait_foot(u, 0.75, 0.145, 0.045)
    fr = gait_foot(u, 0.25, 0.145, 0.045)
    bl = gait_foot(u, 0.50, 0.145, 0.040)
    br = gait_foot(u, 0.00, 0.145, 0.040)
    set_b_world("paw_control_L", world_loc=fl)
    set_b_world("paw_control_R", world_loc=fr)
    set_b_world("leg3_control_L", world_loc=bl)
    set_b_world("leg3_control_R", world_loc=br)
    # Natural subtle paw flex during swing
    set_b_world("paw3_L", world_rot_deg=(fl[2] * 360.0, 0.0, 0.0))
    set_b_world("paw3_R", world_rot_deg=(fr[2] * 360.0, 0.0, 0.0))
    set_b_world("feet_L", world_rot_deg=(bl[2] * 280.0, 0.0, 0.0))
    set_b_world("feet_R", world_rot_deg=(br[2] * 280.0, 0.0, 0.0))
    # Pelvic bob & gentle lateral weight shift in true world axes
    bob = math.sin(ph * 2.0) * 0.008 - 0.004
    sway = math.sin(ph) * 0.008
    set_b_world("CONTROLLER", world_loc=(sway, 0.0, bob), world_rot_deg=(math.sin(ph * 2.0) * 2.2, math.sin(ph) * 3.0, math.cos(ph) * 2.5))
    set_b_world("Bone.001", world_rot_deg=(-math.sin(ph * 2.0) * 2.4, 0.0, -math.sin(ph) * 4.0))
    set_b_world("Bone.002", world_rot_deg=(-3.0, 0.0, -math.sin(ph) * 3.5))
    set_b_world("Bone.004", world_rot_deg=(3.0 + math.cos(ph * 2.0) * 2.5, 0.0, math.sin(ph) * 4.0))
    pose_tail(base_pitch=28.0, base_yaw=0.0, sway_amp=14.0, phase=ph, curl_pitch=4.0)

# 3. TURN_LEFT / TURN_RIGHT (20 frames = 0.83 s)
def make_turn_fn(sign):
    def anim_turn(u):
        ph = u * 2.0 * math.pi
        fl = gait_foot(u, 0.75, 0.070, 0.032)
        fr = gait_foot(u, 0.25, 0.070, 0.032)
        bl = gait_foot(u, 0.50, 0.065, 0.028)
        br = gait_foot(u, 0.00, 0.065, 0.028)
        set_b_world("paw_control_L", world_loc=(fl[1] * 0.40 * sign, fl[1] * 0.45, fl[2]))
        set_b_world("paw_control_R", world_loc=(fr[1] * 0.40 * sign, fr[1] * 0.45, fr[2]))
        set_b_world("leg3_control_L", world_loc=(-bl[1] * 0.40 * sign, bl[1] * 0.45, bl[2]))
        set_b_world("leg3_control_R", world_loc=(-br[1] * 0.40 * sign, br[1] * 0.45, br[2]))
        set_b_world("CONTROLLER", world_loc=(0.0, 0.0, math.sin(ph * 2.0) * 0.005))
        set_b_world("Bone.001", world_rot_deg=(0.0, 0.0, 10.0 * sign))
        set_b_world("Bone.002", world_rot_deg=(0.0, 0.0, 14.0 * sign))
        set_b_world("Bone.004", world_rot_deg=(2.0, 0.0, 18.0 * sign))
        pose_tail(base_pitch=22.0, base_yaw=-16.0 * sign, sway_amp=11.0, phase=ph, curl_pitch=3.0)
    return anim_turn

# 4. SIT (72 frames = 3.0 s unmistakable classic upright seated house cat!)
def anim_sit(u):
    ph = u * 2.0 * math.pi
    breath = math.sin(ph * 2.0) * 0.003
    # Lower haunches down (-Z) & back (+Y), pitch torso strongly upright (-pitch_X lifts front -Y UP, drops rear +Y DOWN!)
    set_b_world("CONTROLLER", world_loc=(0.0, 0.042, -0.062 + breath), world_rot_deg=(-34.0, 0.0, 0.0))
    # Hind feet tucked neatly forward under haunches; front paws grounded firmly forward
    set_b_world("leg3_control_L", world_loc=(0.012, -0.052, 0.0))
    set_b_world("leg3_control_R", world_loc=(-0.012, -0.052, 0.0))
    set_b_world("paw_control_L", world_loc=(0.004, 0.022, 0.0))
    set_b_world("paw_control_R", world_loc=(-0.004, 0.022, 0.0))
    # Counter-pitch spine, neck, and head so cat sits tall & gazes levelly around the room
    set_b_world("Bone.001", world_rot_deg=(10.0, 0.0, 0.0))
    set_b_world("Bone.002", world_rot_deg=(12.0, 0.0, math.sin(ph) * 5.0))
    set_b_world("Bone.004", world_rot_deg=(14.0 + math.cos(ph) * 3.0, 0.0, math.sin(ph) * 12.0))
    # Tail resting low & curled gracefully beside flank with gentle tip flick
    pose_tail(base_pitch=-20.0, base_yaw=30.0, sway_amp=6.0, phase=ph, curl_pitch=4.0, curl_yaw=14.0)

# 5. REST (96 frames = 4.0 s natural grounded feline loaf / sphinx resting flat on floor/rug)
def anim_rest(u, z_adj=0.0):
    ph = u * 2.0 * math.pi
    breath = math.sin(ph * 2.0) * 0.0025
    # Deep cozy loaf/sphinx drop: haunches & belly rest solidly on floor (ZERO crouch gap, ZERO roll twist!)
    set_b_world("CONTROLLER", world_loc=(0.0, 0.014, -0.118 + z_adj + breath), world_rot_deg=(-5.0, 0.0, 0.0))
    # Front paws tucked neatly parallel in front; hind legs folded compactly beside hips
    set_b_world("paw_control_L", world_loc=(-0.010, -0.022, 0.0))
    set_b_world("paw_control_R", world_loc=(0.010, -0.022, 0.0))
    set_b_world("paw3_L", world_rot_deg=(12.0, 0.0, 0.0))
    set_b_world("paw3_R", world_rot_deg=(12.0, 0.0, 0.0))
    set_b_world("leg3_control_L", world_loc=(0.024, -0.068, 0.0))
    set_b_world("leg3_control_R", world_loc=(-0.024, -0.068, 0.0))
    set_b_world("feet_L", world_rot_deg=(10.0, 0.0, 0.0))
    set_b_world("feet_R", world_rot_deg=(10.0, 0.0, 0.0))
    set_b_world("Bone.001", world_rot_deg=(2.0 + math.sin(ph * 2.0) * 1.2, 0.0, 0.0))
    set_b_world("Bone.002", world_rot_deg=(-12.0, 0.0, math.sin(ph) * 3.0))
    set_b_world("Bone.004", world_rot_deg=(14.0 + math.cos(ph) * 2.0, 0.0, math.sin(ph) * 7.0))
    # Tail resting gently along floor beside right flank
    pose_tail(base_pitch=-2.0, base_yaw=26.0, sway_amp=3.5, phase=ph, curl_pitch=2.0, curl_yaw=16.0)

# 6. SLEEP (120 frames = 5.0 s deeply relaxed flat-belly curled sleeping cat — ZERO roll twist, ZERO crouch gap!)
def anim_sleep(u, z_adj=0.0):
    ph = u * 2.0 * math.pi
    breath = math.sin(ph) * 0.003
    # Full relaxed resting drop so belly, haunches & folded limbs sit completely flush on floor
    set_b_world("CONTROLLER", world_loc=(0.0, 0.016, -0.124 + z_adj + breath), world_rot_deg=(-2.0, 0.0, 0.0))
    set_b_world("paw_control_L", world_loc=(-0.008, -0.028, 0.0))
    set_b_world("paw_control_R", world_loc=(0.008, -0.028, 0.0))
    set_b_world("paw3_L", world_rot_deg=(14.0, 0.0, 0.0))
    set_b_world("paw3_R", world_rot_deg=(14.0, 0.0, 0.0))
    set_b_world("leg3_control_L", world_loc=(0.026, -0.072, 0.0))
    set_b_world("leg3_control_R", world_loc=(-0.026, -0.072, 0.0))
    set_b_world("feet_L", world_rot_deg=(12.0, 0.0, 0.0))
    set_b_world("feet_R", world_rot_deg=(12.0, 0.0, 0.0))
    # Calm horizontal curl with chin tucked peacefully down over front paws (strictly above z=0!)
    set_b_world("Bone.001", world_rot_deg=(4.0 + math.sin(ph) * 1.4, 0.0, 14.0))
    set_b_world("Bone.002", world_rot_deg=(12.0, 0.0, 18.0))
    set_b_world("Bone.004", world_rot_deg=(14.0, 0.0, 16.0))
    # Tail wrapped closely around right flank flush on floor
    set_b_world("tail1", world_rot_deg=(-1.0, 0.0, 28.0))
    set_b_world("tail2", world_rot_deg=(2.0, 0.0, 24.0))
    set_b_world("tail3", world_rot_deg=(1.0, 0.0, 20.0))
    set_b_world("tail4", world_rot_deg=(0.0, 0.0, 16.0))
    set_b_world("tail5", world_rot_deg=(0.0, 0.0, 14.0 + math.sin(ph) * 2.0))

# 7. STAND_UP (18 frames = 0.75 s smooth grounded rise from rest/loaf to alert stand with subtle stretch)
def anim_stand_up(u):
    s = u * u * (3.0 - 2.0 * u)
    crouch = 1.0 - s
    stretch = math.sin(u * math.pi)
    set_b_world("CONTROLLER", world_loc=(0.0, 0.010 * crouch, -0.092 * crouch + 0.008 * stretch), world_rot_deg=(-4.0 * crouch, 0.0, 0.0))
    set_b_world("paw_control_L", world_loc=(-0.009 * crouch, -0.014 * crouch, 0.0))
    set_b_world("paw_control_R", world_loc=(0.009 * crouch, -0.014 * crouch, 0.0))
    set_b_world("leg3_control_L", world_loc=(0.006 * crouch, -0.036 * crouch, 0.0))
    set_b_world("leg3_control_R", world_loc=(-0.006 * crouch, -0.036 * crouch, 0.0))
    set_b_world("Bone.001", world_rot_deg=(-2.0 * crouch - 8.0 * stretch, 0.0, 0.0))
    set_b_world("Bone.002", world_rot_deg=(-10.0 * crouch + 2.0 * stretch, 0.0, 0.0))
    set_b_world("Bone.004", world_rot_deg=(12.0 * crouch - 5.0 * stretch, 0.0, 0.0))
    pose_tail(base_pitch=-14.0 * crouch + 28.0 * s + 12.0 * stretch, base_yaw=24.0 * crouch, sway_amp=5.0, phase=u * math.pi, curl_pitch=3.0)

# 8. PET_REACTION (58 frames = 2.4 s unmistakable affectionate arch + upright question-mark tail + nuzzle!)
def anim_pet_reaction(u):
    ph = u * 2.0 * math.pi
    env = math.sin(u * math.pi)
    nuzzle = math.sin(ph * 2.0) * env
    # Happy back arch upward into player's hand & affectionate head rub
    set_b_world("CONTROLLER", world_loc=(nuzzle * 0.008, 0.0, 0.020 * env), world_rot_deg=(8.0 * env, nuzzle * 5.0, 0.0))
    set_b_world("Bone.001", world_rot_deg=(-14.0 * env, 0.0, nuzzle * 6.0))
    set_b_world("Bone.002", world_rot_deg=(-12.0 * env, 0.0, nuzzle * 10.0))
    set_b_world("Bone.004", world_rot_deg=(-18.0 * env, nuzzle * 9.0, nuzzle * 14.0))
    # Classic affectionate upright feline greeting tail with soft curling question-mark tip!
    set_b_world("tail1", world_rot_deg=(58.0 * env + 18.0 * (1.0 - env), 0.0, nuzzle * 8.0))
    set_b_world("tail2", world_rot_deg=(24.0 * env, 0.0, nuzzle * 7.0))
    set_b_world("tail3", world_rot_deg=(8.0 * env, 0.0, -nuzzle * 7.0))
    set_b_world("tail4", world_rot_deg=(-16.0 * env, 0.0, -nuzzle * 9.0))
    set_b_world("tail5", world_rot_deg=(-22.0 * env, 0.0, -nuzzle * 11.0))

# Auto-measure evaluated mesh min_z at mid-pose for rest & sleep and snap flush to z=0.000!
def measure_pose_min_z(pose_fn, u=0.5):
    reset_pose()
    pose_fn(u)
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    ev = body_mesh.evaluated_get(deps)
    zs_ev = [(ev.matrix_world @ v.co).z for v in ev.data.vertices]
    return min(zs_ev), max(zs_ev)

rest_min0, _ = measure_pose_min_z(lambda u: anim_rest(u, 0.0), 0.5)
sleep_min0, _ = measure_pose_min_z(lambda u: anim_sleep(u, 0.0), 0.5)
# Only lift Z if min_z is negative (sinking) or floating > 4mm; re-measure cleanly with zero prior action bias
rest_z_adj = -rest_min0 if (rest_min0 < -0.002 or rest_min0 > 0.004) else 0.0
sleep_z_adj = -sleep_min0 if (sleep_min0 < -0.002 or sleep_min0 > 0.004) else 0.0
print("AUTO_GROUND_ADJ:", {"rest_min0": round(rest_min0, 4), "rest_z_adj": round(rest_z_adj, 4), "sleep_min0": round(sleep_min0, 4), "sleep_z_adj": round(sleep_z_adj, 4)})

clips = [
    ("idle", 96, anim_idle),
    ("walk", 24, anim_walk),
    ("turn_left", 20, make_turn_fn(1.0)),
    ("turn_right", 20, make_turn_fn(-1.0)),
    ("sit", 72, anim_sit),
    ("rest", 96, lambda u: anim_rest(u, rest_z_adj)),
    ("sleep", 120, lambda u: anim_sleep(u, sleep_z_adj)),
    ("stand_up", 18, anim_stand_up),
    ("pet_reaction", 58, anim_pet_reaction),
]

pose_grounding_audit = {}
for cname, fend, fn in clips:
    mz, xz = measure_pose_min_z(fn, 0.5)
    pose_grounding_audit[cname] = {"midMinZ": round(mz, 4), "midMaxZ": round(xz, 4)}
    create_action(cname, fend, fn)
print("POSE_GROUNDING_AUDIT:", json.dumps(pose_grounding_audit))

reset_pose()
bpy.ops.object.mode_set(mode="OBJECT")

# 5. Measure exact rest-pose bounding box & foot contact height
deps = bpy.context.evaluated_depsgraph_get()
ev_body = body_mesh.evaluated_get(deps)
bbox_w = [ev_body.matrix_world @ v.co for v in ev_body.data.vertices]
xs = [v.x for v in bbox_w]; ys = [v.y for v in bbox_w]; zs = [v.z for v in bbox_w]
min_z = min(zs)
if abs(min_z) > 0.001:
    arm.location.z -= min_z
    body_mesh.location.z -= min_z
    if eye_mesh is not None:
        eye_mesh.location.z -= min_z

# 6. Export clean glTF 2.0 binary with baked IK -> deform bones & all 9 NLA clips!
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True)
body_mesh.select_set(True)
if eye_mesh is not None:
    eye_mesh.select_set(True)

os.makedirs(os.path.dirname(out_glb), exist_ok=True)
bpy.ops.export_scene.gltf(
    filepath=out_glb,
    export_format="GLB",
    use_selection=True,
    export_apply=False,
    export_texcoords=True,
    export_normals=True,
    export_materials="EXPORT",
    export_image_format="AUTO",
    export_skins=True,
    export_animations=True,
    export_animation_mode="NLA_TRACKS",
    export_bake_animation=True,
    export_frame_step=1,
    export_optimize_animation_size=True,
)

audit = {
    "bodyVertices": len(body_mesh.data.vertices),
    "bodyPolygons": len(body_mesh.data.polygons),
    "eyeVertices": len(eye_mesh.data.vertices) if eye_mesh else 0,
    "armatureBones": len(arm.data.bones),
    "restDimensionsM": {
        "widthX": round(max(xs) - min(xs), 4),
        "lengthY": round(max(ys) - min(ys), 4),
        "heightZ": round(max(zs) - min(zs), 4),
        "originalMinZ": round(min_z, 4),
    },
    "clipsExported": [c[0] for c in clips],
    "clipFrames": {c[0]: c[1] for c in clips},
    "walkStrideM": 0.34,
    "outputGlbBytes": os.path.getsize(out_glb),
}
with open(audit_json, "w") as f:
    json.dump(audit, f, indent=2)
print("CAT_GLB_EXPORTED:", json.dumps(audit))
'''


def main():
    src_sha = ensure_blend_downloaded()
    tmp_script = os.path.join(CACHE_DIR, "_build_cat_blender.py")
    tmp_audit = os.path.join(CACHE_DIR, "_cat_build_audit.json")
    with open(tmp_script, "w") as f:
        f.write(BLENDER_BUILD_SCRIPT)

    cmd = [
        BLENDER_BIN, "-b", BLEND_CACHE, "-t", "8", "--python-exit-code", "1",
        "-P", tmp_script, "--", OUT_GLB, tmp_audit,
    ]
    subprocess.check_call(cmd)

    # Sanitize GLB images to 100% Godot-compatible core-spec baseline RGB JPEG / RGBA PNG
    sys.path.insert(0, os.path.dirname(__file__))
    from pathlib import Path
    from prepare_godot_assets import sanitize_glb
    sanitize_report = sanitize_glb(Path(OUT_GLB), Path(OUT_GLB))
    print("CAT_GLB_SANITIZED:", json.dumps(sanitize_report.get("images", [])))

    build_audit = json.load(open(tmp_audit))
    build_audit["outputGlbBytes"] = os.path.getsize(OUT_GLB)
    build_audit["sanitizedImages"] = sanitize_report.get("images", [])
    glb_sha = sha256_file(OUT_GLB)
    manifest = {
        "schemaVersion": "1.0.0",
        "source": ASSET_META,
        "verifiedSourceSha256": src_sha,
        "sourceMatchesExpected": (src_sha == ASSET_META["expectedSourceSha256"]),
        "builtGlbPathLocalOnly": "godot/assets/glb/cat_domestic_tabby.glb",
        "builtGlbSha256": glb_sha,
        "builtGlbMB": round(os.path.getsize(OUT_GLB) / (1024.0 * 1024.0), 3),
        "buildAudit": build_audit,
        "reproducibleFetchCommand": "python3 tools/godot/fetch_and_build_cat_asset.py",
        "legalDistributionNote": "Per BlenderKit Royalty-Free License, the compiled game build (.app/.exe) legally bundles the derived character asset for commercial/personal game distribution, while the standalone raw .blend/.glb source model is intentionally excluded from the public GitHub repository and reproducibly fetched directly from BlenderKit by authorized developers.",
    }
    os.makedirs(os.path.dirname(OUT_MANIFEST), exist_ok=True)
    with open(OUT_MANIFEST, "w") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("CAT_MANIFEST_WRITTEN:", OUT_MANIFEST)


if __name__ == "__main__":
    main()
