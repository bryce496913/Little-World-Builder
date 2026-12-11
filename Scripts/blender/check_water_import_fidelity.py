"""Check that every shipped water tile imports into Blender faithfully (no file is written).

    python Scripts/blender/check_water_import_fidelity.py <repo_root>        # bpy module

For each manifest asset with category "water": imports a copy of the shipped USDZ and compares
it with the USD data read directly by Blender's bundled pxr: per-mesh vertex/face counts,
vertex positions (after undoing the Y-up -> Z-up import rotation), material colour/opacity
(opacity arrives as Principled Transmission, see below),
dimensions, and the root origin. This is the gate before any animation work on a tile.
"""

import json
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix
from pxr import Usd, UsdGeom, UsdShade

root_dir = os.path.abspath((sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])[0])
manifest = json.load(open(os.path.join(root_dir, "Little World Builder", "AssetManifest.json")))
water = [m for m in manifest if m["category"] == "water"]
bad = 0
for m in water:
    path = os.path.join(root_dir, "App Ready USDZ", m["fileName"])
    st = Usd.Stage.Open(path)
    mpu = UsdGeom.GetStageMetersPerUnit(st)
    ref = {}
    for p in st.Traverse():
        if p.IsA(UsdGeom.Mesh):
            mesh = UsdGeom.Mesh(p)
            xf = np.array(mesh.ComputeLocalToWorldTransform(Usd.TimeCode.Default()))
            pts = np.array(mesh.GetPointsAttr().Get()) @ xf[:3, :3] + xf[3, :3]
            mat = UsdShade.MaterialBindingAPI(p).ComputeBoundMaterial()[0]
            sh = [UsdShade.Shader(q) for q in Usd.PrimRange(mat.GetPrim()) if UsdShade.Shader(q)][0]
            col = tuple(sh.GetInput("diffuseColor").Get())
            op = sh.GetInput("opacity").Get() if sh.GetInput("opacity") else 1.0
            ref[p.GetName()] = (pts * mpu, len(mesh.GetFaceVertexCountsAttr().Get()), col, op)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.usd_import(filepath=path)
    to_file = Matrix.Rotation(-1.5707963267948966, 4, "X") if UsdGeom.GetStageUpAxis(st) == "Y" else Matrix()
    issues = []
    # A root Xform with a single mesh child is merged into that mesh by Blender's importer.
    root = bpy.data.objects.get(st.GetDefaultPrim().GetName()) or [o for o in bpy.data.objects if o.type == "MESH" and o.parent is None][0]
    if root.matrix_world.translation.length > 1e-9:
        issues.append("root origin moved")
    for name, (pts, nfaces, col, op) in ref.items():
        ob = bpy.data.objects.get(name)
        if ob is None:
            issues.append(f"{name} missing")
            continue
        got = np.array([tuple(to_file @ ob.matrix_world @ v.co) for v in ob.data.vertices])
        if got.shape != pts.shape or np.abs(got - pts).max() > 1e-5:
            issues.append(f"{name} vertices differ")
        if len(ob.data.polygons) != nfaces:
            issues.append(f"{name} faces {len(ob.data.polygons)} != {nfaces}")
        bsdf = ob.active_material.node_tree.nodes.get("Principled BSDF")
        bc = tuple(bsdf.inputs["Base Color"].default_value)[:3]
        # Blender's USD importer maps UsdPreviewSurface opacity to Transmission = 1 - opacity
        # (Alpha stays 1); its exporter maps it back. Effective opacity = alpha * (1 - transmission).
        alpha = bsdf.inputs["Alpha"].default_value * (1.0 - bsdf.inputs["Transmission Weight"].default_value)
        if np.abs(np.array(bc) - col).max() > 1e-3 or abs(alpha - op) > 1e-3:
            issues.append(f"{name} material {bc}/{alpha:.3f} != {col}/{op:.3f}")
    allp = np.vstack([r[0] for r in ref.values()])
    dims = np.round(allp.max(0) - allp.min(0), 3)
    status = "FAITHFUL" if not issues else "NOT FAITHFUL: " + "; ".join(issues)
    bad += bool(issues)
    print(f"IMPORT {m['id']:28s} meshes={len(ref)} dims(file units)={tuple(dims)} up={UsdGeom.GetStageUpAxis(st)} {status}")
print("RESULT:", "ALL FAITHFUL" if not bad else f"{bad} NOT FAITHFUL")
sys.exit(1 if bad else 0)
