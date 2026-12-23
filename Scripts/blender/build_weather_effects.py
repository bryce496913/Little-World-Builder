"""Build the toy-style Phase 2 weather effects (rain, snow, clouds, fog) as looping skinned USDZ.

Run: python Scripts/blender/build_weather_effects.py [effect function] <repo root>
Each effect: one joined mesh, one bone per particle, rigid weights (every vertex 100% to one bone),
seamless clip, Y-up meters, origin at ground centre. Authored footprint 1 m x 1 m; the app scales it.
"""
import math, random, sys
from pathlib import Path
import bpy

ROOT = Path(sys.argv[-1]).resolve()
OUT = ROOT / "Animation" / "weather"
FPS = 24


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    return scene


def material(name, rgb, alpha=1.0, emission=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.6
    bsdf.inputs["Alpha"].default_value = alpha
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def build(asset_id, clip, frames, particles, make_mesh, mat, keyframes, seed=7):
    """particles: list of per-particle params; make_mesh(i, p) adds one mesh object at the origin;
    keyframes(pose_bone, i, p) keys the bone's location/scale over [0, frames]."""
    scene = reset()
    mat = mat()  # None: make_mesh assigns its own (multi-colour) materials
    random.seed(seed)
    scene.frame_start, scene.frame_end = 0, frames
    arm_data = bpy.data.armatures.new(asset_id + "_rig")
    rig = bpy.data.objects.new(asset_id + "_rig", arm_data)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    root = arm_data.edit_bones.new("root"); root.head = (0, 0, 0); root.tail = (0, 0, 0.05)
    names = []
    for i, p in enumerate(particles):
        b = arm_data.edit_bones.new(f"p{i:03d}"); b.parent = root
        b.head = p["rest"]; b.tail = (p["rest"][0], p["rest"][1], p["rest"][2] + 0.02)
        names.append(b.name)
    bpy.ops.object.mode_set(mode="OBJECT")
    parts = []
    for i, p in enumerate(particles):
        obj = make_mesh(i, p)
        obj.location = p["rest"]
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        group = obj.vertex_groups.new(name=names[i])
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        if mat is not None:
            obj.data.materials.clear(); obj.data.materials.append(mat)
        parts.append(obj)
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    mesh = bpy.context.view_layer.objects.active
    mesh.name = asset_id
    bpy.ops.object.shade_flat()
    mod = mesh.modifiers.new("Armature", "ARMATURE"); mod.object = rig
    mesh.parent = rig
    rig.animation_data_create()
    action = bpy.data.actions.new(f"{asset_id}_{clip}")
    rig.animation_data.action = action
    for i, p in enumerate(particles):
        keyframes(rig.pose.bones[names[i]], i, p)
    for fc in _fcurves(action):
        for k in fc.keyframe_points: k.interpolation = "LINEAR"
    OUT.joinpath(asset_id).mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / asset_id / f"{asset_id}.blend"))
    bpy.ops.wm.usd_export(
        filepath=str(OUT / asset_id / f"{asset_id}.usdz"), export_animation=True, export_armatures=True,
        only_deform_bones=False, export_shapekeys=False, export_materials=True, generate_preview_surface=True,
        export_uvmaps=True, export_normals=True, selected_objects_only=False, root_prim_path="/" + asset_id,
        evaluation_mode="RENDER", convert_orientation=True, export_global_forward_selection="NEGATIVE_Z",
        export_global_up_selection="Y")
    print("exported", asset_id, len(particles), "particles", frames, "frames")


def _fcurves(action):
    if hasattr(action, "fcurves") and len(action.fcurves):
        return list(action.fcurves)
    curves = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags: curves.extend(bag.fcurves)
    return curves


HIDDEN = 0.001  # USD export drops frames whose joint matrix is singular, so never key exactly 0.


def key(pb, frame, offset, scale):
    """offset is in armature space; pose location is bone-local (bones point +Z, so convert)."""
    from mathutils import Vector
    pb.location = pb.bone.matrix_local.to_3x3().inverted() @ Vector(offset)
    # Scale may be a bone-local (x, y, z) tuple; bones point up, so local y is height.
    pb.scale = tuple(max(v, HIDDEN) for v in scale) if isinstance(scale, tuple) else (max(scale, HIDDEN),) * 3
    pb.keyframe_insert("location", frame=frame); pb.keyframe_insert("scale", frame=frame)


