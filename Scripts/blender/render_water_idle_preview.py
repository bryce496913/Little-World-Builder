"""Render a water idle loop preview (the .blend is opened, never saved).

    python Scripts/blender/render_water_idle_preview.py <repo_root> <asset_id> [island_id]

Left: close-up of the animated tile. Right: build context at in-app relative sizes
(largest dimension = 0.18 m x max grid footprint, as in Model.swift): the animated tile, an
adjacent duplicate tile (also animated, to show copies side by side) and a static island
touching its edge. Every 2nd frame of the loop is rendered (12 fps GIF, same loop length;
the last frame equals the first, so it is skipped). Cycles CPU, since Workbench/EEVEE need a GPU.
"""

import json
import math
import os
import subprocess
import sys
import tempfile

import bpy
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
root_dir, asset_id = os.path.abspath(a[0]), a[1]
island_id = a[2] if len(a) > 2 else "lagoon_island"
out_dir = os.path.join(root_dir, "Animation", "water", asset_id)
manifest = {m["id"]: m for m in json.load(open(os.path.join(root_dir, "Little World Builder", "AssetManifest.json")))}


def app_size(aid):
    fp = manifest[aid]["gridFootprint"]
    return 0.18 * max(fp["width"], fp["depth"]) * manifest[aid]["defaultScale"]


def world_bounds(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs if o.type == "MESH" for c in o.bound_box]
    return (Vector([min(p[i] for p in pts) for i in range(3)]), Vector([max(p[i] for p in pts) for i in range(3)]))


def fit(root_obj, objs, aid, centre_xy, base_z=0.0):
    """Scale an imported asset to its in-app size and put its lowest point at base_z."""
    bpy.context.view_layer.update()
    lo, hi = world_bounds(objs)
    s = app_size(aid) / max(hi - lo)
    root_obj.scale *= s
    bpy.context.view_layer.update()
    lo, hi = world_bounds(objs)
    root_obj.location += Vector((centre_xy[0] - (lo.x + hi.x) / 2, centre_xy[1] - (lo.y + hi.y) / 2, base_z - lo.z))


bpy.ops.wm.open_mainfile(filepath=os.path.join(out_dir, f"{asset_id}_idle.blend"))
scn = bpy.context.scene
tile_root = bpy.data.objects[asset_id]
tile_objs = [o for o in bpy.data.objects if o.type == "MESH"]
fit(tile_root, tile_objs, asset_id, (0.0, 0.0))
half = app_size(asset_id) / 2

# Duplicate tile (linked copies share the rig action, so it animates in sync) on the +X side.
dup_root = tile_root.copy()
scn.collection.objects.link(dup_root)
for ob in list(bpy.data.objects):
    if ob.parent is tile_root:  # the rig
        rig_copy = ob.copy()
        scn.collection.objects.link(rig_copy)
        rig_copy.parent = dup_root
        for m in [c for c in bpy.data.objects if c.parent is ob and c.type == "MESH"]:
            mc = m.copy()
            scn.collection.objects.link(mc)
            mc.parent = rig_copy
            mc.modifiers[0].object = rig_copy
dup_root.location.x += 2 * half

# Static island touching the tile's -Y edge.
before = set(bpy.data.objects)
bpy.ops.wm.usd_import(filepath=os.path.join(root_dir, "App Ready USDZ", f"{island_id}.usdz"), set_frame_range=False)
isl = [o for o in bpy.data.objects if o not in before]
isl_root = [o for o in isl if o.parent is None and o.type == "EMPTY" and o.name != "Looks"][0]
fit(isl_root, isl, island_id, (0.0, 0.0))
bpy.context.view_layer.update()
lo, hi = world_bounds(isl)
isl_root.location.y += -half - hi.y

sun = bpy.data.objects.new("preview_sun", bpy.data.lights.new("preview_sun", "SUN"))
sun.data.energy = 3.5
sun.rotation_euler = (math.radians(35), math.radians(10), math.radians(25))
scn.collection.objects.link(sun)
scn.world = bpy.data.worlds.new("preview_world")
if scn.world.node_tree:
    scn.world.node_tree.nodes["Background"].inputs[0].default_value = (0.86, 0.82, 0.72, 1.0)
scn.render.engine = "CYCLES"
scn.cycles.device = "CPU"
scn.cycles.samples = 12
scn.render.resolution_x, scn.render.resolution_y = 400, 400


def camera(name, target, dist, ortho, direction):
    cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
    scn.collection.objects.link(cam)
    target, d = Vector(target), Vector(direction).normalized()
    cam.location = target + d * dist
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.type, cam.data.ortho_scale = "ORTHO", ortho
    cam.data.clip_start, cam.data.clip_end = 0.001, 100
    return cam


views = {
    "tile": camera("cam_tile", (0, 0, 0.0), 5, 2 * half * 1.08, (0.25, -0.6, 1.0)),
    "context": camera("cam_ctx", (half * 0.85, -half * 0.45, 0.0), 8, 2 * half * 2.15, (0.15, -0.45, 1.0)),
}
tmp = tempfile.mkdtemp(prefix="water_preview_")
frames = list(range(scn.frame_start, scn.frame_end, 2))
for key, cam in views.items():
    scn.camera = cam
    for i, f in enumerate(frames):
        scn.frame_set(f)
        scn.render.filepath = os.path.join(tmp, f"{key}_{i:03d}.png")
        bpy.ops.render.render(write_still=True)

gif = os.path.join(out_dir, f"{asset_id}_idle_preview.gif")
subprocess.run([
    "ffmpeg", "-y", "-loglevel", "error", "-framerate", "12", "-i", os.path.join(tmp, "tile_%03d.png"),
    "-framerate", "12", "-i", os.path.join(tmp, "context_%03d.png"), "-filter_complex",
    "[0][1]hstack=inputs=2,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer",
    "-loop", "0", gif,
], check=True)
print("PREVIEW_OK", gif, len(frames), "frames")
