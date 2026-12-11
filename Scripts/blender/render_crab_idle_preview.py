"""Render the crab idle loop preview from the pilot .blend (the .blend is opened, not saved).

    python Scripts/blender/render_crab_idle_preview.py <repo_root>     # bpy module, or
    blender --background --python Scripts/blender/render_crab_idle_preview.py -- <repo_root>

Renders frames 0-59 (frame 60 equals frame 0, so it is skipped to avoid a held frame in the
looping preview) with Cycles on the CPU, then encodes Animation/crabs/crabs_idle_pilot_preview.gif
with ffmpeg. Left half: full group (other crabs must stay still). Right half: centre-crab close-up.
"""

import math
import os
import subprocess
import sys
import tempfile

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
root = os.path.abspath(args[0] if args else os.getcwd())
out_dir = os.path.join(root, "Animation", "crabs")
bpy.ops.wm.open_mainfile(filepath=os.path.join(out_dir, "crabs_idle_pilot.blend"))
scn = bpy.context.scene

sun = bpy.data.objects.new("preview_sun", bpy.data.lights.new("preview_sun", "SUN"))
sun.data.energy = 4.0
sun.rotation_euler = (math.radians(40), math.radians(15), math.radians(30))
scn.collection.objects.link(sun)
world = bpy.data.worlds.new("preview_world")
scn.world = world
world.color = (0.75, 0.82, 0.88)
if world.node_tree and "Background" in world.node_tree.nodes:  # node-based worlds (Blender 5 default)
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.82, 0.88, 1.0)

scn.render.engine = "CYCLES"
scn.cycles.device = "CPU"
scn.cycles.samples = 24
scn.render.resolution_x, scn.render.resolution_y = 400, 400
scn.render.image_settings.file_format = "PNG"


def camera(name, target_mm, dist_mm, ortho_mm, direction):
    cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
    scn.collection.objects.link(cam)
    target = Vector(target_mm) * 0.001
    direction = Vector(direction).normalized()
    cam.location = target + direction * dist_mm * 0.001
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = ortho_mm * 0.001
    cam.data.clip_start, cam.data.clip_end = 1e-5, 1.0
    return cam


# Centre crab faces +Y (slightly -X); both cameras look at its front so the pincer is visible.
views = {"group": camera("cam_group", (0.13, -0.13, 0.3), 12, 7.2, (-0.25, 1.0, 0.9)),
         "closeup": camera("cam_close", (-0.3, 1.0, 0.45), 12, 1.9, (-0.35, 1.0, 0.55))}

tmp = tempfile.mkdtemp(prefix="crab_preview_")
for key, cam in views.items():
    scn.camera = cam
    for f in range(0, 60):
        scn.frame_set(f)
        scn.render.filepath = os.path.join(tmp, f"{key}_{f:03d}.png")
        bpy.ops.render.render(write_still=True)

gif = os.path.join(out_dir, "crabs_idle_pilot_preview.gif")
subprocess.run([
    "ffmpeg", "-y", "-loglevel", "error", "-framerate", "24",
    "-i", os.path.join(tmp, "group_%03d.png"), "-framerate", "24", "-i", os.path.join(tmp, "closeup_%03d.png"),
    "-filter_complex",
    "[0][1]hstack=inputs=2,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=bayer",
    "-loop", "0", gif,
], check=True)
print("PREVIEW_OK", gif)
