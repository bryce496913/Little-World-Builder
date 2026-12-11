"""Independent check of a water idle CANDIDATE (travelling-wave technique) vs the shipped tile.

    python Scripts/blender/check_water_idle_export.py <repo_root> <asset_id>

Uses only Pixar USD (`pip install usd-core`); never opens the .blend. Checks the exported file:
- every shipped mesh is present, identical (topology, materials incl. opacity) and never moves;
- the one added mesh (`<asset_id>_wave`) uses an existing tile material, is ~invisible at the
  first/last frame, emerges from and sinks into the surface, peaks mid-path, stays inside the
  rim, and moves every frame; the loop is seamless over repeats;
- clip name/length, static root joint, no animated prim transforms, units and axes.
It does NOT prove RealityKit playback. Apple Quick Look (select the file, press Space) plays it;
Xcode's USDZ viewer does not play animation.
"""

import os
import sys

import numpy as np
from pxr import Gf, Usd, UsdGeom, UsdShade, UsdSkel, Vt

TOL = 1e-4
root_dir, asset_id = os.path.abspath(sys.argv[1]), sys.argv[2]
SHIPPED = os.path.join(root_dir, "App Ready USDZ", f"{asset_id}.usdz")
CAND = os.path.join(root_dir, "Animation", "water", asset_id, f"{asset_id}_idle_CANDIDATE.usdz")
WAVE = f"{asset_id}_wave"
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
up = {"Y": 1, "Z": 2}[UsdGeom.GetStageUpAxis(ship)]
horiz = [i for i in range(3) if i != up]

check(UsdGeom.GetStageUpAxis(cand) == UsdGeom.GetStageUpAxis(ship), f"up axis {UsdGeom.GetStageUpAxis(cand)} matches shipped")
check(UsdGeom.GetStageMetersPerUnit(cand) == UsdGeom.GetStageMetersPerUnit(ship), "metersPerUnit matches shipped")
check(cand.GetDefaultPrim().GetName() == ship.GetDefaultPrim().GetName(), f"default prim {cand.GetDefaultPrim().GetName()}")
check(set(cm) == set(sm) | {WAVE}, f"shipped meshes {sorted(sm)} + one added {WAVE}")
for n in sm:
    check(list(sm[n].GetFaceVertexIndicesAttr().Get()) == list(cm[n].GetFaceVertexIndicesAttr().Get()), f"{n}: topology identical")
    check(mat_values(sm[n]) == mat_values(cm[n]), f"{n}: material {mat_values(cm[n])} identical")
check(mat_values(cm[WAVE]) in [mat_values(m) for m in sm.values()], f"{WAVE}: reuses an existing tile material {mat_values(cm[WAVE])}")

cache = UsdSkel.Cache()
sr = [UsdSkel.Root(p) for p in cand.Traverse() if p.IsA(UsdSkel.Root)]
check(len(sr) == 1, "one SkelRoot")
cache.Populate(sr[0], Usd.TraverseInstanceProxies())
binding = cache.ComputeSkelBindings(sr[0], Usd.TraverseInstanceProxies())[0]
sq = cache.GetSkelQuery(binding.GetSkeleton())
anim = sq.GetAnimQuery()
t0, tN, fps = cand.GetStartTimeCode(), cand.GetEndTimeCode(), cand.GetTimeCodesPerSecond()
N = int(tN - t0)
check(anim.GetPrim().GetName() == f"{asset_id}_idle", f"clip {anim.GetPrim().GetName()}")
check(4.0 <= N / fps <= 8.0, f"duration {N / fps:.2f} s ({N} frames @ {fps:g} fps)")
check(len(anim.GetJointTransformTimeSamples()) == N + 1, f"{len(anim.GetJointTransformTimeSamples())} exported samples for {N + 1} frames")
joints = [str(j) for j in sq.GetJointOrder()]
L = lambda t: sq.ComputeJointLocalTransforms(t)  # noqa: E731
ri = joints.index("root")
check(all(Gf.IsClose(L(t)[ri], L(t0)[ri], 1e-9) for t in range(int(t0), int(tN) + 1)), "root joint static (no root motion)")
# The wave restarts at the far side by design, so joint transforms differ at frame N vs 0;
# the seam is checked below by requiring the wave to be tiny at that moment.
animated = [str(p.GetPath()) for p in cand.Traverse() if p.IsA(UsdGeom.Xformable) and UsdGeom.Xformable(p).TransformMightBeTimeVarying()]
check(not animated, "no time-varying prim transforms")


