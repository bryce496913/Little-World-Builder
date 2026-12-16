# Shipped asset part-addressability audit

## Scope, revision and verdict

Audited `main` at **`6420bdb987531cf2e4ec418a165e36da876b4fdb`** (PR #72 merged), branch `codex/catalog-parts-audit`, 2026-12-16. `AGENTS.md` and `Docs/ASSET_ONBOARDING.md` were read. The original dirty checkout on `codex/world-save-confirmation` was preserved. Only this report and `Scripts/audit_asset_parts.py` are proposed changes.

Inventory is exactly the 68 entries in `Little World Builder/AssetManifest.json`, each referencing `App Ready USDZ/<fileName>`. All 68 exact shipped packages opened successfully in OpenUSD 26.11: **506 meshes, 431 declared materials (including unused materials), 31 skeletons, 31 clips, zero UsdGeom face subsets**. All mesh binding selectors and full package hashes are recorded below. These are USD selectors, **not presumed RealityKit entity paths or numeric material slots**.

**Subsequent Pass 072B.2 device evidence (Bryce, December 16, 2026): five specific material regions are now S1.** All 30 reported physical-iPhone checks passed: Cottage 6/6, Campfire 9/9, Lighthouse 7/7, persistence/regression 8/8. Confirmed RealityKit selectors are the registered ModelEntity **Root** material indices: Small Cottage windows 4; Campfire flame 4, inner fire 5, sparks 6; Lighthouse beam 6. Independent control, instance isolation, animation/pause compatibility, authored restoration and saved-world restoration passed. Device model, iOS version, tested commit and console logs were unspecified. This later user-reported result is distinct from the original Linux USD-only inspection. All other candidates remain at their original classifications. See `Docs/EnvironmentalMaterials.md` for production integration and the separate pending acceptance of the new automatic system.

Status definitions apply to each named relevant part in the inventory:

- **S1 — Runtime-ready:** independent selector verified after actual load and placement. Only the five device-confirmed pilot regions above are S1.
- **S2 — Separated in USDZ; runtime unverified or flattened:** independent mesh/material bindings observed in the shipped package. Here the reason is **unverified**, never proven flattened.
- **S3 — Asset-side split needed:** for the explicitly stated finer control, the current mesh has one binding and no subsets. Prefer a distinct face-material binding; separate mesh only for independently moving geometry. This does not mean the whole asset needs remodeling.
- **S4 — Not applicable or blocked:** no relevant feature verified, finer semantic identity unresolved, or tool/source unavailable. Reasons are explicit per row.

## Evidence method and boundaries

The read-only script uses `Usd.Stage.Open` on manifest paths, traverses composed Mesh/Material/Skeleton/SkelAnimation prims, computes resolved material bindings, lists face subsets, checks skin primvars, records animation-source relationships and all time-sampled attributes, and reports connected-component bounds. It never saves/exports a layer. Connected components are diagnostic geometry groups, **not independently addressable USD entities/subsets**. Material counts include unused declarations; use mesh bindings to determine actual usage. A material shared by distinct meshes can often be copied/overridden per renderer after import; this alone does not justify an asset split.

For priority semantic checks, the exact shipped points/faces and bound diffuse materials were inspected in temporary host orthographic geometry views, plus connected-piece bounds. Colour/name alone was not used as proof of a window, lamp, foam or leaf. These views are geometric inspection, not PBR/RealityKit/animation validation. In particular raw skinned points may be compact placeholders; their bounds are not an animated silhouette. Transforms, units and rig relationships in the appendix must be respected. Shader opacity/emission and composed material bindings were read separately.

No archived export was used as evidence about shipped geometry. `Animation/*/README.md` was consulted only for provenance. It is partly historical: shipped calm water now has a wave rig; the two penguin packages currently have no clip. The shipped packages, not an older README or a standalone generated preview, govern this audit.

**Editable sources:** tracked `Animation/crabs/crabs_idle_pilot.blend` and `Animation/water/shallow_lagoon_ripples/shallow_lagoon_ripples_idle.blend` are both **131-byte unresolved Git LFS pointers in this worktree**, not available editable Blender data. They identify candidate source locations only. Neither was matched to the current shipped binary; Blender was not available/used. Resolving authoring-source LFS objects is a separate source-handoff prerequisite; this audit did not rewrite or hydrate those tracked files. `Scripts/blender/build_crab_idle_pilot.py` and `build_water_idle.py` also describe pilot authoring, not verified current-source provenance. For all other entries no matching editable source was located in the tracked repository. `3MF/USDZ/` exports are not editable Blender sources. Source locations outside this repo are unknown.

## One row per manifest asset

All file paths below are literal shipped paths. `None` in Source means no matching editable source located; `pilot?` means an unresolved LFS source pointer above, unverified against the current shipped rig/geometry. Mesh/material/rig details and exact USD selectors follow the inventory.

| Stable asset ID | Shipped USDZ | Editable source | Meshes / declared materials / rig joints / clips | Relevant parts and status (only five pilot regions runtime-verified) |
| --- | --- | --- | --- | --- |
| `floating_island` | `App Ready USDZ/floating_island.usdz` | None | 4 / 5 / 0 / 0 | S2 separate terrain material regions; exact bindings below. S4 named light-emitting part: none verified. No rig. |
| `forest_island` | `App Ready USDZ/forest_island.usdz` | None | 4 / 5 / 0 / 0 | S2 separate terrain material regions; exact bindings below. S4 named light-emitting part: none verified. No rig. |
| `lagoon_island` | `App Ready USDZ/lagoon_island.usdz` | None | 3 / 4 / 0 / 0 | S2 separate terrain material regions; exact bindings below. S4 named light-emitting part: none verified. No rig. |
| `rocky_island` | `App Ready USDZ/rocky_island.usdz` | None | 3 / 4 / 0 / 0 | S2 separate terrain material regions; exact bindings below. S4 named light-emitting part: none verified. No rig. |
| `sandy_beach_island` | `App Ready USDZ/sandy_beach_island.usdz` | None | 3 / 4 / 0 / 0 | S2 separate terrain material regions; exact bindings below. S4 named light-emitting part: none verified. No rig. |
| `snow_island` | `App Ready USDZ/snow_island.usdz` | None | 4 / 5 / 0 / 0 | S2 separate terrain material regions; exact bindings below. S4 named light-emitting part: none verified. No rig. |
| `volcano_island` | `App Ready USDZ/volcano_island.usdz` | None | 5 / 6 / 0 / 0 | S2 separate terrain material regions; exact bindings below. S4 named light-emitting part: none verified. No rig. |
| `tree` | `App Ready USDZ/tree.usdz` | None | 2 / 3 / 2 / 1 | S2 canopy versus trunk: distinct meshes/bindings; existing wind rig. See priority evidence. |
| `tree_cluster` | `App Ready USDZ/tree_cluster.usdz` | None | 8 / 3 / 5 / 1 | S2 four canopies versus four trunks: separate meshes; shared canopy/trunk materials across trees. Mesh selection, not a global material edit, is needed per tree. |
| `rock` | `App Ready USDZ/rock.usdz` | None | 1 / 2 / 0 / 0 | S4 finer part selection: one whole-rock mesh and one used binding, no light-emitting part or authored rig; no independent subpart requested. |
| `rock_cluster` | `App Ready USDZ/rock_cluster.usdz` | None | 10 / 2 / 0 / 0 | S2 mesh/material regions exist (exact paths below); S4 light-emitting target: none verified. No automatic split recommended without a defined visual part. |
| `grass` | `App Ready USDZ/grass.usdz` | None | 10 / 2 / 31 / 1 | S2 ten clump meshes share one binding; individual blades inside a clump have no face subsets. S3 only if independently shading a single blade is required; existing rig already supports deformation. |
| `flowers` | `App Ready USDZ/flowers.usdz` | None | 30 / 4 / 31 / 1 | S2 stems, petals and centres have separate mesh/binding groups; shared materials across plants. Per-group overrides need runtime verification; individual flowers inside each mesh are not separate selectors. |
| `coral` | `App Ready USDZ/coral.usdz` | None | 40 / 5 / 0 / 0 | S2 mesh/material regions exist (exact paths below); S4 light-emitting target: none verified. No automatic split recommended without a defined visual part. |
| `birds` | `App Ready USDZ/birds.usdz` | None | 3 / 3 / 22 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `crabs` | `App Ready USDZ/crabs.usdz` | pilot? crab .blend (LFS blocked) | 2 / 2 / 16 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `fish` | `App Ready USDZ/fish.usdz` | None | 2 / 2 / 25 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `manta` | `App Ready USDZ/manta.usdz` | None | 2 / 3 / 5 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `turtle` | `App Ready USDZ/turtle.usdz` | None | 2 / 2 / 6 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `whale` | `App Ready USDZ/whale.usdz` | None | 3 / 3 / 5 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `calm_low_level_water` | `App Ready USDZ/calm_low_level_water.usdz` | None | 1 / 1 / 50 / 1 | S4 separate detail selection: one water mesh/material and no separate foam/bubbles. Its shipped wave rig is present; do not rely on the older static-slab note. |
| `shallow_lagoon_ripples` | `App Ready USDZ/shallow_lagoon_ripples.usdz` | pilot? lagoon .blend (LFS blocked) | 2 / 2 / 103 / 1 | S2 LagoonSurface versus SoftRipples, separate bindings; rigged. Ripple geometry is positioned by its skinning, not raw point bounds. |
| `high_tide_ocean_swell` | `App Ready USDZ/high_tide_ocean_swell.usdz` | None | 2 / 3 / 95 / 1 | S2 StormSurface versus Whitecaps; separate bindings and rig. Base/rim/waves inside StormSurface have no face subsets: S3 only if those must be shaded separately. |
| `choppy_storm_seas` | `App Ready USDZ/choppy_storm_seas.usdz` | None | 2 / 3 / 95 / 1 | S2 StormSurface versus Whitecaps; separate bindings and rig. S3 for independent base-versus-wave shading within the surface mesh. |
| `boiling_magical_springs` | `App Ready USDZ/boiling_magical_springs.usdz` | None | 5 / 3 / 61 / 1 | S2 PondBase, RaisedPool, GrowingBubbles, PopRipples, BurstDroplets. Three detail meshes share one material; use per-mesh overrides if preserved. |
| `swampy_green_bubbling_water` | `App Ready USDZ/swampy_green_bubbling_water.usdz` | None | 5 / 2 / 102 / 1 | S2 SwampSurface, SoftRipples, OriginalSubsurface, GasBubbles, PopRings. Four details share one material; no split justified before runtime import test. |
| `turquoise_river` | `App Ready USDZ/turquoise_river.usdz` | None | 3 / 3 / 0 / 0 | S2 three mesh/binding regions; base slab and upper stream/streak geometry differ geometrically. Animated detail absent. No runtime surface/foam selector verified. |
| `palm_tree` | `App Ready USDZ/palm_tree.usdz` | None | 5 / 5 / 0 / 0 | S2 fronds (Part2/Part3) versus trunk (Part4/Part5); each own binding. Finer individual fronds share a mesh; no rig. |
| `palm_trees` | `App Ready USDZ/palm_trees.usdz` | None | 5 / 5 / 0 / 0 | S2 material-group meshes separate crown/trunk regions at USD level; per-tree/frond isolation not established. No rig. |
| `pine_tree` | `App Ready USDZ/pine_tree.usdz` | None | 5 / 5 / 0 / 0 | S2 foliage layers versus trunk have separate mesh/binding regions. No rig; per-branch semantics unverified. |
| `pine_trees` | `App Ready USDZ/pine_trees.usdz` | None | 6 / 6 / 0 / 0 | S2 mesh/material regions exist; grouped foliage/trunks require runtime mapping. No rig; per-tree selector not established. |
| `bamboo` | `App Ready USDZ/bamboo.usdz` | None | 6 / 6 / 0 / 0 | S2 leaf sheets and stem groups are separate material-group meshes; many disconnected pieces per mesh. Per-stalk/per-leaf selectors not exposed by subsets; no rig. |
| `bush` | `App Ready USDZ/bush.usdz` | None | 6 / 6 / 0 / 0 | S2 canopy regions versus low branch geometry separated by meshes/bindings; several crowns share each material-group mesh. No rig. |
| `cacti` | `App Ready USDZ/cacti.usdz` | None | 8 / 8 / 0 / 0 | S2 grouped mesh/binding regions; per-plant and spine semantics pending. No rig. |
| `cactus` | `App Ready USDZ/cactus.usdz` | None | 5 / 5 / 0 / 0 | S2 body, flower and other mesh/binding regions; no independently identified trunk/leaf distinction. No rig; do not infer spikes from a colour alone. |
| `large_mushroom` | `App Ready USDZ/large_mushroom.usdz` | None | 7 / 7 / 0 / 0 | S2 cap, stalk and other mesh/binding regions visible in exact-geometry inspection. No rig; finer cap-decoration controls pending mapping. |
| `mushrooms` | `App Ready USDZ/mushrooms.usdz` | None | 7 / 7 / 0 / 0 | S2 mesh/binding regions in the group; per-mushroom controls not established. No rig. |
| `blacktip_shark` | `App Ready USDZ/black_tip.usdz` | None | 7 / 7 / 5 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `butterflies` | `App Ready USDZ/butterflies.usdz` | None | 11 / 11 / 73 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `dolphins` | `App Ready USDZ/dolphins.usdz` | None | 8 / 8 / 13 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `great_white_shark` | `App Ready USDZ/great_white.usdz` | None | 5 / 5 / 5 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `hammerhead_shark` | `App Ready USDZ/hammerhead.usdz` | None | 6 / 6 / 5 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `jellyfish` | `App Ready USDZ/jelly_fish.usdz` | None | 4 / 4 / 17 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `land_penguins` | `App Ready USDZ/land_penguins.usdz` | None | 12 / 12 / 0 / 0 | S2 penguin/ice mesh/material regions; no rig/clip in the shipped USDZ. Standalone animation history is not evidence of installation. |
| `seal` | `App Ready USDZ/seal.usdz` | None | 10 / 10 / 5 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `swimming_penguins` | `App Ready USDZ/swimming_penguins.usdz` | None | 11 / 11 / 0 / 0 | S2 material regions but no rig/clip in the shipped USDZ. Per-penguin/flipper ownership is not established by those colour groups. |
| `whale_shark` | `App Ready USDZ/whale_shark.usdz` | None | 7 / 7 / 5 / 1 | S2 body/material regions and any listed rig joints; no independently validated limb/individual-creature selector. S4 light-emitting part: none verified. |
| `beach_hut` | `App Ready USDZ/beach_hut.usdz` | None | 7 / 7 / 0 / 0 | S2 thin exterior panels Mesh_6 and Mesh_7 have distinct bindings; geometric window candidates, no emissive shader. Walls/trim are other meshes; no rig. |
| `dock` | `App Ready USDZ/dock.usdz` | None | 10 / 10 / 0 / 0 | S2 lamp-region Mesh_3 and top Mesh_4 have separate bindings; Mesh_3 also includes low deck fixtures. S3 for a lamp-only override of that combined material; identify the intended lens before export. |
| `fence` | `App Ready USDZ/fench.usdz` | None | 6 / 6 / 0 / 0 | S2 mesh/material regions exist (exact paths below); S4 light-emitting target: none verified. No automatic split recommended without a defined visual part. |
| `fishing_shack` | `App Ready USDZ/fishing_shack.usdz` | None | 8 / 8 / 0 / 0 | S2 exterior panel Mesh_6 and two small front details Mesh_7/Mesh_8 are separate; window/fixture semantics need close-view confirmation. No rig/emission. |
| `lighthouse` | `App Ready USDZ/lighthouse.usdz` | None | 7 / 7 / 2 / 1 | S1 SearchBeam: RealityKit Root material 6, confirmed by Bryce in Pass 072B.2. Standalone emissive USD mesh/binding and animated joint. S3 lantern-only glow: Mesh_3/M3 also includes three lower window details. Pilot candidate below. |
| `log_cabin` | `App Ready USDZ/log_cabin.usdz` | None | 6 / 6 / 0 / 0 | S2 window-region Mesh_6/M6 is distinct from wall logs/roof; its two components share a binding. S3 only for individual-window lighting, not both together. No rig. |
| `small_cottage` | `App Ready USDZ/small_cottage.usdz` | None | 5 / 5 / 0 / 0 | S1 window group: RealityKit Root material 4, confirmed by Bryce in Pass 072B.2. Mesh_5/M5 contains three thin wall-mounted window panels; all share binding. S3 only if windows need distinct lighting from one another. No rig. |
| `fishing_boat` | `App Ready USDZ/fishingboat.usdz` | None | 16 / 16 / 0 / 0 | S2 hull/sail/fixture material regions; no lens/window identity established from names or colours. Any rig/clip below must be preserved; runtime selectors pending. |
| `pirate_ship` | `App Ready USDZ/pirate_ship.usdz` | None | 13 / 13 / 2 / 1 | S2 hull/sail/fixture material regions; no lens/window identity established from names or colours. Any rig/clip below must be preserved; runtime selectors pending. |
| `raft` | `App Ready USDZ/raft.usdz` | None | 11 / 11 / 0 / 0 | S2 hull/sail/fixture material regions; no lens/window identity established from names or colours. Any rig/clip below must be preserved; runtime selectors pending. |
| `rowboat` | `App Ready USDZ/rowboat.usdz` | None | 7 / 7 / 2 / 1 | S2 hull/sail/fixture material regions; no lens/window identity established from names or colours. Any rig/clip below must be preserved; runtime selectors pending. |
| `sailboat` | `App Ready USDZ/sailboat.usdz` | None | 12 / 12 / 2 / 1 | S2 hull/sail/fixture material regions; no lens/window identity established from names or colours. Any rig/clip below must be preserved; runtime selectors pending. |
| `campfire` | `App Ready USDZ/campfire.usdz` | None | 12 / 12 / 2 / 1 | S1 flame body Part5/M5 → RealityKit Root 4, inner detail Part6/M6 → Root 5, sparks Part7/M7 → Root 6, confirmed by Bryce in Pass 072B.2; logs/pot/stones remain separate, existing flame rig preserved. |
| `chest` | `App Ready USDZ/chest.usdz` | None | 13 / 13 / 0 / 0 | S2 mesh/material regions exist (exact paths below); S4 light-emitting target: none verified. No automatic split recommended without a defined visual part. |
| `hammock` | `App Ready USDZ/hammock.usdz` | None | 10 / 10 / 4 / 1 | S2 canopy materials (Part2–4), trunks/supports (Part1/6) and hammock/ropes (Part7–10) separate at USD level. Existing sway rig crosses the appropriate groups; preserve weights. |
| `table` | `App Ready USDZ/table.usdz` | None | 13 / 13 / 0 / 0 | S2 mesh/material regions exist (exact paths below); S4 light-emitting target: none verified. No automatic split recommended without a defined visual part. |
| `tent` | `App Ready USDZ/tent.usdz` | None | 12 / 12 / 0 / 0 | S2 mesh/material regions exist (exact paths below); S4 light-emitting target: none verified. No automatic split recommended without a defined visual part. |
| `ancient_stone_ruins` | `App Ready USDZ/ancient_stone_ruins.usdz` | None | 7 / 7 / 0 / 0 | S2 mesh/material regions exist (exact paths below); S4 light-emitting target: none verified. No automatic split recommended without a defined visual part. |
| `watch_tower` | `App Ready USDZ/watch_tower.usdz` | None | 7 / 7 / 0 / 0 | S2 upper platform fixtures Mesh_4/Mesh_5 have their own bindings. Which is a light-emitting lens is not established; do not declare a lamp from yellow alone. No rig/emission. |
| `well` | `App Ready USDZ/well.usdz` | None | 15 / 15 / 0 / 0 | S2 water-region Mesh_13 and highlight Mesh_14 are separate from stone/roof/rope materials. No confirmed lamp/fire; no rig. |
| `windmill` | `App Ready USDZ/windmill.usdz` | None | 7 / 7 / 2 / 1 | S2 sails/framework have existing rig. Mesh_6/M6 is two wall-window regions, separate from walls/sails; per-window independence needs a binding split only if requested. |

## Priority findings and proposed day/night pilot

**Pilot: `lighthouse`, SearchBeam — S1 after Bryce's Pass 072B.2 verification (Root material 6).** Exact mesh `/Asset/SearchRig/SearchBeam` binds exclusively to `/Asset/Looks/SearchBeamMaterial`; its shader has `emissiveColor = (1, 0.82, 0.30)` and opacity `0.16`. This is the only authored emissive input found in all 68 packages. Geometry is a narrow projected cone beginning at the lantern at Y 0.009635, extending to X 0.008, with Z radius 0.00165 (file units). Its 300-second clip `/Asset/SearchRig/lighthouse_search_idle` targets `root/searchBeam`; rotations/scales already drive the search duty cycle. Independent day/night changes must preserve that clock and skeletal visibility, not overwrite its joint scale. The beam already has emission; this audit implements no new glow.

The Lighthouse beam, Campfire's three fire materials and Cottage's window group now have verified runtime selectors listed above. Pass 072B.3 uses only those five mappings; the other import probes remain follow-ups. A *stationary lantern-only* pilot still requires the conditional Claude task below because M3 also covers the lower windows.

**Lighthouse lantern/windows — S3 for lantern-only control.** `/Asset/SearchRig/Mesh_3` has one `/Asset/Looks/M3` binding and no subsets. Its 17-vertex upper lantern component spans Y 0.00904–0.01023, X/Z ±0.00064; three other 8-vertex components occur at Y 0.003417–0.003796, 0.004917–0.005296 and 0.006417–0.006796. Exact-geometry inspection places those on the tower's lower windows. A whole-M3 change therefore affects the lantern and all three windows. A material subset isolating the upper component is sufficient for stationary lantern emission; a new mesh is unnecessary unless separate motion is required. Do not confuse this M3 with the standalone SearchBeam material.

**Campfire — S1 for the three verified fire material groups, finer parts conditional.** `/Asset/FireRig/Part5` → `/Asset/Looks/M5` contains the central tall flame form and two small elevated fragments (three connected components); Y 0.000181–0.001268. `Part6` → `M6` is one small low inner patch, Y 0.000198–0.000220. `Part7` → `M7` has four isolated high spark pieces, Y 0.001350–0.001939. These geometric locations distinguish fire details from the logs, support and pot meshes; none currently has an emissive shader. All three material regions are independent USD selectors; they are not proof that individual sparks survive as entities. Preserve `/Asset/FireRig/campfire_flicker_idle`, skeleton `root/flame`, weights and all static support vertices. S3 only if each spark or the two small M5 fragments need their own material behavior.

**Dock and houses — avoid assigning a light by colour.** Dock `/Asset/Mesh_3` → `M3` combines two upper lamp-region components (Y 0.00372–0.00408) with two low fixtures (Y 0.00176–0.00184); it cannot be globally changed for lamp-only glow. `/Asset/Mesh_4` → `M4` is a separate upper fixture at Y 0.0042–0.00445, but the intended lens versus housing needs close-view confirmation. For a Dock lamp pilot, first identify the emitting faces, then bind just those faces; preserve the deck geometry exactly. Small Cottage `/Asset/Mesh_5` has three thin wall-mounted window panels under one M5 binding, geometrically distinct from walls/roof. Log Cabin `/Asset/Mesh_6` has two analogous window-region components under M6. Small Cottage whole-window-group control is S1 (Root 4); Log Cabin remains S2. Different windows in a group require S3 face bindings only if independently requested. Beach Hut `Mesh_6`/`Mesh_7` and Fishing Shack `Mesh_6` are separate thin exterior panels; target semantics and runtime selectors still require a close-view/import check. Watch Tower's gold upper fixtures are not established emitters merely because their material is gold.

**Water — all seven exact shipped packages, not archived stills.**

- `calm_low_level_water`: one `/calm_low_level_water/WaveRig/OpenSCAD_Model_0_0_Color_1` water mesh, one material, 50-joint rig. No separate foam/bubble part exists. A surface/base/rim-specific material behavior would need face bindings; a second mesh is not justified for a whole-water lighting change.
- `shallow_lagoon_ripples`: `/shallow_lagoon_ripples/LagoonRig/LagoonSurface` and `SoftRipples` bind to different materials. Surface versus ripple control is S2; there are 103 rig joints. Raw ripple vertices near Y/Z zero are not evidence that the visible ripples are missing.
- `high_tide_ocean_swell` and `choppy_storm_seas`: `StormSurface` versus `Whitecaps` are separate meshes/bindings under their respective rigs (full paths below), 95 joints each. No water-versus-foam remodeling is justified. Surface/base/wave regions *within* StormSurface have one binding/no subsets, so independent tint/emission there would require a finer material split, preserving skin weights.
- `boiling_magical_springs`: separate `PondBase`, `RaisedPool`, `GrowingBubbles`, `PopRipples`, `BurstDroplets`; the three detail meshes share `mat_1_1_Color_1`. RaisedPool is a distinct sheet/disc spanning Y 2.5–3.5, not the slab bottom. Shared detail material can be copied per preserved runtime mesh; no automatic Claude split. Keep its 61-joint bubble rig and raised waterline.
- `swampy_green_bubbling_water`: `SwampSurface` differs from `SoftRipples`, `OriginalSubsurface`, `GasBubbles`, `PopRings`; those four details share `mat_1_1_Color_1`. OriginalSubsurface extends below Y zero (down to −0.847759), so do not move it to 'repair' the separation. Preserve 102 joints and bubble/ring timing.
- `turquoise_river`: three material-bound meshes; the slab spans Y 0–2, upper stream/streak regions Y 2–3.5 and 2.1376–3.1467. No skeleton/clip or subsets. Geometry separates regions but the labels `Color_1`/`Color_2` alone do not identify a particular fleck as foam; further semantic inspection is pending.

**Foliage — mesh identity and material identity differ.** Tree's two meshes separate low trunk geometry (authored Z −0.25–7.1509) and elevated canopy (Z 7.1193–14.1630), matching exact-geometry views and separate bindings. Tree Cluster's alternating eight meshes separate four corresponding trunks/crowns but reuse two material bindings. Flowers has ten triples of stem/petal/centre meshes, not one merged flower mesh; the same three bindings repeat. Grass has ten clump meshes, each with three disconnected pieces and a shared material, plus an existing 31-joint rig. None of these proves a material array slot is stable after ModelEntity import. Palm fronds versus trunk regions already differ by mesh/binding; Bamboo has leaf sheets and stems distributed across six meshes with many components. Prefer existing mesh/rig controls before proposing new separation. If per-leaf/per-blade emission is eventually needed, current connected pieces are not selectors; a face-binding subset may be sufficient. No such feature was requested or implemented here.

## App-path findings and Codex handoff

Current `Model.swift` uses `try await ModelEntity(contentsOf:)` through Deferred/Future (PR #70), not the deprecated loader named in older AGENTS import-gate prose. `makePlacementEntity` recursively clones that ModelEntity and applies the prepared root transform. `ARViewContainer` restoration also recursively clones the cached source; playback uses root `availableAnimations`. The five pilot mappings above are now device-verified; other per-part mappings remain unaudited. `ModelEntity` import may flatten geometry/material regions; a surviving clip or a working scene light is not proof that a USD material path is an entity selector.

The three pilot isolation probes below were subsequently reported passed by Bryce in 072B.2. Codex follow-ups remain for one foam tile, Tree canopy and other house window groups; preserve the same evidence standard:

1. Use the exact manifest URL and actual default loader. Dump entity hierarchy, ModelComponent mesh/material slot counts and discoverable clips on the loaded template. Record resource/part information if names collapse; do not invent slots from USD material numbering.
2. Repeat on `makePlacementEntity` clones registered directly beneath build-root. With a reversible Debug-only material override in a follow-up pass, isolate one part on one copy; verify other parts and a second copy remain unchanged. Dump exact selectors after catalog rotation/normalization, not only on a separately imported Entity.
3. Save/Clear/Restore through the existing app path; repeat isolation on a restored instance. Verify independent editing, clip playback/pause and unchanged instance transforms. Record iPhone/iOS/build and visible evidence.
4. If the app path flattens a needed region, compare a minimal alternate Entity loader only to isolate import loss. This is a Codex import question; do not ask Claude to remodel an already separate export until the cause is established.

No production loader change or glow implementation belongs to this audit. If these checks cannot run, keep S2; never silently promote it to S1.

## Claude handoff — conditional minimal asset tasks

No bulk remodeling request is justified. Source provenance must be established first; editable sources outside this repo were not supplied.

| Asset ID | Target and smallest proposed change | Trigger | Required preservation checks |
| --- | --- | --- | --- |
| `lighthouse` | Give the upper lantern component of Mesh_3 a distinct face-material binding (leave the three lower windows on M3). Do not rebuild SearchBeam. | Only for a stationary lantern-only day/night pilot; not needed for the existing SearchBeam candidate. | Appearance/rest triangles; original Y-up metre scale; root origin; base contact; all SearchRig weights/joints and 300-s search rotation/visibility; saved-placement bounds/normalization. |
| `dock` | After visually identifying the lens, bind only its faces separately from the low M3 deck fixtures; retain mesh if stationary. | Only if lamp-only glow is chosen and the selected lens is in the combined region. | Appearance/scale/origin, deck contact and exact support triangles/waterline behavior; no authored animation exists now. Do not move posts/planks or alter deck collision selection. |
| `small_cottage` / `log_cabin` | Distinct material bindings for individual window-panel components in Mesh_5 / Mesh_6; separate meshes unnecessary for stationary windows. | Only if windows must react differently from each other; entire window-group control already has a separate USD binding. | Appearance, scale, original root origin and ground contact; no current clip/rig. Preserve placement bounds and every saved-instance scale/transform assumption. |
| `high_tide_ocean_swell` / `choppy_storm_seas` | Distinct face binding within StormSurface for the specifically requested wave-versus-base region; retain existing Whitecaps. | Only for finer surface-region lighting; water/whitecap separation already exists. | Appearance, scale, origin, original base contact/waterline; all 95 joints, vertex weights, loop duration/phase and surface silhouette. Do not remodel to solve a loader problem. |

These tasks are recommendations, not authorization to replace live binaries. Bryce handles live USDZ/PNG changes per onboarding; Claude supplies editable source/export/preview; Codex owns runtime selection and integration.

## Reproduction and validation

Inspection requires Python 3 and `usd-core==26.11`. Install in a task-local environment if needed. Actual host commands (outputs outside tracked files):

```sh
python3 -m pip install --target /workspace/work/usd-audit-deps usd-core==26.11
PYTHONPATH=/workspace/work/usd-audit-deps python3 Scripts/audit_asset_parts.py > /workspace/work/asset-parts.json 2> /workspace/work/asset-parts-warnings.txt
python3 Scripts/validate_assets.py
git diff --check
```

The initial sandboxed package install could not reach the proxy; the permitted escalated install succeeded. OpenUSD inspection completed with **68/68, zero inspection errors**. It reported **80 bound mesh prims across 11 older assets** without an applied MaterialBindingAPI schema (`floating_island`, `forest_island`, `lagoon_island`, `rocky_island`, `sandy_beach_island`, `snow_island`, `volcano_island`, `rock`, `rock_cluster`, `coral`, `turquoise_river`): resolved bindings are recorded, but these warnings are not runtime compatibility proof or grounds for editing assets here. No authored face subsets were found. A first script iteration mishandled absent skin primvars; that was corrected with validity guards and all 68 packages were re-inspected.

Temporary geometric views read the same Stage meshes and bound materials through OpenUSD/Matplotlib, with no exported/re-saved USD layers or tracked images. They do not simulate the app's renderer or apply UsdSkel playback. All semantic claims above are constrained accordingly. The JSON also contains exact connected-component bounds, shaders, time-sampled attributes and joint lists for deeper reproduction.

Asset validator: **68 entries / 68 models passed**, referenced PNG decode succeeded and no live unresolved LFS pointers. `git diff --check` passed. Xcode/RealityKit/Simulator/iPhone unavailable; **zero app-loader/placed-instance/restored-instance part selectors verified by that original host run**; the five later user-verified mappings are explicitly recorded above, and no Apple test/build result claimed. Before handoff, compare binary/manifest paths against the reviewed commit; only report/script changes are permitted.

## Exact shipped-package evidence index

For each entry: full SHA-256; stage axes/units; mesh → resolved material binding (no presumed runtime slot), vertex/face/component counts and skin data; rig/clip relationships. All material paths are USD identifiers. `skin=yes` means both joint primvars were present, not that runtime animation was tested. Zero face subsets applies to every entry. A declared but unused material is not an actionable selector.

<details>
<summary>floating_island — 4 meshes</summary>

Shipped `App Ready USDZ/floating_island.usdz`; SHA-256 `f03e9246cee9f076923209767c1cbf81508eaf16793338b863743a1775df1d25`. Default prim `/Root`, Z-up, 0.001 m/unit.

- `/Root/OpenSCAD_Model_Color_1_1` → `/Looks/Color_1`; 102 vertices / 37 faces / 79 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_2_1` → `/Looks/Color_2`; 102 vertices / 100 faces / 39 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_3_1` → `/Looks/Color_3`; 102 vertices / 24 faces / 87 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_4_1` → `/Looks/Color_4`; 102 vertices / 23 faces / 87 connected pieces; skin=no.

</details>

<details>
<summary>forest_island — 4 meshes</summary>

Shipped `App Ready USDZ/forest_island.usdz`; SHA-256 `663b8aa4c9e782912a710f0110e36493c92ba412403c7d748d3555c7c3261e9c`. Default prim `/Root`, Z-up, 0.001 m/unit.

- `/Root/OpenSCAD_Model_Color_1_1` → `/Looks/Color_1`; 97 vertices / 59 faces / 51 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_2_1` → `/Looks/Color_2`; 97 vertices / 76 faces / 42 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_3_1` → `/Looks/Color_3`; 97 vertices / 39 faces / 68 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_4_1` → `/Looks/Color_4`; 97 vertices / 16 faces / 86 connected pieces; skin=no.

</details>

<details>
<summary>lagoon_island — 3 meshes</summary>

Shipped `App Ready USDZ/lagoon_island.usdz`; SHA-256 `8a27c3d64f8fd6387a98dbef00c7f72e6fabc0a2beffe35d523b9b83687de247`. Default prim `/Root`, Z-up, 0.001 m/unit.

- `/Root/OpenSCAD_Model_Color_1_1` → `/Looks/Color_1`; 89 vertices / 29 faces / 69 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_2_1` → `/Looks/Color_2`; 89 vertices / 77 faces / 44 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_3_1` → `/Looks/Color_3`; 89 vertices / 68 faces / 45 connected pieces; skin=no.

</details>

<details>
<summary>rocky_island — 3 meshes</summary>

Shipped `App Ready USDZ/rocky_island.usdz`; SHA-256 `163cc74303619f209293d412f805415b546563fbd0d9c29471b997615e559950`. Default prim `/Root`, Z-up, 0.001 m/unit.

- `/Root/OpenSCAD_Model_Color_1_1` → `/Looks/Color_1`; 84 vertices / 89 faces / 27 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_2_1` → `/Looks/Color_2`; 84 vertices / 32 faces / 59 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_3_1` → `/Looks/Color_3`; 84 vertices / 43 faces / 58 connected pieces; skin=no.

</details>

<details>
<summary>sandy_beach_island — 3 meshes</summary>

Shipped `App Ready USDZ/sandy_beach_island.usdz`; SHA-256 `71fe807c32f41ca3650fd287b6f6d40766aaa3efbc007092e2c269826a20425c`. Default prim `/Root`, Z-up, 0.001 m/unit.

- `/Root/OpenSCAD_Model_Color_1_1` → `/Looks/Color_1`; 132 vertices / 141 faces / 50 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_2_1` → `/Looks/Color_2`; 132 vertices / 94 faces / 76 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_3_1` → `/Looks/Color_3`; 132 vertices / 25 faces / 115 connected pieces; skin=no.

</details>

<details>
<summary>snow_island — 4 meshes</summary>

Shipped `App Ready USDZ/snow_island.usdz`; SHA-256 `f9763683b8c51f9718a928f80595ed3cc3187727fc08df3b0ceda5a170263548`. Default prim `/Root`, Z-up, 0.001 m/unit.

- `/Root/OpenSCAD_Model_Color_1_1` → `/Looks/Color_1`; 118 vertices / 47 faces / 86 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_2_1` → `/Looks/Color_2`; 118 vertices / 34 faces / 93 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_3_1` → `/Looks/Color_3`; 118 vertices / 81 faces / 57 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_4_1` → `/Looks/Color_4`; 118 vertices / 70 faces / 63 connected pieces; skin=no.

</details>

<details>
<summary>volcano_island — 5 meshes</summary>

Shipped `App Ready USDZ/volcano_island.usdz`; SHA-256 `21bb0b39c4e22f0abb5a45ee64fdae875cff8fc470c5d734079e4b270f26cc3e`. Default prim `/Root`, Z-up, 0.001 m/unit.

- `/Root/OpenSCAD_Model_Color_1_1` → `/Looks/Color_1`; 106 vertices / 29 faces / 82 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_2_1` → `/Looks/Color_2`; 106 vertices / 28 faces / 83 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_3_1` → `/Looks/Color_3`; 106 vertices / 38 faces / 78 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_4_1` → `/Looks/Color_4`; 106 vertices / 46 faces / 74 connected pieces; skin=no.
- `/Root/OpenSCAD_Model_Color_5_1` → `/Looks/Color_5`; 106 vertices / 59 faces / 65 connected pieces; skin=no.

</details>

<details>
<summary>tree — 2 meshes</summary>

Shipped `App Ready USDZ/tree.usdz`; SHA-256 `54eab989d52bd304bba57f0410843d6c2d63a26ea06ae9f9225b164748080644`. Default prim `/Tree`, Z-up, 0.001 m/unit.

- `/Tree/WindRig/Mesh_001_Tree_OpenSCAD_Model_1_1` → `/Looks/Mat_1_1_Color_1`; 94 vertices / 162 faces / 1 connected pieces; skin=yes.
- `/Tree/WindRig/Mesh_002_Tree_OpenSCAD_Model_1_2` → `/Looks/Mat_1_2_Color_2`; 269 vertices / 512 faces / 1 connected pieces; skin=yes.

Skeleton `/Tree/WindRig/Skeleton`: 2 joints; animation source `/Tree/WindRig/tree_canopy_wind_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Tree/WindRig/tree_canopy_wind_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>

<details>
<summary>tree_cluster — 8 meshes</summary>

Shipped `App Ready USDZ/tree_cluster.usdz`; SHA-256 `743552361680decc0daf9a4c6968b0d552bf360b092f31b685672061627d746d`. Default prim `/TREE_CLUSTER`, Z-up, 0.001 m/unit.

- `/TREE_CLUSTER/WindRig/Mesh_001_TREE_CLUSTER_OpenSCAD_Model_1_1_1` → `/Looks/Mat_1_1_Color_1`; 94 vertices / 162 faces / 1 connected pieces; skin=yes.
- `/TREE_CLUSTER/WindRig/Mesh_002_TREE_CLUSTER_OpenSCAD_Model_1_1_2` → `/Looks/Mat_1_2_Color_2`; 269 vertices / 512 faces / 1 connected pieces; skin=yes.
- `/TREE_CLUSTER/WindRig/Mesh_003_TREE_CLUSTER_OpenSCAD_Model_2_1_1` → `/Looks/Mat_1_1_Color_1`; 94 vertices / 162 faces / 1 connected pieces; skin=yes.
- `/TREE_CLUSTER/WindRig/Mesh_004_TREE_CLUSTER_OpenSCAD_Model_2_1_2` → `/Looks/Mat_1_2_Color_2`; 269 vertices / 512 faces / 1 connected pieces; skin=yes.
- `/TREE_CLUSTER/WindRig/Mesh_005_TREE_CLUSTER_OpenSCAD_Model_3_1_1` → `/Looks/Mat_1_1_Color_1`; 94 vertices / 162 faces / 1 connected pieces; skin=yes.
- `/TREE_CLUSTER/WindRig/Mesh_006_TREE_CLUSTER_OpenSCAD_Model_3_1_2` → `/Looks/Mat_1_2_Color_2`; 269 vertices / 512 faces / 1 connected pieces; skin=yes.
- `/TREE_CLUSTER/WindRig/Mesh_007_TREE_CLUSTER_OpenSCAD_Model_4_1_1` → `/Looks/Mat_1_1_Color_1`; 94 vertices / 162 faces / 1 connected pieces; skin=yes.
- `/TREE_CLUSTER/WindRig/Mesh_008_TREE_CLUSTER_OpenSCAD_Model_4_1_2` → `/Looks/Mat_1_2_Color_2`; 269 vertices / 512 faces / 1 connected pieces; skin=yes.

Skeleton `/TREE_CLUSTER/WindRig/Skeleton`: 5 joints; animation source `/TREE_CLUSTER/WindRig/tree_cluster_canopy_wind_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/TREE_CLUSTER/WindRig/tree_cluster_canopy_wind_idle`; stage time 0–288 at 24 time codes/s (12 s).

Shared bindings: `/Looks/Mat_1_1_Color_1` on 4 meshes; `/Looks/Mat_1_2_Color_2` on 4 meshes.

</details>

<details>
<summary>rock — 1 meshes</summary>

Shipped `App Ready USDZ/rock.usdz`; SHA-256 `e888d55baba8e9394942d6dbd7fd0c613ab47fcfc38f2eac8fb3a51ecb37fb3b`. Default prim `/Rock`, Z-up, 0.001 m/unit.

- `/Rock/Mesh_001_Rock_OpenSCAD_Model_1_1` → `/Looks/Mat_1_1_Color_1`; 65 vertices / 122 faces / 2 connected pieces; skin=no.

</details>

<details>
<summary>rock_cluster — 10 meshes</summary>

Shipped `App Ready USDZ/rock_cluster.usdz`; SHA-256 `97470231d174d9a3f939b6d64fe713e717ea5fcb90b84be19f908de3b32da723`. Default prim `/ROCK_CLUSTER`, Z-up, 0.001 m/unit.

- `/ROCK_CLUSTER/Mesh_001_ROCK_CLUSTER_OpenSCAD_Model_1_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.
- `/ROCK_CLUSTER/Mesh_002_ROCK_CLUSTER_OpenSCAD_Model_2_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.
- `/ROCK_CLUSTER/Mesh_003_ROCK_CLUSTER_OpenSCAD_Model_3_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.
- `/ROCK_CLUSTER/Mesh_004_ROCK_CLUSTER_OpenSCAD_Model_4_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.
- `/ROCK_CLUSTER/Mesh_005_ROCK_CLUSTER_OpenSCAD_Model_5_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.
- `/ROCK_CLUSTER/Mesh_006_ROCK_CLUSTER_OpenSCAD_Model_6_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.
- `/ROCK_CLUSTER/Mesh_007_ROCK_CLUSTER_OpenSCAD_Model_7_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.
- `/ROCK_CLUSTER/Mesh_008_ROCK_CLUSTER_OpenSCAD_Model_8_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.
- `/ROCK_CLUSTER/Mesh_009_ROCK_CLUSTER_OpenSCAD_Model_9_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.
- `/ROCK_CLUSTER/Mesh_010_ROCK_CLUSTER_OpenSCAD_Model_10_1_1` → `/Looks/Mat_1_1_Color_1`; 15 vertices / 26 faces / 1 connected pieces; skin=no.

Shared bindings: `/Looks/Mat_1_1_Color_1` on 10 meshes.

</details>

<details>
<summary>grass — 10 meshes</summary>

Shipped `App Ready USDZ/grass.usdz`; SHA-256 `5a609f4b8dd4f04004ed6af95aafb4a163493be79e63fc6f70850f76758349b0`. Default prim `/Grass`, Z-up, 0.001 m/unit.

- `/Grass/WindRig/Mesh_001_Grass_OpenSCAD_Model_1_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.
- `/Grass/WindRig/Mesh_002_Grass_OpenSCAD_Model_2_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.
- `/Grass/WindRig/Mesh_003_Grass_OpenSCAD_Model_3_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.
- `/Grass/WindRig/Mesh_004_Grass_OpenSCAD_Model_4_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.
- `/Grass/WindRig/Mesh_005_Grass_OpenSCAD_Model_5_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.
- `/Grass/WindRig/Mesh_006_Grass_OpenSCAD_Model_6_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.
- `/Grass/WindRig/Mesh_007_Grass_OpenSCAD_Model_7_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.
- `/Grass/WindRig/Mesh_008_Grass_OpenSCAD_Model_8_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.
- `/Grass/WindRig/Mesh_009_Grass_OpenSCAD_Model_9_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.
- `/Grass/WindRig/Mesh_010_Grass_OpenSCAD_Model_10_1_1` → `/Looks/Mat_1_1_Color_1`; 33 vertices / 54 faces / 3 connected pieces; skin=yes.

Skeleton `/Grass/WindRig/Skeleton`: 31 joints; animation source `/Grass/WindRig/grass_wind_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Grass/WindRig/grass_wind_idle`; stage time 0–192 at 24 time codes/s (8 s).

Shared bindings: `/Looks/Mat_1_1_Color_1` on 10 meshes.

</details>

<details>
<summary>flowers — 30 meshes</summary>

Shipped `App Ready USDZ/flowers.usdz`; SHA-256 `1bad5babc9c47dd583e30b4a8ca405f80fb1fd6df20ecee86afd3e87e72a6e24`. Default prim `/Flowers`, Z-up, 0.001 m/unit.

- `/Flowers/WindRig/Mesh_001_Flowers_OpenSCAD_Model_1_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_002_Flowers_OpenSCAD_Model_1_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_003_Flowers_OpenSCAD_Model_1_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_004_Flowers_OpenSCAD_Model_2_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_005_Flowers_OpenSCAD_Model_2_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_006_Flowers_OpenSCAD_Model_2_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_007_Flowers_OpenSCAD_Model_3_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_008_Flowers_OpenSCAD_Model_3_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_009_Flowers_OpenSCAD_Model_3_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_010_Flowers_OpenSCAD_Model_4_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_011_Flowers_OpenSCAD_Model_4_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_012_Flowers_OpenSCAD_Model_4_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_013_Flowers_OpenSCAD_Model_5_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_014_Flowers_OpenSCAD_Model_5_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_015_Flowers_OpenSCAD_Model_5_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_016_Flowers_OpenSCAD_Model_6_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_017_Flowers_OpenSCAD_Model_6_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_018_Flowers_OpenSCAD_Model_6_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_019_Flowers_OpenSCAD_Model_7_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_020_Flowers_OpenSCAD_Model_7_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_021_Flowers_OpenSCAD_Model_7_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_022_Flowers_OpenSCAD_Model_8_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_023_Flowers_OpenSCAD_Model_8_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_024_Flowers_OpenSCAD_Model_8_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_025_Flowers_OpenSCAD_Model_9_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_026_Flowers_OpenSCAD_Model_9_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_027_Flowers_OpenSCAD_Model_9_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_028_Flowers_OpenSCAD_Model_10_1_1` → `/Looks/Mat_1_1_Color_1`; 24 vertices / 30 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_029_Flowers_OpenSCAD_Model_10_1_2` → `/Looks/Mat_1_2_Color_2`; 72 vertices / 117 faces / 3 connected pieces; skin=yes.
- `/Flowers/WindRig/Mesh_030_Flowers_OpenSCAD_Model_10_1_3` → `/Looks/Mat_1_3_Color_3`; 30 vertices / 39 faces / 3 connected pieces; skin=yes.

Skeleton `/Flowers/WindRig/Skeleton`: 31 joints; animation source `/Flowers/WindRig/flowers_wind_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Flowers/WindRig/flowers_wind_idle`; stage time 0–192 at 24 time codes/s (8 s).

Shared bindings: `/Looks/Mat_1_1_Color_1` on 10 meshes; `/Looks/Mat_1_2_Color_2` on 10 meshes; `/Looks/Mat_1_3_Color_3` on 10 meshes.

</details>

<details>
<summary>coral — 40 meshes</summary>

Shipped `App Ready USDZ/coral.usdz`; SHA-256 `5165fd93301dbb72b2986d2c8f7fdf6134a46242aa5a588611e8e140d93592d0`. Default prim `/Coral`, Z-up, 0.001 m/unit.

- `/Coral/Mesh_001_Coral_OpenSCAD_Model_1_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_002_Coral_OpenSCAD_Model_1_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_003_Coral_OpenSCAD_Model_1_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_004_Coral_OpenSCAD_Model_1_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_005_Coral_OpenSCAD_Model_2_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_006_Coral_OpenSCAD_Model_2_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_007_Coral_OpenSCAD_Model_2_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_008_Coral_OpenSCAD_Model_2_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_009_Coral_OpenSCAD_Model_3_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_010_Coral_OpenSCAD_Model_3_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_011_Coral_OpenSCAD_Model_3_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_012_Coral_OpenSCAD_Model_3_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_013_Coral_OpenSCAD_Model_4_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_014_Coral_OpenSCAD_Model_4_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_015_Coral_OpenSCAD_Model_4_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_016_Coral_OpenSCAD_Model_4_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_017_Coral_OpenSCAD_Model_5_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_018_Coral_OpenSCAD_Model_5_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_019_Coral_OpenSCAD_Model_5_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_020_Coral_OpenSCAD_Model_5_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_021_Coral_OpenSCAD_Model_6_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_022_Coral_OpenSCAD_Model_6_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_023_Coral_OpenSCAD_Model_6_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_024_Coral_OpenSCAD_Model_6_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_025_Coral_OpenSCAD_Model_7_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_026_Coral_OpenSCAD_Model_7_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_027_Coral_OpenSCAD_Model_7_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_028_Coral_OpenSCAD_Model_7_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_029_Coral_OpenSCAD_Model_8_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_030_Coral_OpenSCAD_Model_8_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_031_Coral_OpenSCAD_Model_8_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_032_Coral_OpenSCAD_Model_8_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_033_Coral_OpenSCAD_Model_9_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_034_Coral_OpenSCAD_Model_9_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_035_Coral_OpenSCAD_Model_9_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_036_Coral_OpenSCAD_Model_9_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_037_Coral_OpenSCAD_Model_10_1_1` → `/Looks/Mat_1_1_Color_1`; 56 vertices / 83 faces / 3 connected pieces; skin=no.
- `/Coral/Mesh_038_Coral_OpenSCAD_Model_10_1_2` → `/Looks/Mat_1_2_Color_2`; 48 vertices / 78 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_039_Coral_OpenSCAD_Model_10_1_3` → `/Looks/Mat_1_3_Color_3`; 69 vertices / 99 faces / 1 connected pieces; skin=no.
- `/Coral/Mesh_040_Coral_OpenSCAD_Model_10_1_4` → `/Looks/Mat_1_4_Color_4`; 20 vertices / 32 faces / 1 connected pieces; skin=no.

Shared bindings: `/Looks/Mat_1_1_Color_1` on 10 meshes; `/Looks/Mat_1_2_Color_2` on 10 meshes; `/Looks/Mat_1_3_Color_3` on 10 meshes; `/Looks/Mat_1_4_Color_4` on 10 meshes.

</details>

<details>
<summary>birds — 3 meshes</summary>

Shipped `App Ready USDZ/birds.usdz`; SHA-256 `de320b04ae3505baf611ed8539f6e380c9f4f806e660afc80d0f8a0bdba546b6`. Default prim `/Asset_birds`, Z-up, 0.001 m/unit.

- `/Asset_birds/FlightRig/Mesh_1_1_1` → `/Looks/Mat_1_1_Color_1`; 668 vertices / 1021 faces / 7 connected pieces; skin=yes.
- `/Asset_birds/FlightRig/Mesh_2_1_2` → `/Looks/Mat_1_2_Color_2`; 2067 vertices / 689 faces / 689 connected pieces; skin=yes.
- `/Asset_birds/FlightRig/Mesh_3_1_3` → `/Looks/Mat_1_3_Color_3`; 70 vertices / 84 faces / 7 connected pieces; skin=yes.

Skeleton `/Asset_birds/FlightRig/Skeleton`: 22 joints; animation source `/Asset_birds/FlightRig/birds_flight_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset_birds/FlightRig/birds_flight_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>

<details>
<summary>crabs — 2 meshes</summary>

Shipped `App Ready USDZ/crabs.usdz`; SHA-256 `ca5e6f5cc88e00ae5aff563daaab5a6ca4146039bcbf1e91ee9a9510bfad8087`. Default prim `/Asset_crabs`, Z-up, 0.001 m/unit.

- `/Asset_crabs/ClawRig/Mesh_1_1_1` → `/Looks/Mat_1_1_Color_1`; 720 vertices / 1415 faces / 5 connected pieces; skin=yes.
- `/Asset_crabs/ClawRig/Mesh_2_1_2` → `/Looks/Mat_1_2_Color_2`; 180 vertices / 295 faces / 10 connected pieces; skin=yes.

Skeleton `/Asset_crabs/ClawRig/Skeleton`: 16 joints; animation source `/Asset_crabs/ClawRig/crabs_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset_crabs/ClawRig/crabs_idle`; stage time 0–192 at 24 time codes/s (8 s).

</details>

<details>
<summary>fish — 2 meshes</summary>

Shipped `App Ready USDZ/fish.usdz`; SHA-256 `26b09c907549a9f33c930006f4c7a1c923849d676845fb8c8573712dbab8302d`. Default prim `/Asset_fish`, Z-up, 0.001 m/unit.

- `/Asset_fish/SwimRig/Mesh_1_1_1` → `/Looks/Mat_1_1_Color_1`; 2379 vertices / 793 faces / 793 connected pieces; skin=yes.
- `/Asset_fish/SwimRig/Mesh_2_1_2` → `/Looks/Mat_1_2_Color_2`; 2355 vertices / 785 faces / 785 connected pieces; skin=yes.

Skeleton `/Asset_fish/SwimRig/Skeleton`: 25 joints; animation source `/Asset_fish/SwimRig/fish_swim_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset_fish/SwimRig/fish_swim_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>

<details>
<summary>manta — 2 meshes</summary>

Shipped `App Ready USDZ/manta.usdz`; SHA-256 `2cb9badb6bafeb07b1d72580ee11d03cdf6d9f2de884921100950b5224048cf0`. Default prim `/Asset_manta`, Z-up, 0.001 m/unit.

- `/Asset_manta/SwimRig/Mesh_1_1_1` → `/Looks/Mat_1_1_Color_1`; 184 vertices / 323 faces / 1 connected pieces; skin=yes.
- `/Asset_manta/SwimRig/Mesh_2_1_2` → `/Looks/Mat_1_2_Color_2`; 58 vertices / 69 faces / 3 connected pieces; skin=yes.

Skeleton `/Asset_manta/SwimRig/Skeleton`: 5 joints; animation source `/Asset_manta/SwimRig/manta_figure_eight_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset_manta/SwimRig/manta_figure_eight_idle`; stage time 0–960 at 24 time codes/s (40 s).

</details>

<details>
<summary>turtle — 2 meshes</summary>

Shipped `App Ready USDZ/turtle.usdz`; SHA-256 `c00ee486f8513bce362df5c60e416237719e3f0f7ff3b9f837c6af8ed55046b2`. Default prim `/Asset_turtle`, Z-up, 0.001 m/unit.

- `/Asset_turtle/SwimRig/Mesh_1_1_1` → `/Looks/Mat_1_1_Color_1`; 167 vertices / 222 faces / 12 connected pieces; skin=yes.
- `/Asset_turtle/SwimRig/Mesh_2_1_2` → `/Looks/Mat_1_2_Color_2`; 131 vertices / 194 faces / 1 connected pieces; skin=yes.

Skeleton `/Asset_turtle/SwimRig/Skeleton`: 6 joints; animation source `/Asset_turtle/SwimRig/turtle_peaceful_swim`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset_turtle/SwimRig/turtle_peaceful_swim`; stage time 0–960 at 24 time codes/s (40 s).

</details>

<details>
<summary>whale — 3 meshes</summary>

Shipped `App Ready USDZ/whale.usdz`; SHA-256 `1f8a585b249ce8b263491c2c7db8053cff1ba3314690c4f52405741ba8676af1`. Default prim `/Asset_whale`, Z-up, 0.001 m/unit.

- `/Asset_whale/SwimRig/Mesh_1_1_1` → `/Looks/Mat_1_1_Color_1`; 190 vertices / 353 faces / 1 connected pieces; skin=yes.
- `/Asset_whale/SwimRig/Mesh_2_1_2` → `/Looks/Mat_1_2_Color_2`; 33 vertices / 33 faces / 3 connected pieces; skin=yes.
- `/Asset_whale/SwimRig/Mesh_3_1_3` → `/Looks/Mat_1_3_Color_3`; 16 vertices / 20 faces / 2 connected pieces; skin=yes.

Skeleton `/Asset_whale/SwimRig/Skeleton`: 5 joints; animation source `/Asset_whale/SwimRig/whale_dive_return_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset_whale/SwimRig/whale_dive_return_idle`; stage time 0–1200 at 24 time codes/s (50 s).

</details>

<details>
<summary>calm_low_level_water — 1 meshes</summary>

Shipped `App Ready USDZ/calm_low_level_water.usdz`; SHA-256 `227b22c70d96431d76910f7cd7426e21412404f49efc0bb646b4faa62ee90c4a`. Default prim `/calm_low_level_water`, Y-up, 1 m/unit.

- `/calm_low_level_water/WaveRig/OpenSCAD_Model_0_0_Color_1` → `/Looks/mat_1_1_Color_1`; 1177 vertices / 2302 faces / 1 connected pieces; skin=yes.

Skeleton `/calm_low_level_water/WaveRig/Skeleton`: 50 joints; animation source `/calm_low_level_water/WaveRig/calm_low_level_water_wave_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/calm_low_level_water/WaveRig/calm_low_level_water_wave_idle`; stage time 0–144 at 24 time codes/s (6 s).

</details>

<details>
<summary>shallow_lagoon_ripples — 2 meshes</summary>

Shipped `App Ready USDZ/shallow_lagoon_ripples.usdz`; SHA-256 `8afcdcda6249d01c0afbf6ff844c085490535750087f7be85fd390cd1bcd3548`. Default prim `/shallow_lagoon_ripples`, Y-up, 1 m/unit.

- `/shallow_lagoon_ripples/LagoonRig/LagoonSurface` → `/Looks/mat_1_2_Color_2`; 1361 vertices / 2590 faces / 41 connected pieces; skin=yes.
- `/shallow_lagoon_ripples/LagoonRig/SoftRipples` → `/Looks/mat_1_1_Color_1`; 42 vertices / 36 faces / 3 connected pieces; skin=yes.

Skeleton `/shallow_lagoon_ripples/LagoonRig/Skeleton`: 103 joints; animation source `/shallow_lagoon_ripples/LagoonRig/shallow_lagoon_ripples_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/shallow_lagoon_ripples/LagoonRig/shallow_lagoon_ripples_idle`; stage time 0–336 at 24 time codes/s (14 s).

</details>

<details>
<summary>high_tide_ocean_swell — 2 meshes</summary>

Shipped `App Ready USDZ/high_tide_ocean_swell.usdz`; SHA-256 `1f10771839eda5894905899d6d2add5b4b4b1cf6ccc13721a1b80bc6dfdaf354`. Default prim `/high_tide_ocean_swell`, Y-up, 1 m/unit.

- `/high_tide_ocean_swell/HighTideRig/StormSurface` → `/Looks/mat_1_3_Color_3`; 1329 vertices / 2590 faces / 9 connected pieces; skin=yes.
- `/high_tide_ocean_swell/HighTideRig/Whitecaps` → `/Looks/mat_1_2_Color_2`; 90 vertices / 80 faces / 5 connected pieces; skin=yes.

Skeleton `/high_tide_ocean_swell/HighTideRig/Skeleton`: 95 joints; animation source `/high_tide_ocean_swell/HighTideRig/high_tide_ocean_swell_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/high_tide_ocean_swell/HighTideRig/high_tide_ocean_swell_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>

<details>
<summary>choppy_storm_seas — 2 meshes</summary>

Shipped `App Ready USDZ/choppy_storm_seas.usdz`; SHA-256 `320dea27911a8fe3b50b5326fa8ba60e1857f238b88bd7c1e41bf4733465ed83`. Default prim `/choppy_storm_seas`, Y-up, 1 m/unit.

- `/choppy_storm_seas/RollingSeaRig/StormSurface` → `/Looks/mat_1_3_Color_3`; 1355 vertices / 2590 faces / 35 connected pieces; skin=yes.
- `/choppy_storm_seas/RollingSeaRig/Whitecaps` → `/Looks/mat_1_2_Color_2`; 90 vertices / 80 faces / 5 connected pieces; skin=yes.

Skeleton `/choppy_storm_seas/RollingSeaRig/Skeleton`: 95 joints; animation source `/choppy_storm_seas/RollingSeaRig/choppy_storm_seas_rolling_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/choppy_storm_seas/RollingSeaRig/choppy_storm_seas_rolling_idle`; stage time 0–144 at 24 time codes/s (6 s).

</details>

<details>
<summary>boiling_magical_springs — 5 meshes</summary>

Shipped `App Ready USDZ/boiling_magical_springs.usdz`; SHA-256 `3b6d162a1c79280de520bffccb57dedde7bb5f9f6d2bacabb760685d22eb9fe7`. Default prim `/boiling_magical_springs`, Y-up, 1 m/unit.

- `/boiling_magical_springs/BoilingRig/PondBase` → `/Looks/mat_1_2_Color_2`; 71 vertices / 94 faces / 23 connected pieces; skin=yes.
- `/boiling_magical_springs/BoilingRig/RaisedPool` → `/Looks/mat_1_3_Color_3`; 34 vertices / 64 faces / 1 connected pieces; skin=yes.
- `/boiling_magical_springs/BoilingRig/GrowingBubbles` → `/Looks/mat_1_1_Color_1`; 972 vertices / 1728 faces / 12 connected pieces; skin=yes.
- `/boiling_magical_springs/BoilingRig/PopRipples` → `/Looks/mat_1_1_Color_1`; 480 vertices / 480 faces / 12 connected pieces; skin=yes.
- `/boiling_magical_springs/BoilingRig/BurstDroplets` → `/Looks/mat_1_1_Color_1`; 144 vertices / 192 faces / 24 connected pieces; skin=yes.

Skeleton `/boiling_magical_springs/BoilingRig/Skeleton`: 61 joints; animation source `/boiling_magical_springs/BoilingRig/boiling_magical_springs_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/boiling_magical_springs/BoilingRig/boiling_magical_springs_idle`; stage time 0–192 at 24 time codes/s (8 s).

Shared bindings: `/Looks/mat_1_1_Color_1` on 3 meshes.

</details>

<details>
<summary>swampy_green_bubbling_water — 5 meshes</summary>

Shipped `App Ready USDZ/swampy_green_bubbling_water.usdz`; SHA-256 `5761edac91273cba25a7d2e7b5664601b233f92a4f37df94edf9de99cea8aaca`. Default prim `/swampy_green_bubbling_water`, Y-up, 1 m/unit.

- `/swampy_green_bubbling_water/SwampRig/SwampSurface` → `/Looks/mat_1_2_Color_2`; 1227 vertices / 2322 faces / 35 connected pieces; skin=yes.
- `/swampy_green_bubbling_water/SwampRig/SoftRipples` → `/Looks/mat_1_1_Color_1`; 20 vertices / 16 faces / 2 connected pieces; skin=yes.
- `/swampy_green_bubbling_water/SwampRig/OriginalSubsurface` → `/Looks/mat_1_1_Color_1`; 132 vertices / 44 faces / 44 connected pieces; skin=yes.
- `/swampy_green_bubbling_water/SwampRig/GasBubbles` → `/Looks/mat_1_1_Color_1`; 1134 vertices / 2016 faces / 14 connected pieces; skin=yes.
- `/swampy_green_bubbling_water/SwampRig/PopRings` → `/Looks/mat_1_1_Color_1`; 560 vertices / 560 faces / 14 connected pieces; skin=yes.

Skeleton `/swampy_green_bubbling_water/SwampRig/Skeleton`: 102 joints; animation source `/swampy_green_bubbling_water/SwampRig/swampy_green_bubbling_water_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/swampy_green_bubbling_water/SwampRig/swampy_green_bubbling_water_idle`; stage time 0–288 at 24 time codes/s (12 s).

Shared bindings: `/Looks/mat_1_1_Color_1` on 4 meshes.

</details>

<details>
<summary>turquoise_river — 3 meshes</summary>

Shipped `App Ready USDZ/turquoise_river.usdz`; SHA-256 `0ebf697679acf502f023a39c1fd86b4dd0308f6d407474c937a75e14bc90ca27`. Default prim `/turquoise_river`, Y-up, 1 m/unit.

- `/turquoise_river/OpenSCAD_Model_0_0_Color_1` → `/Looks/mat_1_1_Color_1`; 46 vertices / 68 faces / 2 connected pieces; skin=no.
- `/turquoise_river/OpenSCAD_Model_0_1_Color_2` → `/Looks/mat_1_2_Color_2`; 25 vertices / 27 faces / 3 connected pieces; skin=no.
- `/turquoise_river/OpenSCAD_Model_0_2_Color_3` → `/Looks/mat_1_3_Color_3`; 57 vertices / 105 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>palm_tree — 5 meshes</summary>

Shipped `App Ready USDZ/palm_tree.usdz`; SHA-256 `0e291c599c901cf7b70fd1519f4b2a108f3a9ce4f9e0a1b2fe1bdd0a17774ca0`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 90 vertices / 146 faces / 2 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 92 vertices / 137 faces / 10 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 109 vertices / 167 faces / 11 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 203 vertices / 281 faces / 3 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 154 vertices / 203 faces / 6 connected pieces; skin=no.

</details>

<details>
<summary>palm_trees — 5 meshes</summary>

Shipped `App Ready USDZ/palm_trees.usdz`; SHA-256 `fcb61f3822953a37f4d604f4f9de28cffeb2345cbdf71f38262d42ac46160d1e`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 366 vertices / 586 faces / 8 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 370 vertices / 550 faces / 40 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 437 vertices / 669 faces / 44 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 816 vertices / 1157 faces / 14 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 564 vertices / 750 faces / 25 connected pieces; skin=no.

</details>

<details>
<summary>pine_tree — 5 meshes</summary>

Shipped `App Ready USDZ/pine_tree.usdz`; SHA-256 `17d043b2d745bbc25e508d775dff5701e22e8ed6de86ca7d2c3580064a450bbc`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 36 vertices / 44 faces / 4 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 32 vertices / 44 faces / 1 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 36 vertices / 48 faces / 2 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 18 vertices / 24 faces / 1 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 18 vertices / 28 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>pine_trees — 6 meshes</summary>

Shipped `App Ready USDZ/pine_trees.usdz`; SHA-256 `f6810ebccab4b9de2f397752101322f098ba679e129365e17b28e809eb6a6f7b`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 180 vertices / 220 faces / 20 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 160 vertices / 220 faces / 5 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 171 vertices / 247 faces / 4 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 124 vertices / 178 faces / 4 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 106 vertices / 153 faces / 5 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 95 vertices / 126 faces / 4 connected pieces; skin=no.

</details>

<details>
<summary>bamboo — 6 meshes</summary>

Shipped `App Ready USDZ/bamboo.usdz`; SHA-256 `5c10af39840c6311231556609167a213abb5572a98367e553ad3986c79586c66`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 796 vertices / 1183 faces / 96 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 576 vertices / 864 faces / 72 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 469 vertices / 609 faces / 21 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 1230 vertices / 1694 faces / 48 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 462 vertices / 623 faces / 21 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 302 vertices / 411 faces / 14 connected pieces; skin=no.

</details>

<details>
<summary>bush — 6 meshes</summary>

Shipped `App Ready USDZ/bush.usdz`; SHA-256 `826b590eb5a203ac2982725961b5a750a24300646d9bbbaf1a63a7dfadf5e077`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 104 vertices / 168 faces / 4 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 226 vertices / 294 faces / 6 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 28 vertices / 28 faces / 4 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 336 vertices / 452 faces / 1 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 89 vertices / 108 faces / 4 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 28 vertices / 28 faces / 4 connected pieces; skin=no.

</details>

<details>
<summary>cacti — 8 meshes</summary>

Shipped `App Ready USDZ/cacti.usdz`; SHA-256 `2632cf80d4a11e931ba011761f4713ccf3019c8897c9a2dc913e2b4205678ccc`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 168 vertices / 208 faces / 7 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 236 vertices / 297 faces / 9 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 231 vertices / 268 faces / 17 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 342 vertices / 451 faces / 11 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 247 vertices / 343 faces / 4 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 177 vertices / 249 faces / 3 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 136 vertices / 164 faces / 14 connected pieces; skin=no.
- `/Asset/Part8` → `/Asset/Looks/M8`; 110 vertices / 158 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>cactus — 5 meshes</summary>

Shipped `App Ready USDZ/cactus.usdz`; SHA-256 `880ecb53757465cd277de5c6c79738400538c728c77fd35f766692ee3cf11468`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 347 vertices / 441 faces / 11 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 261 vertices / 321 faces / 1 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 126 vertices / 147 faces / 15 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 90 vertices / 127 faces / 1 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 40 vertices / 48 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>large_mushroom — 7 meshes</summary>

Shipped `App Ready USDZ/large_mushroom.usdz`; SHA-256 `5017f2c587d54b18b4566171c7b3f811c4997e413bf1b0100acd1368997e6424`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 133 vertices / 135 faces / 13 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 348 vertices / 450 faces / 25 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 66 vertices / 103 faces / 2 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 102 vertices / 136 faces / 8 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 120 vertices / 168 faces / 3 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 117 vertices / 167 faces / 3 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 60 vertices / 83 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>mushrooms — 7 meshes</summary>

Shipped `App Ready USDZ/mushrooms.usdz`; SHA-256 `03f30998a135240b2a03669e96a4d02f40378f11acc3f57af283f463767b7a42`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 255 vertices / 361 faces / 3 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 290 vertices / 386 faces / 18 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 220 vertices / 315 faces / 10 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 150 vertices / 157 faces / 12 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 35 vertices / 61 faces / 1 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 35 vertices / 61 faces / 1 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 67 vertices / 95 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>blacktip_shark — 7 meshes</summary>

Shipped `App Ready USDZ/black_tip.usdz`; SHA-256 `54ce4decafbf82d88b71125645069b5d3a3f7923d54b7aabaeb82d8d455160ad`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/SwimRig/Part1` → `/Asset/Looks/M1`; 178 vertices / 241 faces / 1 connected pieces; skin=yes.
- `/Asset/SwimRig/Part2` → `/Asset/Looks/M2`; 149 vertices / 197 faces / 1 connected pieces; skin=yes.
- `/Asset/SwimRig/Part3` → `/Asset/Looks/M3`; 28 vertices / 30 faces / 2 connected pieces; skin=yes.
- `/Asset/SwimRig/Part4` → `/Asset/Looks/M4`; 22 vertices / 24 faces / 2 connected pieces; skin=yes.
- `/Asset/SwimRig/Part5` → `/Asset/Looks/M5`; 140 vertices / 192 faces / 10 connected pieces; skin=yes.
- `/Asset/SwimRig/Part6` → `/Asset/Looks/M6`; 110 vertices / 132 faces / 7 connected pieces; skin=yes.
- `/Asset/SwimRig/Part7` → `/Asset/Looks/M7`; 90 vertices / 128 faces / 7 connected pieces; skin=yes.

Skeleton `/Asset/SwimRig/Skeleton`: 5 joints; animation source `/Asset/SwimRig/blacktip_slow_swim_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/SwimRig/blacktip_slow_swim_idle`; stage time 0–1440 at 24 time codes/s (60 s).

</details>

<details>
<summary>butterflies — 11 meshes</summary>

Shipped `App Ready USDZ/butterflies.usdz`; SHA-256 `4c3d75c205060789b7d7ddb414ca8beb086b2266ae86cb7843780eb4a8509a93`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/FlightRig/Part1` → `/Asset/Looks/M1`; 2362 vertices / 3940 faces / 120 connected pieces; skin=yes.
- `/Asset/FlightRig/Part2` → `/Asset/Looks/M2`; 2768 vertices / 4140 faces / 93 connected pieces; skin=yes.
- `/Asset/FlightRig/Part3` → `/Asset/Looks/M3`; 216 vertices / 264 faces / 12 connected pieces; skin=yes.
- `/Asset/FlightRig/Part4` → `/Asset/Looks/M4`; 576 vertices / 672 faces / 48 connected pieces; skin=yes.
- `/Asset/FlightRig/Part5` → `/Asset/Looks/M5`; 168 vertices / 204 faces / 12 connected pieces; skin=yes.
- `/Asset/FlightRig/Part6` → `/Asset/Looks/M6`; 216 vertices / 264 faces / 12 connected pieces; skin=yes.
- `/Asset/FlightRig/Part7` → `/Asset/Looks/M7`; 168 vertices / 204 faces / 12 connected pieces; skin=yes.
- `/Asset/FlightRig/Part8` → `/Asset/Looks/M8`; 216 vertices / 264 faces / 12 connected pieces; skin=yes.
- `/Asset/FlightRig/Part9` → `/Asset/Looks/M9`; 168 vertices / 204 faces / 12 connected pieces; skin=yes.
- `/Asset/FlightRig/Part10` → `/Asset/Looks/M10`; 216 vertices / 264 faces / 12 connected pieces; skin=yes.
- `/Asset/FlightRig/Part11` → `/Asset/Looks/M11`; 168 vertices / 204 faces / 12 connected pieces; skin=yes.

Skeleton `/Asset/FlightRig/Skeleton`: 73 joints; animation source `/Asset/FlightRig/butterflies_flight_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/FlightRig/butterflies_flight_idle`; stage time 0–480 at 24 time codes/s (20 s).

</details>

<details>
<summary>dolphins — 8 meshes</summary>

Shipped `App Ready USDZ/dolphins.usdz`; SHA-256 `bc491395936dcb44a8805a40657ad83088346937d364efb483d04f30deb89b65`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/SwimRig/Part1` → `/Asset/Looks/M1`; 365 vertices / 446 faces / 9 connected pieces; skin=yes.
- `/Asset/SwimRig/Part2` → `/Asset/Looks/M2`; 278 vertices / 375 faces / 3 connected pieces; skin=yes.
- `/Asset/SwimRig/Part3` → `/Asset/Looks/M3`; 144 vertices / 204 faces / 6 connected pieces; skin=yes.
- `/Asset/SwimRig/Part4` → `/Asset/Looks/M4`; 60 vertices / 78 faces / 6 connected pieces; skin=yes.
- `/Asset/SwimRig/Part5` → `/Asset/Looks/M5`; 189 vertices / 261 faces / 12 connected pieces; skin=yes.
- `/Asset/SwimRig/Part6` → `/Asset/Looks/M6`; 156 vertices / 224 faces / 18 connected pieces; skin=yes.
- `/Asset/SwimRig/Part7` → `/Asset/Looks/M7`; 72 vertices / 100 faces / 8 connected pieces; skin=yes.
- `/Asset/SwimRig/Part8` → `/Asset/Looks/M8`; 63 vertices / 72 faces / 3 connected pieces; skin=yes.

Skeleton `/Asset/SwimRig/Skeleton`: 13 joints; animation source `/Asset/SwimRig/dolphins_figure_eight_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/SwimRig/dolphins_figure_eight_idle`; stage time 0–1152 at 24 time codes/s (48 s).

</details>

<details>
<summary>great_white_shark — 5 meshes</summary>

Shipped `App Ready USDZ/great_white.usdz`; SHA-256 `371e0f9a45aaf265ed9b049bb8e97f59ff88a9331f0c0539c712323b90acc9de`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/SwimRig/Part1` → `/Asset/Looks/M1`; 181 vertices / 240 faces / 3 connected pieces; skin=yes.
- `/Asset/SwimRig/Part2` → `/Asset/Looks/M2`; 202 vertices / 269 faces / 1 connected pieces; skin=yes.
- `/Asset/SwimRig/Part3` → `/Asset/Looks/M3`; 152 vertices / 202 faces / 10 connected pieces; skin=yes.
- `/Asset/SwimRig/Part4` → `/Asset/Looks/M4`; 149 vertices / 183 faces / 10 connected pieces; skin=yes.
- `/Asset/SwimRig/Part5` → `/Asset/Looks/M5`; 22 vertices / 26 faces / 2 connected pieces; skin=yes.

Skeleton `/Asset/SwimRig/Skeleton`: 5 joints; animation source `/Asset/SwimRig/great_white_patrol_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/SwimRig/great_white_patrol_idle`; stage time 0–1728 at 24 time codes/s (72 s).

</details>

<details>
<summary>hammerhead_shark — 6 meshes</summary>

Shipped `App Ready USDZ/hammerhead.usdz`; SHA-256 `c19684eaf7227afccfdd6896c69b1e300897aa39a38b3e21e8c0b2b096fdc673`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/SwimRig/Part1` → `/Asset/Looks/M1`; 280 vertices / 377 faces / 3 connected pieces; skin=yes.
- `/Asset/SwimRig/Part2` → `/Asset/Looks/M2`; 249 vertices / 318 faces / 3 connected pieces; skin=yes.
- `/Asset/SwimRig/Part3` → `/Asset/Looks/M3`; 66 vertices / 92 faces / 2 connected pieces; skin=yes.
- `/Asset/SwimRig/Part4` → `/Asset/Looks/M4`; 36 vertices / 44 faces / 2 connected pieces; skin=yes.
- `/Asset/SwimRig/Part5` → `/Asset/Looks/M5`; 144 vertices / 196 faces / 10 connected pieces; skin=yes.
- `/Asset/SwimRig/Part6` → `/Asset/Looks/M6`; 123 vertices / 151 faces / 11 connected pieces; skin=yes.

Skeleton `/Asset/SwimRig/Skeleton`: 5 joints; animation source `/Asset/SwimRig/hammerhead_patrol_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/SwimRig/hammerhead_patrol_idle`; stage time 0–1728 at 24 time codes/s (72 s).

</details>

<details>
<summary>jellyfish — 4 meshes</summary>

Shipped `App Ready USDZ/jelly_fish.usdz`; SHA-256 `78144ee59b2db2ee04316cd257b146db5d234a092fb61c8f2ca2687f5b05c8fa`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/BobRig/Part1` → `/Asset/Looks/M1`; 1392 vertices / 2528 faces / 64 connected pieces; skin=yes.
- `/Asset/BobRig/Part2` → `/Asset/Looks/M2`; 1776 vertices / 2592 faces / 192 connected pieces; skin=yes.
- `/Asset/BobRig/Part3` → `/Asset/Looks/M3`; 1776 vertices / 3104 faces / 32 connected pieces; skin=yes.
- `/Asset/BobRig/Part4` → `/Asset/Looks/M4`; 960 vertices / 1664 faces / 32 connected pieces; skin=yes.

Skeleton `/Asset/BobRig/Skeleton`: 17 joints; animation source `/Asset/BobRig/jellyfish_gentle_bob_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/BobRig/jellyfish_gentle_bob_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>

<details>
<summary>land_penguins — 12 meshes</summary>

Shipped `App Ready USDZ/land_penguins.usdz`; SHA-256 `398f2dd887a78d16a43209509af7666cc27264af9d29cd7d90f657e2bd413994`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 390 vertices / 732 faces / 6 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 680 vertices / 1022 faces / 4 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 415 vertices / 493 faces / 15 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 156 vertices / 226 faces / 6 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 72 vertices / 84 faces / 6 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 81 vertices / 102 faces / 3 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 65 vertices / 78 faces / 3 connected pieces; skin=no.
- `/Asset/Part8` → `/Asset/Looks/M8`; 86 vertices / 102 faces / 4 connected pieces; skin=no.
- `/Asset/Part9` → `/Asset/Looks/M9`; 193 vertices / 340 faces / 1 connected pieces; skin=no.
- `/Asset/Part10` → `/Asset/Looks/M10`; 52 vertices / 61 faces / 1 connected pieces; skin=no.
- `/Asset/Part11` → `/Asset/Looks/M11`; 21 vertices / 33 faces / 1 connected pieces; skin=no.
- `/Asset/Part12` → `/Asset/Looks/M12`; 14 vertices / 19 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>seal — 10 meshes</summary>

Shipped `App Ready USDZ/seal.usdz`; SHA-256 `43025ab3fbc5a484113bd52d6de1088a4de99399bc431bbc4c800d4e4103181d`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/SwimRig/Part1` → `/Asset/Looks/M1`; 223 vertices / 322 faces / 3 connected pieces; skin=yes.
- `/Asset/SwimRig/Part2` → `/Asset/Looks/M2`; 130 vertices / 178 faces / 2 connected pieces; skin=yes.
- `/Asset/SwimRig/Part3` → `/Asset/Looks/M3`; 56 vertices / 71 faces / 6 connected pieces; skin=yes.
- `/Asset/SwimRig/Part4` → `/Asset/Looks/M4`; 46 vertices / 68 faces / 2 connected pieces; skin=yes.
- `/Asset/SwimRig/Part5` → `/Asset/Looks/M5`; 20 vertices / 28 faces / 2 connected pieces; skin=yes.
- `/Asset/SwimRig/Part6` → `/Asset/Looks/M6`; 62 vertices / 90 faces / 4 connected pieces; skin=yes.
- `/Asset/SwimRig/Part7` → `/Asset/Looks/M7`; 12 vertices / 16 faces / 1 connected pieces; skin=yes.
- `/Asset/SwimRig/Part8` → `/Asset/Looks/M8`; 49 vertices / 72 faces / 4 connected pieces; skin=yes.
- `/Asset/SwimRig/Part9` → `/Asset/Looks/M9`; 26 vertices / 37 faces / 3 connected pieces; skin=yes.
- `/Asset/SwimRig/Part10` → `/Asset/Looks/M10`; 16 vertices / 24 faces / 2 connected pieces; skin=yes.

Skeleton `/Asset/SwimRig/Skeleton`: 5 joints; animation source `/Asset/SwimRig/seal_out_and_back_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/SwimRig/seal_out_and_back_idle`; stage time 0–960 at 24 time codes/s (40 s).

</details>

<details>
<summary>swimming_penguins — 11 meshes</summary>

Shipped `App Ready USDZ/swimming_penguins.usdz`; SHA-256 `580934a5367daea8d07e9bcf6656d664271575de830d679ab970b86220e29353`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 883 vertices / 1265 faces / 5 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 489 vertices / 594 faces / 9 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 150 vertices / 192 faces / 6 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 72 vertices / 84 faces / 6 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 81 vertices / 102 faces / 3 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 60 vertices / 78 faces / 3 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 168 vertices / 198 faces / 6 connected pieces; skin=no.
- `/Asset/Part8` → `/Asset/Looks/M8`; 189 vertices / 225 faces / 6 connected pieces; skin=no.
- `/Asset/Part9` → `/Asset/Looks/M9`; 426 vertices / 774 faces / 6 connected pieces; skin=no.
- `/Asset/Part10` → `/Asset/Looks/M10`; 72 vertices / 108 faces / 9 connected pieces; skin=no.
- `/Asset/Part11` → `/Asset/Looks/M11`; 96 vertices / 144 faces / 12 connected pieces; skin=no.

</details>

<details>
<summary>whale_shark — 7 meshes</summary>

Shipped `App Ready USDZ/whale_shark.usdz`; SHA-256 `b665ae16ee83369bb2af47c6d1f7c6e99f31fc9f815f7f2784fe298732d3fb3a`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/SwimRig/Part1` → `/Asset/Looks/M1`; 425 vertices / 589 faces / 9 connected pieces; skin=yes.
- `/Asset/SwimRig/Part2` → `/Asset/Looks/M2`; 147 vertices / 183 faces / 1 connected pieces; skin=yes.
- `/Asset/SwimRig/Part3` → `/Asset/Looks/M3`; 32 vertices / 36 faces / 2 connected pieces; skin=yes.
- `/Asset/SwimRig/Part4` → `/Asset/Looks/M4`; 374 vertices / 482 faces / 42 connected pieces; skin=yes.
- `/Asset/SwimRig/Part5` → `/Asset/Looks/M5`; 90 vertices / 132 faces / 10 connected pieces; skin=yes.
- `/Asset/SwimRig/Part6` → `/Asset/Looks/M6`; 34 vertices / 38 faces / 1 connected pieces; skin=yes.
- `/Asset/SwimRig/Part7` → `/Asset/Looks/M7`; 36 vertices / 56 faces / 2 connected pieces; skin=yes.

Skeleton `/Asset/SwimRig/Skeleton`: 5 joints; animation source `/Asset/SwimRig/whale_shark_slow_swim_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/SwimRig/whale_shark_slow_swim_idle`; stage time 0–1920 at 24 time codes/s (80 s).

</details>

<details>
<summary>beach_hut — 7 meshes</summary>

Shipped `App Ready USDZ/beach_hut.usdz`; SHA-256 `68f423bf5b08e80b1c29d5cfd3c2c5cc9e402bbc28e7d7171f9f0641c67d2555`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Mesh_1` → `/Asset/Looks/M1`; 68 vertices / 110 faces / 3 connected pieces; skin=no.
- `/Asset/Mesh_2` → `/Asset/Looks/M2`; 96 vertices / 118 faces / 5 connected pieces; skin=no.
- `/Asset/Mesh_3` → `/Asset/Looks/M3`; 168 vertices / 156 faces / 16 connected pieces; skin=no.
- `/Asset/Mesh_4` → `/Asset/Looks/M4`; 156 vertices / 108 faces / 26 connected pieces; skin=no.
- `/Asset/Mesh_5` → `/Asset/Looks/M5`; 68 vertices / 106 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_6` → `/Asset/Looks/M6`; 8 vertices / 10 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_7` → `/Asset/Looks/M7`; 44 vertices / 68 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>dock — 10 meshes</summary>

Shipped `App Ready USDZ/dock.usdz`; SHA-256 `9753bfcc1be58e9728d921e0c3d57155572f94b2deb0f8ff7ea7d40e49a8b409`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Mesh_1` → `/Asset/Looks/M1`; 220 vertices / 304 faces / 10 connected pieces; skin=no.
- `/Asset/Mesh_2` → `/Asset/Looks/M2`; 720 vertices / 1141 faces / 12 connected pieces; skin=no.
- `/Asset/Mesh_3` → `/Asset/Looks/M3`; 88 vertices / 140 faces / 4 connected pieces; skin=no.
- `/Asset/Mesh_4` → `/Asset/Looks/M4`; 18 vertices / 24 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_5` → `/Asset/Looks/M5`; 164 vertices / 204 faces / 9 connected pieces; skin=no.
- `/Asset/Mesh_6` → `/Asset/Looks/M6`; 30 vertices / 43 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_7` → `/Asset/Looks/M7`; 194 vertices / 267 faces / 6 connected pieces; skin=no.
- `/Asset/Mesh_8` → `/Asset/Looks/M8`; 290 vertices / 419 faces / 10 connected pieces; skin=no.
- `/Asset/Mesh_9` → `/Asset/Looks/M9`; 48 vertices / 76 faces / 2 connected pieces; skin=no.
- `/Asset/Mesh_10` → `/Asset/Looks/M10`; 24 vertices / 38 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>fence — 6 meshes</summary>

Shipped `App Ready USDZ/fench.usdz`; SHA-256 `9fe3e39983e269f321979ffaa6a5db3b4b84c2073a1d53e1b067a46d331e94b2`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Mesh_1` → `/Asset/Looks/M1`; 202 vertices / 250 faces / 9 connected pieces; skin=no.
- `/Asset/Mesh_2` → `/Asset/Looks/M2`; 90 vertices / 120 faces / 6 connected pieces; skin=no.
- `/Asset/Mesh_3` → `/Asset/Looks/M3`; 72 vertices / 108 faces / 3 connected pieces; skin=no.
- `/Asset/Mesh_4` → `/Asset/Looks/M4`; 54 vertices / 72 faces / 2 connected pieces; skin=no.
- `/Asset/Mesh_5` → `/Asset/Looks/M5`; 22 vertices / 22 faces / 2 connected pieces; skin=no.
- `/Asset/Mesh_6` → `/Asset/Looks/M6`; 24 vertices / 24 faces / 2 connected pieces; skin=no.

</details>

<details>
<summary>fishing_shack — 8 meshes</summary>

Shipped `App Ready USDZ/fishing_shack.usdz`; SHA-256 `a9b6ef1a00d929498bc4d505d96736cb85ec4a691c4c02fd412832ca67c90f54`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Mesh_1` → `/Asset/Looks/M1`; 218 vertices / 274 faces / 17 connected pieces; skin=no.
- `/Asset/Mesh_2` → `/Asset/Looks/M2`; 239 vertices / 355 faces / 2 connected pieces; skin=no.
- `/Asset/Mesh_3` → `/Asset/Looks/M3`; 40 vertices / 50 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_4` → `/Asset/Looks/M4`; 34 vertices / 56 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_5` → `/Asset/Looks/M5`; 50 vertices / 69 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_6` → `/Asset/Looks/M6`; 8 vertices / 10 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_7` → `/Asset/Looks/M7`; 23 vertices / 34 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_8` → `/Asset/Looks/M8`; 21 vertices / 36 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>lighthouse — 7 meshes</summary>

Shipped `App Ready USDZ/lighthouse.usdz`; SHA-256 `fa0f87260659d1992bce982d4c1f616524797df725f4152a81e1c60a5bc8df11`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/SearchRig/Mesh_1` → `/Asset/Looks/M1`; 44 vertices / 78 faces / 1 connected pieces; skin=yes.
- `/Asset/SearchRig/Mesh_2` → `/Asset/Looks/M2`; 410 vertices / 816 faces / 5 connected pieces; skin=yes.
- `/Asset/SearchRig/Mesh_3` → `/Asset/Looks/M3`; 41 vertices / 47 faces / 4 connected pieces; skin=yes.
- `/Asset/SearchRig/Mesh_4` → `/Asset/Looks/M4`; 74 vertices / 94 faces / 3 connected pieces; skin=yes.
- `/Asset/SearchRig/Mesh_5` → `/Asset/Looks/M5`; 89 vertices / 125 faces / 3 connected pieces; skin=yes.
- `/Asset/SearchRig/Mesh_6` → `/Asset/Looks/M6`; 10 vertices / 12 faces / 1 connected pieces; skin=yes.
- `/Asset/SearchRig/SearchBeam` → `/Asset/Looks/SearchBeamMaterial`; 17 vertices / 16 faces / 1 connected pieces; skin=yes.

Skeleton `/Asset/SearchRig/Skeleton`: 2 joints; animation source `/Asset/SearchRig/lighthouse_search_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/SearchRig/lighthouse_search_idle`; stage time 0–7200 at 24 time codes/s (300 s).

</details>

<details>
<summary>log_cabin — 6 meshes</summary>

Shipped `App Ready USDZ/log_cabin.usdz`; SHA-256 `9c3f7ca8f7c8e120e0e38eac60e29cfc8beb246561b12adf091d274a86fe4772`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Mesh_1` → `/Asset/Looks/M1`; 176 vertices / 240 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_2` → `/Asset/Looks/M2`; 236 vertices / 294 faces / 2 connected pieces; skin=no.
- `/Asset/Mesh_3` → `/Asset/Looks/M3`; 195 vertices / 253 faces / 6 connected pieces; skin=no.
- `/Asset/Mesh_4` → `/Asset/Looks/M4`; 1991 vertices / 3321 faces / 15 connected pieces; skin=no.
- `/Asset/Mesh_5` → `/Asset/Looks/M5`; 1049 vertices / 1326 faces / 87 connected pieces; skin=no.
- `/Asset/Mesh_6` → `/Asset/Looks/M6`; 48 vertices / 58 faces / 2 connected pieces; skin=no.

</details>

<details>
<summary>small_cottage — 5 meshes</summary>

Shipped `App Ready USDZ/small_cottage.usdz`; SHA-256 `272320ad0046d410bde6d1b60ef39412360a5988a6a7fa03f889097be532f63d`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Mesh_1` → `/Asset/Looks/M1`; 40 vertices / 64 faces / 2 connected pieces; skin=no.
- `/Asset/Mesh_2` → `/Asset/Looks/M2`; 52 vertices / 60 faces / 5 connected pieces; skin=no.
- `/Asset/Mesh_3` → `/Asset/Looks/M3`; 46 vertices / 54 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_4` → `/Asset/Looks/M4`; 38 vertices / 62 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_5` → `/Asset/Looks/M5`; 24 vertices / 24 faces / 3 connected pieces; skin=no.

</details>

<details>
<summary>fishing_boat — 16 meshes</summary>

Shipped `App Ready USDZ/fishingboat.usdz`; SHA-256 `fcb34094f72176b0a99c90b09be450ab4358a0e5f5c1f58e11fe8e4967ab491c`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part0` → `/Asset/Looks/M0`; 87 vertices / 98 faces / 2 connected pieces; skin=no.
- `/Asset/Part1` → `/Asset/Looks/M1`; 58 vertices / 82 faces / 2 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 56 vertices / 57 faces / 3 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 459 vertices / 523 faces / 30 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 76 vertices / 114 faces / 2 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 60 vertices / 58 faces / 6 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 258 vertices / 314 faces / 8 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 265 vertices / 299 faces / 16 connected pieces; skin=no.
- `/Asset/Part8` → `/Asset/Looks/M8`; 23 vertices / 33 faces / 1 connected pieces; skin=no.
- `/Asset/Part9` → `/Asset/Looks/M9`; 169 vertices / 229 faces / 10 connected pieces; skin=no.
- `/Asset/Part10` → `/Asset/Looks/M10`; 55 vertices / 90 faces / 3 connected pieces; skin=no.
- `/Asset/Part11` → `/Asset/Looks/M11`; 104 vertices / 135 faces / 3 connected pieces; skin=no.
- `/Asset/Part12` → `/Asset/Looks/M12`; 19 vertices / 29 faces / 1 connected pieces; skin=no.
- `/Asset/Part13` → `/Asset/Looks/M13`; 321 vertices / 401 faces / 2 connected pieces; skin=no.
- `/Asset/Part14` → `/Asset/Looks/M14`; 264 vertices / 380 faces / 7 connected pieces; skin=no.
- `/Asset/Part15` → `/Asset/Looks/M15`; 141 vertices / 202 faces / 6 connected pieces; skin=no.

</details>

<details>
<summary>pirate_ship — 13 meshes</summary>

Shipped `App Ready USDZ/pirate_ship.usdz`; SHA-256 `6eedca6c6b3fdf2f40c305fe95d83f78ba3eddf1de744dac69dd1529ddbd0f13`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/ShipRig/Part0` → `/Asset/Looks/M0`; 242 vertices / 298 faces / 2 connected pieces; skin=yes.
- `/Asset/ShipRig/Part1` → `/Asset/Looks/M1`; 234 vertices / 254 faces / 4 connected pieces; skin=yes.
- `/Asset/ShipRig/Part2` → `/Asset/Looks/M2`; 384 vertices / 463 faces / 11 connected pieces; skin=yes.
- `/Asset/ShipRig/Part3` → `/Asset/Looks/M3`; 433 vertices / 518 faces / 23 connected pieces; skin=yes.
- `/Asset/ShipRig/Part4` → `/Asset/Looks/M4`; 400 vertices / 653 faces / 16 connected pieces; skin=yes.
- `/Asset/ShipRig/Part5` → `/Asset/Looks/M5`; 647 vertices / 895 faces / 24 connected pieces; skin=yes.
- `/Asset/ShipRig/Part6` → `/Asset/Looks/M6`; 82 vertices / 108 faces / 7 connected pieces; skin=yes.
- `/Asset/ShipRig/Part7` → `/Asset/Looks/M7`; 324 vertices / 488 faces / 8 connected pieces; skin=yes.
- `/Asset/ShipRig/Part8` → `/Asset/Looks/M8`; 117 vertices / 143 faces / 1 connected pieces; skin=yes.
- `/Asset/ShipRig/Part9` → `/Asset/Looks/M9`; 42 vertices / 60 faces / 1 connected pieces; skin=yes.
- `/Asset/ShipRig/Part10` → `/Asset/Looks/M10`; 22 vertices / 20 faces / 4 connected pieces; skin=yes.
- `/Asset/ShipRig/Part11` → `/Asset/Looks/M11`; 99 vertices / 112 faces / 7 connected pieces; skin=yes.
- `/Asset/ShipRig/Part12` → `/Asset/Looks/M12`; 251 vertices / 312 faces / 4 connected pieces; skin=yes.

Skeleton `/Asset/ShipRig/Skeleton`: 2 joints; animation source `/Asset/ShipRig/pirate_ship_small_waves_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/ShipRig/pirate_ship_small_waves_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>

<details>
<summary>raft — 11 meshes</summary>

Shipped `App Ready USDZ/raft.usdz`; SHA-256 `d6e1bcd00d00cc1aedec5ecc70417e0c75dacf3a19cb016df61ef47f3f068b33`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 216 vertices / 288 faces / 18 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 411 vertices / 511 faces / 6 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 198 vertices / 266 faces / 5 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 537 vertices / 622 faces / 22 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 577 vertices / 662 faces / 27 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 61 vertices / 79 faces / 5 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 75 vertices / 101 faces / 1 connected pieces; skin=no.
- `/Asset/Part8` → `/Asset/Looks/M8`; 125 vertices / 176 faces / 6 connected pieces; skin=no.
- `/Asset/Part9` → `/Asset/Looks/M9`; 84 vertices / 126 faces / 3 connected pieces; skin=no.
- `/Asset/Part10` → `/Asset/Looks/M10`; 67 vertices / 88 faces / 3 connected pieces; skin=no.
- `/Asset/Part11` → `/Asset/Looks/M11`; 20 vertices / 19 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>rowboat — 7 meshes</summary>

Shipped `App Ready USDZ/rowboat.usdz`; SHA-256 `de75e96682652a8e96f1dd6dd03f28c49718cba022db60ac2ece7c1d424c9446`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/ShipRig/Part0` → `/Asset/Looks/M0`; 204 vertices / 223 faces / 7 connected pieces; skin=yes.
- `/Asset/ShipRig/Part1` → `/Asset/Looks/M1`; 218 vertices / 268 faces / 7 connected pieces; skin=yes.
- `/Asset/ShipRig/Part2` → `/Asset/Looks/M2`; 120 vertices / 144 faces / 5 connected pieces; skin=yes.
- `/Asset/ShipRig/Part3` → `/Asset/Looks/M3`; 352 vertices / 404 faces / 17 connected pieces; skin=yes.
- `/Asset/ShipRig/Part4` → `/Asset/Looks/M4`; 281 vertices / 261 faces / 29 connected pieces; skin=yes.
- `/Asset/ShipRig/Part5` → `/Asset/Looks/M5`; 74 vertices / 130 faces / 2 connected pieces; skin=yes.
- `/Asset/ShipRig/Part6` → `/Asset/Looks/M6`; 134 vertices / 184 faces / 3 connected pieces; skin=yes.

Skeleton `/Asset/ShipRig/Skeleton`: 2 joints; animation source `/Asset/ShipRig/rowboat_small_waves_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/ShipRig/rowboat_small_waves_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>

<details>
<summary>sailboat — 12 meshes</summary>

Shipped `App Ready USDZ/sailboat.usdz`; SHA-256 `33ddd4c38202381e3d8f147b80adc3b1a27f824bed737cbeee9219ea7cd1b091`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/ShipRig/Part0` → `/Asset/Looks/M0`; 88 vertices / 111 faces / 1 connected pieces; skin=yes.
- `/Asset/ShipRig/Part1` → `/Asset/Looks/M1`; 34 vertices / 62 faces / 1 connected pieces; skin=yes.
- `/Asset/ShipRig/Part2` → `/Asset/Looks/M2`; 258 vertices / 387 faces / 5 connected pieces; skin=yes.
- `/Asset/ShipRig/Part3` → `/Asset/Looks/M3`; 138 vertices / 166 faces / 4 connected pieces; skin=yes.
- `/Asset/ShipRig/Part4` → `/Asset/Looks/M4`; 44 vertices / 50 faces / 1 connected pieces; skin=yes.
- `/Asset/ShipRig/Part5` → `/Asset/Looks/M5`; 8 vertices / 6 faces / 1 connected pieces; skin=yes.
- `/Asset/ShipRig/Part6` → `/Asset/Looks/M6`; 106 vertices / 113 faces / 8 connected pieces; skin=yes.
- `/Asset/ShipRig/Part7` → `/Asset/Looks/M7`; 71 vertices / 86 faces / 6 connected pieces; skin=yes.
- `/Asset/ShipRig/Part8` → `/Asset/Looks/M8`; 28 vertices / 44 faces / 1 connected pieces; skin=yes.
- `/Asset/ShipRig/Part9` → `/Asset/Looks/M9`; 57 vertices / 80 faces / 3 connected pieces; skin=yes.
- `/Asset/ShipRig/Part10` → `/Asset/Looks/M10`; 17 vertices / 23 faces / 1 connected pieces; skin=yes.
- `/Asset/ShipRig/Part11` → `/Asset/Looks/M11`; 8 vertices / 12 faces / 1 connected pieces; skin=yes.

Skeleton `/Asset/ShipRig/Skeleton`: 2 joints; animation source `/Asset/ShipRig/sailboat_small_waves_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/ShipRig/sailboat_small_waves_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>

<details>
<summary>campfire — 12 meshes</summary>

Shipped `App Ready USDZ/campfire.usdz`; SHA-256 `4fe2d54e9529d5e3aa32364e72e1c3b4be31b3b5a1ef66234f41354686926641`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/FireRig/Part1` → `/Asset/Looks/M1`; 96 vertices / 143 faces / 1 connected pieces; skin=yes.
- `/Asset/FireRig/Part2` → `/Asset/Looks/M2`; 151 vertices / 181 faces / 8 connected pieces; skin=yes.
- `/Asset/FireRig/Part3` → `/Asset/Looks/M3`; 108 vertices / 134 faces / 9 connected pieces; skin=yes.
- `/Asset/FireRig/Part4` → `/Asset/Looks/M4`; 141 vertices / 163 faces / 11 connected pieces; skin=yes.
- `/Asset/FireRig/Part5` → `/Asset/Looks/M5`; 288 vertices / 478 faces / 3 connected pieces; skin=yes.
- `/Asset/FireRig/Part6` → `/Asset/Looks/M6`; 10 vertices / 9 faces / 1 connected pieces; skin=yes.
- `/Asset/FireRig/Part7` → `/Asset/Looks/M7`; 34 vertices / 48 faces / 4 connected pieces; skin=yes.
- `/Asset/FireRig/Part8` → `/Asset/Looks/M8`; 94 vertices / 139 faces / 2 connected pieces; skin=yes.
- `/Asset/FireRig/Part9` → `/Asset/Looks/M9`; 197 vertices / 234 faces / 1 connected pieces; skin=yes.
- `/Asset/FireRig/Part10` → `/Asset/Looks/M10`; 73 vertices / 110 faces / 3 connected pieces; skin=yes.
- `/Asset/FireRig/Part11` → `/Asset/Looks/M11`; 124 vertices / 177 faces / 4 connected pieces; skin=yes.
- `/Asset/FireRig/Part12` → `/Asset/Looks/M12`; 73 vertices / 108 faces / 3 connected pieces; skin=yes.

Skeleton `/Asset/FireRig/Skeleton`: 2 joints; animation source `/Asset/FireRig/campfire_flicker_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/FireRig/campfire_flicker_idle`; stage time 0–144 at 24 time codes/s (6 s).

</details>

<details>
<summary>chest — 13 meshes</summary>

Shipped `App Ready USDZ/chest.usdz`; SHA-256 `505134891cf36f0877c32cb3641e00b7dfe22466d68956cd5d54862cebdbde2f`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 181 vertices / 123 faces / 29 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 80 vertices / 66 faces / 10 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 176 vertices / 150 faces / 16 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 782 vertices / 1140 faces / 14 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 117 vertices / 135 faces / 7 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 20 vertices / 26 faces / 1 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 874 vertices / 1204 faces / 8 connected pieces; skin=no.
- `/Asset/Part8` → `/Asset/Looks/M8`; 577 vertices / 598 faces / 26 connected pieces; skin=no.
- `/Asset/Part9` → `/Asset/Looks/M9`; 82 vertices / 132 faces / 3 connected pieces; skin=no.
- `/Asset/Part10` → `/Asset/Looks/M10`; 45 vertices / 79 faces / 1 connected pieces; skin=no.
- `/Asset/Part11` → `/Asset/Looks/M11`; 48 vertices / 76 faces / 1 connected pieces; skin=no.
- `/Asset/Part12` → `/Asset/Looks/M12`; 97 vertices / 137 faces / 6 connected pieces; skin=no.
- `/Asset/Part13` → `/Asset/Looks/M13`; 144 vertices / 144 faces / 24 connected pieces; skin=no.

</details>

<details>
<summary>hammock — 10 meshes</summary>

Shipped `App Ready USDZ/hammock.usdz`; SHA-256 `1b061356a8473658f13c6958887258e36b8b59dbaefd6dc71819108605df8a61`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/SwayRig/Part1` → `/Asset/Looks/M1`; 126 vertices / 122 faces / 10 connected pieces; skin=yes.
- `/Asset/SwayRig/Part2` → `/Asset/Looks/M2`; 106 vertices / 156 faces / 2 connected pieces; skin=yes.
- `/Asset/SwayRig/Part3` → `/Asset/Looks/M3`; 78 vertices / 108 faces / 2 connected pieces; skin=yes.
- `/Asset/SwayRig/Part4` → `/Asset/Looks/M4`; 20 vertices / 26 faces / 2 connected pieces; skin=yes.
- `/Asset/SwayRig/Part5` → `/Asset/Looks/M5`; 110 vertices / 142 faces / 2 connected pieces; skin=yes.
- `/Asset/SwayRig/Part6` → `/Asset/Looks/M6`; 138 vertices / 182 faces / 2 connected pieces; skin=yes.
- `/Asset/SwayRig/Part7` → `/Asset/Looks/M7`; 243 vertices / 408 faces / 2 connected pieces; skin=yes.
- `/Asset/SwayRig/Part8` → `/Asset/Looks/M8`; 130 vertices / 166 faces / 2 connected pieces; skin=yes.
- `/Asset/SwayRig/Part9` → `/Asset/Looks/M9`; 279 vertices / 461 faces / 9 connected pieces; skin=yes.
- `/Asset/SwayRig/Part10` → `/Asset/Looks/M10`; 41 vertices / 49 faces / 2 connected pieces; skin=yes.

Skeleton `/Asset/SwayRig/Skeleton`: 4 joints; animation source `/Asset/SwayRig/hammock_gentle_sway_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/SwayRig/hammock_gentle_sway_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>

<details>
<summary>table — 13 meshes</summary>

Shipped `App Ready USDZ/table.usdz`; SHA-256 `8d5849117fc039490a139ee5f373d37cedb75b1a05e877940f40d7b100dbcb23`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part1` → `/Asset/Looks/M1`; 421 vertices / 625 faces / 3 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 96 vertices / 128 faces / 8 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 144 vertices / 180 faces / 18 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 202 vertices / 272 faces / 5 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 164 vertices / 216 faces / 4 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 67 vertices / 78 faces / 7 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 63 vertices / 89 faces / 1 connected pieces; skin=no.
- `/Asset/Part8` → `/Asset/Looks/M8`; 18 vertices / 28 faces / 1 connected pieces; skin=no.
- `/Asset/Part9` → `/Asset/Looks/M9`; 32 vertices / 64 faces / 1 connected pieces; skin=no.
- `/Asset/Part10` → `/Asset/Looks/M10`; 23 vertices / 33 faces / 1 connected pieces; skin=no.
- `/Asset/Part11` → `/Asset/Looks/M11`; 12 vertices / 17 faces / 1 connected pieces; skin=no.
- `/Asset/Part12` → `/Asset/Looks/M12`; 36 vertices / 56 faces / 2 connected pieces; skin=no.
- `/Asset/Part13` → `/Asset/Looks/M13`; 12 vertices / 12 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>tent — 12 meshes</summary>

Shipped `App Ready USDZ/tent.usdz`; SHA-256 `0fdc0305e0a23a5a9c0439e977c02acbe34a8d7b068830d49dd0f15a62437e57`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Part0` → `/Asset/Looks/M0`; 56 vertices / 64 faces / 1 connected pieces; skin=no.
- `/Asset/Part1` → `/Asset/Looks/M1`; 75 vertices / 74 faces / 4 connected pieces; skin=no.
- `/Asset/Part2` → `/Asset/Looks/M2`; 98 vertices / 111 faces / 2 connected pieces; skin=no.
- `/Asset/Part3` → `/Asset/Looks/M3`; 158 vertices / 197 faces / 7 connected pieces; skin=no.
- `/Asset/Part4` → `/Asset/Looks/M4`; 288 vertices / 355 faces / 12 connected pieces; skin=no.
- `/Asset/Part5` → `/Asset/Looks/M5`; 164 vertices / 252 faces / 6 connected pieces; skin=no.
- `/Asset/Part6` → `/Asset/Looks/M6`; 55 vertices / 79 faces / 2 connected pieces; skin=no.
- `/Asset/Part7` → `/Asset/Looks/M7`; 19 vertices / 19 faces / 1 connected pieces; skin=no.
- `/Asset/Part8` → `/Asset/Looks/M8`; 56 vertices / 66 faces / 3 connected pieces; skin=no.
- `/Asset/Part9` → `/Asset/Looks/M9`; 58 vertices / 60 faces / 4 connected pieces; skin=no.
- `/Asset/Part10` → `/Asset/Looks/M10`; 36 vertices / 44 faces / 3 connected pieces; skin=no.
- `/Asset/Part11` → `/Asset/Looks/M11`; 60 vertices / 71 faces / 2 connected pieces; skin=no.

</details>

<details>
<summary>ancient_stone_ruins — 7 meshes</summary>

Shipped `App Ready USDZ/ancient_stone_ruins.usdz`; SHA-256 `5d8d35ab886921e9e015e4882727992dc59e9d75252eaab45ba07e99a242b0f9`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Mesh_1` → `/Asset/Looks/M1`; 227 vertices / 288 faces / 13 connected pieces; skin=no.
- `/Asset/Mesh_2` → `/Asset/Looks/M2`; 251 vertices / 321 faces / 9 connected pieces; skin=no.
- `/Asset/Mesh_3` → `/Asset/Looks/M3`; 273 vertices / 370 faces / 4 connected pieces; skin=no.
- `/Asset/Mesh_4` → `/Asset/Looks/M4`; 18 vertices / 24 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_5` → `/Asset/Looks/M5`; 18 vertices / 28 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_6` → `/Asset/Looks/M6`; 126 vertices / 161 faces / 5 connected pieces; skin=no.
- `/Asset/Mesh_7` → `/Asset/Looks/M7`; 42 vertices / 48 faces / 3 connected pieces; skin=no.

</details>

<details>
<summary>watch_tower — 7 meshes</summary>

Shipped `App Ready USDZ/watch_tower.usdz`; SHA-256 `06006aae72ac5433b0a16ee76c94ea269fe2b16725e50919bd0407b5d2a0ae3a`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Mesh_1` → `/Asset/Looks/M1`; 128 vertices / 176 faces / 4 connected pieces; skin=no.
- `/Asset/Mesh_2` → `/Asset/Looks/M2`; 478 vertices / 800 faces / 5 connected pieces; skin=no.
- `/Asset/Mesh_3` → `/Asset/Looks/M3`; 835 vertices / 1569 faces / 2 connected pieces; skin=no.
- `/Asset/Mesh_4` → `/Asset/Looks/M4`; 18 vertices / 28 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_5` → `/Asset/Looks/M5`; 16 vertices / 24 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_6` → `/Asset/Looks/M6`; 33 vertices / 47 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_7` → `/Asset/Looks/M7`; 6 vertices / 8 faces / 1 connected pieces; skin=no.

</details>

<details>
<summary>well — 15 meshes</summary>

Shipped `App Ready USDZ/well.usdz`; SHA-256 `fcbd93f46d7b4bbc15764e00bf759227e4ef5d8af82585109c53827cc05feb4f`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/Mesh_1` → `/Asset/Looks/M1`; 358 vertices / 402 faces / 4 connected pieces; skin=no.
- `/Asset/Mesh_2` → `/Asset/Looks/M2`; 236 vertices / 356 faces / 9 connected pieces; skin=no.
- `/Asset/Mesh_3` → `/Asset/Looks/M3`; 206 vertices / 302 faces / 12 connected pieces; skin=no.
- `/Asset/Mesh_4` → `/Asset/Looks/M4`; 54 vertices / 68 faces / 3 connected pieces; skin=no.
- `/Asset/Mesh_5` → `/Asset/Looks/M5`; 259 vertices / 335 faces / 13 connected pieces; skin=no.
- `/Asset/Mesh_6` → `/Asset/Looks/M6`; 84 vertices / 96 faces / 4 connected pieces; skin=no.
- `/Asset/Mesh_7` → `/Asset/Looks/M7`; 59 vertices / 75 faces / 4 connected pieces; skin=no.
- `/Asset/Mesh_8` → `/Asset/Looks/M8`; 247 vertices / 279 faces / 18 connected pieces; skin=no.
- `/Asset/Mesh_9` → `/Asset/Looks/M9`; 316 vertices / 377 faces / 20 connected pieces; skin=no.
- `/Asset/Mesh_10` → `/Asset/Looks/M10`; 360 vertices / 414 faces / 22 connected pieces; skin=no.
- `/Asset/Mesh_11` → `/Asset/Looks/M11`; 28 vertices / 33 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_12` → `/Asset/Looks/M12`; 24 vertices / 29 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_13` → `/Asset/Looks/M13`; 37 vertices / 35 faces / 2 connected pieces; skin=no.
- `/Asset/Mesh_14` → `/Asset/Looks/M14`; 15 vertices / 23 faces / 1 connected pieces; skin=no.
- `/Asset/Mesh_15` → `/Asset/Looks/M15`; 136 vertices / 148 faces / 8 connected pieces; skin=no.

</details>

<details>
<summary>windmill — 7 meshes</summary>

Shipped `App Ready USDZ/windmill.usdz`; SHA-256 `21a28dd873c62793b13ea1f05b90320a1f05f9fb193b86dff150d33f3a32b207`. Default prim `/Asset`, Y-up, 1 m/unit.

- `/Asset/WindmillRig/Mesh_1` → `/Asset/Looks/M1`; 61 vertices / 99 faces / 1 connected pieces; skin=yes.
- `/Asset/WindmillRig/Mesh_2` → `/Asset/Looks/M2`; 541 vertices / 635 faces / 27 connected pieces; skin=yes.
- `/Asset/WindmillRig/Mesh_3` → `/Asset/Looks/M3`; 68 vertices / 102 faces / 3 connected pieces; skin=yes.
- `/Asset/WindmillRig/Mesh_4` → `/Asset/Looks/M4`; 624 vertices / 816 faces / 4 connected pieces; skin=yes.
- `/Asset/WindmillRig/Mesh_5` → `/Asset/Looks/M5`; 280 vertices / 160 faces / 60 connected pieces; skin=yes.
- `/Asset/WindmillRig/Mesh_6` → `/Asset/Looks/M6`; 16 vertices / 20 faces / 2 connected pieces; skin=yes.
- `/Asset/WindmillRig/Mesh_7` → `/Asset/Looks/M7`; 50 vertices / 54 faces / 2 connected pieces; skin=yes.

Skeleton `/Asset/WindmillRig/Skeleton`: 2 joints; animation source `/Asset/WindmillRig/windmill_sails_idle`. Skinned mesh relationships resolve to this skeleton in the JSON inspection.

Clip `/Asset/WindmillRig/windmill_sails_idle`; stage time 0–288 at 24 time codes/s (12 s).

</details>
