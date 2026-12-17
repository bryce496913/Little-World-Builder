# Pass 072D.2A — Architectural illumination Debug preview

Reviewed baseline: `main` at **`f99d2506fe9fac05b9e18f33e5d7a87dde7bcbc0`** (PR #76 merged). Branch: `codex/architectural-illumination`. PR #77 at `417bb1b9345d0cf873e10f48666aaa2b87130203` supplies the investigation; it was read, not merged. Its mapping document is included unchanged apart from the gate note below so the handoff is self-contained.

## Reported architectural acceptance — 072D.2A

Bryce reports **18/18 architectural acceptance checks passed** and authorizes proceeding directly to 072D.2B. No per-step breakdown, exact tested commit, iPhone model, iOS version or runtime layout reports were supplied with that confirmation. Record this as consolidated user-reported device acceptance; do not individually sign off every item of the longer village checklist or invent array counts/selectors. Combined with the earlier 63 environmental-material checks, there are **81 reported successful checks**. These are not new Codex device runs or measured performance results.

Architectural effects remain Debug-gated. Production promotion for **both architectural and natural/magical batches is deferred to 072D.3**, after the new batch is reviewed and complete selector contracts are recorded. Natural/magical device acceptance is pending.

## Scope and approval gate

The **Lighting** menu in Debug has **Preview Architectural Illumination (Debug)**, initially off. Enable it, then switch Day/Night for the proposed village effects. The label shows Architecture Preview while enabled. Default and Debug Warm Test retain authored emission. Toggling candidates never changes the existing Cottage, Campfire or Lighthouse searchlight policies.

All nine new bindings remain **proposed**, including Log Cabin (index 5 user-identified, full renderer/type/layout contract still pending). No new Release mapping is enabled. Candidate configuration, state, reports and controls are enclosed by `#if DEBUG`; Release retains the original five production entries. There are no new natural/magical effects, light entities, profiles, clocks, preferences or saved fields.

## Candidate contract

All selectors below propose the registered root ModelEntity. Runtime count is **observed**, not predicted from USD mesh count. Each experiment requires the exact filename, pinned SHA, active registration identity/parent, root ModelComponent, an in-range index and PhysicallyBasedMaterial. It records the actual count/type and captures that count for subsequent layout safety. It does not search children or fall back to another slot.

| Asset ID | Exact file in `App Ready USDZ/` | Index | Intended part | Artistic configuration | Approval |
| --- | --- | ---: | --- | --- | --- |
| `log_cabin` | `log_cabin.usdz` | 5 | Both windows | Window | Proposed; iPhone pending |
| `beach_hut` | `beach_hut.usdz` | 5 | Rectangular window | Window | Proposed; iPhone pending |
| `fishing_shack` | `fishing_shack.usdz` | 5 | Rectangular window | Window | Proposed; iPhone pending |
| `windmill` | `windmill.usdz` | 5 | Both windows | Window | Proposed; iPhone pending |
| `dock` | `dock.usdz` | 3 | Upper cylindrical insert | Lantern | Proposed; iPhone pending |
| `lighthouse` | `lighthouse.usdz` | 2 | Upper lantern + three lower windows | Combined | Proposed; iPhone pending |
| `watch_tower` | `watch_tower.usdz` | 4 | Hanging fixture | Lantern | Proposed; iPhone pending |
| `fishing_boat` | `fishingboat.usdz` | 5 | Six cabin windows | Window | Proposed; iPhone pending |
| `pirate_ship` | `pirate_ship.usdz` | 6 | Aft windows + three upper fixtures | Combined | Proposed; iPhone pending |

Window/Combined colour: RGB `(1, 0.82, 0.55)`, maximum **1.8**. Lantern colour: RGB `(1, 0.72, 0.36)`, maximum **2.0**. All use the existing window role and its Morning **0.15**, Day **0**, Evening **0.65**, Night **1** response; no new role/clock is needed to vary colour/maxima. Values are provisional art settings, not measured luminance. Day and Default restore the entire authored material; only emissive colour/intensity change otherwise. Auto uses the existing local-clock interpolation and refresh events.

### Exact package revisions

- `log_cabin`: `9c3f7ca8f7c8e120e0e38eac60e29cfc8beb246561b12adf091d274a86fe4772`
- `beach_hut`: `68f423bf5b08e80b1c29d5cfd3c2c5cc9e402bbc28e7d7171f9f0641c67d2555`
- `fishing_shack`: `a9b6ef1a00d929498bc4d505d96736cb85ec4a691c4c02fd412832ca67c90f54`
- `windmill`: `21a28dd873c62793b13ea1f05b90320a1f05f9fb193b86dff150d33f3a32b207`
- `dock`: `9753bfcc1be58e9728d921e0c3d57155572f94b2deb0f8ff7ea7d40e49a8b409`
- `lighthouse`: `fa0f87260659d1992bce982d4c1f616524797df725f4152a81e1c60a5bc8df11`
- `watch_tower`: `06006aae72ac5433b0a16ee76c94ea269fe2b16725e50919bd0407b5d2a0ae3a`
- `fishing_boat`: `fcb34094f72176b0a99c90b09be450ab4358a0e5f5c1f58e11fe8e4967ab491c`
- `pirate_ship`: `6eedca6c6b3fdf2f40c305fe95d83f78ba3eddf1de744dac69dd1529ddbd0f13`

## Ownership, lifecycle and precedence

`EnvironmentalMaterialConfiguration.architecturalCandidates` is a Debug extension of the existing centralized contract. It produces explicitly proposed configurations only after observing a renderer. `registry` remains the five verified production entries. A rejected runtime or visual result is report state, not permission to rewrite a selector.

`EnvironmentalMaterialController` is still the single material owner. Weak registration metadata lets the toggle resolve already-placed candidates without traversing the scene. It stores no second material baseline: automatic candidate slots and explicit magenta experiments use the same Slot/original PBR value. Reusing an inspector slot adopts its genuine baseline, not its currently magenta appearance. Profile updates remain grouped/batched and skip unchanged effective state. Package checks retain at most one metadata/result entry per registered allowlisted ID: 11 distinct IDs across production and candidates. No per-frame scan, per-object timer, reload, clone or collision reconstruction is added.

Precedence: authored → verified production → eligible Debug architectural slot → explicit magenta override. Closing the inspector restores current candidate lighting; Default cancels magenta and restores authored emission. Disabling architecture cancels candidate-slot overrides and restores only candidate baselines, preserving production beam slot 6 and any independent production-slot inspection. Clear releases weak registrations, observations and material slots but retains the active preview setting and lighting mode. New/restored registrations apply current levels immediately. Exit ends the owner session, releases state and resets the toggle; late registrations are ignored.

The per-asset **rejected/skip/requires separation** visual decision suppresses that candidate for the rest of this builder session, including other copies and Clear/Restore; start a new session to retest it. An accepted observation is a tester report only, never an automatic Release promotion. Deleting an instance releases its records. UUID reuse validates the new entity and captures a new baseline. A package/index/type/root/layout mismatch rejects without fallback. Changing a renderer layout cannot safely restore an old array; the owner follows the existing fail-closed policy rather than overwriting an unrecognized array.

## Reports

For the normal Day/Night verification, use **Lighting → Copy Architectural Runtime Report (Debug)**. It copies observed asset/instance IDs, proposed index, resolved root path (`[]`), material type/count, pinned package SHA and match result, pending/rejected status, rejection reason and whether the automatic candidate layer was applied under a non-Default profile. Applied means the slot was processed; it does **not** certify the intended visible region, and Day can legitimately have zero emission. A missing root or rejected package has no successful application.

For visual acceptance or a mismatch, use the existing Inspect Materials sheet: select the proposed slot, note the region, isolation/unrelated geometry, animation, Placed/Restored phase, restoration result and visual decision, then Record and Copy. The JSON includes the automatic experiment metadata plus the tester's answers. Record an accepted result for both a placed and restored instance. Unsupported material/index/root/package failures are visible in the automatic report; do not manually hunt every slot. Reports are session-local and must be copied before exit. No material/entity handles are serialized.

## Original architectural iPhone checklist — reference after consolidated acceptance

Record **iPhone model / iOS / tested commit**. No new device check has been performed by Codex. The 18/18 report above supersedes the prior aggregate pending status; individual rows below are not a supplied itemized result.

1. Build one village with Cottage, all nine candidates, Campfire, suitable island/water tiles. Enable architecture preview. Try Default → Day → Morning → Evening → Night → Auto. Confirm authored Day/Default, subtle morning and warm night, readable camera/guide/water unchanged, and the three accepted pilots still correct. Copy the automatic report once.
2. Confirm only the table's named regions illuminate. Dock must use the upper insert, never low deck fittings; if it is only a cap, reject/skip. Watch Tower must read as a lantern, otherwise skip. Lighthouse lantern/windows intentionally glow together, with its beam independently working. Pirate Ship's combined fixtures must be suitable, otherwise reject. Hut/Shack ornaments, boat walls/hulls, windmill sails and structural geometry must stay authored. For each asset record Accepted / Incorrect material / Combined unsuitable / Skip / Requires separation, and copy the existing visual report. Do not change indices on a failed prediction.
3. Pause Windmill, Lighthouse and Pirate Ship individually, then Pause All while changing lighting. Their playback time/controllers must remain unchanged. At Night place another building; under global pause place an animated candidate. It must inherit emission and begin paused. Confirm boats still target visible water and props still target Dock deck in Free/Grid.
4. Edit height/rotation/scale, Save → Clear → Restore elsewhere. Compare schema-v2 instance IDs and root-local transforms and confirm active preview + lighting inheritance. Verify the same mapped region after restore, then copy a Restored report. Test magenta → profile change → close; current candidate appearance must return. Test Default during magenta; authored must return.
5. Disable architectural preview: proposed effects disappear, production pilots/beam remain. Repeated toggles must not accumulate emission or change other copies/templates. Delete candidates; Clear/Restore again; check no stale appearance. Leave/reopen builder: Default and preview off. No formal performance improvement is claimed.

| Asset | Placed region correct | Unrelated glow absent | Restored correct | Animation | Visual decision |
| --- | --- | --- | --- | --- | --- |
| `log_cabin` | Pending | Pending | Pending | Pending / N/A | Pending |
| `beach_hut` | Pending | Pending | Pending | Pending / N/A | Pending |
| `fishing_shack` | Pending | Pending | Pending | Pending / N/A | Pending |
| `windmill` | Pending | Pending | Pending | Pending / N/A | Pending |
| `dock` | Pending | Pending | Pending | Pending / N/A | Pending |
| `lighthouse` | Pending | Pending | Pending | Pending / N/A | Pending |
| `watch_tower` | Pending | Pending | Pending | Pending / N/A | Pending |
| `fishing_boat` | Pending | Pending | Pending | Pending / N/A | Pending |
| `pirate_ship` | Pending | Pending | Pending | Pending / N/A | Pending |

## Production promotion and conditional asset work

After Bryce approves device results, a separate focused promotion must record the actual root/path, supported type, observed array count, exact package identity and placed/restored evidence for each accepted mapping. Only then move that complete contract into the existing verified Release registry. Do not promote a Debug proposal or update audit classifications because the code can apply it. Preserve the existing five selectors, colours, maxima, hash/layout gates and 63 reported accepted checks.

No Blender task is authorized now. Only if device results demonstrate unsuitable combined regions should Claude receive a minimal material separation task (Dock lens, Lighthouse lantern-only or Pirate Ship fixtures); preserve geometry, appearance, scale/origin, rig/skin/clip/playback, contact/waterline and support surfaces. No remodeling or reanimation is needed for the current proposed experiment.

## Validation and limitations

Host checks and unavailable Apple commands are listed in the PR. Added tests cover exact nine contracts/approval/filenames, fixture layouts/failures, profile response/baselines, independent beam, inspector precedence, copy/template isolation, registration/restore/UUID identity, pause, rejection and cleanup; actual shipped-loader tests exercise real package hashes and placed/restored clones. Existing placement/water/deck/persistence tests remain unchanged. These are added assertions, not executed RealityKit evidence on this Linux host.

All 68 USDZs and 68 PNG resources, the manifest, production profiles, placement/persistence code and five production entries must remain unchanged. Xcode/RealityKit/iPhone are unavailable here. No successful compilation, passing XCTest, semantic runtime mapping or new visual acceptance is claimed. The proposed material array layout may differ on a real SDK; failures must stay rejected until investigated.

### Executed host results

- Asset validator: passed, **68 manifest entries / 68 USDZ**, referenced PNG decode and unresolved-pointer checks passed.
- All **nine candidate SHA-256 pins matched** the exact shipped packages and PR #77 identities.
- All **136 live USDZ/PNG Git hashes matched** reviewed baseline; manifest unchanged.
- Production registry text and shared emission profiles match baseline exactly; no new lighting timer. No placement, loader, persistence, animation implementation or Xcode resource change.
- Static non-Debug extraction of the three modified app files contains no candidate configurations, toggle, observation/report or inspector symbols. This is source exclusion evidence, not a compiled Release result.
- `git diff --check`: passed.
- Focused XCTest and full XCTest attempted: unavailable (`xcodebuild` absent).
- Debug Simulator, Release Simulator, generic iOS Debug and generic iOS Release builds attempted: unavailable for the same reason. No compilation or XCTest pass is claimed.
- New iPhone village tests: **all pending**. The previous 63 reported pilot checks remain historical acceptance, not execution of this pass.
