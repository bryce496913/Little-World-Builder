# Water idle pass: handoff to Codex

Blender asset-side pass for every current water model. Recipe and settings: `Docs/BlenderAnimationWorkflow.md` (Water section). **Every export here is a CANDIDATE**. Nothing here goes into `App Ready USDZ/`, `Thumbnails/` or `AssetManifest.json` until Codex verifies it and Bryce approves it on iPhone.

**Gate:** no animated export contract exists yet. There was no Codex reply or "Pass 053" handoff on `main`, and the crab pilot (`Animation/crabs/`) has not been verified in the app. So, as instructed, this pass proves **one** water loop and does not batch the rest. Five tiles are ready to build with one command once Codex confirms the pilot plays through the app's RealityKit path.

## Inventory (from `AssetManifest.json`, category `water`)

All seven are OpenSCAD exports: Y-up, `metersPerUnit` 1, a 32 × 32 disc footprint, root origin (0,0,0), translucent UsdPreviewSurface materials, no UVs. **No editable `.blend` or parametric source exists.** `3MF/Water/*.3mf` (and the extension-less older variants) are mesh exports, and `3MF/USDZ/Water/*.usdz` are byte-identical to the shipped files. Every tile passes `Scripts/blender/check_water_import_fidelity.py`, which confirms that geometry, face counts, materials incl. opacity, dimensions, axes and origin survive the Blender import. No island has water built in (all island materials are opaque earth/sand/foliage), so no island is in scope. `coral` uses water snapping but is a plant, so it is out of scope.

## Status (one row per current water asset)

| Asset ID | Original source | Animation source | Export / preview | Clip | Waterline & edge notes | Validation | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `shallow_lagoon_ripples` (**pilot**) | `App Ready USDZ/shallow_lagoon_ripples.usdz` (import verified faithful) | `Animation/water/shallow_lagoon_ripples/shallow_lagoon_ripples_idle.blend` | `…/shallow_lagoon_ripples_idle_CANDIDATE.usdz` (19.2 KB vs 14.1 KB shipped) · `…/shallow_lagoon_ripples_idle_preview.gif` | `shallow_lagoon_ripples_idle`, 144 frames @ 24 fps = **6.0 s** | Base slab (footprint, rim, waterline Y 0.5, thickness) never moves. The two ripple pieces drift horizontally on 0.3-unit circles (~1% of the tile), in opposite directions, and stay ≥ 2.2 units inside the rim. No vertex changes height. Bounds are never exceeded, so the app's size normalization is unchanged | Export check all pass (frame 0 == shipped, materials/opacity, static base & root, 145 distinct samples, seamless over 3 repeats, no held frames). Blender re-import recovers the clip. `.blend` reopened OK. Preview with an adjacent duplicate and the lagoon island | **Awaiting playback verification**: RealityKit loading of this UsdSkel candidate is unproven |
| `calm_low_level_water` | `App Ready USDZ/calm_low_level_water.usdz` (import verified faithful) | none (reference script only) | `…/calm_low_level_water/calm_low_level_water_shader_REFERENCE.gif` (Blender-only visual reference, **not an export**) | none | A plain 24-sided slab (48 vertices, all on the rim, no detail geometry). Any vertex animation would move the rim, waterline or thickness; anything else needs remeshing | n/a | **Blocked**: needs an **app-side shader** (Codex pass; settings below). Model left unchanged |
| `high_tide_ocean_swell` | shipped USDZ (import faithful) | not built | none | planned `high_tide_ocean_swell_idle`, 6 s, drift 0.35 | 2 swell bars plus 2 foam strips. **Foam must share its bar's joint** (same centres). Nearest piece is 1.85 inside the rim | import fidelity pass | **Blocked**: waiting for Codex to confirm the pilot (batch gate) |
| `choppy_storm_seas` | shipped USDZ (import faithful) | not built | none | planned `choppy_storm_seas_idle`, 5 s, drift 0.5 (slightly livelier) | 3 wave cones plus 3 caps, paired by centre. ≥ 4.8 inside the rim | import fidelity pass | **Blocked**: batch gate |
| `boiling_magical_springs` | shipped USDZ (import faithful) | not built | none | planned `boiling_magical_springs_idle`, 4 s, drift 0.4 | 4 bubbles drift. The raised pool disc (Color_3, Y 2.5–3.5) counts as **surface** and stays static. ≥ 5.5 inside the rim | import fidelity pass | **Blocked**: batch gate |
| `swampy_green_bubbling_water` | shipped USDZ (import faithful) | not built | none | planned `swampy_green_bubbling_water_idle`, 6 s, drift 0.3 | 7 bubble pieces. Two hang **below** the base (Y −0.85…0) under their top halves; pair them or keep them static, because the shipped model already extends 0.85 under the water plane. ≥ 6 inside the rim | import fidelity pass | **Blocked**: batch gate (and confirm the under-plane parts with Bryce) |
| `turquoise_river` | shipped USDZ (import faithful) | not built | none | planned `turquoise_river_idle`, 6 s, drift 0.3 | 2 current streaks plus 3 white flecks. Nearest is 1.71 inside the rim | import fidelity pass | **Blocked**: batch gate |

