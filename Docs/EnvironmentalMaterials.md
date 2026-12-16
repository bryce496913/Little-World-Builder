# Pass 072B — runtime material investigation harness

## Scope and gate

Baseline `main`: **`382f876`**, including Pass 072A's shipped-asset audit (PR #73), scene lighting/day-night (PR #72), and the async `ModelEntity(contentsOf:)` loader (PR #70). Branch: `codex/runtime-material-pilot`. Existing unrelated work on `codex/world-save-confirmation` remains untouched.

**RealityKit/Xcode/iPhone are unavailable on this Linux host.** Section 11 of the Pass 072B request explicitly permits a runtime diagnostic/test harness under this constraint and forbids speculative production overrides. This PR follows that fallback. It does not claim completed runtime addressability verification or a shipped environmental-emission implementation.

The existing `SceneLightingController` remains the sole production lighting owner, with unchanged profiles, local clock, mode control and lifecycle. No second lighting/material timer or production material registry was introduced. No source selectors were guessed, no bindings were promoted from S2 to S1, and `Docs/AssetPartsAudit.md` is unchanged. No alternate loader is used.

## Current selector evidence

All entries remain **S2 — separated in USDZ; runtime unverified**, not known flattened. The exact shipped findings from 072A are hypotheses for the visual check, not programmed runtime selectors:

| Asset | Original USD target(s) | Verified RealityKit entity path / material index | Current result |
| --- | --- | --- | --- |
| `lighthouse` | `/Asset/SearchRig/SearchBeam` → `/Asset/Looks/SearchBeamMaterial` | **None yet** | Standalone authored emissive/transparent beam; preserve the 300-second search clip and root/searchBeam scaling/rotation. Never use M3 as a lantern-only selector. |
| `campfire` | `/Asset/FireRig/Part5` → M5; Part6 → M6; Part7 → M7 | **None yet** | Flame body, low inner detail and sparks are USD candidates; preserve the six-second flicker and all original skinning. |
| `small_cottage` | `/Asset/Mesh_5` → `/Asset/Looks/M5` | **None yet** | Three window panels share one distinct USD binding; whole window-group isolation is the intended test. |

A merged scene-lighting toggle that visibly affects objects does not establish any of these per-part selectors. Numeric material suffixes are never converted to RealityKit indices. A flattened entity hierarchy may still preserve separate material slots; log and test those before considering loader or asset changes.

## Debug-only diagnostics

`RuntimeMaterialDiagnostics` lives in the already compiled `CustomARView.swift`, under `#if DEBUG`. The three pilot IDs are the only allowlisted assets. One-shot log hooks occur at:

- `Model.asyncLoadModelEntity` receive-value: **loaded-template**, through the actual async initializer.
- `ARViewContainer.place` after registration/playback attachment: **placed-clone**, after existing preparation/confirmation.
- Restore's successful final commit after registration/playback: **restored-instance**.
- An explicit inspector opening: **debug-inspector**.

Logs include every imported node's name, root-relative name path, child-index path, ModelComponent presence, mesh resource description (bounded to 160 characters), parts-per-model counts, material indices/types and discoverable animation counts per node. They do not run in the AR frame callback and do not enumerate catalog assets beyond these three. All functions are read-only until the user explicitly chooses a preview slot.

Animation counts identify where resources are discoverable; they do not prove playback. The harness neither changes an animation handle nor writes a joint transform. Retain the logged root-relative name arrays/index paths and screenshot/video alongside the tested commit to establish a future selector mapping.

## Reversible per-instance experiment

A Debug build shows **Inspect Materials (Debug)** in Edit for a selected lighthouse, campfire or cottage. Its sheet enumerates actual ModelComponent material arrays on that placed/restored instance. Each row displays the observed entity path, child indices, material index and runtime type. It does not label an unverified row as 'beam', 'flame' or 'window'.

Choose a supported row to apply **magenta emission, intensity 2** to that slot. This is a diagnostic marker, not an environmental profile or desired production appearance. The operator must observe which visible part changes. Unsupported materials remain inspection-only. A whole-asset change is a failed isolation result, not permission to call that slot verified.

Resolution uses the observed root-relative name path and material index/type. Missing entities/slots, duplicate paths and type changes fail closed. Child indices distinguish rows in the report, but are not silently used to bypass name ambiguity or promoted as stable selectors. If imported nodes have duplicate/empty names, the experiment may refuse them; record that limitation before considering a more stable mesh/resource mapping in a separate, evidenced follow-up.

`RuntimeMaterialProbe` accepts only registered direct build-root pilot instances. It cannot modify the cached source. For a supported `PhysicallyBasedMaterial`, it copies the original value and changes only `emissiveColor` and `emissiveIntensity` on the selected instance slot. Base color/textures, opacity/blending, roughness, metallic and all other original fields are retained. Other slots and other copies are not edited. It never substitutes a generic unlit/glowing material. SimpleMaterial, UnlitMaterial, shader graphs and any unsupported runtime type are rejected rather than converted.

**Restore authored material**, Done and sheet dismissal restore the original PBR value. Selecting another slot first resets the previous experiment. The temporary owner keeps weak root/renderer references and only one baseline material plus selector/count. Edit's WorldManager change observation checks registration on the next main-actor turn; deletion/Clear/replacement prunes the old binding. Restored instances with reused UUIDs but different entity identities do not inherit the old preview. Leaving the sheet/builder clears its observations and state. No per-object timer, whole-model clone, reload, mesh generation or collision preparation is triggered by a preview.

This scope deliberately does not cache environment bindings for every instance or auto-apply an unverified slot at placement/restore. Production appearance remains authored under the existing scene lighting, including the lighthouse's original emission.

## Environmental emission policy — deferred, not enabled

