"""Independent check of the crab idle CANDIDATE export against the shipped static asset.

Uses only Pixar USD (`pip install usd-core`); it never opens the .blend, so it validates the
exported artifact itself. It does NOT prove RealityKit playback; that is Codex's iPhone check.

    python Scripts/blender/check_crab_idle_export.py [repo_root]

Exits non-zero if any check fails.
"""

import os
import sys

import numpy as np
from pxr import Gf, Usd, UsdGeom, UsdShade, UsdSkel, Vt

TOL = 1e-6  # metres (1 micron; the asset is ~7 mm across)
root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.getcwd())
SHIPPED = os.path.join(root, "App Ready USDZ", "crabs.usdz")
CANDIDATE = os.path.join(root, "Animation", "crabs", "crabs_idle_pilot_CANDIDATE.usdz")
failures = []


def check(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        failures.append(msg)


def world_points_m(stage, mesh, time=Usd.TimeCode.Default()):
    """Mesh points in metres in stage world space (applies stage metersPerUnit)."""
    pts = np.array(mesh.GetPointsAttr().Get(time), dtype=float)
    xf = np.array(mesh.ComputeLocalToWorldTransform(time), dtype=float)
    pts = pts @ xf[:3, :3] + xf[3, :3]
    return pts * UsdGeom.GetStageMetersPerUnit(stage)


def materials(stage, mesh):
    mat = UsdShade.MaterialBindingAPI(mesh.GetPrim()).ComputeBoundMaterial()[0]
    for p in Usd.PrimRange(mat.GetPrim()):
        sh = UsdShade.Shader(p)
        if sh and sh.GetIdAttr().Get() == "UsdPreviewSurface":
            g = lambda n: sh.GetInput(n).Get()  # noqa: E731
            return tuple(round(x, 4) for x in g("diffuseColor")), round(g("roughness"), 3), round(g("metallic"), 3)
    return None


ship = Usd.Stage.Open(SHIPPED)
cand = Usd.Stage.Open(CANDIDATE)
ship_meshes = {p.GetName(): UsdGeom.Mesh(p) for p in ship.Traverse() if p.IsA(UsdGeom.Mesh)}
cand_meshes = {p.GetName(): UsdGeom.Mesh(p) for p in cand.Traverse() if p.IsA(UsdGeom.Mesh)}

# ---- stage metadata ---------------------------------------------------------------------
print(f"shipped:   upAxis={UsdGeom.GetStageUpAxis(ship)} metersPerUnit={UsdGeom.GetStageMetersPerUnit(ship)}")
print(f"candidate: upAxis={UsdGeom.GetStageUpAxis(cand)} metersPerUnit={UsdGeom.GetStageMetersPerUnit(cand)} "
      f"frames {cand.GetStartTimeCode()}-{cand.GetEndTimeCode()} @ {cand.GetTimeCodesPerSecond()} tc/s")
check(UsdGeom.GetStageUpAxis(cand) == UsdGeom.GetStageUpAxis(ship), "up axis matches shipped (Z)")
check(cand.GetDefaultPrim().GetName() == ship.GetDefaultPrim().GetName(), "default prim name matches (Asset_crabs)")
check(set(cand_meshes) == set(ship_meshes), f"same mesh set {sorted(ship_meshes)}")

# ---- skeleton / clip --------------------------------------------------------------------
skel_cache = UsdSkel.Cache()
skel_roots = [p for p in cand.Traverse() if p.IsA(UsdSkel.Root)]
check(len(skel_roots) == 1, "exactly one SkelRoot")
skel_root = UsdSkel.Root(skel_roots[0])
skel_cache.Populate(skel_root, Usd.TraverseInstanceProxies())
bindings = skel_cache.ComputeSkelBindings(skel_root, Usd.TraverseInstanceProxies())
check(len(bindings) == 1, "one skeleton binding")
binding = bindings[0]
skel_query = skel_cache.GetSkelQuery(binding.GetSkeleton())
anim = skel_query.GetAnimQuery()
check(bool(anim), "SkelAnimation bound to skeleton")
anim_prim = anim.GetPrim()
print(f"clip prim: {anim_prim.GetPath()}  joints: {list(skel_query.GetJointOrder())}")
check(anim_prim.GetName() == "crabs_idle", "clip named crabs_idle")
times = anim.GetJointTransformTimeSamples()
check(len(times) > 1, f"clip has {len(times)} time samples ({times[0] if times else '-'}..{times[-1] if times else '-'})")
fps = cand.GetTimeCodesPerSecond()
dur = (cand.GetEndTimeCode() - cand.GetStartTimeCode()) / fps
check(2.0 <= dur <= 3.0, f"duration {dur:.3f} s within 2-3 s")

joints = [str(j) for j in skel_query.GetJointOrder()]
root_idx = [i for i, j in enumerate(joints) if j.split("/")[-1] == "root"]
check(len(root_idx) == 1, "root joint present")
xf0 = skel_query.ComputeJointLocalTransforms(cand.GetStartTimeCode())
xfN = skel_query.ComputeJointLocalTransforms(cand.GetEndTimeCode())
check(all(Gf.IsClose(a, b, 1e-6) for a, b in zip(xf0, xfN)), "loop seam: all joint transforms at last frame == first frame")

# Root never moves; the asset Xform and SkelRoot carry no animation.
root_static = all(
    Gf.IsClose(skel_query.ComputeJointLocalTransforms(t)[root_idx[0]], xf0[root_idx[0]], 1e-9)
    for t in np.arange(cand.GetStartTimeCode(), cand.GetEndTimeCode() + 1)
)
check(root_static, "root joint static for every frame (no root motion)")
xform_animated = [p.GetPath() for p in cand.Traverse()
                  if p.IsA(UsdGeom.Xformable) and UsdGeom.Xformable(p).TransformMightBeTimeVarying()]
check(not xform_animated, f"no time-varying prim transforms {xform_animated or ''}")

# ---- rest pose vs shipped ----------------------------------------------------------------
ship_pts = {n: world_points_m(ship, m) for n, m in ship_meshes.items()}
ship_all = np.vstack(list(ship_pts.values()))
smin, smax = ship_all.min(0), ship_all.max(0)
print(f"shipped bounds (mm): min {np.round(smin * 1000, 4)} max {np.round(smax * 1000, 4)}")


def skinned(time):
    out = {}
    xforms = skel_query.ComputeSkinningTransforms(time)
    for sq in binding.GetSkinningTargets():
        mesh = UsdGeom.Mesh(sq.GetPrim())
        pts = Vt.Vec3fArray(mesh.GetPointsAttr().Get())
        sq.ComputeSkinnedPoints(xforms, pts, time)
        # skinned points are in skeleton space; map to world through the skeleton's transform
        sk = np.array(UsdGeom.Xformable(binding.GetSkeleton().GetPrim()).ComputeLocalToWorldTransform(time))
        p = np.array(pts, dtype=float) @ sk[:3, :3] + sk[3, :3]
        out[sq.GetPrim().GetName()] = p * UsdGeom.GetStageMetersPerUnit(cand)
    return out


rest = skinned(cand.GetStartTimeCode())
for n in ship_meshes:
    d = np.abs(rest[n] - ship_pts[n]).max()
    check(d < TOL, f"{n}: rest pose matches shipped vertex-for-vertex (max diff {d * 1e3:.2e} mm)")
    sv = len(ship_meshes[n].GetFaceVertexIndicesAttr().Get())
    cv = len(cand_meshes[n].GetFaceVertexIndicesAttr().Get())
    check(sv == cv, f"{n}: topology unchanged ({cv} face-vertex indices)")
    check(materials(ship, ship_meshes[n]) == materials(cand, cand_meshes[n]),
          f"{n}: material {materials(cand, cand_meshes[n])} matches shipped")

rest_all = np.vstack(list(rest.values()))
check(np.allclose(rest_all.min(0), smin, atol=TOL) and np.allclose(rest_all.max(0), smax, atol=TOL),
      "rest bounds == shipped bounds (dimensions, facing, origin unchanged)")
def origin_m(stage):
    xf = UsdGeom.Xformable(stage.GetDefaultPrim()).ComputeLocalToWorldTransform(Usd.TimeCode.Default())
    return np.array(xf.ExtractTranslation()) * UsdGeom.GetStageMetersPerUnit(stage)


check(np.allclose(origin_m(ship), origin_m(cand), atol=TOL),
      f"placement origin: asset root at {origin_m(cand)} m in both files")

# ---- every frame: what moves, contact, bounds ---------------------------------------------
moved_any = np.zeros(len(ship_pts["Mesh_1_1_1"]), dtype=bool)
eye_max = body_max = 0.0
lowest = np.inf
over = 0.0
for t in np.arange(cand.GetStartTimeCode(), cand.GetEndTimeCode() + 1):
    s = skinned(t)
    db = np.linalg.norm(s["Mesh_1_1_1"] - ship_pts["Mesh_1_1_1"], axis=1)
    moved_any |= db > TOL
    body_max = max(body_max, db.max())
    eye_max = max(eye_max, np.linalg.norm(s["Mesh_2_1_2"] - ship_pts["Mesh_2_1_2"], axis=1).max())
    allp = np.vstack(list(s.values()))
    lowest = min(lowest, allp[:, 2].min())
    over = max(over, (allp.max(0) - smax).max(), (smin - allp.min(0)).max())

moved = np.where(moved_any)[0]
print(f"vertices that ever move: {len(moved)} (index {moved.min() if len(moved) else '-'}..{moved.max() if len(moved) else '-'}), "
      f"max displacement {body_max * 1e3:.4f} mm")
check(len(moved) > 0, "the claw actually animates")
check(eye_max < TOL, f"eyes never move (max {eye_max * 1e3:.2e} mm)")
check(abs(lowest - smin[2]) < TOL, f"ground contact fixed: lowest Z every frame = shipped {smin[2] * 1e3:.4f} mm")
check(over < TOL, f"animated pose never exceeds shipped bounds (max overshoot {over * 1e3:.2e} mm)")

print("\nRESULT:", "ALL CHECKS PASSED" if not failures else f"{len(failures)} FAILED")
sys.exit(1 if failures else 0)