def falling(height, speed_frames, step=1):
    """Seamless fall keyed every `step` frames. A particle is hidden on the samples either side of its wrap,
    so the bottom-to-top jump interpolates while invisible. Frame `frames` equals frame 0 exactly."""
    def keys(pb, i, p):
        frames = speed_frames
        drift = p.get("drift", (0, 0))
        edge = step / frames
        for f in range(0, frames + 1, step):
            t = (p["phase"] + f / frames) % 1.0
            sway = math.sin(t * 2 * math.pi * p.get("wobble", 0))
            visible = edge <= t <= 1 - edge
            key(pb, f, (drift[0] * sway, drift[1] * sway, -height * t), 1 if visible else 0)
    return keys


def orbit(radius_key, turns=1, bob=0.0):
    def keys(pb, i, p):
        frames = p["frames"]; steps = 12
        for s in range(steps + 1):
            t = s / steps; a = 2 * math.pi * (turns * t + p["phase"])
            r = p[radius_key]; cx, cy = p["rest"][0], p["rest"][1]
            # Bone rest sits on the orbit start; offset relative to it.
            sx, sy = cx - r * math.cos(2 * math.pi * p["phase"]), cy - r * math.sin(2 * math.pi * p["phase"])
            x, y = sx + r * math.cos(a), sy + r * math.sin(a)
            key(pb, round(t * frames), (x - cx, y - cy, bob * math.sin(2 * math.pi * t * 2 + i)), 1)
    return keys


def area(n, z_lo, z_hi, extent=0.5):
    return [(random.uniform(-extent, extent), random.uniform(-extent, extent), random.uniform(z_lo, z_hi)) for _ in range(n)]


# --- Rain: 90 toy capsule drops falling 0.9 m, 1 s loop -------------------------------------------
def rain():
    random.seed(1)
    ps = [{"rest": (x, y, 1.0), "phase": random.random()} for x, y, _ in area(90, 0, 0)]
    def mesh(i, p):
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.0035, depth=0.02)
        return bpy.context.active_object
    build("weather_rain", "fall", 24, ps, mesh, lambda: material("RainDrop", (0.55, 0.78, 1.0), alpha=0.8),
          falling(0.9, 24))


# --- Snow: 70 chunky low-poly flakes, 8 s loop, gentle side wobble ----------------------------------
def snow():
    random.seed(2)
    ps = [{"rest": (x, y, 1.0), "phase": random.random(), "wobble": random.choice((1, 2)),
           "drift": (random.uniform(-.04, .04), random.uniform(-.04, .04))} for x, y, _ in area(70, 0, 0)]
    def mesh(i, p):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.008)
        return bpy.context.active_object
    build("weather_snow", "fall", 192, ps, mesh, lambda: material("SnowFlake", (0.96, 0.98, 1.0)), falling(0.9, 192, step=4))


# --- Clouds: 5 puffy clouds orbiting slowly at ~1.05 m, 60 s loop ----------------------------------
def clouds():
    random.seed(3)
    ps = []
    for i in range(5):
        a = i / 5 * 2 * math.pi
        ps.append({"rest": (0.35 * math.cos(a), 0.35 * math.sin(a), random.uniform(1.0, 1.1)), "phase": i / 5,
                   "r": 0.35, "frames": 1440, "size": random.uniform(0.8, 1.2)})
    def mesh(i, p):
        puffs = []
        for (dx, dy, dz, r) in ((0, 0, 0, .07), (.07, .01, -.01, .055), (-.07, -.01, -.01, .05), (.02, .04, .02, .05), (-.02, -.04, .01, .045)):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r * p["size"], location=(dx * p["size"], dy * p["size"], dz * p["size"]))
            puffs.append(bpy.context.active_object)
        for o in puffs: o.select_set(True)
        bpy.context.view_layer.objects.active = puffs[0]; bpy.ops.object.join()
        obj = bpy.context.active_object; obj.scale = (1, 1, 0.65)
        return obj
    build("weather_cloud", "drift", 1440, ps, mesh, lambda: material("Cloud", (0.97, 0.97, 1.0)), orbit("r", turns=1))


