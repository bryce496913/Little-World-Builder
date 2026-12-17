# Pass 072D.2B — Natural and magical illumination Debug preview

Reviewed `main` at **`9165a2f69781ca817621e4a253fa42f5554cc06e`** (PR #78 merged). Branch: `codex/natural-magical-illumination`. This is an opt-in, package-checked Debug experiment using the existing material owner. Stop before joint production promotion in 072D.3.

## Reported architectural acceptance — 072D.2A

Bryce reports **18/18 architectural acceptance checks passed** and authorizes proceeding directly to 072D.2B. No per-step breakdown, exact tested commit, iPhone model, iOS version or runtime layout reports were supplied with that confirmation. Record this as consolidated user-reported device acceptance; do not individually sign off every item of the longer village checklist or invent array counts/selectors. Combined with the earlier 63 environmental-material checks, there are **81 reported successful checks**. These are not new Codex device runs or measured performance results.

Architectural effects remain Debug-gated. Production promotion for **both architectural and natural/magical batches is deferred to 072D.3**, after the new batch is reviewed and complete selector contracts are recorded. Natural/magical device acceptance is pending.

## Scope, controls and candidate mappings

In a Debug builder, open **Lighting → Preview Natural & Magical Illumination (Debug)**, then compare Day/Evening/Night/Default. It starts off independently of the architectural preview. **Copy Natural & Magical Runtime Report (Debug)** copies this batch only; the existing architectural report remains architectural-only. The lighting label indicates either/both previews. Clear/Restore retains both choices within the session; exit resets both.

Root below is the proposed registered ModelEntity renderer, not a USD prim selector. All seven indices are **proposed** and all natural device checks remain **pending**. No approved array count is inferred from USD mesh count. One primary slot per asset keeps the first device test focused; optional Jellyfish slot 3 and alternate water packing predictions are not automatically enabled.

| Stable ID | Exact file in `App Ready USDZ/` | Proposed root index | Target | Response | Maximum |
| --- | --- | ---: | --- | --- | ---: |
| `boiling_magical_springs` | `boiling_magical_springs.usdz` | 2 | Bubbles, pop rings and droplets | Magical water | 0.8 |
| `swampy_green_bubbling_water` | `swampy_green_bubbling_water.usdz` | 1 | Ripples, bubbles and rings (shared with subsurface) | Magical water | 0.8 |
| `jellyfish` | `jelly_fish.usdz` | 2 | Primary bell region | Bioluminescence | 0.8 |
| `large_mushroom` | `large_mushroom.usdz` | 3 | Raised cap spots | Magical mushrooms | 0.8 |
| `mushrooms` | `mushrooms.usdz` | 1 | Grouped cap spots | Magical mushrooms | 0.8 |
| `coral` | `coral.usdz` | 1 | Shared branching colony family | Fluorescence | 0.6 |
| `volcano_island` | `volcano_island.usdz` | 2 | Possible lava pool/pocket patches | Lava | 1.2 |

Emission colour is the selected material's **authored base-colour tint**, not its usually unlit emissive colour. The inspected packages use solid colour bindings; this does not establish a general texture-to-emission workflow. PBR materials are copied by value and only emissive colour/intensity are changed. Opacity/blending, textures, roughness, metallic, culling and other fields remain authored. Zero strength and Default return the full original material. No replacement material, glow shader, light, bloom, collision rebuild or asset change is introduced. Maxima are provisional art values, not measured luminance.

| Shared response | Morning | Day | Evening | Night |
| --- | ---: | ---: | ---: | ---: |
| Magical water | 0.20 | 0.10 | 0.55 | 1.00 |
| Bioluminescence | 0.10 | 0.00 | 0.45 | 1.00 |
| Magical mushrooms | 0.10 | 0.00 | 0.50 | 1.00 |
| Coral fluorescence | 0.10 | 0.00 | 0.40 | 0.80 |
| Lava | 0.70 | 0.60 | 0.85 | 1.00 |

These are normalized multipliers from the earlier 072D direction, carried by the **existing** lighting profiles/Auto interpolation. Water and lava stay subtly active during Day; the other effects return authored daytime appearance. Default always restores authored. No timer or per-frame traversal is added. Animation pause never stops the environmental clock.

## Source evidence and limitations

The exact mesh/binding evidence is in `EnvironmentalEmissionMaterialMappings.md` and `AssetPartsAudit.md`; their proposed confidence classifications remain unchanged. The shortlist’s first-use packing hypothesis is not a RealityKit ordering contract.

- **Springs:** `/boiling_magical_springs/BoilingRig/` GrowingBubbles, PopRipples and BurstDroplets share `/Looks/mat_1_1_Color_1`. Slot 2 is the first-use prediction. A different importer may put it at 0 or split slots; never fall back automatically. PondBase and RaisedPool must not glow uniformly. Preserve raised-pool height, 61-joint animation and boat waterline.
- **Swamp:** `/swampy_green_bubbling_water/SwampRig/` SoftRipples, GasBubbles, PopRings and OriginalSubsurface share `/Looks/mat_1_1_Color_1`. Slot 1 is proposed, with the known subsurface limitation. Reject/skip if unwanted subsurface/base fragments glow, water turns opaque or the selected slot is the whole surface. Preserve the 102-joint animation and transparency.
- **Jellyfish:** `/Asset/BobRig/Part3` → `/Asset/Looks/M3`, proposed slot 2, targets bells. Trailing anatomy and optional Part4/slot3 are excluded initially. Preserve the 17-joint bobbing animation.
- **Large Mushroom:** `/Asset/Part4` → M4, slot 3, eight raised cap details. Avoid the stalk and mixed cap/base decoration regions.
- **Mushrooms:** `/Asset/Part2` → M2, slot 1, grouped cap spots. Preserve stems and base.
- **Coral:** `/Coral/Mesh_002_Coral_OpenSCAD_Model_1_1_2` and equivalent Mesh_006/010/014/018/022/026/030/034/038 bind `/Looks/Mat_1_2_Color_2`. All ten branching colonies share this material, intentionally treated as a family. Slot 1 packing is uncertain because an unused Default material exists. No individual-colony or authored fluorescence claim.
- **Volcano:** `/Root/OpenSCAD_Model_Color_3_1` → `/Looks/Color_3`, proposed slot 2, covers flat pockets and a small upper patch. Geometry/context support a possible lava interpretation; Bryce must approve that interpretation. Skip if it is non-lava terrain or the slot targets the cone/base. An unused Default material makes packing uncertain.

### Package identities

- `boiling_magical_springs`: `3b6d162a1c79280de520bffccb57dedde7bb5f9f6d2bacabb760685d22eb9fe7`
- `swampy_green_bubbling_water`: `5761edac91273cba25a7d2e7b5664601b233f92a4f37df94edf9de99cea8aaca`
- `jellyfish`: `78144ee59b2db2ee04316cd257b146db5d234a092fb61c8f2ca2687f5b05c8fa`
- `large_mushroom`: `5017f2c587d54b18b4566171c7b3f811c4997e413bf1b0100acd1368997e6424`
- `mushrooms`: `03f30998a135240b2a03669e96a4d02f40378f11acc3f57af283f463767b7a42`
- `coral`: `5165fd93301dbb72b2986d2c8f7fdf6134a46242aa5a588611e8e140d93592d0`
- `volcano_island`: `21bb0b39c4e22f0abb5a45ee64fdae875cff8fc470c5d734079e4b270f26cc3e`

## Shared ownership and safety

The existing Debug candidate configuration type now accepts a semantic role and maximum override; it is reused for both batches. The existing material owner uses the same weak registration metadata, root identity/parent validation, package gate, observed-layout capture, authored PBR Slot and batched assignment mechanism. It does not add a natural material cache or parallel application path. The historical internal observation type name is retained for compatibility; a batch field separates reports. Inspector JSON has separate optional architectural/natural observation fields.

Each candidate needs its exact filename/SHA, actual root renderer, in-range proposed index and supported PBR type. The observed count is cached for layout drift checks, not promoted to an approved contract. A failed package/root/index/type/layout leaves the candidate rejected, with no guessed replacement index. Material preview isolation, Default cancellation and closing the inspector still use the existing baseline. The per-asset rejected/skip/requires-separation decision suppresses that candidate for the rest of the builder session. Rejecting a natural asset cannot disable an architectural effect, and toggling either batch off restores only that batch. Explicit magenta remains highest precedence.

Metadata/package caches are bounded by the current registered candidates and fixed allowlist (18 distinct IDs across the five production slots and both batches). Removal/Clear releases instance slots/observations/weak registrations. Session exit clears preview/rejection state; a reused UUID captures the new entity’s own baseline. Registration applies active levels before playback startup. Saved transforms/schema, collision helpers, water/Dock targeting and animation owners are untouched.

## Consolidated iPhone acceptance — all new checks pending

Record iPhone/iOS/tested commit and copy the automatic report once. Keep architecture preview available for the cross-batch regression.

1. Place Springs, Swamp, Jellyfish, both Mushroom assets, Coral and Volcano alongside an accepted building, Lighthouse/Campfire and water/boat controls. Enable Natural & Magical Preview; compare Default → Day → Morning → Evening → Night → Auto. Check subtle detail illumination, authored colour, daytime water/lava, and exact Default restoration. No screenspace tint or camera/guide change.
2. Verify each named target. Look at both water tiles from close/grazing angles: transparency, animated bubbles/rings, rims, raised pool and waterline must remain intact. Place a boat on raised water in Free/Grid and near an edge. Reject the mapping if a whole slab, underside or inappropriate surface glows. Confirm only bell regions, cap spots, branching family and approved lava pockets respond; skip effects whose visual meaning is unsuitable.
3. Place two copies of an animated natural asset. Pause one, then Pause All, and switch lighting; neither playback time nor pause state may change. Place a new animated copy under global pause at Night: it must start paused and inherit emission. Rotate/scale/change height; no material operation should change a transform.
4. Save → Clear → Restore at another AR location. Verify instance IDs and root-local transforms, current preview/lighting, animation and matching material region. Copy Placed/Restored inspector observations with region, isolation, unrelated geometry, animation, restoration and visual decision.
5. With both previews on, turn each off/on independently. Natural toggle must leave accepted windows/lanterns and Lighthouse beam correct; architecture toggle must leave natural effects correct. Try magenta → profile change → close, then Default while inspecting. Delete/Clear and leave/reopen: no stale state; new session is Default with both previews off.

| Candidate | Intended region / no unrelated glow | Transparency / animation | Placed + restored | Decision |
| --- | --- | --- | --- | --- |
| `boiling_magical_springs` | Pending | Pending / N/A | Pending | Pending |
| `swampy_green_bubbling_water` | Pending | Pending / N/A | Pending | Pending |
| `jellyfish` | Pending | Pending / N/A | Pending | Pending |
| `large_mushroom` | Pending | Pending / N/A | Pending | Pending |
| `mushrooms` | Pending | Pending / N/A | Pending | Pending |
| `coral` | Pending | Pending / N/A | Pending | Pending |
| `volcano_island` | Pending | Pending / N/A | Pending | Pending |

Return Accepted / Incorrect material / Combined unsuitable / Skip / Requires separation with the copied runtime report (root/path, type/count, package, index). Successful application is not semantic acceptance. Do not authorize Blender splitting solely from shared source bindings; a device-demonstrated limitation must name the minimal required separation while preserving appearance, scale/origin, contact/waterline, rigs and support geometry.

## Verification and handoff

Focused coverage is added for exact seven candidates/Release exclusion, shared response interpolation and midnight continuity with injected clock, independent toggles/reports/rejection, authored and non-emissive property preservation, template/instance isolation, magenta precedence, no cumulative emission, real package gates and shipped placed/restored clones. Existing architectural, animation, placement and persistence coverage is retained. No iPhone, RealityKit or Xcode is available on this Linux host, so no new visual/runtime acceptance or successful Apple compilation is claimed. Test/build command outcomes are appended below.

**Stop after this Debug batch.** 072D.3 will jointly promote only accepted mappings with full actual runtime contracts; no new architectural or natural entry is in the Release registry here.

### Executed host checks

- `python3 Scripts/validate_assets.py`: passed, 68 entries / 68 USDZ, PNG decoding and live resource checks.
- All seven SHA-256 pins match exact shipped packages. All 136 USDZ/PNG Git hashes match baseline.
- Five production registry entries and nine architectural identities/indices unchanged. No new clock/timer, placement, persistence, animation implementation, manifest or Xcode wiring change.
- Static Release-source checks exclude both candidate batches, additional response roles and controls; not a compiled Release verification.
- `git diff --check`: passed.
- Focused and full XCTest commands attempted: unavailable, `xcodebuild` absent on Linux.
- Debug/Release Simulator and generic iOS Debug/Release builds attempted: unavailable for the same reason.
- No new iPhone or RealityKit verification performed. Seven natural/magical visual mappings remain pending; architectural 18/18 is user-reported historical acceptance.
