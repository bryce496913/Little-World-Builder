# Production environmental emission — Pass 072B.3

## Revision and device evidence

Reviewed baseline: `main` at **`21d292e`** (PR #74 merged). Branch: `codex/production-environmental-emission`. The existing ModelEntity loader, placement/collision path, SceneLightingController, animation owner and schema-v2 persistence remain in use. The original dirty `codex/world-save-confirmation` checkout is preserved.

**Bryce reported all 30 Pass 072B.2 physical-iPhone checks passed on December 16, 2026:** Small Cottage 6/6, Campfire 9/9, Lighthouse 7/7, persistence/regression 8/8. Independent material control, two-copy isolation, animation/pause compatibility, original-material restoration and saved-world restoration were confirmed. The exact iPhone model, iOS version, tested commit and console logs were **not supplied**. These reported results establish the following selector contract; they do not establish acceptance of the new automatic production implementation.

| Stable ID | Semantic role | Verified runtime selector | USD audit mapping | Status |
| --- | --- | --- | --- | --- |
| `small_cottage` | Window group (three panels together) | Root, zero-based material **4**, PhysicallyBasedMaterial | `/Asset/Mesh_5` → `/Asset/Looks/M5` | S1 |
| `campfire` | Flame | Root, material **4**, PhysicallyBasedMaterial | `/Asset/FireRig/Part5` → M5 | S1 |
| `campfire` | Inner fire | Root, material **5**, PhysicallyBasedMaterial | `/Asset/FireRig/Part6` → M6 | S1 |
| `campfire` | Sparks | Root, material **6**, PhysicallyBasedMaterial | `/Asset/FireRig/Part7` → M7 | S1 |
| `lighthouse` | Searchlight beam | Root, material **6**, PhysicallyBasedMaterial | `/Asset/SearchRig/SearchBeam` → SearchBeamMaterial | S1 |

**Root means the registered placed/restored ModelEntity**, not an entity whose literal name must be `Root`, and not a USD prim path. Only these five regions are promoted in `AssetPartsAudit.md`. The Lighthouse M3 lantern/lower-window region is excluded. Individual Cottage windows and other assets remain outside the contract.

## Central configuration and package gate

`EnvironmentalMaterialConfiguration.registry`, in the existing compiled `CustomARView.swift` alongside scene lighting, is the typed allowlist. Each entry has catalog ID, root selector, zero-based index, required PhysicallyBasedMaterial type, expected root material-array count, package SHA-256, semantic role, colour, response policy and maximum intensity. No manifest/schema/resource wiring changes are needed.

| Asset | Required root material count | SHA-256 pinned to current shipped USDZ |
| --- | ---: | --- |
| `small_cottage` | 5 | `272320ad0046d410bde6d1b60ef39412360a5988a6a7fa03f889097be532f63d` |
| `campfire` | 12 | `4fe2d54e9529d5e3aa32364e72e1c3b4be31b3b5a1ef66234f41354686926641` |
| `lighthouse` | 7 | `fa0f87260659d1992bce982d4c1f616524797df725f4152a81e1c60a5bc8df11` |

These package identities were measured from the reviewed repository, not supplied as the identity of Bryce's tested binary. They conservatively pin the selector configuration to the currently shipped exports. Validation checks exact filename/package hash, root ModelComponent, material count, index ranges and supported types before capturing any slot. A failed contract leaves the asset unmodified and records a per-instance rejection reason; it never searches another entity/index as a fallback. All three Campfire targets must validate before that instance is controlled. Runtime type/count drift stops further control; restoration does not overwrite an array whose layout is no longer safe.

Hashes are checked once per asset URL/file-size/modification-date identity and cached in a dictionary with at most one entry for each of the three allowlisted catalog IDs. The cache stores only metadata/results, not models/materials. A new binary revision must be reviewed and its selectors revalidated before updating the hash. A future RealityKit importer could reorder indistinguishable material slots while retaining their count/types; package pinning does not prove compatibility with every future importer. Re-run the shipped-model tests and visual selector check after importer/SDK changes rather than guessing new indices.

## One authoritative lighting state and one material owner

`SceneLightingController` remains authoritative for Default/Auto/Manual and its existing local-clock timer/foreground/time-zone notifications. `SceneLightingProfile.emission` carries shared `EnvironmentalEmissionLevels`, interpolated with the same fraction/keyframes as light colour/intensity/environment exponent. No second clock or time-of-day calculation exists.

`WorldManager.environmentalMaterials` is the lifetime/binding service, **not another lighting controller**. It receives only resolved emission levels from the existing lighting owner. It has no timer, clock, light source, shader effect or preferences. `ARViewContainer.makeUIView` binds the service to the lighting owner during session setup. Debug and Release both run production emission; only the explicit inspector/magenta override remains Debug-only. Debug Warm Test restores authored emission while preserving its original scene-light experiment.

The per-instance record is keyed by placed-instance UUID **and actual root identity**, with weak root/parent/renderer references. Each controlled slot stores its genuine authored PBR value, index/count, configuration and last applied appearance. There is one authored cache shared with the Debug inspector. Cached Model entities are never registered into this service; entry points require the registered LocalModelComponent identity and WorldManager's direct build-root relationship. No template, material on another instance, mesh, joint, collision shape or object transform is modified.

## Initial artistic response

Normalized strengths are provisional visual controls:

| Profile | Windows | Flame | Inner fire | Sparks | Searchlight |
| --- | ---: | ---: | ---: | ---: | ---: |
| Morning | 0.15 | 0.45 | 0.55 | 0.35 | 0.15 |
| Day | 0 | 0.30 | 0.40 | 0.20 | 0 |
| Evening | 0.65 | 0.80 | 0.90 | 0.65 | 0.65 |
| Night | 1 | 1 | 1 | 1 | 1 |

| Role | RGB emission | Maximum | Baseline relationship in a non-Default profile |
| --- | --- | ---: | --- |
| Windows | (1, 0.82, 0.55), warm residential gold | 1.8 | Positive strength replaces emission intensity with `maximum × strength`; zero strength returns the entire original material. Day is exactly authored. |
| Flame | (1, 0.30, 0.06), warm orange | 2.0 | `maximum × strength`; Day = 0.60, so the fire remains active. |
| Inner fire | (1, 0.78, 0.24), golden yellow | 2.8 | `maximum × strength`; Day = 1.12. |
| Sparks | (1, 0.58, 0.14), warm amber | 1.4 | `maximum × strength`; Day = 0.28. |
| Searchlight | **Authored colour unchanged** | 1.5 additional | `original.emissiveIntensity + maximum × strength`; Day = authored intensity, Night adds 1.5 exactly once. |

Default restores every original PBR value exactly, including the beam's authored emission and transparency. No accumulation occurs: each update starts from the authored value, never from the last rendered result. Replacement and additive policies are explicit, not mixed. Finite positive strengths are clamped to 1; zero/invalid strengths preserve authored appearance. Current fire/window exports have no authored emissive textures, and the Lighthouse preserves its authored emissive-colour field rather than recreating it.

Only `emissiveColor` (for fixed-colour roles) and `emissiveIntensity` change. All other properties are retained by copying the original PhysicallyBasedMaterial: textures, base colour, metallic, roughness, blending/opacity, normal/AO maps, face culling and other fields. Searchlight opacity/blending and skeletal scale/visibility are untouched. Reduced daytime emission is not full beam hiding and does not alter opacity or joints.

These maxima have not been calibrated on a device in this pass. They are conservative starting choices, not measured luminance. No PointLight/SpotLight, bloom, neighboring-object illumination or new shadow effect is added.

## Placement, restore, editing and cleanup

1. Existing preparation/confirmation attaches a clone beneath the active build-root.
2. Existing `WorldManager.register` records its instance identity, then validates/captures environmental slots and applies the **current** emission profile synchronously.
3. Existing animation startup follows with unchanged effective individual/global pause rules.

The same register method runs after the saved transform has been restored and after the restore request's existing staleness/AR-view checks. A newly placed or restored Night Cottage therefore receives Night immediately without a mode toggle. Save files still contain identities and authoritative local transforms only; they contain no material handles, intensities, extra lights or playback state.

Delete (`removeSelected` and `remove(entity:)`), Clear and world activation/replacement restore surviving entities and remove old bindings. Clear preserves the active emission levels, matching the existing session lighting mode. Reused UUIDs with new entities first release the old record and capture the new clone's authored baseline. Repeated registration of the same live entity does not recapture an already-modified value. A detached/reparented/expired root is dropped on the next profile update; normal lifecycle removal is immediate.

Session teardown removes/restores all bindings, clears levels and disables registration. Late asynchronous callbacks cannot create new material records for an ended session. A new builder session re-enables registration with Default and no material state. The generic AR-view lifetime issue in the performance plan is not rewritten here.

Lighting updates do not call play/pause/resume or change controller identity/time. A paused fire or beam still changes emission. Rotate, scale, height, Undo/Reset, placement/contact support and grid operations are untouched; their material binding is attached to the same registered root identity.

## Coordinated Debug override precedence

Inspect Materials remains available. For a controlled slot it obtains the original baseline from the production owner, **not** the currently environment-modified value. The same owner also holds the single temporary baseline for an explicitly selected non-controlled Debug slot, removing it on preview dismissal.

- Production determines normal appearance.
- A magenta preview temporarily wins for that selected slot. Other eligible slots/instances still follow the profile.
- Morning/Day/Evening/Night/Auto updates change the underlying levels without replacing the active preview.
- Closing, resetting or changing preview restores the appearance for the **current** environment profile.
- **Default explicitly cancels previews** and restores genuine authored materials. The inspector observes the existing lighting configuration and clears its expired preview token.
- Delete/Clear/replacement/session end invalidates the preview and releases its baseline. A stale token cannot restore into a new entity with a reused UUID.

No second authored cache remains in RuntimeMaterialProbe. Debug diagnostics, inspector and magenta path are excluded from Release. There is no production selection-specific effect.

## Cost and limitations

Bindings resolve at registration, not per AR frame. Profile events iterate only cached eligible records. Slot updates are batched per renderer, preserving its mesh resource; unchanged effective appearance skips material assignment. No model load, clone, bounds measurement, hierarchy traversal, collision generation or geometry creation happens on profile changes. There is no timer per object. Registry size is proportional to live supported instances (1/3/1 production slots); Debug can temporarily add one explicit diagnostic slot. Package metadata cache is bounded by three asset IDs.

This is an architectural cost bound, **not a measured frame-rate or memory improvement**. The performance baseline remains a measurement plan. First-use package hashing adds a small synchronous file read; no iPhone latency measurement was performed. Profile maxima and transparent-water/beam appearance still need visual calibration. No other asset's S2 selector has been promoted or enabled.

## Automated coverage and results

Existing placement, animation, persistence, scene lighting and Pass 072B probe tests are retained. The old probe fixture now explicitly starts the material session, matching its new lifecycle gate. Nine new production-focused test methods cover these overlapping behaviors:

- exact five IDs/indices/root/type/revision contracts and shared level table;
- all four profile formulas, Campfire Day activity, authored Default, source/two-copy isolation, non-emissive properties and beam-style blending/opacity preservation;
- repeated changes without accumulated brightness, stable registry size and skipped unchanged assignments;
- package mismatch, missing root/slot layout, wrong count/type and unsupported asset rejection;
- injected clock interpolation, midnight continuity, Manual holding, returning to current-time Auto and existing session reset;
- selection/edit transforms, identical encoded schema-v2 placed records, restore/new entity UUID reuse, deletion/Clear cleanup;
- paused handles/times, Pause All and newly attached paused objects inheriting emission;
- shared Debug baseline, preview precedence, profile change while previewing, Default cancellation and restoration;
- actual three shipped packages through production loader, placement clone, registration and saved-transform restore, checking revision/type/layout and authored reset;
- late-registration rejection after session teardown.

**Host checks:** asset validator passed (68 manifest entries / 68 USDZs, PNG decode, no live LFS pointers); all **136** manifest USDZ/PNG SHA-256 values match baseline `21d292e` (including LFS object identity where relevant); `git diff --check` passed. Static checks also confirmed that audit-row promotions are limited to the three pilot assets, the five configured hashes match their packages, only the existing clock publisher remains, and Release conditional content excludes the Debug probe/magenta path. These are source checks, not Apple compilation.

**Apple checks could not execute:** focused XCTest, full XCTest, Debug/Release Simulator builds, generic iOS Debug/Release builds. Every attempted command was unavailable because `xcodebuild` is missing on this Linux host (exit 127). No new tests, compilation, Simulator run or new physical-iPhone production-emission checks are claimed passed. No new binaries or project wiring changed.

On a Mac with Xcode 16+ / iOS 18+ support, choose a concrete Simulator UUID for test destinations, run the full `Little_World_BuilderTests` suite and the four build variants above, then sign/install for any additional device checks; consolidated acceptance is recorded below. If the pinned root layout fails under that SDK, leave the original appearance and investigate; do not change selectors to a nearby slot.

## Historical granular production physical-iPhone checklist (55 steps)

Record iPhone model, iOS version, tested commit, ambient lighting, observed visual defects and any measured performance issue. **The previous 30 passed checks do not mark these 55 as passed.**

### Small Cottage

1. Place two Small Cottages.
2. Default: confirm original appearance.
3. Select Manual Day.
4. Confirm original daytime window appearance.
5. Morning: confirm subtle warmth.
6. Evening: confirm increased illumination.
7. Night: confirm warm gold windows.
8. Confirm only the three window panels illuminate.
9. Confirm walls/roof/other materials remain unchanged.
10. Place a third Cottage during Night.
11. Confirm it receives Night emission immediately.

### Campfire

12. Place two Campfires.
13. Confirm flame, inner fire and existing sparks behavior/animation.
14. Switch Day/Evening/Night.
15. Confirm active-looking Day fire.
16. Confirm stronger Night emission.
17. Confirm logs/stones/pot do not glow.
18. Pause one Campfire.
19. Change profile.
20. Confirm emission updates without animation resuming.

### Lighthouse

21. Place two Lighthouses.
22. Confirm original search animation.
23. Switch Day/Evening/Night.
24. Confirm only the beam receives the material change.
25. Confirm original transparency.
26. Confirm walls/lower windows unchanged.
27. Pause a Lighthouse and change profiles.
28. Confirm no animation restart/advance.

### Global lighting/animation

29. Pause All.
30. Change lighting profile.
31. Confirm animations stay paused.
32. Place another animated pilot.
33. Confirm paused startup and current emission.
34. Auto: confirm current local time.
35. Manual: confirm choice holds.
36. Default: confirm exact authored appearances.

### Debug

37. Open Inspect Materials.
38. Apply a magenta preview to one slot.
39. Change profile while previewing.
40. Close inspector.
41. Confirm current environmental appearance returns.

### Save/restore/lifetime

42. Build a mixed pilot/scenery world.
43. Rotate, scale and adjust heights.
44. Select Night.
45. Save.
46. Clear.
47. Restore at another AR location.
48. Confirm restored Night emission.
49. Confirm authoritative local transforms unchanged.
50. Confirm independent restored editing.
51. Delete a pilot and change profiles.
52. Confirm no stale behavior/crash.
53. Repeat Clear/Restore several times.
54. Leave/reopen builder.
55. Confirm Default and no stale material state.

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

## Decision and scope

Production implementation is prepared for the five device-verified slots only. **The three production pilots are device-accepted via the consolidated report above. Mac compilation/XCTest remain unavailable on this Linux host.** No new Claude separation task is required for these slots. No lantern-only Lighthouse control, individual-window controls, extra effects, animation changes, assets, manifest changes, preferences or save-schema changes are included. Do not expand beyond these pilots until Bryce approves the resulting appearance.

## Pass 072D.2A — guarded architectural investigation

See [ArchitecturalIllumination.md](ArchitecturalIllumination.md) for the nine **Debug-only** automatic proposals, exact package checks, observed-layout contract, reporting and consolidated village checklist. The existing five verified production entries and profiles remain unchanged. The 072D.1 stop gate has now been extended by explicit user authorization for this Debug experiment; no new mapping is approved for Release. All nine physical-device results remain pending (Log Cabin index 5 alone was user-identified earlier). Natural/magical candidates are excluded. PR #77's mapping investigation was referenced without merging it.

## Reported architectural acceptance — 072D.2A

Bryce reports **18/18 architectural acceptance checks passed** and authorizes proceeding directly to 072D.2B. No per-step breakdown, exact tested commit, iPhone model, iOS version or runtime layout reports were supplied with that confirmation. Record this as consolidated user-reported device acceptance; do not individually sign off every item of the longer village checklist or invent array counts/selectors. Combined with the earlier 63 environmental-material checks, there are **81 reported successful checks**. These are not new Codex device runs or measured performance results.

Architectural effects remain Debug-gated. Production promotion for **both architectural and natural/magical batches is deferred to 072D.3**, after the new batch is reviewed and complete selector contracts are recorded. Natural/magical device acceptance is pending.

See [NaturalMagicalIllumination.md](NaturalMagicalIllumination.md) for the guarded seven-asset 072D.2B experiment. Proposed numeric indices are unchanged from the shortlist, no alternate index is selected automatically, and no new production mapping or audit classification is promoted.