# --- Storm clouds: 9 bigger, darker, lumpier clouds lower down (~0.8-0.9 m) in two rings, 90 s loop ------
def storm_clouds():
    random.seed(5)
    ps = []
    for i in range(9):
        ring = 0.18 if i < 3 else 0.42
        a = i / (3 if i < 3 else 6) * 2 * math.pi + (0 if i < 3 else 0.4)
        ps.append({"rest": (ring * math.cos(a), ring * math.sin(a), random.uniform(0.8, 0.9)),
                   "phase": a / (2 * math.pi), "r": ring, "frames": 2160, "size": random.uniform(1.3, 1.7)})
    def mesh(i, p):
        lobes = []
        for _ in range(random.randint(5, 7)):
            r = random.uniform(.04, .07) * p["size"]
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r, location=(
                random.uniform(-.08, .08) * p["size"], random.uniform(-.05, .05) * p["size"], random.uniform(-.015, .02) * p["size"]))
            lobe = bpy.context.active_object
            for v in lobe.data.vertices: v.co *= random.uniform(0.85, 1.15)
            lobes.append(lobe)
        for o in lobes: o.select_set(True)
        bpy.context.view_layer.objects.active = lobes[0]; bpy.ops.object.join()
        obj = bpy.context.active_object; obj.scale = (1, 1, 0.6)
        return obj
    build("weather_storm_cloud", "drift", 2160, ps, mesh, lambda: material("StormCloud", (0.38, 0.40, 0.46)),
          orbit("r", turns=1))


# --- Lightning bolt: one static toy zigzag, 0.85 m tall, tip at the origin, glowing pale yellow -------------
def lightning_bolt():
    scene = reset()
    pts = [(0.0, 0.85), (0.11, 0.6), (-0.03, 0.56), (0.09, 0.3), (-0.04, 0.27), (0.03, 0.0)]
    verts, faces, w, d = [], [], 0.022, 0.01
    for x, z in pts:  # a flat-ish ribbon with thickness, widest at the top
        k = 0.4 + 0.6 * z / 0.85
        verts += [(x - w * k, -d, z), (x + w * k, -d, z), (x + w * k, d, z), (x - w * k, d, z)]
    for i in range(len(pts) - 1):
        a, b = i * 4, (i + 1) * 4
        for j in range(4):
            faces.append((a + j, a + (j + 1) % 4, b + (j + 1) % 4, b + j))
    faces += [(0, 1, 2, 3), tuple(range(len(verts) - 4, len(verts)))[::-1]]
    mesh = bpy.data.meshes.new("weather_lightning_bolt"); mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("weather_lightning_bolt", mesh); scene.collection.objects.link(obj)
    obj.data.materials.append(material("Bolt", (1.0, 0.95, 0.55), emission=4))
    out = OUT / "weather_lightning_bolt"; out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "weather_lightning_bolt.blend"))
    bpy.ops.wm.usd_export(filepath=str(out / "weather_lightning_bolt.usdz"), export_animation=False,
        export_materials=True, generate_preview_surface=True, export_normals=True, root_prim_path="/weather_lightning_bolt",
        convert_orientation=True, export_global_forward_selection="NEGATIVE_Z", export_global_up_selection="Y")
    print("exported weather_lightning_bolt")


# --- Rainbow (rare event): static toy arc of 6 flat bands, 0.5 m radius, standing across the island ------------
def rainbow():
    scene = reset()
    colours = ((0.93, 0.26, 0.26), (0.98, 0.58, 0.2), (0.98, 0.88, 0.3), (0.36, 0.78, 0.36), (0.3, 0.55, 0.95), (0.6, 0.38, 0.85))
    band, outer, segments, depth = 0.028, 0.55, 24, 0.012
    obj_parts = []
    for b, rgb in enumerate(colours):
        r1, r0 = outer - b * band, outer - (b + 1) * band
        verts, faces = [], []
        for i in range(segments + 1):
            a = math.pi * i / segments
            for r in (r0, r1):
                for y in (-depth, depth):
                    verts.append((r * math.cos(a), y, r * math.sin(a)))
        for i in range(segments):
            q = [i * 4 + k for k in range(4)]; n = [(i + 1) * 4 + k for k in range(4)]
            # inner, outer, front, back faces of the band segment (r0y-,r0y+,r1y-,r1y+)
            faces += [(q[0], n[0], n[1], q[1]), (q[2], q[3], n[3], n[2]), (q[0], q[2], n[2], n[0]), (q[1], n[1], n[3], q[3])]
        mesh = bpy.data.meshes.new(f"band{b}"); mesh.from_pydata(verts, [], faces)
        o = bpy.data.objects.new(f"band{b}", mesh); scene.collection.objects.link(o)
        o.data.materials.append(material(f"Rainbow{b}", rgb)); obj_parts.append(o)
    for o in obj_parts: o.select_set(True)
    bpy.context.view_layer.objects.active = obj_parts[0]; bpy.ops.object.join()
    bpy.context.active_object.name = "weather_rainbow"
    _export_static("weather_rainbow")


