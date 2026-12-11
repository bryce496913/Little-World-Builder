# Crab idle pilot: handoff to Codex

**CANDIDATE, not a production replacement.** No animated export contract has been confirmed yet. Do not copy these files into `App Ready USDZ/` until Codex has verified playback and Bryce has approved the asset on iPhone. Recipe and exact settings: `Docs/BlenderAnimationWorkflow.md`.

| Item | Value |
| --- | --- |
| Asset ID | `crabs` (manifest entry unchanged: `crabs.usdz`, `crabs.png`, `defaultScale` 0.35) |
| Original source | No editable `.blend` exists in the repo, and none was supplied. Source used: shipped `App Ready USDZ/crabs.usdz` (sha256 `b16a03b8…bef23b33`, unchanged), imported as a copy. The import was verified faithful: vertex counts 720/180, materials, bounds and root transform all identical |
| Edited source | `Animation/crabs/crabs_idle_pilot.blend` (built by `Scripts/blender/build_crab_idle_pilot.py`) |
| Candidate export | `Animation/crabs/crabs_idle_pilot_CANDIDATE.usdz` (UsdSkel, Blender 5.3.1 USD exporter) |
| Preview | `Animation/crabs/crabs_idle_pilot_preview.gif`: 60 frames at 24 fps, whole group on the left, close-up on the right (Cycles CPU render) |
| Animated crab | Centre (largest) crab of the five. The other four and every eye stay still (weighted to the static `root`) |
| Clip | `crabs_idle` (`SkelAnimation` at `/Asset_crabs/crabs_rig/crabs_rig/crabs_idle`): frames 0–60 at 24 fps = **2.5 s**, frame 60 == frame 0 for a seamless loop. Subtle pincer lift (≤7°) and turn (≤3°); peak vertex motion 0.117 mm |
| Skeleton | Joints `root`, `root/claw`; one SkelRoot, both meshes bound |
| Units / axes | Z-up. Shipped: `metersPerUnit 0.001`, mm points. Candidate: `metersPerUnit 1.0`, root Xform scale 0.001, mm points. The physical size is identical (checked to 1 µm) |
| Origin | Asset origin (0,0,0), the same as shipped; the `Asset_crabs` default prim name is kept |
| Contact point | Lowest point Z = −0.2297 mm (0.23 mm below the origin, as shipped), fixed on every frame. Group bounds (mm) min (−3.301, −2.406, −0.230), max (3.570, 2.154, 0.916), never exceeded |
| Root motion | **None.** The root joint is static on all frames; no prim transform is time-varying |
| Hierarchy change | Shipped: `/Asset_crabs/Mesh_*`. Candidate: `/Asset_crabs/crabs_rig` (SkelRoot) `/Mesh_*/Mesh_*`; materials move from `/Looks` to `/_materials` (outside the default prim) |

## Checks done (Claude, in Blender and USD only)

- Exported file, checked independently of the `.blend` (`python Scripts/blender/check_crab_idle_export.py`): all checks pass. Rest pose matches the shipped vertices within 2e-7 mm; topology, materials, bounds, origin and facing are unchanged; the clip name, 61 samples and 2.5 s length are right; the seam is exact; root and transforms are static; the eyes and other crabs never move; contact Z and bounds hold on every frame.
- The candidate re-imported into an empty Blender scene recovers the `crabs_idle` action with the same motion.
- The `.blend` reopened: one action, claw bone only, zero slope at the loop ends.

**None of these prove RealityKit playback.**

## Known limitations / open questions

1. RealityKit loading of a UsdSkel asset through the app's `ModelEntity.loadModelAsync` + clone/restore path is unverified. A `ModelEntity` load may flatten the hierarchy or drop the skeleton; `Entity.load` may be required. `availableAnimations` must list one clip.
2. Materials now sit outside the default prim (`/_materials`). Check that they resolve on device; if not, re-export with a material path under the root.
3. The stage `metersPerUnit` changed (0.001 → 1 with a 0.001 root scale). Same physical size, but confirm the app's normalization gives the same displayed size as the shipped model.
4. The motion is deliberately tiny (0.12 mm on a 7 mm model before app scaling). If it is invisible at app scale, Bryce decides on a stronger pass.
5. Only one crab of the group animates, as scoped for this pilot.

## Codex follow-up (not done here)

- [ ] Load the candidate in a test build without replacing `App Ready USDZ/crabs.usdz`; confirm the clip is discovered and loops on newly placed **and** cloned/restored instances.
- [ ] Verify playback on iPhone (Bryce).
- [ ] Place the crab at different island elevations; confirm visible contact matches the static crab.
- [ ] Save, clear and reload, then place the saved island at a new AR location. The placement transform must be unchanged and the animation must still play.
- [ ] Send Claude the confirmed export contract (format, exporter, hierarchy, clip naming) or the needed changes before any further asset is animated.
