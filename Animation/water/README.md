# Water idle pass: handoff to Codex

Blender asset-side pass for every current water model. Recipe and settings: `Docs/BlenderAnimationWorkflow.md` (Water section). **Every export here is a CANDIDATE**. Nothing here goes into `App Ready USDZ/`, `Thumbnails/` or `AssetManifest.json` until Codex verifies it and Bryce approves it on iPhone.

**Gate:** no animated export contract exists yet. There was no Codex reply or "Pass 053" handoff on `main`, and the crab pilot (`Animation/crabs/`) has not been verified in the app. So, as instructed, this pass proves **one** water loop and does not batch the rest. The other five water tiles wait for the pilot's visual approval and Codex's in-app check.

**Testing note (Bryce):** the candidate animates in macOS **Quick Look** (select the file in Finder, press Space). Double-clicking opens Xcode's USDZ viewer, which does **not** play animations, so a still model there is not a failure.

## Codex-authored animated tiles (current direction)

Bryce chose Codex's animated exports. Each file below was checked by Claude before install: real USDZ (not an LFS pointer), USD validators clean, skinned bounds evaluated on every 4th frame against the shipped tile, clip present. Installed files **replace the shipped USDZ under the same filename**, so manifest entries, thumbnails and saved worlds are unchanged. The app now loops bundled clips on placed and restored instances (`Model.startBundledAnimations`).

| Asset ID | File (SHA-256, size) | Clip | Check result | Status |
| --- | --- | --- | --- | --- |
| `calm_low_level_water` | `App Ready USDZ/calm_low_level_water.usdz` (343,853 B) | `calm_low_level_water_wave_idle`, 0–144 @ 24 fps = 6 s | Footprint 32 × 32, origin and Y-up match; frame-0 bounds == shipped (Y 0–1); wave peaks at Y 4.51 | **Installed**: awaiting build + iPhone check |
| `high_tide_ocean_swell` | `App Ready USDZ/high_tide_ocean_swell.usdz` (524,920 B) | `high_tide_ocean_swell_idle`, 0–288 = 12 s | Footprint 32 × 32 kept; rest height 7.36 (shipped 6.0), max 7.70 | **Installed**: awaiting build + iPhone check |
| `boiling_magical_springs` | `App Ready USDZ/boiling_magical_springs.usdz` (313,814 B) | `boiling_magical_springs_idle`, 0–192 = 8 s | Footprint 32 × 32 kept; max height 5.16 (shipped 5.88) | **Installed**: awaiting build + iPhone check |
| `choppy_storm_seas` | installed for on-device testing (Bryce, 2026-12-12) | `choppy_storm_seas_rolling_idle`, 6 s | **Whitecaps leave the tile**: 24 of 90 whitecap vertices are outside the rim at frame 0 (x up to 26.4) and sweep x −27…+30 during the loop. The app would size the tile by 42.4 instead of 32 (≈ 24% smaller in-app) and caps would float over neighbouring tiles | Installed for testing; still needs a Codex fix (keep caps inside the rim) |
| `gentle_water_wave` | not installed | `water_wave_idle`, 6 s | Valid, but no catalog asset of this name; root prim `WaterWave`, 0.32 units across (others are 32) | **Blocked**: confirm which tile it replaces (or add as a new asset with a thumbnail) |
| `shallow_lagoon_ripples` | `App Ready USDZ/shallow_lagoon_ripples.usdz` (396,282 B) | `shallow_lagoon_ripples_idle`, 0–336 = 14 s | Footprint 32 × 32 kept; max height 0.69 (shipped 0.70). Supersedes Claude's Blender pilot in `Animation/water/shallow_lagoon_ripples/` (kept for reference only) | **Installed**: awaiting build + iPhone check |
| `swampy_green_bubbling_water` | `App Ready USDZ/swampy_green_bubbling_water.usdz` (502,618 B) | `swampy_green_bubbling_water_idle`, 0–288 = 12 s | Footprint 32 × 32 kept; same under-surface depth as shipped (−0.848); max height 2.68 (shipped 2.85) | **Installed**: awaiting build + iPhone check |
| `turquoise_river` | shipped static file | none | n/a | **Waiting** for a Codex file |

Thumbnails were not regenerated. Calm and high-tide now look different at rest (taller swell), so Bryce may want new thumbnails.

## Inventory (from `AssetManifest.json`, category `water`)

