# Pass 072D.1 — Environmental emission inspection handoff

Reviewed main: `858972651cdb659dc4560313fd710cf24302136c` (merge of production PR #75). This stage expands Debug investigation only. Stage 072D.2 is blocked until Bryce returns physical-iPhone selector evidence. No new production mappings or calibration values are enabled. The existing five selectors, package hashes, maxima and shared profiles remain unchanged.

## Bryce’s consolidated production acceptance (Pass 072D.1 record)

| Category | Reported iPhone result |
| --- | --- |
| Small Cottage | 7/7 passed |
| Campfire | 5/5 passed |
| Lighthouse | 5/5 passed |
| Lighting and animation controls | 5/5 passed |
| Debug inspector | 3/3 passed |
| Persistence and lifecycle | 8/8 passed |
| Total B.3 | **33/33 passed** |

Together with B.2’s 30/30, this is **63 reported successful device checks**. Cottage, Campfire and Lighthouse are device-accepted production pilots. Bryce confirmed automatic profile response, new-placement inheritance, Default authored restoration, isolation, animation and individual/global pause compatibility, Debug precedence, saved-world restoration, unchanged transforms, independent editing, repeated Clear/Restore and session cleanup. No visual issues, stale behavior or slowdown were reported. Absence of observed slowdown is not a measured performance improvement.

The exact tested commit, iPhone model and iOS version were not supplied. This consolidated report does **not** mark each item of the historical granular 55-step checklist as individually executed. New expansion candidates remain unverified; see [072D.1 handoff](EnvironmentalEmissionExpansion.md).

## Evidence and candidate inventory

Read-only OpenUSD inspection covered all 68 exact manifest packages. Reproduce with `PYTHONPATH=/path/to/usd-core python3 Scripts/audit_asset_parts.py > /tmp/parts.json`. The existing [asset audit](AssetPartsAudit.md) supplies component geometry evidence; USD mesh/material paths below are **not RealityKit selectors**. All 16 new investigations are “Separated in USDZ; runtime unverified” where separation exists; semantic uncertainty is stated explicitly. No candidate is promoted to runtime-ready. Editable source availability remains as recorded in the asset audit; no source/export change is authorized.

| Asset ID | Exact shipped file | USD meshes / animation records | Inspection target and device checkpoint |
| --- | --- | --- | --- |
| `log_cabin` | `App Ready USDZ/log_cabin.usdz` | 6 / 0 | Mesh_6 / Looks/M6: two window components; test both together. |
| `beach_hut` | `App Ready USDZ/beach_hut.usdz` | 7 / 0 | Mesh_6 and Mesh_7 thin exterior panels: establish windows versus trim visually. |
| `fishing_shack` | `App Ready USDZ/fishing_shack.usdz` | 8 / 0 | Mesh_6 exterior panel, Mesh_7/8 front details: function unresolved. |
| `windmill` | `App Ready USDZ/windmill.usdz` | 7 / 1 | WindmillRig/Mesh_6 / Looks/M6: two window regions; preserve rotating sails. |
| `dock` | `App Ready USDZ/dock.usdz` | 10 / 0 | Mesh_3 combines upper lamp region and lower deck fixtures. Mesh_4 may be a cap. Reject unwanted deck glow; identify actual lens. Preserve deck supports. |
| `lighthouse` | `App Ready USDZ/lighthouse.usdz` | 7 / 1 | SearchRig/Mesh_3 / Looks/M3 combines upper lantern and three lower windows; not lantern-only. Existing beam slot 6 unchanged. |
| `watch_tower` | `App Ready USDZ/watch_tower.usdz` | 7 / 0 | Mesh_4/5 fixture geometry: lens function unproven; colour alone is insufficient. |
| `fishing_boat` | `App Ready USDZ/fishingboat.usdz` | 16 / 0 | Cabin-window/lamp semantics unresolved; inspect actual placed model. |
| `pirate_ship` | `App Ready USDZ/pirate_ship.usdz` | 13 / 1 | Lantern/window semantics unresolved; preserve ship rocking rig. |
| `boiling_magical_springs` | `App Ready USDZ/boiling_magical_springs.usdz` | 5 / 1 | BoilingRig: PondBase, RaisedPool, GrowingBubbles, PopRipples, BurstDroplets. Details share a binding; test whether runtime separates them. Preserve raised pool/waterline and 61-joint rig. |
| `swampy_green_bubbling_water` | `App Ready USDZ/swampy_green_bubbling_water.usdz` | 5 / 1 | SwampRig: SwampSurface, SoftRipples, OriginalSubsurface, GasBubbles, PopRings. Details share binding; test separation without changing transparency or 102-joint rig. |
| `jellyfish` | `App Ready USDZ/jelly_fish.usdz` | 4 / 1 | BobRig/Part1–4: body-region semantics unresolved; preserve 17-joint bobbing rig. |
| `large_mushroom` | `App Ready USDZ/large_mushroom.usdz` | 7 / 0 | Seven meshes: identify cap details visually; do not illuminate stalk by assumption. |
| `mushrooms` | `App Ready USDZ/mushrooms.usdz` | 7 / 0 | Seven meshes: identify selected details, shared slots may affect multiple mushrooms. |
| `coral` | `App Ready USDZ/coral.usdz` | 40 / 0 | 40 meshes and four used bindings: fluorescent region is proposed, not established; test shared-region scope. |
| `volcano_island` | `App Ready USDZ/volcano_island.usdz` | 5 / 0 | Five meshes: lava presence and independent control unresolved; no glow merely because a material is orange. |

### Package revisions inspected

- `log_cabin`: `9c3f7ca8f7c8e120e0e38eac60e29cfc8beb246561b12adf091d274a86fe4772`
- `beach_hut`: `68f423bf5b08e80b1c29d5cfd3c2c5cc9e402bbc28e7d7171f9f0641c67d2555`
- `fishing_shack`: `a9b6ef1a00d929498bc4d505d96736cb85ec4a691c4c02fd412832ca67c90f54`
- `windmill`: `21a28dd873c62793b13ea1f05b90320a1f05f9fb193b86dff150d33f3a32b207`
- `dock`: `9753bfcc1be58e9728d921e0c3d57155572f94b2deb0f8ff7ea7d40e49a8b409`
- `lighthouse`: `fa0f87260659d1992bce982d4c1f616524797df725f4152a81e1c60a5bc8df11`
- `watch_tower`: `06006aae72ac5433b0a16ee76c94ea269fe2b16725e50919bd0407b5d2a0ae3a`
- `fishing_boat`: `fcb34094f72176b0a99c90b09be450ab4358a0e5f5c1f58e11fe8e4967ab491c`
- `pirate_ship`: `6eedca6c6b3fdf2f40c305fe95d83f78ba3eddf1de744dac69dd1529ddbd0f13`
- `boiling_magical_springs`: `3b6d162a1c79280de520bffccb57dedde7bb5f9f6d2bacabb760685d22eb9fe7`
- `swampy_green_bubbling_water`: `5761edac91273cba25a7d2e7b5664601b233f92a4f37df94edf9de99cea8aaca`
- `jellyfish`: `78144ee59b2db2ee04316cd257b146db5d234a092fb61c8f2ca2687f5b05c8fa`
- `large_mushroom`: `5017f2c587d54b18b4566171c7b3f811c4997e413bf1b0100acd1368997e6424`
- `mushrooms`: `03f30998a135240b2a03669e96a4d02f40378f11acc3f57af283f463767b7a42`
- `coral`: `5165fd93301dbb72b2986d2c8f7fdf6134a46242aa5a588611e8e140d93592d0`
- `volcano_island`: `21bb0b39c4e22f0abb5a45ee64fdae875cff8fc470c5d734079e4b270f26cc3e`

## Debug workflow and shortest iPhone checklist

1. Record app commit, iPhone model and iOS version. Use a Debug build. Place two copies of one candidate and select one → **Inspect Materials (Debug)**. Existing three pilots plus the 16 candidates give 18 unique eligible IDs. Release has no inspector or reporting UI.
2. Read the stable ID, discovered slot count, entity name path, child-index path, zero-based material index and type. Tap one slot for the existing magenta emission preview. Unsupported types remain inspection/report-only: no material conversion occurs. Report ambiguous/missing layouts rather than guessing. Loader/placed/restored one-shot logs include hierarchy/clip observations.
3. Identify the actual affected visual region. Check the second copy is unchanged; note unrelated geometry and animation behavior. Test individual/global pause, profile changes under the override, closing the inspector, and Default restoration. Unsupported material rows can also be selected and reported.
4. Fill the region and explicit Yes/No/Not checked/Not applicable answers. Choose Placed or Restored accurately. **Record and Copy Material Report** copies a JSON session report; paste it into the handoff. Reports retain at most the latest 256 value-only observations, replace the same instance/path/slot/phase entry, and clear on leaving/re-entering the builder. Copy before leaving. No report is stored in saved worlds or preferences.
5. Repeat the candidate-specific checks above. Save → Clear → Restore in another AR location; inspect the same region again and mark Restored. Verify unchanged transforms, animation, transparency, waterline and Dock supports. Deletion/Clear and builder exit must leave no preview behind. Recheck the existing Cottage, Campfire and Lighthouse production effects.

### Blank return table (repeat rows as needed)

Device / iOS / tested commit: **pending**

| Asset ID | Instance ID | Phase | Runtime entity path (array) | Child indices | Material index/type | Visible region | Isolated? | Unrelated geometry? | Animation functional? | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| | | | | | | | | | | |

No runtime mapping is supplied in this document. A USD name, material number or shared binding alone never authorizes production emission or Blender remodeling.

## Follow-ups by owner

- **Bryce:** execute the Debug checklist and return reports, screenshots if useful, device/iOS and tested commit. All new candidate device checks are pending.
- **Codex:** resolve any flattening/import limitations using actual loader/placed/restored evidence. Only after approved isolated mappings arrive, propose D.2 registry additions using existing ownership and safety checks. Do not alter the loader just to preserve hypothetical parts.
- **Claude:** no asset task authorized yet. If runtime evidence proves a combined binding blocks a desired region, propose only that material split for the named asset/part. Preserve appearance, scale, origin, ground contact/waterline, existing clips/rig/weights, and Dock/water support geometry. Prefer material binding separation to new meshes. Lighthouse lantern-only and Dock lens are conditional candidates, not assignments.

## Validation

Automated host validation and Apple-tool availability are recorded with this PR. No new RealityKit runtime or iPhone result is claimed. The shipped-package audit is read-only. All 68 USDZ and 68 referenced PNG files must remain byte-identical to baseline. Historical B.3 acceptance above is user-reported evidence, not a new test run.

### Executed checks for this pass

- `python3 Scripts/validate_assets.py`: passed, 68 manifest entries / 68 USDZs; referenced PNG decoding and live LFS checks passed.
- Read-only OpenUSD audit: completed for all 68 packages, including all 16 candidates; no package inspection errors.
- Baseline Git-object comparison: all 136 live USDZ/PNG resources unchanged. Manifest unchanged.
- Static removal of `#if DEBUG` sections: all four changed app files identical to baseline in non-Debug code. This verifies source exclusion, not a successful Release compilation.
- `git diff --check`: passed.
- Added XCTest coverage: 16-candidate eligibility / unchanged five production mappings, value-only JSON round trip and replacement/bounds/clear, candidate two-copy isolation and authored restoration/session cleanup, plus all candidate packages through production load/placed/restored clones. Existing unsupported, ambiguous, stale-instance and pilot assertions remain intact.
- Focused XCTest and full XCTest attempted: unavailable (`xcodebuild` absent on Linux).
- Debug Simulator, Release Simulator, generic iOS Debug and generic iOS Release build commands attempted: unavailable for the same reason. No Apple SDK, RealityKit runtime or physical iPhone is available here. Compilation and new runtime/device verification remain pending; no new selector is declared verified.

**Stop gate:** D.1 investigative implementation and handoff prepared; D.2 remains on hold pending Bryce’s verified material mappings. No production expansion is included.

## Pass 072D.2A — guarded architectural investigation

See [ArchitecturalIllumination.md](ArchitecturalIllumination.md) for the nine **Debug-only** automatic proposals, exact package checks, observed-layout contract, reporting and consolidated village checklist. The existing five verified production entries and profiles remain unchanged. The 072D.1 stop gate has now been extended by explicit user authorization for this Debug experiment; no new mapping is approved for Release. All nine physical-device results remain pending (Log Cabin index 5 alone was user-identified earlier). Natural/magical candidates are excluded. PR #77's mapping investigation was referenced without merging it.

## Reported architectural acceptance — 072D.2A

Bryce reports **18/18 architectural acceptance checks passed** and authorizes proceeding directly to 072D.2B. No per-step breakdown, exact tested commit, iPhone model, iOS version or runtime layout reports were supplied with that confirmation. Record this as consolidated user-reported device acceptance; do not individually sign off every item of the longer village checklist or invent array counts/selectors. Combined with the earlier 63 environmental-material checks, there are **81 reported successful checks**. These are not new Codex device runs or measured performance results.

Architectural effects remain Debug-gated. Production promotion for **both architectural and natural/magical batches is deferred to 072D.3**, after the new batch is reviewed and complete selector contracts are recorded. Natural/magical device acceptance is pending.

See [NaturalMagicalIllumination.md](NaturalMagicalIllumination.md) for the guarded seven-asset 072D.2B experiment. Proposed numeric indices are unchanged from the shortlist, no alternate index is selected automatically, and no new production mapping or audit classification is promoted.
