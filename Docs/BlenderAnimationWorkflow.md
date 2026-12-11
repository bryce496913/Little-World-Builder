# Blender animation workflow (asset side)

How Claude Code turns an existing packaged model into an animated **candidate** for Codex to integrate. Proven on one pilot: the centre crab of asset ID `crabs` (see `Animation/crabs/README.md` for the handoff). Read `AGENTS.md` first for ownership and the runtime-import gate; that file wins on any conflict.

Status: **the animated export contract is not yet confirmed by Codex.** Every animated export is a candidate for app verification, not a production replacement.

## 1. Pick the source

1. Find the asset in `Little World Builder/AssetManifest.json`: use its `id` and `fileName`.
2. Look for an editable original (`.blend` or other upstream source) in the repo, then ask Bryce. As of this pilot none is tracked: the `3MF/` files and `3MF/USDZ/` are exports, not Blender sources.
3. If only the packaged USDZ exists, import a **copy** (`bpy.ops.wm.usd_import` on `App Ready USDZ/<file>.usdz`; the shipped file is only read) and confirm it survived: same mesh/vertex/face counts, same material values, same bounds, same root transform and units. If anything is lost, stop and ask for the original source. Never remodel or rebuild an asset to get around a missing source.

## 2. Rig non-destructively

- Keep the imported hierarchy, mesh data, materials, units (the shipped crab is mm in a `0.001` scaled root) and the asset origin exactly as imported. Only remove the import-only `Looks` scope empty.
- Add one armature parented to the asset root, with a static `root` bone at the origin and only the bones the motion needs.
- Add an Armature modifier. Weight **every** vertex of every mesh: moving parts to their bone, everything else 100% to `root`. USD skinning can collapse unweighted points, and it keeps other crabs in a group completely still.
- Where a moving part is welded to the body (the crabs are one shell per crab), blend weights across the joint (smoothstep over ~0.25 mm here) instead of separating geometry.
- Motion must not move the root, lower anything toward the support surface, or push the pose outside the shipped bounds. The app measures the model's bounds when it normalizes size.

## 3. Name and time the clip

- Action/clip name: `<asset id>_<clip>`, e.g. `crabs_idle`. The USD export writes it as the `SkelAnimation` prim name.
- 24 fps; frames `0` to `N`, where the pose at frame `N` equals frame `0`; duration = N / 24 s. Frame 0 is the shipped rest pose.
- Bezier, auto-clamped keys. Identical first/last keys then have zero slope, so the wrap is seamless.

## 4. Export settings (Blender USD exporter, candidate)

`bpy.ops.wm.usd_export` to `Animation/<asset id>/<asset id>_<clip>_pilot_CANDIDATE.usdz` with:
`export_animation=True, export_armatures=True, only_deform_bones=False, export_shapekeys=False, export_materials=True, generate_preview_surface=True, export_uvmaps=True, export_normals=True, selected_objects_only=False, root_prim_path="", evaluation_mode="RENDER", convert_orientation=False`.

The result is a UsdSkel asset: `SkelRoot` → `Skeleton` + `SkelAnimation`, skinned `Mesh` prims, UsdPreviewSurface materials. Default prim name, Z-up and the 0.001 root scale are preserved; the stage switches from `metersPerUnit = 0.001` (shipped) to `1.0` with that scale, so the physical size is identical.

## 5. Checks before handoff

Run all three. Each checks a different thing; none of them proves RealityKit playback.

| Check | How | What it proves |
| --- | --- | --- |
| Source scene | Reopen the `.blend`: one action on the claw bone only, zero end slopes, lowest Z the same on every frame | The Blender source is correct |
| Exported artifact | `python Scripts/blender/check_crab_idle_export.py` (usd-core only, never opens the `.blend`): rest pose vertex-for-vertex vs shipped, topology, materials, bounds, origin, clip name/length, static root joint, no animated transforms, seam, contact Z and bounds on every frame | The export file carries the clip and matches the shipped static asset |
| Round trip | Import the candidate into an empty Blender scene; confirm the action and the same motion | A USD reader other than the writer recovers the clip |
| App / device | Codex and Bryce | **Not done by Claude.** Only this proves playback |

Preview: `Scripts/blender/render_crab_idle_preview.py` renders frames `0..N-1` (Cycles CPU; Workbench/EEVEE need a GPU) into a looping GIF: the whole group on the left, a close-up on the right.

## 6. Storage

