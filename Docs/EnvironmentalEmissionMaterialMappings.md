# Pass 072D.1A — Environmental emission material mappings

Reviewed `main` at **`f99d2506fe9fac05b9e18f33e5d7a87dde7bcbc0`** (PR #76 merged). Branch: `codex/emission-material-mappings`. Scope: the 16 requested assets only; documentation and read-only inspection. No production registry, Swift, profile, binary, animation, placement or persistence changes.

## Consolidated shortlist

**Try these indices first in the existing Debug inspector. Every new numeric prediction is provisional.** “Root proposed” means the registered placed ModelEntity, not a USD prim or a literal entity name. It is a hypothesis based on the current flattening evidence, not a resolved runtime path. Record the observed path if a child renderer is used instead. No new mapping is classified Verified without RealityKit evidence.

| Asset | Part to illuminate | Material index / part (zero-based) | Entity path | Confidence | Notes |
| --- | --- | --- | --- | --- | --- |
| Log Cabin (`log_cabin`) | Both windows | **5** | Root pending | User identified | Bryce identified index 5 on device; runtime path/type/layout not supplied. |
| Beach Hut (`beach_hut`) | Rectangular window panel | **5** | Root proposed | Proposed | Mesh_6; omit circular Mesh_7 ornament and wall/door materials. |
| Fishing Shack (`fishing_shack`) | Rectangular window panel | **5** | Root proposed | Proposed | Mesh_6; omit small circular Mesh_7/8 details, not established lanterns. |
| Windmill (`windmill`) | Both windows | **5** | Root proposed | Proposed | Mesh_6; preserve sails, no glowing framework. |
| Dock (`dock`) | Upper cylindrical lantern insert | **3** | Root proposed | Proposed | Mesh_4 is a separate six-sided insert above the frame. Test lens appearance; do not use combined Mesh_3 (likely slot 2), which includes deck fixtures. |
| Lighthouse (`lighthouse`) | Upper lantern + three lower windows | **2** | Root proposed | Proposed | Mesh_3 group together; cannot promise lantern-only. Existing verified beam slot 6 unchanged. |
| Watch Tower (`watch_tower`) | Hanging cylindrical fixture | **4** | Root proposed | Proposed | Mesh_5 hangs below roof edge; light-emitting function still needs visual approval. Skip thin Mesh_4 ledge/detail. |
| Fishing Boat (`fishing_boat`) | Six cabin window panels | **5** | Root proposed | Proposed | Part5 has six thin panels around cabin, distinct from Part6 walls. Do not glow hull/roof. |
| Pirate Ship (`pirate_ship`) | Aft windows + three cylindrical fixtures | **6** | Root proposed | Proposed | Part6 has four flat aft panels and three upper cylinders. Combined window/fixture effect conditional on device appearance; omit Part4 port/hardware group. |
| Magical Springs (`boiling_magical_springs`) | Bubbles + pop rings + droplets together | **2 first**; alternate **0** | Root proposed | Proposed | Three meshes share detail binding. First-use material packing predicts 2; declaration-order packing predicts 0. Runtime may instead expose per-mesh slots. Keep base and RaisedPool off. |
| Swamp Water (`swampy_green_bubbling_water`) | Ripples + bubbles + rings (also subsurface) | **1 first**; alternate **0** | Root proposed | Proposed | Shared binding also includes OriginalSubsurface. Combined subtle glow only if subsurface remains unobtrusive; surface-only control is not established. |
| Jellyfish (`jellyfish`) | Bell regions | **2**, then optional **3** | Root proposed | Proposed | Part3 bell region first; Part4 upper bell regions optional. Part1/2 trailing anatomy excluded initially. |
| Large Mushroom (`large_mushroom`) | Raised cap spots | **3** | Root proposed | Proposed | Part4: eight cap details. Avoid whole cap Part3 and mixed cap/base regions Part5/6. |
| Mushrooms (`mushrooms`) | Cap spots across group | **1** | Root proposed | Proposed | Part2: 18 spot components. Part4 stems and Part7 base excluded. |
| Coral (`coral`) | Branch-shaped colonies (one shared family) | **1 first**; ordering uncertain | Root proposed | Proposed | Mat_1_2_Color_2 on ten branch meshes; all ten together is intentional. Unused Default material may affect packing. No per-colony claim. |
| Volcano Island (`volcano_island`) | Flat pool/pocket patches | **2 first**; ordering uncertain | Root proposed | Proposed | Color_3 includes flat ground pockets and small upper patch; proposed lava interpretation follows geometry and context, requires visual approval. Unused Default may affect packing. |

## How the proposed indices were derived

The actual app uses `ModelEntity(contentsOf:)` in `Model.swift`, then prepares and clones for placement and restore. Existing user-verified Root mappings match the first-encountered bound-material sequence: Cottage Mesh_5 → 4, Campfire Part5/6/7 → 4/5/6, Lighthouse SearchBeam → 6. Bryce’s new Log Cabin Mesh_6 → **5** is additional user-reported corroboration, **not proof of an importer ordering rule**. No importer contract guarantees mesh traversal order equals material array order. We use that sequence only to prioritize a very short device search, never as production selectors.

For the regular Asset/Looks exports each mesh has its own material, in matching hierarchy/declaration order, so both common ordering hypotheses agree. Fishing Boat and Pirate Ship start at Part0/M0: index 5 means Part5, not M6. Waters repeat a material across mesh prims: first-use deduplication predicts Springs detail slot 2 and Swamp detail slot 1, while declaration ordering could put each at 0. Importers may duplicate slots per mesh rather than deduplicate; if the expected part is absent, inspect the reported slots, not an expanding guessed index list. Coral and Volcano declare unused Default materials; without runtime evidence we cannot say whether those are discarded or retain a slot. Start at the listed value, report actual array layout and do not silently shift an approved mapping.

Log Cabin index 5 is **User identified** exactly as supplied in the request. Device/iOS/tested commit, entity path, material type and restored-instance confirmation were not supplied. It must not be upgraded to a complete verified contract. The original five production mappings remain unchanged: Cottage Root 4; Campfire Root 4/5/6; Lighthouse Root 6.

## Exact shipped USD evidence

Mesh-highlight views were generated read-only from each exact package: world-transform mesh vertices, use the authored up axis, highlight one mesh against translucent whole-model context, then zoom fixture geometry. Face topology and connected-component bounds were inspected alongside the view. Labels and colours alone were not used as semantic evidence. These are host geometry views, not RealityKit rendering or iPhone appearance tests. All face-subset lists for these packages are empty.

### `log_cabin`

Shipped `App Ready USDZ/log_cabin.usdz`; SHA-256 `9c3f7ca8f7c8e120e0e38eac60e29cfc8beb246561b12adf091d274a86fe4772`.

- `/Asset/Mesh_6` → `/Asset/Looks/M6` (58 faces).

### `beach_hut`

Shipped `App Ready USDZ/beach_hut.usdz`; SHA-256 `68f423bf5b08e80b1c29d5cfd3c2c5cc9e402bbc28e7d7171f9f0641c67d2555`.

- `/Asset/Mesh_6` → `/Asset/Looks/M6` (10 faces).
- `/Asset/Mesh_7` → `/Asset/Looks/M7` (68 faces).

### `fishing_shack`

Shipped `App Ready USDZ/fishing_shack.usdz`; SHA-256 `a9b6ef1a00d929498bc4d505d96736cb85ec4a691c4c02fd412832ca67c90f54`.

- `/Asset/Mesh_6` → `/Asset/Looks/M6` (10 faces).
- `/Asset/Mesh_7` → `/Asset/Looks/M7` (34 faces).
- `/Asset/Mesh_8` → `/Asset/Looks/M8` (36 faces).

### `windmill`

Shipped `App Ready USDZ/windmill.usdz`; SHA-256 `21a28dd873c62793b13ea1f05b90320a1f05f9fb193b86dff150d33f3a32b207`.

- `/Asset/WindmillRig/Mesh_6` → `/Asset/Looks/M6` (20 faces).
- Existing animation: `/Asset/WindmillRig/windmill_sails_idle`. Materials must not alter rigs or playback.

### `dock`

Shipped `App Ready USDZ/dock.usdz`; SHA-256 `9753bfcc1be58e9728d921e0c3d57155572f94b2deb0f8ff7ea7d40e49a8b409`.

- `/Asset/Mesh_3` → `/Asset/Looks/M3` (140 faces).
- `/Asset/Mesh_4` → `/Asset/Looks/M4` (24 faces).

### `lighthouse`

Shipped `App Ready USDZ/lighthouse.usdz`; SHA-256 `fa0f87260659d1992bce982d4c1f616524797df725f4152a81e1c60a5bc8df11`.

- `/Asset/SearchRig/Mesh_3` → `/Asset/Looks/M3` (47 faces).
- `/Asset/SearchRig/SearchBeam` → `/Asset/Looks/SearchBeamMaterial` (16 faces).
- Existing animation: `/Asset/SearchRig/lighthouse_search_idle`. Materials must not alter rigs or playback.

### `watch_tower`

Shipped `App Ready USDZ/watch_tower.usdz`; SHA-256 `06006aae72ac5433b0a16ee76c94ea269fe2b16725e50919bd0407b5d2a0ae3a`.

- `/Asset/Mesh_4` → `/Asset/Looks/M4` (28 faces).
- `/Asset/Mesh_5` → `/Asset/Looks/M5` (24 faces).

### `fishing_boat`

Shipped `App Ready USDZ/fishingboat.usdz`; SHA-256 `fcb34094f72176b0a99c90b09be450ab4358a0e5f5c1f58e11fe8e4967ab491c`.

- `/Asset/Part5` → `/Asset/Looks/M5` (58 faces).
- `/Asset/Part6` → `/Asset/Looks/M6` (314 faces).

### `pirate_ship`

Shipped `App Ready USDZ/pirate_ship.usdz`; SHA-256 `6eedca6c6b3fdf2f40c305fe95d83f78ba3eddf1de744dac69dd1529ddbd0f13`.

- `/Asset/ShipRig/Part4` → `/Asset/Looks/M4` (653 faces).
- `/Asset/ShipRig/Part6` → `/Asset/Looks/M6` (108 faces).
- Existing animation: `/Asset/ShipRig/pirate_ship_small_waves_idle`. Materials must not alter rigs or playback.

### `boiling_magical_springs`

Shipped `App Ready USDZ/boiling_magical_springs.usdz`; SHA-256 `3b6d162a1c79280de520bffccb57dedde7bb5f9f6d2bacabb760685d22eb9fe7`.

- `/boiling_magical_springs/BoilingRig/PondBase` → `/Looks/mat_1_2_Color_2` (94 faces).
- `/boiling_magical_springs/BoilingRig/RaisedPool` → `/Looks/mat_1_3_Color_3` (64 faces).
- `/boiling_magical_springs/BoilingRig/GrowingBubbles` → `/Looks/mat_1_1_Color_1` (1728 faces).
- `/boiling_magical_springs/BoilingRig/PopRipples` → `/Looks/mat_1_1_Color_1` (480 faces).
- `/boiling_magical_springs/BoilingRig/BurstDroplets` → `/Looks/mat_1_1_Color_1` (192 faces).
- Existing animation: `/boiling_magical_springs/BoilingRig/boiling_magical_springs_idle`. Materials must not alter rigs or playback.

### `swampy_green_bubbling_water`

Shipped `App Ready USDZ/swampy_green_bubbling_water.usdz`; SHA-256 `5761edac91273cba25a7d2e7b5664601b233f92a4f37df94edf9de99cea8aaca`.

- `/swampy_green_bubbling_water/SwampRig/SwampSurface` → `/Looks/mat_1_2_Color_2` (2322 faces).
- `/swampy_green_bubbling_water/SwampRig/SoftRipples` → `/Looks/mat_1_1_Color_1` (16 faces).
- `/swampy_green_bubbling_water/SwampRig/OriginalSubsurface` → `/Looks/mat_1_1_Color_1` (44 faces).
- `/swampy_green_bubbling_water/SwampRig/GasBubbles` → `/Looks/mat_1_1_Color_1` (2016 faces).
- `/swampy_green_bubbling_water/SwampRig/PopRings` → `/Looks/mat_1_1_Color_1` (560 faces).
- Existing animation: `/swampy_green_bubbling_water/SwampRig/swampy_green_bubbling_water_idle`. Materials must not alter rigs or playback.

### `jellyfish`

Shipped `App Ready USDZ/jelly_fish.usdz`; SHA-256 `78144ee59b2db2ee04316cd257b146db5d234a092fb61c8f2ca2687f5b05c8fa`.

- `/Asset/BobRig/Part1` → `/Asset/Looks/M1` (2528 faces).
- `/Asset/BobRig/Part2` → `/Asset/Looks/M2` (2592 faces).
- `/Asset/BobRig/Part3` → `/Asset/Looks/M3` (3104 faces).
- `/Asset/BobRig/Part4` → `/Asset/Looks/M4` (1664 faces).
- Existing animation: `/Asset/BobRig/jellyfish_gentle_bob_idle`. Materials must not alter rigs or playback.

### `large_mushroom`

Shipped `App Ready USDZ/large_mushroom.usdz`; SHA-256 `5017f2c587d54b18b4566171c7b3f811c4997e413bf1b0100acd1368997e6424`.

- `/Asset/Part3` → `/Asset/Looks/M3` (103 faces).
- `/Asset/Part4` → `/Asset/Looks/M4` (136 faces).
- `/Asset/Part5` → `/Asset/Looks/M5` (168 faces).
- `/Asset/Part6` → `/Asset/Looks/M6` (167 faces).

### `mushrooms`

Shipped `App Ready USDZ/mushrooms.usdz`; SHA-256 `03f30998a135240b2a03669e96a4d02f40378f11acc3f57af283f463767b7a42`.

- `/Asset/Part2` → `/Asset/Looks/M2` (386 faces).
- `/Asset/Part4` → `/Asset/Looks/M4` (157 faces).
- `/Asset/Part7` → `/Asset/Looks/M7` (95 faces).

### `coral`

Shipped `App Ready USDZ/coral.usdz`; SHA-256 `5165fd93301dbb72b2986d2c8f7fdf6134a46242aa5a588611e8e140d93592d0`.

- `/Coral/Mesh_001_Coral_OpenSCAD_Model_1_1_1` → `/Looks/Mat_1_1_Color_1` (83 faces).
- `/Coral/Mesh_002_Coral_OpenSCAD_Model_1_1_2` → `/Looks/Mat_1_2_Color_2` (78 faces).
- `/Coral/Mesh_003_Coral_OpenSCAD_Model_1_1_3` → `/Looks/Mat_1_3_Color_3` (99 faces).
- `/Coral/Mesh_004_Coral_OpenSCAD_Model_1_1_4` → `/Looks/Mat_1_4_Color_4` (32 faces).
- The same four bindings repeat across all ten colonies (40 meshes); branch candidates are Mesh_002, 006, 010, 014, 018, 022, 026, 030, 034 and 038, each with the exact suffix pattern `Coral_OpenSCAD_Model_<colony>_1_2`. Mat_1_1 is tubular geometry; Mat_1_3/4 rounded colonies. A single branch-family effect is a proposed artistic choice, not authored fluorescence.

### `volcano_island`

Shipped `App Ready USDZ/volcano_island.usdz`; SHA-256 `21bb0b39c4e22f0abb5a45ee64fdae875cff8fc470c5d734079e4b270f26cc3e`.

- `/Root/OpenSCAD_Model_Color_3_1` → `/Looks/Color_3` (38 faces).

## Combined regions and skip decisions

- **Dock:** M3 contains two upper frame pieces and two low deck fixtures; treating all of M3 as a lamp would illuminate unrelated deck fittings. That proposal is **Blocked** if only M3 is controllable. M4 is a separate upper six-sided insert, making proposed slot 3 the better first test. If it is merely a cap rather than the visible emitting face, **Skip** the effect; do not substitute the combined M3 silently.
- **Lighthouse:** M3 joins the upper lantern and three lower rectangular windows. Combined illumination is reasonable if Bryce approves it. Lantern-only control is **Blocked** on this binding absent finer importer separation. Beam slot 6 is already verified and outside the new mapping.
- **Pirate Ship:** Part6 combines four aft panels and three cylinders above them. Combined window/lantern illumination is plausible. Skip the hardware/porthole group Part4 and reject the effect if the cylinders prove unrelated decoration.
- **Magical Springs:** the three animation detail meshes share one binding and are all suitable for a combined magical detail effect. Separate per-detail intensity is not established. PondBase and RaisedPool must remain authored; no uniform glowing slab is proposed.
- **Swamp:** ripples, bubbles, rings and OriginalSubsurface share one binding. A restrained combined effect is conditional; **Blocked** for bubbles-only control if flattened into one slot. Skip if subsurface or unwanted base fragments visibly glow; do not alter water transparency.
- **Mushrooms:** spots can glow together; individual spot control is unnecessary. Large Mushroom Part5/6 also cover base decorations, so skip those for cap-only emission.
- **Coral:** branch-family illumination across ten copies is suitable only as an approved visual direction. Individual-colony control is not established; shared binding alone is not a reason to remodel.
- **Volcano:** Color_3 covers distinct flat pockets on the island top plus a small upper patch, rather than the entire cone/base. This supports a proposed lava-pool interpretation beyond its orange colour. Confirm that interpretation visually; **Skip** if those are intended as non-lava terrain.
- **Beach Hut/Fishing Shack/Watch Tower:** skip circular ornaments, knobs and thin ledges. Watch Tower’s hanging six-sided object is a fixture candidate, not a proven emissive lens; skip if Bryce does not recognize it as a lantern.

No whole asset requires an unconditional skip before the targeted tests, but the conditional skips above are deliberate alternatives to artificial glow. No Blender task or material split is authorized by this report.

## Animation/export history corroboration

The retained workspace generation scripts were reviewed, not executed: `magical-pond/build.py` constructs hemispherical GrowingBubbles, expanding PopRipples and BurstDroplets with the same detail binding; `swamp-water/build.py` constructs GasBubbles/PopRings and retains below-base OriginalSubsurface; `jellyfish-bob/build.py` explicitly identifies Part3 bell components for motion ownership; `pirate-ship-rock/build.py` preserves each original Part/material while adding a ship joint; `windmill-turn/build.py` preserves original bindings while animating sails. These workspace scripts are not tracked repository source and are corroboration only. Exact shipped mesh/binding/animation evidence above is authoritative. Original/archive exports were not used to infer current runtime indices.

## Focused remaining device checks

1. Record iPhone, iOS and tested commit. In Debug place two copies and try only the shortlisted slots first. Confirm path, zero-based index, type and total count in the inspector. For Log Cabin begin directly at 5 and verify the reported window result on a restored copy.
2. Check the named part highlights, the second copy stays unchanged, and no wall, deck, hull, stem or pool surface unintentionally highlights. Test combined groups explicitly: Dock, Lighthouse, Pirate Ship, Springs, Swamp and Coral. Reject a mismatched mapping rather than approving the nearest colour.
3. Close/reset the preview, change lighting, test animation and pause where present, then Save → Clear → Restore and confirm the same region remains addressable without transform changes. Copy a report with Placed/Restored phase and Yes/No answers. For ambiguous packing, return the observed slot list once; no need to manually explore every material on every asset.

No Apple tooling/RealityKit/iPhone is available on this Linux host. No new runtime index, visual effect, PBR type/layout or placed/restored contract is claimed verified. D.2 remains gated on review and approval.

## Reproduction and validation

Inspection used the existing `Scripts/audit_asset_parts.py` `audit(entry)` function with manifest entries filtered to the 16 IDs above (OpenUSD via `PYTHONPATH=/workspace/work/usd-audit-deps`, byte-read only). The helper returns exact mesh paths, resolved binding paths, faces, subsets, components, animation prims and SHA-256. Mesh views used `UsdGeom.XformCache().GetLocalToWorldTransform(prim)`, `GetPointsAttr`, `GetFaceVertexCountsAttr`, `GetFaceVertexIndicesAttr` and Matplotlib `Poly3DCollection`; no USD layer was edited or exported. Older missing MaterialBindingAPI warnings remain as recorded in the asset audit; resolved bindings are source evidence, not runtime proof. The first local helper name shadowed Python’s inspect module; renaming it resolved the host-only script error before inspection completed.

- Exact-package inspection: **16/16 complete**, zero inspection failures after that correction.
- `python3 Scripts/validate_assets.py`: **passed**, 68 manifest entries / 68 USDZ files, thumbnail decoding and live-resource checks.
- `git diff --check`: passed.
- App behavior, five production mappings, manifest and all 136 live USDZ/PNG resources unchanged against the reviewed commit.
- Documentation-only pass: no new app tests or build required; Xcode/RealityKit/device verification unavailable and pending as above.

## Pass 072D.2A status

The nine architectural rows above now have an opt-in **Debug-only** automatic illumination experiment; see [ArchitecturalIllumination.md](ArchitecturalIllumination.md). This changes no confidence classification or predicted index. No new selector is RealityKit/device-verified and none is promoted to Release. The seven natural/magical proposals remain out of scope. Runtime-layout observations and explicit device acceptance are required before production promotion.

## Reported architectural acceptance — 072D.2A

Bryce reports **18/18 architectural acceptance checks passed** and authorizes proceeding directly to 072D.2B. No per-step breakdown, exact tested commit, iPhone model, iOS version or runtime layout reports were supplied with that confirmation. Record this as consolidated user-reported device acceptance; do not individually sign off every item of the longer village checklist or invent array counts/selectors. Combined with the earlier 63 environmental-material checks, there are **81 reported successful checks**. These are not new Codex device runs or measured performance results.

Architectural effects remain Debug-gated. Production promotion for **both architectural and natural/magical batches is deferred to 072D.3**, after the new batch is reviewed and complete selector contracts are recorded. Natural/magical device acceptance is pending.

See [NaturalMagicalIllumination.md](NaturalMagicalIllumination.md) for the guarded seven-asset 072D.2B experiment. Proposed numeric indices are unchanged from the shortlist, no alternate index is selected automatically, and no new production mapping or audit classification is promoted.