def skinned(t):
    xf = sq.ComputeSkinningTransforms(t)
    out = {}
    for q in binding.GetSkinningTargets():
        p = Vt.Vec3fArray(UsdGeom.Mesh(q.GetPrim()).GetPointsAttr().Get())
        q.ComputeSkinnedPoints(xf, p, t)
        out[q.GetPrim().GetName()] = world(cand, binding.GetSkeleton().GetPrim(), p, t)
    return out


check(set(skinned(t0)) == set(cm), "every mesh is skinned to the skeleton")
ref = {n: world(ship, m.GetPrim(), m.GetPointsAttr().Get()) for n, m in sm.items()}
allref = np.vstack(list(ref.values()))
base = max(ref, key=lambda k: np.ptp(ref[k][:, horiz]))
rim_r = np.linalg.norm(ref[base][:, horiz], axis=1).max()
surface = ref[base][:, up].max()
frames = list(range(int(t0), int(tN) + 1))
traj = [skinned(t) for t in frames]

static_max = max(np.abs(f[n] - ref[n]).max() for f in traj for n in sm)
check(static_max < TOL, f"every shipped mesh is identical to shipped and never moves (max {static_max:.2e})")

W = np.stack([f[WAVE] for f in traj])  # [frame, vert, xyz]
size = np.ptp(W, axis=1).max(1)
height = W[:, :, up].max(1) - surface
lowest = W[:, :, up].min()
reach = np.linalg.norm(W[:, :, horiz], axis=2).max(1)
peak_f = int(np.argmax(height))
print(f"wave: surface Y {surface:.3f}; peak height {height.max():.3f} at frame {peak_f}; "
      f"size at ends {size[0]:.4f}/{size[-1]:.4f}; max reach {reach.max():.3f} (rim {rim_r:.3f})")
check(size[0] < 0.05 and size[-1] < 0.05, "wave is ~gone at the first and last frame (emerges/sinks at the side)")
check(abs(peak_f - N / 2) <= 3, "wave is tallest at the middle of its path (+/-3 frames; half-float scale plateaus near 1)")
h = height[: N // 2 + 1]
check(bool(np.all(np.diff(h) > -1e-6)) and bool(np.all(np.diff(height[N // 2:]) < 1e-6)), "wave grows toward the centre, then shrinks")
check(lowest >= surface - 0.02 - TOL, f"wave never sinks below the surface (lowest {lowest - surface:+.3f} vs surface)")
check(reach.max() <= rim_r - 0.5, "wave stays >= 0.5 units inside the rim on every frame")

P = W
loop = np.concatenate([P[:-1]] * 3)
v = np.diff(loop, axis=0)
a = np.linalg.norm(np.diff(v, axis=0), axis=2).max(1)
vel = np.linalg.norm(v, axis=2).max(1)
held = int((vel[:N] < 1e-9).sum())
check(held == 0, f"wave moves on every frame, including through the wrap ({held} held)")
# At the seam the wave is ~invisible, so a position reset there is not visible; check size is continuous.
end_size = max(np.ptp(loop[N - 1], axis=0).max(), np.ptp(loop[N + 1], axis=0).max())
check(end_size < 0.5, f"loop restarts while the wave is tiny ({end_size:.2f} units, ~{100 * end_size / (2 * rim_r):.1f}% of the tile)")
print("\nRESULT:", "ALL CHECKS PASSED" if not fails else f"{len(fails)} FAILED")
sys.exit(1 if fails else 0)