def _export_static(asset_id):
    out = OUT / asset_id; out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out / f"{asset_id}.blend"))
    bpy.ops.wm.usd_export(filepath=str(out / f"{asset_id}.usdz"), export_animation=False, export_materials=True,
        generate_preview_surface=True, export_normals=True, root_prim_path="/" + asset_id, convert_orientation=True,
        export_global_forward_selection="NEGATIVE_Z", export_global_up_selection="Y")
    print("exported", asset_id)


# --- Northern lights (rare event): 3 tall wavy curtains high in the sky (~1.15-1.45 m), 12 s loop ----------------
# Each curtain is a strip of 16 panels; each panel's bone sways sideways with a phase that travels along the strip.
def aurora():
    # v3 (Bryce's references): 5 curtains of rays that blend lime/green at the base through teal or blue-violet
    # to magenta, violet or rose at the top. Rays rise and fall and stretch in a wave that travels along each
    # curtain. The app draws every material unlit and translucent, so overlap glows.
    random.seed(6)
    palette = {"lime": (0.62, 1.0, 0.32), "green": (0.18, 1.0, 0.55), "teal": (0.2, 0.85, 0.9),
               "indigo": (0.45, 0.45, 1.0), "magenta": (1.0, 0.12, 0.7), "violet": (0.62, 0.22, 1.0),
               "rose": (1.0, 0.2, 0.38)}
    curtains = (  # (y, base height, ray height, colours bottom->top)
        (-0.32, 1.15, 0.30, ("lime", "green", "violet", "magenta")),
        (-0.14, 1.22, 0.36, ("green", "teal", "indigo", "violet")),
        (0.04, 1.18, 0.32, ("lime", "green", "magenta", "rose")),
        (0.2, 1.26, 0.38, ("green", "teal", "violet", "magenta")),
        (0.36, 1.14, 0.28, ("lime", "green", "indigo", "violet")))
    ps = []
    for c, (y0, z0, h, colours) in enumerate(curtains):
        for k in range(34):
            x = -0.62 + k * 0.0375
            wave = 0.55 + 0.45 * math.sin(k * 0.42 + c * 1.9)
            ps.append({"rest": (x, y0 + 0.07 * math.sin(k * 0.28 + c * 1.3), z0 + 0.04 * math.sin(k * 0.5 + c)),
                       "phase": (k / 34 + c / 5) % 1, "frames": 288, "colours": colours,
                       "h": h * wave * random.uniform(0.8, 1.15), "w": random.uniform(0.022, 0.045)})
    mats = {}
    def mat_for(name):
        if name not in mats: mats[name] = material("Aurora_" + name, palette[name], alpha=0.5)
        return mats[name]
    def mesh(i, p):
        segments = []
        for j, colour in enumerate(p["colours"]):
            seg_h = p["h"] / 4
            bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, -p["h"] / 2 + seg_h * (j + 0.5)))
            seg = bpy.context.active_object
            for v in seg.data.vertices:  # taper upward across the whole ray: rays, not slabs
                frac = (j + (0.5 + v.co.y)) / 4
                v.co.x *= 1 - 0.7 * frac
            seg.rotation_euler = (math.pi / 2, 0, 0); seg.scale = (p["w"], seg_h, 1)
            bpy.context.view_layer.objects.active = seg
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
            seg.data.materials.append(mat_for(colour)); segments.append(seg)
        bpy.ops.object.select_all(action="DESELECT")
        for o in segments: o.select_set(True)
        bpy.context.view_layer.objects.active = segments[0]; bpy.ops.object.join()
        return bpy.context.active_object
    def keys(pb, i, p):
        steps = 16
        for s_ in range(steps + 1):
            t = s_ / steps; a = 2 * math.pi * (t + p["phase"])
            # rise/fall, a gentle sideways sway, and a vertical stretch pulse (bone-local y is height)
            offset = (0.03 * math.sin(a + 1.0), 0.05 * math.sin(a), 0.06 * math.sin(2 * a))
            key(pb, round(t * p["frames"]), offset, (1, 1 + 0.35 * math.sin(a + 0.6), 1))
    build("weather_aurora", "shimmer", 288, ps, mesh, lambda: None, keys)


