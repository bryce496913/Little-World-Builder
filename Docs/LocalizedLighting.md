# Pass 072E — Localized lighting Debug experiment

Reviewed `main` at **`4566de866fc6602ec7bb4c0cb31bd937913578d3`** (PR #79 merged). Branch: `codex/localized-lighting`. No production activation or promotion of architectural/natural materials. The existing five production selectors and all candidate material profiles remain unchanged.

## Implementation and limits

The Debug Lighting menu has **Preview Localized Lighting**, an **Active local-light budget** picker (0–3, default 3), and **Copy Localized Lighting Diagnostics**. Default and Debug Warm Test disable these new lights. Material emission remains independent: switching this preview off or losing a budget slot does not disable emissive materials. Both material-preview toggles keep their existing behavior.

The existing `SceneLightingController` owns the setting and supplies the existing resolved emission levels through `EnvironmentalMaterialController`. `LocalizedLightBindings` is a registration/lifetime helper on that existing owner, not another scene controller or clock. It stores weak roots/parents, fixed configuration, bounded package-validation metadata and at most one active PointLight per selected source. It never stores or changes asset materials. Registration, deletion, Clear and teardown reuse the existing owner hooks; no WorldManager/placement/persistence rewrite.

### Candidate configurations

Coordinates are authored **root-local**, measured from the exact pinned shipped meshes (all four exports have metersPerUnit=1). Existing catalog orientation/normalization is already on the placed root. Child positions inherit root rotation, scale and height changes. Light world scale is reset to 1 so miniature normalization does not multiply attenuation radius. This physical-size choice and visual seating must be checked on iPhone.

| Asset | Native light | Local origin | Max lumens | Radius | Existing response | Status |
| --- | --- | --- | ---: | ---: | --- | --- |
| Campfire | PointLight | `(0.00002, 0.00070, 0)` | 90 | 0.35 m | flame: .45/.30/.80/1 | Debug implementation; visual pending |
| Dock | PointLight | `(0.00535, 0.004325, 0.00115)` | 35 | 0.30 m | window: .15/0/.65/1 | Debug implementation; visual pending |
| Watch Tower | PointLight | `(0.001524, 0.00810, -0.00132)` | 30 | 0.30 m | window: .15/0/.65/1 | Debug implementation; visual pending |
| Lighthouse | SpotLight intended | `(0, 0.009635, 0)` | disabled | disabled | searchlight intended | **Blocked synchronization; no spotlight instantiated** |

Point lights use warm RGB `(1,.58,.32)` for Campfire and `(1,.72,.32)` for lanterns. Morning/Day/Evening/Night use the existing interpolated profile strengths above, with Campfire still active in Day. These are conservative starting values, not device-calibrated light measurements. Default removes all new local lights.

No shadow component or dynamic shadows are enabled. The native RealityKit point-light path is used; no material tint, bloom or camera postprocessing simulates illumination. Point lights can affect supported **virtual** lit materials; unlit/custom materials and transparency may respond differently. **They do not illuminate the physical environment or camera pixels.** Native AR-mode appearance and renderer limits remain unverified on this Linux host.

### Exact source evidence and package gates

- Campfire `/Asset/FireRig/Part5` spans approximately Y `.00018–.00127`; its fixed light source sits in the flame volume. The point light is steady and does not add a flame animation.
- Dock `/Asset/Mesh_4` bounds approximately X `.00522–.00548`, Y `.00420–.00445`, Z `.001037–.001263`; use its upper cylindrical insert centre rather than combined Mesh_3/deck fittings.
- Watch Tower `/Asset/Mesh_5` bounds approximately X `.001419–.001630`, Y `.00798–.00822`, Z `-.001415–-.001225`; use the hanging fixture centre.
- Lighthouse `/Asset/SearchRig/SearchBeam` originates at `(0,.009635,0)` and is skinned to `root/searchBeam`.

Each source requires its exact filename/SHA, active registered instance UUID/catalog ID/parent, and an imported visual bound containing the authored origin. A failed origin/package check disables that source and reports it rather than guessing another position. Geometry is measured only at registration; no mesh traversal on profile/frame updates. Package checks are finite (four identities), metadata-cached. No USDZ or asset transform is changed.

| Asset | Shipped SHA-256 |
| --- | --- |
| Campfire | `4fe2d54e9529d5e3aa32364e72e1c3b4be31b3b5a1ef66234f41354686926641` |
| Dock | `9753bfcc1be58e9728d921e0c3d57155572f94b2deb0f8ff7ea7d40e49a8b409` |
| Watch Tower | `06006aae72ac5433b0a16ee76c94ea269fe2b16725e50919bd0407b5d2a0ae3a` |
| Lighthouse | `fa0f87260659d1992bce982d4c1f616524797df725f4152a81e1c60a5bc8df11` |

## Lighthouse synchronization investigation — blocked

Read-only shipped USD inspection and the retained export script establish two joints (`root`, `root/searchBeam`), fixed origin `(0,.009635,0)`, a 300-second `lighthouse_search_idle` clip, rotating beam quaternion keys during the first 30 seconds and skeletal scale hiding it for the remaining 270 seconds. Existing runtime evidence establishes a flattened root material array, not an independently attachable beam Entity.

A separate Entity-level spotlight cannot simply be parented to the named USD mesh or joint string. The current app has no verified evaluated-joint attachment path. Reading `jointTransforms` as the live animated pose, or assuming it preserves global joint transforms, has **not** been verified with the supported SDK/RealityKit runtime. No unsupported API or host-side pose assumption is implemented. No independent time/rotation loop is used, and the visible beam/animation/pause behavior are untouched.

Therefore the Lighthouse is registered as a blocked candidate with a precise diagnostic; **no static or independently rotating spotlight** is added. This is a verification limitation, not a claim that RealityKit can never implement it. A focused Apple-runtime follow-up must prove attachment/evaluated pose access through the actual load/clone/restore path, including skeletal scale visibility, 300-second clip phase, individual pause and global pause, before enabling a native SpotLight. If joint evaluation is unavailable, remain blocked rather than approximating from a second clock.

## Budget, prioritization and cleanup

The initial configurable budget clamps to **0–3 active local lights**, leaving headroom for the existing scene light. It is a deliberate conservative experiment cap, not a measured device maximum. Only registered, correctly identified, enabled sources with positive profile strength are eligible. Sources beyond 2 m from the camera are excluded; front-half-space sources rank before those behind, then nearest distance, then stable UUID. This is a relevance heuristic, not occlusion/frustum visibility proof.

The existing AR SceneEvents.Update callback supplies camera pose. The helper samples at **no more than 4 Hz**, iterates only registered light sources and their ancestor enable flags, and creates/removes entities only when the selected set changes. Root-parented positions follow edits immediately; budget/radius-scale refresh can take up to .25 seconds. No extra subscription, timer, scene-wide/per-frame mesh traversal, collision generation or model reload. Actual frame-time, thermal and memory impact is pending device measurement; no performance improvement is claimed.

Each light has NonSelectableComponent and no collision or placed-object identity. It cannot become a placement surface. It is a child of the owning placed root; placed roots remain direct build-root children. Material emission remains functional when the point light is off/budgeted out. Schema-v2 serialization enumerates registered placed objects, not these light children; saved transforms are unchanged. Clear removes bindings/light entities but retains preview/profile/budget for restored/new registrations. Exit clears state/camera sampling and resets preview off/budget 3. UUID reuse removes the old source first. No light state goes into world files or preferences.

Diagnostics copy enabled/budget/active counts, instance/asset IDs, configured local and current world positions, actual light lumens/radius and rejection/inactive reasons, plus the unsupported Lighthouse status. Attached/active counts are not proof that pixels are illuminated. New sources wait for a valid camera sample.

## Consolidated physical-iPhone acceptance — pending

Record device/iOS/tested commit, object and active-light counts, thermal state and observations. Use the same scene/position for material-only versus localized comparisons. No new iPhone checks were performed here.

1. At Night build a scene with Campfire, Dock lantern and Watch Tower near a Tree, Rock, boat and supported lit surface. Enable material previews as desired. Toggle Localized Preview off/on; nearby **virtual** surfaces should pick up restrained warm light while camera pixels, placement guide and transforms stay unchanged. Check close/grazing transparent water; reject unusable artifacts. Try Morning/Day/Evening/Auto/Default. Campfire stays active in Day; lanterns do not; Default restores the original look.
2. Rotate, scale and raise/lower each source. Light must originate from its fixture/flame, with a sensible world-meter radius and no material or support geometry changes. Place a new source under Night. Check boats on raised water and props on Dock deck in Free/Grid.
3. Place more than three sources. Compare budgets 0/1/2/3 and move the iPhone between them. Verify nearby/front sources win without duplicates; copy diagnostics. Compare frame time/thermal/memory at the same scene and build configuration; do not approve performance from visual smoothness alone. Watch for budget-switch popping and .25-second lag.
4. Pause Campfire and Pause All, then toggle lighting/profile. Playback must remain paused at the same phase; a new animated source should start paused. Lighthouse beam must remain untouched; diagnostics must explicitly report its spotlight blocked, with no unsynchronized local cone.
5. Save → Clear → Restore at another AR location. Verify source transforms/IDs/layout, active profile/budget and regenerated eligible point lights. Delete sources; repeat Clear/Restore, then leave/reopen builder. No lingering/duplicate lights; new session Default and preview off. Existing architectural/natural material effects must work with local preview off and when over budget.

## Validation and handoff

Added tests cover budget/ranking/no duplicates, point-light properties/selection exclusion, Default/profile response, rotation/scale/height tracking, package rejection, explicit Lighthouse block, registration/restore/pause/material independence and cleanup, plus exact shipped exports through the production loader/prepared clone path. Apple execution and physical appearance remain pending. Host results are appended below.

Stop before production activation. Three point-light experiments are implemented; **Lighthouse synchronization is blocked**, and all AR visual/performance acceptance is pending. No unverified material mapping is promoted. The next pass should either validate native joint attachment on Apple tooling or retain the explicit block.

### Executed host results

- `python3 Scripts/validate_assets.py`: passed (68 manifest entries/68 USDZs, thumbnail decoding and live-resource checks).
- All four package pins match shipped files; all 136 live USDZ/PNG Git hashes unchanged.
- Production, architectural and natural material configuration blocks match baseline. No new environmental timer.
- Static removal of Debug sections shows **identical non-Debug source** for all three changed app files. This is not a compiled Release result.
- `git diff --check`: passed.
- Focused XCTest and full XCTest attempted: unavailable (`xcodebuild` absent on Linux).
- Debug Simulator, Release Simulator, generic iOS Debug and generic iOS Release builds attempted: unavailable for the same reason. No successful compilation or passing runtime test claimed.
- New physical-iPhone AR appearance/performance checks: **not performed**. Lighthouse evaluated-joint spotlight attachment remains **blocked pending Apple-runtime investigation**, not implemented via a guessed fallback.
