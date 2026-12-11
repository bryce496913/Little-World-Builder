"""Render the VISUAL REFERENCE for an app-side calm-water shader (nothing is exported or saved).

    python Scripts/blender/render_calm_shader_reference.py <repo_root>

`calm_low_level_water` is a plain 24-sided slab (vertices only on its rim), so it has no detail
geometry to animate without remeshing. This script shows the motion Codex should reproduce in
RealityKit (ShaderGraphMaterial/CustomMaterial surface shader): two slow wave bands perturb the
surface NORMAL only, so light glints shift across the water. Geometry, base colour, opacity,
silhouette and waterline are untouched. Coordinates are object-space horizontal position (the
mesh has no UVs); use world-space XZ in-app so adjacent tiles line up. The bands' phase advances
2*pi per loop, so the loop is exact.

Settings (mirrored in Animation/water/README.md): period 8 s; band A scale 0.16 / file unit along
+X+Z diagonal; band B scale 0.23 along -X+Z, phase reversed; bump strength 0.5, distance 0.15;
shimmer only, no vertex motion.
"""

import math
import os
import subprocess
import sys
import tempfile

import bpy
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
root_dir = os.path.abspath(a[0])
out_dir = os.path.join(root_dir, "Animation", "water", "calm_low_level_water")
os.makedirs(out_dir, exist_ok=True)
PERIOD_S, FPS = 8.0, 12  # preview at 12 fps; in-app shader runs on time continuously
N = int(PERIOD_S * FPS)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.usd_import(filepath=os.path.join(root_dir, "App Ready USDZ", "calm_low_level_water.usdz"))
water = [o for o in bpy.data.objects if o.type == "MESH"][0]
mat = water.active_material
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
coord = nt.nodes.new("ShaderNodeTexCoord")
bands = []
for k, (scale, rot) in enumerate(((0.16, 45.0), (0.23, -45.0))):
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Rotation"].default_value = (0, math.radians(rot), 0)  # about file-space Y (up)
    nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.inputs["Scale"].default_value = scale
    wave.inputs["Distortion"].default_value = 1.5
    wave.inputs["Detail"].default_value = 0.0
    nt.links.new(mapping.outputs["Vector"], wave.inputs["Vector"])
    bands.append((wave, 1.0 if k == 0 else -1.0))
mix = nt.nodes.new("ShaderNodeMath")
mix.operation = "ADD"
nt.links.new(bands[0][0].outputs["Fac"], mix.inputs[0])
nt.links.new(bands[1][0].outputs["Fac"], mix.inputs[1])
bump = nt.nodes.new("ShaderNodeBump")
bump.inputs["Strength"].default_value = 0.5
bump.inputs["Distance"].default_value = 0.15
nt.links.new(mix.outputs["Value"], bump.inputs["Height"])
nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

scn = bpy.context.scene
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy, sun.data.angle = 4.0, math.radians(2)
sun.rotation_euler = (math.radians(68), 0, math.radians(160))  # low sun toward camera: glints
scn.collection.objects.link(sun)
scn.world = bpy.data.worlds.new("w")
if scn.world.node_tree:
    scn.world.node_tree.nodes["Background"].inputs[0].default_value = (0.86, 0.82, 0.72, 1.0)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scn.collection.objects.link(cam)
scn.camera = cam
target, d = Vector((0, 0, 0.5)), Vector((0.0, -0.8, 0.75)).normalized()
cam.location = target + d * 80
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.type, cam.data.ortho_scale = "ORTHO", 36
scn.render.engine = "CYCLES"
scn.cycles.device, scn.cycles.samples = "CPU", 12
scn.render.resolution_x, scn.render.resolution_y = 400, 300

tmp = tempfile.mkdtemp(prefix="calm_ref_")
for f in range(N):
    phase = 2 * math.pi * f / N
    for wave, sign in bands:
        wave.inputs["Phase Offset"].default_value = sign * phase
    scn.render.filepath = os.path.join(tmp, f"f_{f:03d}.png")
    bpy.ops.render.render(write_still=True)
gif = os.path.join(out_dir, "calm_low_level_water_shader_REFERENCE.gif")
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(tmp, "f_%03d.png"),
                "-filter_complex", "split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer",
                "-loop", "0", gif], check=True)
print("REFERENCE_OK", gif, N, "frames")