All seven are OpenSCAD exports: Y-up, `metersPerUnit` 1, a 32 × 32 disc footprint, root origin (0,0,0), translucent UsdPreviewSurface materials, no UVs. **No editable `.blend` or parametric source exists.** `3MF/Water/*.3mf` (and the extension-less older variants) are mesh exports, and `3MF/USDZ/Water/*.usdz` are byte-identical to the shipped files. Every tile passes `Scripts/blender/check_water_import_fidelity.py`, which confirms that geometry, face counts, materials incl. opacity, dimensions, axes and origin survive the Blender import. No island has water built in (all island materials are opaque earth/sand/foliage), so no island is in scope. `coral` uses water snapping but is a plant, so it is out of scope.

## Status (one row per current water asset)

| Asset ID | Original source | Animation source | Export / preview | Clip | Waterline & edge notes | Validation | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `shallow_lagoon_ripples` (**pilot**) | `App Ready USDZ/shallow_lagoon_ripples.usdz` (import verified faithful) | `Animation/water/shallow_lagoon_ripples/shallow_lagoon_ripples_idle.blend` | `…/shallow_lagoon_ripples_idle_CANDIDATE.usdz` (23.6 KB vs 14.1 KB shipped) · `…/shallow_lagoon_ripples_idle_preview.gif` | `shallow_lagoon_ripples_idle`, 144 frames @ 24 fps = **6.0 s** | **Travelling wave** (Bryce's direction): one new low-poly crest rises from nothing at one side, grows to 0.8 units high (8 × 22 footprint) mid-tile, and shrinks to nothing by the far side. It travels x −13 → +13, stays ≥ 3 units inside the rim, and never dips below the surface (its base is 0.01 under the slab top). Base slab, rim and ripple rings are identical to shipped and never move. Peak top 1.29 vs shipped max 0.7; the largest dimension (32) is unchanged, so size normalization is unaffected | Export check all pass (shipped meshes identical and static, crest reuses the ripple material, ~gone at both ends, grows then shrinks, inside rim, 145 distinct samples, moves every frame, restart while 0.35 units). Blender re-import recovers the clip. **Plays in macOS Quick Look** (Bryce) | **Awaiting playback verification** in the app/RealityKit path and visual approval |
| `calm_low_level_water` | `App Ready USDZ/calm_low_level_water.usdz` (import verified faithful) | none (reference script only) | `…/calm_low_level_water/calm_low_level_water_shader_REFERENCE.gif` (Blender-only visual reference, **not an export**) | none | A plain 24-sided slab (48 vertices, all on the rim, no detail geometry). Any vertex animation would move the rim, waterline or thickness; anything else needs remeshing | n/a | **Blocked**: needs an **app-side shader** (Codex pass; settings below). Model left unchanged |
| `high_tide_ocean_swell` | shipped USDZ (import faithful) | not built | none | planned `high_tide_ocean_swell_idle`, 6 s, travelling wave (size/path TBD; v2 drift 0.35 superseded) | 2 swell bars plus 2 foam strips. **Foam must share its bar's joint** (same centres). Nearest piece is 1.85 inside the rim | import fidelity pass | **Blocked**: waiting for Codex to confirm the pilot (batch gate) |
| `choppy_storm_seas` | shipped USDZ (import faithful) | not built | none | planned `choppy_storm_seas_idle`, 5 s, travelling wave (size/path TBD; v2 drift 0.5 superseded) | 3 wave cones plus 3 caps, paired by centre. ≥ 4.8 inside the rim | import fidelity pass | **Blocked**: batch gate |
| `boiling_magical_springs` | shipped USDZ (import faithful) | not built | none | planned `boiling_magical_springs_idle`, 4 s, travelling wave (size/path TBD; v2 drift 0.4 superseded) | 4 bubbles. The raised pool disc (Color_3, Y 2.5–3.5) counts as **surface** and stays static. ≥ 5.5 inside the rim | import fidelity pass | **Blocked**: batch gate |
| `swampy_green_bubbling_water` | shipped USDZ (import faithful) | not built | none | planned `swampy_green_bubbling_water_idle`, 6 s, travelling wave (size/path TBD; v2 drift 0.3 superseded) | 7 bubble pieces. Two hang **below** the base (Y −0.85…0) under their top halves; pair them or keep them static, because the shipped model already extends 0.85 under the water plane. ≥ 6 inside the rim | import fidelity pass | **Blocked**: batch gate (and confirm the under-plane parts with Bryce) |
| `turquoise_river` | shipped USDZ (import faithful) | not built | none | planned `turquoise_river_idle`, 6 s, travelling wave (size/path TBD; v2 drift 0.3 superseded) | 2 current streaks plus 3 white flecks. Nearest is 1.71 inside the rim | import fidelity pass | **Blocked**: batch gate |

Unblock the five: once the pilot is approved, add each to `WATER` in `Scripts/blender/build_water_idle.py` (planned notes are in the comments there), then run the build, `check_water_idle_export.py` and `render_water_idle_preview.py` per asset. The per-tile drift values above came from the rejected v2 technique; each tile now needs its own crest size and path for the travelling wave.

## Pilot export details

- Technique history: v1 scaled the ripple rings (exported stepped: UsdSkel joint scales are half floats). v2 drifted the rings on small circles (exported fine, but read as "three circles going around in a pattern"; rejected by Bryce). v3, the current one, is the travelling wave requested by Bryce.
- Added geometry: `shallow_lagoon_ripples_wave`, a 9 × 13-vertex faceted ridge with a flat bottom (cos² profile across, cos^1.5 taper along). It uses the existing light-cyan ripple material (0.498, 1, 1; opacity 0.4). The shipped tile has no interior surface vertices to bulge, so a separate crest is the only way to show a wave without remeshing it.
- Joints: `root` (static; all shipped meshes) and `root/wave` (crest; translation + uniform scale = max(0.001, sin(π·t))). The half-float scale is fine for this 0 → 1 growth: at worst a 2-frame plateau at the peak.
- Units/axes: Y-up, `metersPerUnit` 1.0, same as shipped. The root prim keeps the shipped name and origin. Materials sit in `/_materials`, outside the default prim. No root motion; no prim transform is time-varying.
- Static view: in a viewer that does not play the clip, the rest pose shows the crest at full size mid-tile.

## Limitations found in this pass

1. **UsdSkel joint scales are half floats.** Small scale changes export stepped and held, so do not use them for subtle motion. Large growth (as in the wave) is fine.
2. **Blender's USD importer maps opacity to Transmission** (1 − opacity), and the exporter maps it back exactly. Blender previews show glass-like transmission, so they only approximate RealityKit's transparency.
3. **Overlapping translucent layers:** the crest passes over the ripple rings, so check sorting/flicker on device.
4. **Xcode's USDZ viewer does not play animation.** Use Quick Look or the app.
5. RealityKit playback through the app's `ModelEntity.loadModelAsync` + clone/restore path is still unverified.

## Calm water: recommended app-side shader (separate Codex pass)

Surface-shader shimmer, no geometry change (see the reference GIF and `Scripts/blender/render_calm_shader_reference.py`):
- Perturb the **normal only**. Keep the base colour (0.098, 0.4, 0.8) and opacity 0.4 exactly; do not move vertices.
- Two wave bands over **world-space XZ** (so adjacent tiles line up; the mesh has no UVs): band A at 0.16 cycles per file unit along +X+Z, band B at 0.23 along −X+Z with the phase reversed. Sum them and apply as bump: strength 0.5, distance 0.15 in the reference. **Start there and reduce on device** if it reads busy; calm water should barely move.
- Phase advances 2π every **8 s**. A continuous time input means there is no seam.
- Optionally reuse it as a subtle extra on the other tiles' base slabs later; not part of this pass.

## Codex follow-up (please verify on iPhone)

- [ ] Load `shallow_lagoon_ripples_idle_CANDIDATE.usdz` in a test build (without replacing the shipped file). Confirm `availableAnimations` lists one clip, and the wave rises, crosses and fades every 6 s with no visible restart.
- [ ] **Free and Grid placement**: placement, waterline and footprint match the static tile.
- [ ] **Adjacent tiles**: two copies side by side and against an island. No gaps, no lifted edges, no transparency flicker.
- [ ] **Multiple animated instances** play independently and stay smooth.
- [ ] **Save → Clear → Restore** (also at a new AR location): transforms unchanged and the animation resumes.
- [ ] Reply with the confirmed export contract (or the changes needed) so the five gated tiles can be built.
- [ ] Separate pass: calm-water shader, per the settings above.
