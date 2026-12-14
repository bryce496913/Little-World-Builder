# Boat placement on placed water tiles

Base: `main` at `119dd7f` (PR #62 merged). Branch: `codex/boat-water-targeting`.

## Eligibility and existing architecture

A pending asset must have **placementRole vehicle AND snapBehavior water**. The support must have **category water AND placementRole water**. This covers Fishing Boat, Pirate Ship, Raft, Rowboat and Sailboat, and all seven current water tiles, using catalog metadata rather than filenames. Coral, boats, other props and water-snapping plants do not become supports or water-targeting receivers. Land/base eligibility and the AR-plane fallback remain; placing a saved-world root always bypasses object hits and uses AR planes only.

The existing placement/restore `configure` path starts `PlacementCollisionGeometry.prepare`. Land keeps its existing native static mesh preparation. Water extracts rest-pose triangles from RealityKit mesh contents (including mesh-instance and child transforms), selects the waterline geometry, and asynchronously builds one native static triangle collision helper under that tile. This helper has **no rendering** and no bounds-sized plane. Existing selection collisions are retained. The tile is ineligible until the helper and cached geometry are committed under the same preparation ID; a detached/replaced root cannot complete preparation into a new parent.

Target hits resolve from children through `PlacedObjectResolver` and must match the registered entity under the **active** build root. Previews, nonselectable visuals, disabled or stale entities are rejected. Water collision helpers are transient children of the tile; **boats are direct build-root children**, with no stored support relationship.

## Surface selection evidence

`Scripts/check_water_surfaces.py` opens the actual committed USDA archives. All seven are Y-up. The table reports **source-local rest-pose Y before app normalization**, not a hardcoded placement height or a physical-device measurement. Production reads the imported geometry and does not use asset names, these fixture heights, visual-bounds maxima or root heights to choose a waterline.

| Tile | Selected source-local Y | Surface selection method confirmed by source audit |
| --- | ---: | --- |
| Calm Low-Level Water | 1.0 | Broad top sheet, original triangulated disc outline; discard broad Y=0 underside. |
| Shallow Lagoon Ripples | 0.5 | Broad top sheet; narrow/collapsed ripple detail is excluded. |
| High-Tide Ocean Swell | 3.0 | Broad waterline sheet; moving crests and whitecaps do not provide height. |
| Choppy Storm Seas | 3.5 | Broad waterline sheet; crest/whitecap details excluded. |
| Boiling Magical Springs | 2.5 outer pool, 3.5 raised pool | Retain both actual sheets; choose the highest sheet covering the contact point. The smaller raised pool does not expand to the disc outline. |
| Swampy Green Bubbling Water | 1.5 | Broad top sheet; discard bottom/slab sheets, subsurface fragments, small bubble/ring facets. |
| Turquoise River | 2.0 | Top slab has decorative boolean wave cutouts. Its boundary contains every exact underside outline edge, so use that same triangulated outline at the measured top-sheet height to fill only those cutouts; exclude raised wave/foam geometry. |

The selector groups horizontal triangles using tolerance `largest source span × 1e-5`. It retains sheets whose total projected area is at least 20% of the largest planar group, then removes the lowest qualifying sheet as the underside. For this measured batch the pool's smaller sheet still qualifies; crests, foam, bubbles and rings do not. For a perforated sheet, reconstruction from underside triangles requires **all** underside outline edges to match the top sheet's boundary and lower sheet area; a smaller raised pool cannot qualify. Actual concave/circular boundaries remain, including rejection at a circular tile's bounding-box corners. Inconsistent authored face winding is corrected only in the collision helper.

This is a bounded contract for the current seven geometries, not a universal water/material classifier. A future export lacking distinct broad sheets or matching cutout outlines must be audited; unsupported extraction fails closed instead of inventing a bounds plane. Native import/collision behavior is **not yet verified** on this Linux host; the real-loader XCTest and device checklist below are required.

## Hit ordering, Free/Grid and confirmation

The native query changes from `.nearest` to distance-ordered `.all`. For a boat, ordinary selection/decoration hits on a ready water tile are skipped until its exact water-surface helper is hit. A hit on foreground land stops the search, including a side face rejected for placement or land still preparing. Thus skipping a water crest does not reveal water behind an island. Other registered foreground props also retain blocking behavior; unregistered/transient hits cannot become targets. Below-surface/back-facing water hits are rejected. No eligible object target means the existing AR-plane fallback; saved-world-root targeting remains planes-only.

Free keeps the hit's build-root-local X/Z. Grid first runs the unchanged root-local X/Z, footprint phase and yaw resolver, then evaluates the selected tile's triangles **at that final snapped point**. It takes the highest covered sheet there, including raised-pool transitions. If there is no covered point, the pending solution and visual guides clear, Place is disabled, and the status says `Move boat inside water surface`. It does not fall back to a floor target after an initially valid water hit snaps outside. Only the placement point is tested: hull containment, overlaps and repositioning are intentionally absent.

The resolved contact feeds both the existing prepared-model bottom alignment and the guide. The user height offset is applied once to each final captured transform, after waterline selection; no manifest scale, pivot or hull offset changes. The native water indicator also follows that final captured guide rather than the raw pre-snap hit. Place consumes the captured registered-root transform, without a new raycast or snap. A short-lived support transform/preparation snapshot rejects a moved/deleted/reprepared tile between preview and confirmation. It is never saved or attached to the boat.

Schema-v2 serialization/restoration is unchanged. Restored tile collisions are rebuilt; saved boats get their stored root-local transforms without normalization, waterline adjustment or re-snapping. Later moving or deleting the tile does not move/delete a boat. Waterline means the boat's existing prepared visible base: there is no arbitrary keel/hull correction, buoyancy or animation-following.

## Files and verification

- `NativePlacementManager.swift`: metadata policy, ordered native hits, active-root validation, water collision preparation, geometry selection/coverage and transient water snapshot.
- `ARViewContainer.swift`: pass pending metadata/active world to targeting, resolve final snapped water contact, share captured transforms with the guide/Place, invalid-edge presentation.
- `PlacementSettings.swift` / `WorldManager.swift`: transient capture and confirmation freshness validation; no save schema or object parenting changes.
- Existing XCTest file: focused eligibility matrix (all five boats/seven tiles), coral exclusions, land and plane fallback, world-root planes-only, decorative/foreground hit order, stale/disabled/transient roots, raised-pool heights, underside/crest rejection, cutout/concave footprints, Grid edge rejection, captured guide/confirmation parity, signed height offsets, schema-v2 restore at another root, tile independence and actual seven-file native collision/restore coverage. Existing registration/land/placement assertions remain.
- `Scripts/check_water_surfaces.py`: standard-library source geometry audit; **does not execute the Swift selector or RealityKit**.

Passed here: source geometry audit for all seven sheets, center/outer/edge/cutout checks, `python3 Scripts/validate_assets.py` (**68/68**), Python script syntax and `git diff --check`. All 136 live USDZ/PNG files and the manifest are compared with base; no binary/catalog change is included.

**Not performed:** XCTest execution, native collision or preview rendering, simulator runs, Xcode builds, built-app inspection, and physical-iPhone checks. The Linux environment has no Xcode/Swift/Apple SDKs; attempted `xcodebuild -list`, `xcodebuild test` and generic iOS build report `xcodebuild: command not found`. No device behavior or successful Apple compilation is claimed. PR remains draft pending these checks.

On a Mac with Xcode 16+ / iOS 18+ SDKs:

```sh
python3 Scripts/validate_assets.py
python3 Scripts/check_water_surfaces.py
xcodebuild -list -project "Little World Builder.xcodeproj"
xcodebuild test -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:'Little World BuilderTests'
xcodebuild -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -configuration Debug -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

Choose an available simulator, run the full unit suite (including existing land tests), and compile Debug/Release as available. The native seven-file preparation/restore test is the import gate: inspect any failure before relying on the source-only audit. A signing-disabled generic compile does not prove installation or AR behavior.

## Physical-iPhone checklist (all pending)

1. Raise Calm Water clearly above the floor, then place **all five boats** at least once. Repeat Free and Grid. At zero offset the prepared base should match the local waterline, never the floor; verify positive and negative height offsets apply once and the guide matches Place. Rotate and scale a boat.
2. Repeat on High Tide/Choppy water and bubbling Swamp water. Crests/foam/bubbles must not raise the guide or hide valid surface hits. Check Boiling Springs both on the outer pool and raised pool, and River through its decorative wave channel. Load/check all seven water tiles.
3. At a circular/concave edge, aim inside and let Grid snap the point outside: no valid guide/Place action. Free should retain the inside X/Z. A boat may extend beyond the edge if its contact point is inside; no whole-hull rule is added. Aim away to verify normal plane fallback.
4. Put foreground land between the camera and water, including a cliff side. It must block water behind it; existing upward land targeting remains. Coral, boats, water-snapping plants and previews must not become supports or water receivers. Place a saved world on an AR plane, not on a water tile.
5. Save → Clear → Restore at another AR location. Compare boats by instance ID: position, height, yaw and scale must remain exactly their saved root-local values. Wait for restored water preparation, then place another boat on it. Move/delete the water tile and confirm existing boats remain independent.

Remaining limits: no physical/device or Apple-toolchain validation yet; current seven rest-pose sheet contract only; helpers do not follow animated crests/bubbles; future topology needs an audit. Contact-point coverage only, and existing boat base/pivot semantics are preserved.
