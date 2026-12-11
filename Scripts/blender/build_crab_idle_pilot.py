"""Build the crab idle animation pilot (asset ID `crabs`) non-destructively.

Run with Blender 5.x, either the app or the `bpy` Python module:

    blender --background --python Scripts/blender/build_crab_idle_pilot.py -- <repo_root>
    python Scripts/blender/build_crab_idle_pilot.py <repo_root>        # with `pip install bpy`

What it does (see Docs/BlenderAnimationWorkflow.md):
  1. Imports a *copy* of the shipped `App Ready USDZ/crabs.usdz` (the shipped file is only read).
  2. Leaves mesh geometry, materials, units, axes and the root transform untouched.
  3. Adds a 2-bone armature (`root`, static; `claw`, animated) bound to the centre crab's
     large pincer with smooth weights. Every other vertex, including the other four crabs
     and all eyes, is weighted 100% to the static `root` bone, so it cannot move.
  4. Keys a seamless 60-frame / 24 fps (2.5 s) idle on the `claw` bone only.
  5. Saves `Animation/crabs/crabs_idle_pilot.blend` and exports the CANDIDATE
     `Animation/crabs/crabs_idle_pilot_CANDIDATE.usdz`.

Nothing is written to `App Ready USDZ/`, `Thumbnails/` or the manifest.
"""

import math
import os
import sys

import bpy  # noqa: I001 (bpy must load before bmesh)
import bmesh
from mathutils import Euler, Vector

# ---- pilot settings (keep in sync with Docs/BlenderAnimationWorkflow.md) ----
ASSET_ID = "crabs"
CLIP_NAME = "crabs_idle"
FPS = 24
FRAME_START, FRAME_END = 0, 60          # frame 60 == frame 0 pose -> 2.5 s seamless loop
CRAB_INDEX = 2                           # loose part order by mean X: 2 = centre (largest) crab
CLAW_PIVOT_FWD = 0.62                    # mm along the crab's facing axis from body centre
CLAW_BLEND = (0.55, 0.80)                # weight ramps 0 -> 1 across this forward range (mm)
CLAW_MAX_SIDE = 0.62                     # mm; excludes the side arms
# (frame, pitch-up deg, yaw deg); pitch only lifts the pincer, so it never moves toward the ground
KEYS = [(0, 0.0, 0.0), (18, 7.0, 3.0), (30, 2.0, 0.0), (42, 5.0, -2.5), (60, 0.0, 0.0)]


def repo_root():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    return os.path.abspath(args[0] if args else os.getcwd())


