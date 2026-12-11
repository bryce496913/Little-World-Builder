"""Build a water idle animation candidate non-destructively (asset-side water pass).

    python Scripts/blender/build_water_idle.py <repo_root> <asset_id>            # bpy module
    blender --background --python Scripts/blender/build_water_idle.py -- <repo_root> <asset_id>

Technique ("detail drift"): the tile's base slab, the part that defines footprint,
waterline, edge and thickness, is weighted 100% to a static `root` joint and never moves.
Each separate piece of *detail* geometry (ripple rings, foam, bubbles...) gets one joint at its
own centre on the water surface and drifts **horizontally only** around a small circle
(neighbouring pieces turn opposite ways). Its height and shape never change, so nothing lifts,
sinks, rocks or pulses.

Why translation, not scale: UsdSkel stores joint scales as half floats (~0.001 steps near 1),
so a subtle scale "breathing" export steps and holds (verified on the first pilot attempt).
Joint translations are full floats. Mesh data, materials, axes,
units and the root transform are exactly the shipped values. Export is a UsdSkel CANDIDATE.

Only assets listed in WATER with `enabled=True` are built. Others are gated on Codex confirming
the pilot plays through the app's RealityKit path (see Animation/water/README.md).
"""

import math
import os
import sys

import bpy  # noqa: I001 (bpy must load before bmesh)
import bmesh
from mathutils import Vector

FPS = 24

# Per-asset settings. `detail` = mesh prims holding detail pieces; `drift` = radius of each
# piece's horizontal circle in file units (tiles are 32 across); `period_s` = loop length.
WATER = {
    "shallow_lagoon_ripples": dict(
        enabled=True,  # PILOT
        base="OpenSCAD_Model_0_1_Color_2",
        detail=["OpenSCAD_Model_0_0_Color_1"],
        drift=0.3, period_s=6.0,
    ),
    # Gated until Codex verifies the pilot (settings are the planned starting points):
    # high_tide_ocean_swell:  detail Color_1 (swell bars) + Color_2 (foam), drift 0.35, 6 s
    # choppy_storm_seas:      detail Color_1 (wave cones) + Color_2 (caps),  drift 0.5, 5 s
    # boiling_magical_springs: detail Color_1 (bubbles), Color_3 (pool) static, drift 0.4, 4 s
    # swampy_green_bubbling_water: detail Color_1 (bubbles), drift 0.3, 6 s
    # turquoise_river:        detail Color_1 + Color_2 (current streaks), drift 0.3, 6 s
    # (foam that rides on a wave must share that wave's joint so they never separate)
    # calm_low_level_water:   BLOCKED, no detail geometry; needs an app-side shader
}


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    return os.path.abspath(a[0]), a[1]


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
        parts.append(sorted(comp))
    bm.free()
    return sorted(parts, key=lambda c: (min(c)))


def main():
    root_dir, asset_id = args()
    cfg = WATER[asset_id]
    if not cfg.get("enabled"):
        sys.exit(f"{asset_id} is not enabled for this pass")
    src = os.path.join(root_dir, "App Ready USDZ", f"{asset_id}.usdz")
    out_dir = os.path.join(root_dir, "Animation", "water", asset_id)
    os.makedirs(out_dir, exist_ok=True)
    clip = f"{asset_id}_idle"
    frames = int(round(cfg["period_s"] * FPS))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.usd_import(filepath=src)
    if "Looks" in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects["Looks"])
    asset = bpy.data.objects[asset_id]  # root empty; carries the Y-up -> Z-up import rotation
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]

    # Armature in the meshes' own (Y-up, metre) space: identity under the asset root.
    arm = bpy.data.armatures.new(f"{asset_id}_rig")
    rig = bpy.data.objects.new(f"{asset_id}_rig", arm)
    bpy.context.scene.collection.objects.link(rig)
    rig.parent = asset
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb_root = arm.edit_bones.new("root")
    eb_root.head, eb_root.tail = Vector((0, 0, 0)), Vector((0, 1, 0))
    pieces = []  # (bone name, mesh object, vertex indices)
    for name in cfg["detail"]:
        ob = bpy.data.objects[name]
        for i, part in enumerate(loose_parts(ob.data)):
            co = [ob.data.vertices[j].co for j in part]
            lo = Vector((min(c.x for c in co), min(c.y for c in co), min(c.z for c in co)))
            hi = Vector((max(c.x for c in co), max(c.y for c in co), max(c.z for c in co)))
            centre = Vector(((lo.x + hi.x) / 2, lo.y, (lo.z + hi.z) / 2))  # on the piece's base
            bone = f"detail_{len(pieces)}"
            eb = arm.edit_bones.new(bone)
            eb.head, eb.tail, eb.roll = centre, centre + Vector((0, 1, 0)), 0.0  # bone Y = up
            eb.parent = eb_root
            pieces.append((bone, ob, part))
    bpy.ops.object.mode_set(mode="OBJECT")

    for ob in meshes:
        g_root = ob.vertex_groups.new(name="root")
        owned = set()
        for bone, pob, part in pieces:
            if pob is ob:
                ob.vertex_groups.new(name=bone).add(part, 1.0, "REPLACE")
                owned.update(part)
        g_root.add([v.index for v in ob.data.vertices if v.index not in owned], 1.0, "REPLACE")
        ob.modifiers.new(f"{asset_id}_rig", "ARMATURE").object = rig
        mw = ob.matrix_world.copy()
        ob.parent = rig
        ob.matrix_world = mw

    # Keys on every frame from an exact circle: frame 0 == frame N == shipped rest (offset 0),
    # smooth across the seam. Bone Y is up, so only bone X/Z (horizontal) are offset.
    scn = bpy.context.scene
    scn.render.fps, scn.render.fps_base = FPS, 1.0
    scn.frame_start, scn.frame_end = 0, frames
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(clip)
    for k, (bone, _, _) in enumerate(pieces):
        pb = rig.pose.bones[bone]
        turn = 1.0 if k % 2 == 0 else -1.0
        r = cfg["drift"]
        for f in range(frames + 1):
            a = 0.0 if f == frames else 2 * math.pi * f / frames  # exact seam
            pb.location = (r * (math.cos(a) - 1.0), 0.0, turn * r * math.sin(a))
            pb.keyframe_insert("location", frame=f)
    scn.frame_set(0)

    blend = os.path.join(out_dir, f"{asset_id}_idle.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    usdz = os.path.join(out_dir, f"{asset_id}_idle_CANDIDATE.usdz")
    bpy.ops.wm.usd_export(
        filepath=usdz, export_animation=True, export_armatures=True, only_deform_bones=False,
        export_shapekeys=False, export_materials=True, generate_preview_surface=True,
        export_uvmaps=True, export_normals=True, selected_objects_only=False, root_prim_path="",
        evaluation_mode="RENDER",
        convert_orientation=True, export_global_up_selection="Y", export_global_forward_selection="NEGATIVE_Z",
    )
    print("WATER_OK", asset_id, len(pieces), "pieces", frames, "frames", usdz)


main()