- Pilot files live in `Animation/<asset id>/`, outside `App Ready USDZ/` (the whole folder ships in the app bundle) and outside `Thumbnails/`.
- `.blend`, `.usdz` and `.gif` under `Animation/` are Git LFS (see `.gitattributes`), matching `3MF/USDZ/`. Run `git lfs pull` after cloning.
- Do not edit the manifest, Swift, Xcode settings, or the shipped model/thumbnail. Promoting a candidate into `App Ready USDZ/` is Bryce's binary change, after Codex verification.

## 7. Reproduce the pilot

```bash
pip install bpy==5.3.1 usd-core==26.11 numpy   # bpy needs the Python version it was built for
python Scripts/blender/build_crab_idle_pilot.py .
python Scripts/blender/check_crab_idle_export.py .
python Scripts/blender/render_crab_idle_preview.py .   # needs ffmpeg
```

Or use the Blender app: `blender --background --python Scripts/blender/build_crab_idle_pilot.py -- .`. All pilot constants (crab index, pivot, weight ramp, keys) are at the top of `build_crab_idle_pilot.py`; a new asset gets its own copy of that script rather than edits to this one.

### Pilot settings (`crabs`, Dec 2026)

| Setting | Value |
| --- | --- |
| Tools | Blender 5.3.1 (`bpy` module, headless Linux), usd-core 26.11, ffmpeg 6.1.1 |
| Target | Loose part 2 of `Mesh_1_1_1` sorted by mean X = centre/largest crab (144 verts, mesh-local mm bounds x −1.14…1.16, y −0.90…1.76, z −0.23…0.92) |
| Crab frame | Body centre (−0.171, 0.238) mm; facing (−0.169, 0.986, 0), i.e. +Y turned ~9.8° toward −X |
| Bones | `root` at origin (static); `claw` head (−0.276, 0.849, 0.40) mm, 0.8 mm along facing, roll 0, child of `root` |
| Weights | Claw = smoothstep(0.55 → 0.80 mm along facing) for that crab's verts within ±0.62 mm sideways; everything else 100% `root` |
| Keys (claw XYZ Euler, deg) | f0 (0, 0, 0) · f18 (7, 0, 3) · f30 (2, 0, 0) · f42 (5, 0, −2.5) · f60 (0, 0, 0); X lifts the pincer up, Z turns it |
| Result | 43 verts move (indices 622–685), peak 0.117 mm; eyes and other crabs never move; lowest Z −0.2297 mm on every frame |

## Water tiles (water idle pass)

Handoff and per-asset status: `Animation/water/README.md`. Scripts: `Scripts/blender/build_water_idle.py`, `check_water_idle_export.py`, `check_water_import_fidelity.py`, `render_water_idle_preview.py`, `render_calm_shader_reference.py`.

- **Gate first:** run `check_water_import_fidelity.py` on all tiles. Then pilot one tile, and batch only after Codex confirms the pilot plays through the app's RealityKit path.
- **Motion (travelling wave, chosen by Bryce):** one new low-poly crest per tile rises from nothing at one side, peaks mid-tile and fades by the far side. It is carried by a `wave` joint (translation + uniform scale = sin(π·t), ~0 at both ends), so the loop restarts while it is invisible. Everything shipped is weighted 100% to a static `root` joint and never moves. A circling "drift" of existing detail pieces was tried and rejected as unrealistic.
- **Do not animate small scale changes:** UsdSkel stores joint scales as half floats, so subtle scale curves export stepped. The wave's full 0 → 1 growth is fine.
- **Test playback in Quick Look** (Finder: select, press Space). Xcode's USDZ viewer does not play animation.
- **A tile with no detail geometry** (calm) is not animated in Blender. It gets an app-side normal-shimmer shader instead, with a Blender visual reference.
- **Opacity:** Blender's USD importer turns `opacity` into Transmission (1 − opacity) and the exporter turns it back. Compare effective opacity, and treat Blender previews as approximate transparency.
- **Import quirk:** a root Xform with a single mesh child is merged into that mesh on import (calm tile).
- **Preview:** the animated tile, an adjacent duplicate and an island at in-app relative size (largest dimension = 0.18 m × max footprint cells).

Pilot settings (`shallow_lagoon_ripples`, v3): Blender 5.3.1 (`bpy`), usd-core 26.11; 24 fps, 144 frames (6 s). Crest 8 (across travel) × 22 (along crest) × 0.8 high, 9 × 13 vertices, cos² profile across, cos^1.5 taper along, flat bottom 0.01 below the slab top (Y 0.5), faceted, existing ripple material. The path runs along +X from −13 to +13 through the centre; scale = max(0.001, sin(π·f/144)). Export: `convert_orientation=True`, up Y, forward −Z, other options as for the crab.