After Apple runtime/visual isolation succeeds, capture exact load/placed/restored selectors and material types here before introducing a production cache. Then extend **the existing** SceneLightingController/shared profile interpolation with an emission parameter, using its existing once-per-minute/clock-event refresh. Do not introduce another timer. The requested artistic window/beam strengths (Morning 0.15, Day 0, Evening 0.65, Night 1) are provisional, **not applied by this PR**. Default must restore authored baseline emission; the campfire must retain daytime activity through a separately specified baseline-plus-boost rule.

The implementation gate also defers real profile-to-material integration tests: automatic inherited emission on new/restored objects, multi-region campfire and cottage emission, and mode-driven updates of eligible registered instances are **not implemented or verified** here. Existing scene lighting Default/Auto/Manual behavior remains unchanged. No setting/handle/material/intensity is added to schema-v2 worlds or preferences.

## Tests and results

Five new Debug XCTest cases are in `Little World BuilderTests/Little_World_BuilderTests.swift`:

1. Observed selector resolves, while missing entity/material, ambiguous names and changed material types fail; unsupported types are explicitly flagged.
2. Value-copy emission changes only one instance, leaving a second clone and cached source unchanged; original intensity/roughness restore; transforms and encoded placed-asset save records remain equal; unsupported preview throws.
3. Deletion/Clear/replacement removes preview state and restores the old entity when still alive. Inactive IDs cannot receive a preview.
4. A paused test animation keeps the same handle/time while explicit slot preview/reset and existing Default/Auto/Manual mode changes occur. This checks probe independence, not a new production emission policy.
5. All three **actual shipped USDZs** load through Model's production default loader, prepare/clone through `makePlacementEntity`, register, snapshot and restore through the existing clone/restorer path. Each phase logs actual slots. This test requires material-array observability but does not guess the intended part, assert a particular USD path survives, or automatically preview a semantic target. Full AR collision preparation/anchor placement still needs the actual app/device log hooks.

These tests were **authored but not run** here. Synthetic fixture tests are explicitly distinguished from the shipped-model test, which is also pending. A passing hierarchy-only test would still not establish visually isolated beam/flame/window control.

Host checks actually performed:

- `python3 Scripts/validate_assets.py`: **passed**, 68 entries / 68 USDZs, referenced PNGs decode, no live unresolved LFS pointers.
- `git diff --check`: **passed**.
- Static conditional-source comparison: the four changed app Swift files have identical non-Debug content to the baseline (ignoring blank lines/indentation). This is not a Release compilation result.
- Full XCTest command attempted: `xcodebuild test -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -destination "generic/platform=iOS Simulator"`; could not start (`xcodebuild: command not found`, exit 127). On a Mac, select a concrete available Simulator UUID for tests.
- Debug and Release generic iOS build commands attempted; unavailable for the same reason. No successful build, XCTest, Simulator or new physical-iPhone result is claimed.
- Only conditional Debug diagnostics/inspector/test hooks and this document changed. No USDZ/PNG/Blender/catalog/Xcode-resource/collision/placement-policy/save-format changes.

## Physical-iPhone diagnostic handoff

Build Debug on a Mac with Xcode 16+ / iOS 18+ support and run the full unit suite using an available Simulator destination first. Build Release too, confirming the diagnostics and inspector are absent. Install Debug on iPhone; record **model, iOS version, exact commit** and preserve logs/screenshots.

1. Place two copies each of Lighthouse, Campfire and Small Cottage with the normal app flow. Collect loaded-template and placed-clone logs. Select one copy and open Inspect Materials.
2. Choose one observed slot at a time. Find the isolated lighthouse beam while verifying walls/windows/roof/housing and the second lighthouse remain authored. Confirm the beam still cycles, scales, disappears/reappears and stays transparent without any joint/timing change. Reject whole-model or shared-window M3 results.
3. Repeat to identify Campfire flame/inner detail/sparks and Cottage window group, checking logs/stones/pot and walls/roof respectively. Close the sheet or restore between slots. Check the second copy each time; re-place a third copy to verify the cached template was untouched.
4. Pause an individual animated pilot, preview/reset a slot, and verify the same held pose/handle; repeat with Pause All. Profile changes must still work through the existing lighting menu, but **no profile-driven emission is expected in this gated build**. The magenta experiment is manual and temporary.
5. Exercise rotate/scale/height/Undo/Reset, then close the probe to restore materials. Save, Clear and Restore elsewhere; compare root-local transforms/IDs and collect restored-instance logs. Reopen the inspector and repeat isolation; do not reuse a presumed pre-restore path/index without evidence.
6. Delete/Clear an inspected instance and leave/re-enter the builder. No preview, baseline cache or stale binding may remain; authored Default appearance returns. Test failure/ambiguity with the unit fixtures, not by changing real USDZs or saved worlds.
7. Record successful or failed per-part selector mappings and material types in this document and update S2 to S1 **only** with load + placed + restored visual/instance-isolation evidence. If missing, distinguish hierarchy flattening from material-slot flattening. Only then authorize the full profile-emission pilot and its separate 19-step acceptance run from the request.

## Remaining owners and decision

**Codex:** run the actual loader/clone/restore diagnostics, establish semantic selector/material-type mappings, investigate any import loss, and implement the gated environmental policy only after evidence. Preserve the existing lighting owner, clock, playback ownership and schema-v2 transforms.

**Claude:** no new asset separation request from this pass. Existing 072A conditional lantern-only/window splits remain recommendations only; do not remodel to solve an unobserved loader problem. Both tracked Blender pilot sources remain unrelated/unmatched source candidates, not proof of editable source for these three pilots.

**Decision: device/runtime verification pending.** The runtime harness is prepared; verified selectors remain zero and production material emission remains disabled.
