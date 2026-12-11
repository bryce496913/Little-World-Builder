"""Independent check of a water idle CANDIDATE export against the shipped static tile.

    python Scripts/blender/check_water_idle_export.py <repo_root> <asset_id>

Uses only Pixar USD (`pip install usd-core`); never opens the .blend. Checks the exported
artifact itself: rest/frame-0 match, materials incl. opacity, static base (footprint, edge,
waterline, thickness), detail height fixed, bounds, seam continuity over repeats, root motion,
clip naming/length. It does NOT prove RealityKit playback (Codex / iPhone).
"""

import os
import sys

import numpy as np
from pxr import Gf, Usd, UsdGeom, UsdShade, UsdSkel, Vt

TOL = 1e-4  # metres in file units (tiles are 32 units across; 0.1 mm-equivalent)
root_dir, asset_id = os.path.abspath(sys.argv[1]), sys.argv[2]
SHIPPED = os.path.join(root_dir, "App Ready USDZ", f"{asset_id}.usdz")
CAND = os.path.join(root_dir, "Animation", "water", asset_id, f"{asset_id}_idle_CANDIDATE.usdz")
fails = []


def check(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        fails.append(msg)


def mat_values(mesh):
    mat = UsdShade.MaterialBindingAPI(mesh.GetPrim()).ComputeBoundMaterial()[0]
    for p in Usd.PrimRange(mat.GetPrim()):
        sh = UsdShade.Shader(p)
        if sh and sh.GetIdAttr().Get() == "UsdPreviewSurface":
            v = lambda n: sh.GetInput(n).Get() if sh.GetInput(n) else None  # noqa: E731
            return (tuple(round(c, 3) for c in v("diffuseColor")), round(v("opacity") or 1.0, 3),
                    round(v("roughness") or 0, 3), round(v("metallic") or 0, 3))


def world(stage, prim, pts, t=Usd.TimeCode.Default()):
    m = np.array(UsdGeom.Xformable(prim).ComputeLocalToWorldTransform(t))
    return (np.asarray(pts, float) @ m[:3, :3] + m[3, :3]) * UsdGeom.GetStageMetersPerUnit(stage)


ship, cand = Usd.Stage.Open(SHIPPED), Usd.Stage.Open(CAND)
sm = {p.GetName(): UsdGeom.Mesh(p) for p in ship.Traverse() if p.IsA(UsdGeom.Mesh)}
cm = {p.GetName(): UsdGeom.Mesh(p) for p in cand.Traverse() if p.IsA(UsdGeom.Mesh)}
check(UsdGeom.GetStageUpAxis(cand) == UsdGeom.GetStageUpAxis(ship), f"up axis {UsdGeom.GetStageUpAxis(cand)} matches shipped")
check(UsdGeom.GetStageMetersPerUnit(cand) == UsdGeom.GetStageMetersPerUnit(ship), "metersPerUnit matches shipped")
check(cand.GetDefaultPrim().GetName() == ship.GetDefaultPrim().GetName(), f"default prim {cand.GetDefaultPrim().GetName()}")
check(set(sm) == set(cm), f"same meshes {sorted(sm)}")
for n in sm:
    check(list(sm[n].GetFaceVertexIndicesAttr().Get()) == list(cm[n].GetFaceVertexIndicesAttr().Get()), f"{n}: topology identical")
    check(mat_values(sm[n]) == mat_values(cm[n]), f"{n}: material (color, opacity, rough, metal) {mat_values(cm[n])}")

cache = UsdSkel.Cache()
sr = [UsdSkel.Root(p) for p in cand.Traverse() if p.IsA(UsdSkel.Root)]
check(len(sr) == 1, "one SkelRoot")
cache.Populate(sr[0], Usd.TraverseInstanceProxies())
binding = cache.ComputeSkelBindings(sr[0], Usd.TraverseInstanceProxies())[0]
sq = cache.GetSkelQuery(binding.GetSkeleton())
anim = sq.GetAnimQuery()
t0, tN, fps = cand.GetStartTimeCode(), cand.GetEndTimeCode(), cand.GetTimeCodesPerSecond()
dur = (tN - t0) / fps
check(anim.GetPrim().GetName() == f"{asset_id}_idle", f"clip {anim.GetPrim().GetName()}")
check(4.0 <= dur <= 8.0, f"duration {dur:.2f} s ({int(tN - t0)} frames @ {fps:g} fps) within 4-8 s")
joints = [str(j) for j in sq.GetJointOrder()]
print("joints:", joints)
L = lambda t: sq.ComputeJointLocalTransforms(t)  # noqa: E731
check(all(Gf.IsClose(a, b, 1e-6) for a, b in zip(L(t0), L(tN))), "seam: joint transforms frame N == frame 0")
ri = joints.index("root")
check(all(Gf.IsClose(L(t)[ri], L(t0)[ri], 1e-9) for t in range(int(t0), int(tN) + 1)), "root joint static (no root motion)")
animated = [str(p.GetPath()) for p in cand.Traverse() if p.IsA(UsdGeom.Xformable) and UsdGeom.Xformable(p).TransformMightBeTimeVarying()]
check(not animated, "no time-varying prim transforms")


def skinned(t):
    xf = sq.ComputeSkinningTransforms(t)
    out = {}
    for q in binding.GetSkinningTargets():
        m = UsdGeom.Mesh(q.GetPrim())
        p = Vt.Vec3fArray(m.GetPointsAttr().Get())
        q.ComputeSkinnedPoints(xf, p, t)
        out[q.GetPrim().GetName()] = world(cand, binding.GetSkeleton().GetPrim(), p, t)
    return out


ref = {n: world(ship, m.GetPrim(), m.GetPointsAttr().Get()) for n, m in sm.items()}
allref = np.vstack(list(ref.values()))
lo, hi = allref.min(0), allref.max(0)
up = {"Y": 1, "Z": 2}[UsdGeom.GetStageUpAxis(ship)]
horiz = [i for i in range(3) if i != up]
print(f"shipped bounds min {np.round(lo, 4)} max {np.round(hi, 4)}; up index {up}")
f0 = skinned(t0)
for n in sm:
    d = np.abs(f0[n] - ref[n]).max()
    check(d < TOL, f"{n}: frame 0 == shipped vertex-for-vertex (max {d:.2e})")

# which meshes/vertices are allowed to move: anything not weighted 100% to root
frames = list(range(int(t0), int(tN) + 1))
traj = {n: np.stack([skinned(t)[n] for t in frames]) for n in sm}  # [frame, vert, xyz]
moving, static_max, height_max, overshoot, radius_max = 0, 0.0, 0.0, 0.0, 0.0
base_r = np.max(np.linalg.norm(ref[max(ref, key=lambda k: np.ptp(ref[k][:, horiz]))][:, horiz], axis=1))
for n in sm:
    disp = np.linalg.norm(traj[n] - ref[n][None], axis=2).max(0)
    mv = disp > TOL
    moving += mv.sum()
    if (~mv).any():
        static_max = max(static_max, disp[~mv].max())
    height_max = max(height_max, np.abs(traj[n][:, :, up] - ref[n][None, :, up]).max())
    overshoot = max(overshoot, (traj[n].max((0, 1)) - hi).max(), (lo - traj[n].min((0, 1))).max())
    if mv.any():
        radius_max = max(radius_max, np.linalg.norm(traj[n][:, mv][:, :, horiz], axis=2).max())
base_name = max(sm, key=lambda k: np.ptp(ref[k][:, horiz]))
base_disp = np.linalg.norm(traj[base_name] - ref[base_name][None], axis=2).max()
print(f"moving vertices {moving}; detail max horizontal radius {radius_max:.3f} (base radius {base_r:.3f})")
check(moving > 0, "the water detail animates")
check(base_disp < TOL, f"base slab {base_name} never moves (footprint, edge, waterline, thickness) max {base_disp:.2e}")
check(height_max < TOL, f"no vertex ever changes height (no lift/sink/rock/pulse) max {height_max:.2e}")
check(overshoot < TOL, f"never exceeds shipped bounds (max {overshoot:.2e})")
check(radius_max <= base_r - 0.5, "moving detail stays >= 0.5 units inside the tile edge")

# Seam over repeats: velocity/acceleration across the wrap vs. inside the loop
P = np.concatenate([traj[n] for n in sm], axis=1)  # [frames, verts, 3]; P[-1] == P[0]
loop = np.concatenate([P[:-1]] * 3)  # three repeats
v = np.diff(loop, axis=0)
a = np.linalg.norm(np.diff(v, axis=0), axis=2).max(1)
N = len(P) - 1
seam_a = max(a[N - 1], a[2 * N - 1])
inner_a = np.delete(a, [N - 1, 2 * N - 1]).max()
vel = np.linalg.norm(v, axis=2).max(1)
check(seam_a <= inner_a * 1.05 + 1e-9, f"no jump at seam over 3 repeats (seam accel {seam_a:.2e} <= interior max {inner_a:.2e})")
held = int((vel[:N] < 1e-9).sum())
check(vel[N - 1] > 0 and vel[N] > 0, "no pause at seam (moving through the wrap)")
check(held == 0, f"no held/duplicate frames anywhere in the loop ({held} held; catches quantized channels)")
times = anim.GetJointTransformTimeSamples()
check(len(times) == N + 1, f"{len(times)} exported samples for {N + 1} frames")
print("\nRESULT:", "ALL CHECKS PASSED" if not fails else f"{len(fails)} FAILED")
sys.exit(1 if fails else 0)