Unblock the five: once Codex confirms, add each to `WATER` in `Scripts/blender/build_water_idle.py` (planned values are in the comments there), then run the build, `check_water_idle_export.py` and `render_water_idle_preview.py` per asset.

## Pilot export details

- Units/axes: Y-up, `metersPerUnit` 1.0, the same as shipped. The root prim keeps the shipped name and origin; its rotation is identity apart from a 4e-6° floating-point residue.
- Hierarchy: `/shallow_lagoon_ripples/shallow_lagoon_ripples_rig` (SkelRoot) → Skeleton (`root`, `root/detail_0`, `root/detail_1`) + SkelAnimation + both skinned meshes. Materials are in `/_materials`, outside the default prim (same as the crab).
- Root motion: **none.** The `root` joint is static and no prim transform is time-varying. Only joint **translations** animate (full float).
- Loop: frame 144 == frame 0 == the shipped pose; the motion is a circle, so it is smooth through the wrap.

## Limitations found in this pass

1. **UsdSkel joint scales are half floats.** A first pilot that "breathed" ripple size by ±2.5% exported as ~0.001 steps, with only 16 distinct samples and a pause at the seam (caught by the export check). Subtle water motion must use translation/rotation, not scale.
2. **Blender's USD importer maps opacity to Transmission** (1 − opacity) and its exporter maps it back exactly. Blender previews show glass-like transmission, so the GIFs only approximate RealityKit's alpha-blended transparency.
3. **Coplanar translucent layers.** The ripple pieces' undersides sit exactly on the base top (Y 0.5), as in the shipped model. Sliding them may make existing depth-sorting/z-fighting shimmer more visible on device.
4. RealityKit playback through the app's `ModelEntity.loadModelAsync` + clone/restore path is unverified (the same open question as the crab).

## Calm water: recommended app-side shader (separate Codex pass)

Surface-shader shimmer, no geometry change (see the reference GIF and `Scripts/blender/render_calm_shader_reference.py`):
- Perturb the **normal only**. Keep the base colour (0.098, 0.4, 0.8) and opacity 0.4 exactly; do not move vertices.
- Two wave bands over **world-space XZ** (so adjacent tiles line up; the mesh has no UVs): band A at 0.16 cycles per file unit along +X+Z, band B at 0.23 along −X+Z with the phase reversed. Sum them and apply as bump: strength 0.5, distance 0.15 in the reference. **Start there and reduce on device** if it reads busy; calm water should barely move.
- Phase advances 2π every **8 s**. A continuous time input means there is no seam.
- Optionally reuse it as a subtle extra on the other tiles' base slabs later; not part of this pass.

## Codex follow-up (please verify on iPhone)

- [ ] Load `shallow_lagoon_ripples_idle_CANDIDATE.usdz` in a test build (without replacing the shipped file). Confirm `availableAnimations` lists one clip and it loops without a pause.
- [ ] **Free and Grid placement**: placement, waterline and footprint match the static tile.
- [ ] **Adjacent tiles**: two copies side by side and against an island. No gaps, no lifted edges, no transparency flicker.
- [ ] **Multiple animated instances** play independently and stay smooth.
- [ ] **Save → Clear → Restore** (also at a new AR location): transforms unchanged and the animation resumes.
- [ ] Reply with the confirmed export contract (or the changes needed) so the five gated tiles can be built.
- [ ] Separate pass: calm-water shader, per the settings above.
