"""Build a water idle animation candidate (asset-side water pass).

    python Scripts/blender/build_water_idle.py <repo_root> <asset_id>            # bpy module
    blender --background --python Scripts/blender/build_water_idle.py -- <repo_root> <asset_id>

Technique ("travelling wave", requested by Bryce after reviewing the first pilot):
one wave rises out of the water at one side of the tile, grows as it travels toward the centre,
peaks in the middle, then shrinks and is gone by the far side. Then the loop repeats.

The shipped tile has no interior surface vertices to bulge (each slab top is a single flat
n-gon), so the wave is ONE NEW low-poly crest object, faceted like the rest of the
OpenSCAD style, using the tile's existing detail material. It is the only thing that moves.
Every shipped mesh (base slab, rim, ripple rings) is unchanged and weighted 100% to a static
`root` joint. The crest is carried by a `wave` joint: translation across the tile (full float)
plus uniform scale following sin(pi*t): exactly ~0 at both ends of the path, so it emerges from
and sinks back into the surface, never touches the rim, and the loop is seamless.

Note: UsdSkel stores joint scales as half floats. That is fine for this large 0 -> 1 growth,
but it is why tiny scale "breathing" is not used anywhere (it exports stepped).

Only assets in WATER with `enabled=True` are built; the others wait for the pilot's approval.
"""

import math
import os
import sys

import bpy  # noqa: I001 (bpy must load before bmesh)
import bmesh
from mathutils import Matrix, Vector

FPS = 24
MIN_SCALE = 0.001  # "gone": avoids a fully degenerate (zero-area) mesh at the path ends

# Units are the tile's file units (tiles are 32 across, Y up). `surface_y` = top of the base
# slab; the crest base sits 0.01 below it so its edge blends into the surface.
WATER = {
    "shallow_lagoon_ripples": dict(
        enabled=True,  # PILOT
        material_from="OpenSCAD_Model_0_0_Color_1",  # light-cyan ripple material
        surface_y=0.5,
        width=8.0, length=22.0, height=0.8,  # crest size at the middle of its path
        travel=(-13.0, 13.0), heading_deg=0.0,  # path along +X through the tile centre
        period_s=6.0,
    ),
    # Waiting for pilot approval (planned starting points; same technique):
    # high_tide_ocean_swell (surface 3.0), choppy_storm_seas (3.5, livelier), turquoise_river (2.0,
    # along the current), boiling_magical_springs and swampy_green_bubbling_water (bubbles may
    # suit a rising-bubble variant instead). calm_low_level_water: app-side shader, or a much
    # lower crest if a mesh wave is preferred.
}


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    return os.path.abspath(a[0]), a[1]


def crest_mesh(name, cfg, nu=9, nv=13):
    """Faceted ridge centred on the origin: rounded across (cos^2), tapered along its length."""
    w, l, h, y0 = cfg["width"], cfg["length"], cfg["height"], -0.01
    bm = bmesh.new()
    grid = []
    for i in range(nu):
        u = -1 + 2 * i / (nu - 1)
        row = []
        for j in range(nv):
            v = -1 + 2 * j / (nv - 1)
            y = y0 + h * math.cos(math.pi * u / 2) ** 2 * math.cos(math.pi * v / 2) ** 1.5
            row.append(bm.verts.new((u * w / 2, y, v * l / 2)))
        grid.append(row)
    for i in range(nu - 1):
        for j in range(nv - 1):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    ring = [grid[i][0] for i in range(nu)] + [grid[nu - 1][j] for j in range(1, nv)] + \
           [grid[i][nv - 1] for i in range(nu - 2, -1, -1)] + [grid[0][j] for j in range(nv - 2, 0, -1)]
    bm.faces.new(ring)  # flat bottom, hidden just below the slab top
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = False  # faceted, like the shipped low-poly models
    return me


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
    shipped = [o for o in bpy.data.objects if o.type == "MESH"]

    # New crest object, in the shipped meshes' own (Y-up) space under the asset root.
    heading = Matrix.Rotation(math.radians(cfg["heading_deg"]), 4, "Y")
    crest = bpy.data.objects.new(f"{asset_id}_wave", crest_mesh(f"{asset_id}_wave", cfg))
    bpy.context.scene.collection.objects.link(crest)
    crest.data.materials.append(bpy.data.objects[cfg["material_from"]].active_material)
    crest.data.transform(heading)
    crest.data.transform(Matrix.Translation((0, cfg["surface_y"], 0)))
    crest.parent = asset

    arm = bpy.data.armatures.new(f"{asset_id}_rig")
    rig = bpy.data.objects.new(f"{asset_id}_rig", arm)
    bpy.context.scene.collection.objects.link(rig)
    rig.parent = asset
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb_root = arm.edit_bones.new("root")
    eb_root.head, eb_root.tail = Vector((0, 0, 0)), Vector((0, 1, 0))
    eb = arm.edit_bones.new("wave")
    base = Vector((0, cfg["surface_y"] - 0.01, 0))  # scale pivot on the surface: grows upward
    eb.head, eb.tail, eb.roll = base, base + Vector((0, 1, 0)), 0.0  # bone Y = up, X/Z horizontal
    eb.parent = eb_root
    bpy.ops.object.mode_set(mode="OBJECT")

    for ob in shipped + [crest]:
        g = ob.vertex_groups.new(name="wave" if ob is crest else "root")
        g.add([v.index for v in ob.data.vertices], 1.0, "REPLACE")
        ob.modifiers.new(f"{asset_id}_rig", "ARMATURE").object = rig
        mw = ob.matrix_world.copy()
        ob.parent = rig
        ob.matrix_world = mw

    # Keys on every frame: position moves at constant speed along the heading; size = sin(pi*t).
    scn = bpy.context.scene
    scn.render.fps, scn.render.fps_base = FPS, 1.0
    scn.frame_start, scn.frame_end = 0, frames
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(clip)
    pb = rig.pose.bones["wave"]
    x0, x1 = cfg["travel"]
    d = heading @ Vector((1, 0, 0))
    for f in range(frames + 1):
        t = f / frames
        x = x0 + (x1 - x0) * t
        s = max(MIN_SCALE, math.sin(math.pi * t)) if 0 < f < frames else MIN_SCALE
        pb.location = (d.x * x, 0.0, d.z * x)  # bone space == file space here (bone points up)
        pb.scale = (s, s, s)
        pb.keyframe_insert("location", frame=f)
        pb.keyframe_insert("scale", frame=f)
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
    print("WATER_OK", asset_id, frames, "frames", usdz)


main()