def loose_parts(me):
    bm = bmesh.new()
    bm.from_mesh(me)
    seen, parts = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, comp = [v], []
        seen.add(v.index)
        while stack:
            x = stack.pop()
            comp.append(x.index)
            for e in x.link_edges:
                o = e.other_vert(x)
                if o.index not in seen:
                    seen.add(o.index)
                    stack.append(o)
        parts.append(comp)
    bm.free()
    return sorted(parts, key=lambda c: sum(me.vertices[i].co.x for i in c) / len(c))


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def main():
    root = repo_root()
    src = os.path.join(root, "App Ready USDZ", "crabs.usdz")
    out_dir = os.path.join(root, "Animation", "crabs")
    os.makedirs(out_dir, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0   # no .blend1 backup next to the source
    bpy.ops.wm.usd_import(filepath=src)

    asset = bpy.data.objects["Asset_crabs"]      # 0.001 scale empty: source units are mm
    body = bpy.data.objects["Mesh_1_1_1"]        # red shell, all 5 crabs
    eyes = bpy.data.objects["Mesh_2_1_2"]        # black eyes, all 5 crabs
    if "Looks" in bpy.data.objects:              # import-only scope empty, not geometry
        bpy.data.objects.remove(bpy.data.objects["Looks"])

    # Crab-local frame from the shipped geometry (mesh-local mm, Z up).
    me = body.data
    crab = loose_parts(me)[CRAB_INDEX]
    top = [me.vertices[i].co for i in crab if me.vertices[i].co.z > 0.6]
    centre = sum(top, Vector()) / len(top)
    centre.z = 0.0
    crab_eyes = [v.co for v in eyes.data.vertices
                 if (Vector((v.co.x, v.co.y, 0)) - centre).length < 1.2]
    eye_mid = sum(crab_eyes, Vector()) / len(crab_eyes)
    fwd = Vector((eye_mid.x - centre.x, eye_mid.y - centre.y, 0)).normalized()
    side = Vector((-fwd.y, fwd.x, 0))
    pivot = centre + fwd * CLAW_PIVOT_FWD + Vector((0, 0, 0.40))

    # Armature in the same mm space, parented to the unchanged asset root.
    arm_data = bpy.data.armatures.new("crabs_rig")
    rig = bpy.data.objects.new("crabs_rig", arm_data)
    bpy.context.scene.collection.objects.link(rig)
    rig.parent = asset
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    b_root = arm_data.edit_bones.new("root")
    b_root.head, b_root.tail = Vector((0, 0, 0)), Vector((0, 0, 0.5))
    b_claw = arm_data.edit_bones.new("claw")
    b_claw.head, b_claw.tail = pivot, pivot + fwd * 0.8
    b_claw.roll = 0.0
    b_claw.parent = b_root
    bpy.ops.object.mode_set(mode="OBJECT")

    # Weights: every vertex bound (USD skinning needs it); only the pincer follows `claw`.
    for ob in (body, eyes):
        g_root = ob.vertex_groups.new(name="root")
        g_claw = ob.vertex_groups.new(name="claw")
        claw_ids = set(crab) if ob is body else set()
        for v in ob.data.vertices:
            w = 0.0
            if v.index in claw_ids:
                d = v.co - centre
                if abs(d.dot(side)) <= CLAW_MAX_SIDE:
                    w = smoothstep(CLAW_BLEND[0], CLAW_BLEND[1], d.dot(fwd))
            if w > 0:
                g_claw.add([v.index], w, "REPLACE")
            if w < 1:
                g_root.add([v.index], 1.0 - w, "REPLACE")
        mod = ob.modifiers.new("crabs_rig", "ARMATURE")
        mod.object = rig
        mat = ob.matrix_world.copy()
        ob.parent = rig
        ob.matrix_world = mat

    # Animation: claw bone only. Axes are in bone space (Y = along bone, X = bone side).
    scn = bpy.context.scene
    scn.render.fps, scn.render.fps_base = FPS, 1.0
    scn.frame_start, scn.frame_end = FRAME_START, FRAME_END
    rig.animation_data_create()
    action = bpy.data.actions.new(CLIP_NAME)
    rig.animation_data.action = action
    pb = rig.pose.bones["claw"]
    pb.rotation_mode = "XYZ"
    for f, pitch, yaw in KEYS:
        pb.rotation_euler = Euler((math.radians(pitch), 0.0, math.radians(yaw)), "XYZ")
        pb.keyframe_insert("rotation_euler", frame=f)
    # Blender default interpolation (Bezier, auto-clamped handles) gives zero slope at the
    # identical first/last keys, so the loop wraps without a velocity jump.
    scn.frame_set(FRAME_START)

    blend = os.path.join(out_dir, "crabs_idle_pilot.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)

    usdz = os.path.join(out_dir, "crabs_idle_pilot_CANDIDATE.usdz")
    bpy.ops.wm.usd_export(
        filepath=usdz,
        export_animation=True,
        export_armatures=True,
        only_deform_bones=False,
        export_shapekeys=False,
        export_materials=True,
        generate_preview_surface=True,
        export_uvmaps=True,
        export_normals=True,
        selected_objects_only=False,
        root_prim_path="",
        evaluation_mode="RENDER",
        convert_orientation=False,
    )
    print("PILOT_OK", blend, usdz, "centre", tuple(centre), "fwd", tuple(fwd), "pivot", tuple(pivot))


main()