# --- Tornado (rare event): toy funnel of 12 lumpy rings, narrow at the ground, writhing on a 1.5 s loop ----------
def tornado():
    random.seed(7)
    ps = []
    for k in range(12):
        z = 0.02 + k * 0.05
        ps.append({"rest": (0, 0, z), "phase": -k * 0.07, "r": 0.006 + k * 0.0025, "frames": 36,
                   "ring": 0.015 + (k / 11) ** 1.6 * 0.11})
    def mesh(i, p):
        bpy.ops.mesh.primitive_torus_add(major_segments=10, minor_segments=5, major_radius=p["ring"],
                                         minor_radius=0.012 + p["ring"] * 0.18)
        obj = bpy.context.active_object
        for v in obj.data.vertices: v.co *= random.uniform(0.85, 1.15)
        return obj
    build("weather_tornado", "spin", 36, ps, mesh, lambda: material("Tornado", (0.55, 0.52, 0.5), alpha=0.8),
          orbit("r", turns=1))


# --- Fog v3: a low mist bank, densest at the ground and thinning upward (reference from Bryce) ---------
# 3 bands of wide, very flat overlapping puffs: many low, fewer mid, few high. The app renders them unlit white
# at low opacity, so overlap (not shading) builds density near the ground. 30 s drift loop.
def fog():
    random.seed(4)
    bands = ((55, 0.004, 0.02, 0.07, 0.12), (35, 0.03, 0.05, 0.06, 0.10), (20, 0.06, 0.09, 0.05, 0.08))
    ps = []
    for count, z_lo, z_hi, r_lo, r_hi in bands:
        for x, y, z in area(count, z_lo, z_hi, extent=0.5):
            ps.append({"rest": (x, y, z), "phase": random.random(), "r": random.uniform(.02, .05),
                       "frames": 720, "size": random.uniform(r_lo, r_hi)})
    def mesh(i, p):
        # Irregular wisps: 2-4 lumpy lobes of random size/offset, random stretch and turn, jittered vertices.
        size, lobes = p["size"], []
        for _ in range(random.randint(2, 4)):
            r = size * random.uniform(0.45, 0.9)
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r,
                location=(random.uniform(-size, size) * 0.8, random.uniform(-size, size) * 0.6, 0))
            lobe = bpy.context.active_object
            lobe.scale = (random.uniform(0.8, 1.8), random.uniform(0.6, 1.3), 1)
            lobe.rotation_euler = (0, 0, random.uniform(0, math.pi))
            for v in lobe.data.vertices:
                v.co *= random.uniform(0.75, 1.25)
            lobes.append(lobe)
        for o in lobes: o.select_set(True)
        bpy.context.view_layer.objects.active = lobes[0]; bpy.ops.object.join()
        obj = bpy.context.active_object
        obj.scale = (1, 1, random.uniform(0.18, 0.32)); obj.rotation_euler = (0, 0, random.uniform(0, 2 * math.pi))
        return obj
    build("weather_fog", "drift", 720, ps, mesh, lambda: material("Fog", (1, 1, 1), alpha=0.2),
          orbit("r", turns=1, bob=0.003))


if __name__ == "__main__":
    only = sys.argv[-2] if len(sys.argv) > 2 and not sys.argv[-2].endswith(".py") else None
    for build_one in (rain, snow, clouds, fog, storm_clouds, lightning_bolt, rainbow, aurora, tornado):
        if only in (None, build_one.__name__): build_one()
