# Builder performance investigation — 2026-12-16

## Outcome and baseline

**Device profiling pending; no production optimization justified in this pass.** No iPhone, Simulator, Apple SDK, Swift compiler, Xcode or Instruments is available on this Linux host. No app session ran here. A source review and an asset inventory cannot identify the highest-impact runtime bottleneck, rank memory growth against frame spikes, or establish an AR improvement. Production code, binaries, catalog, placement, persistence and pause behavior remain unchanged.

Reviewed `main` at **`443d94dba412960c58a3334062c702e6e5c2ffeb`**, the merge of PR #67. Task branch: `codex/builder-performance-baseline`, in a separate worktree. The original checkout remains on `codex/world-save-confirmation` at `a3e38d25046159f227fd0d95b50d1f0d7da162f2`, with its existing uncommitted Swift/test/save-documentation changes preserved.

Merged features verified in history and current code:

| Feature | Evidence |
| --- | --- |
| Bundled animated replacements | Installation commits `6a75b6b`, `a7bbf85`, `6f76fdb` are ancestors of the baseline. App placement and restore call `WorldManager.startAnimations(on:)`, which plays `entity.availableAnimations` with `.repeat()`. Actual clip discovery/playback for a particular binary still requires RealityKit. |
| Per-object pause | PR #66, commit `4fa245a`; controllers and pause preference are keyed by instance UUID. |
| Global pause | PR #67, commit `fc0661e`; effective pause is scene pause OR instance pause. New/restored playback reads that rule at attachment; resume uses existing controllers. |
| Boat water targeting | PR #63, commit `3221e48`; final snapped coverage/waterline validation remains in the preview/confirmation path. |
| Structure support | PR #65, commit `56c61db`; only the manifest-opted-in Dock supplies a deck. |
| Save feedback and edit height history | Present in current `ScenePersistenceHelper.swift`, `ContentView.swift`, `WorldManager.swift`; no feature was added to enable this investigation. |

The project targets iOS 18.0. Earlier animation/contact/pause documentation contains outstanding iPhone checks; merged code does not establish that those checks passed.

## Host checks actually performed

- `python3 Scripts/validate_assets.py`: **passed**, 68 manifest entries / 68 bundled USDZs, referenced PNGs decoded, no live unresolved LFS pointers.
- `xcodebuild test -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -destination "generic/platform=iOS Simulator"`: **could not start**, exit 127, `xcodebuild: command not found`. This is not a test failure or passing test run. A Mac must use a concrete Simulator destination for tests.
- `xcodebuild -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -configuration Release -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO build`: **could not start**, exit 127 for the same reason.
- `git diff --check`: passed after writing this document. The PR changes this document only.
- No regression test was added: no production behavior changed and no runtime performance cause was reproduced. Existing duplicate-load, cancellation, placement, save and pause coverage must run on the Mac before an optimization is proposed.

Static asset inventory, computed from manifest references and PNG IHDR dimensions:

| Host file fact | Baseline |
| --- | ---: |
| Thumbnails at 1254 × 1254 | 27 |
| Thumbnails at 800 × 800 | 41 |
| PNG files, compressed total | 39,201,871 bytes |
| Hypothetical simultaneous RGBA8 pixel storage (`sum(width × height × 4)`) | 274,791,728 bytes / 262.06 MiB |
| Packaged USDZ files, total | 13,706,864 bytes |

The 262.06 MiB figure is arithmetic, **not observed resident/retained/peak app memory**. UIKit may defer decoding, reuse backing storage, discard pixels, or use a different representation; GPU/RealityKit allocations and temporary decode buffers are not included. Compressed USDZ bytes do not predict runtime mesh/animation memory.

## Source findings and trace targets

These are verified code paths, not confirmed performance causes:

1. **Builder lifetime:** `ARViewContainer.makeUIView` stores a `SceneEvents.Update` subscription in `PlacementSettings.sceneObserver`. Its closure captures the container and `view`. The settings/managers are app-level `@StateObject`s. `ContentView.onDisappear` clears selection and resets scene pause; it does not cancel that observer or reset the active world. `CustomARView.deinit` clears selection but cannot serve as evidence that the view was released. On leaving the builder, use the Memory Graph/Allocations to determine whether the subscription, AR view, root, controllers and AR session remain active, and whether repeated re-entry grows retained objects or reaches a plateau. Do not claim a measured leak or implement teardown changes from the reference graph alone.
2. **Browsing:** `ContentView.onAppear` calls `ModelsViewModel.fetchData`, which creates `Model`s for all entries; each initializer loads its thumbnail using `UIImage(contentsOfFile:)`. UI cards present a 92-point image. The inventory above makes decoding worth tracing, but does not establish eager pixel decoding or a scrolling bottleneck. Record file/decode stacks, view appearance frequency, native screen scale, allocations and frame hitches before considering image downsampling. Do not change PNGs or add a broad cache.
3. **Loading and bounds:** `Model.asyncLoadModelEntity` already shares one in-flight publisher and keeps the loaded template on each catalog model. `preparedPlacementGeometry()` caches preparation metadata, including bounds, per template load. Guide dimensions and grid settings also guard geometry regeneration. Do not assume repeated USDZ import or bounds cloning on every guide frame. Trace actual import, first preparation and clone counts for cold/warm selection and restore.
4. **Collision preparation:** every placed/restored entity runs `generateCollisionShapes(recursive:)`; eligible supports also run native static-mesh preparation, and water/Dock geometry selection runs on the main actor. This may contribute to placement/restore spikes. It is not measured here. Attribute CPU time and asynchronous waits separately; any correction must preserve native surface precision and helper eligibility, rather than skip support geometry indiscriminately.
5. **Cancellation:** Browse uses a request ID to reject stale selections. Restore checks its request ID and AR-view identity at final commit. The per-asset restore `attach` closure can nevertheless clone/configure a detached staging root before that final check, including after cancellation. Trace whether obsolete loads do significant work or retain staging roots; final rejection alone is not proof of resource cleanup. Do not weaken existing stale-commit guards.
6. **Playback:** `WorldManager.removeSelected`, `remove(entity:)` and `resetActiveWorld` stop/remove controller handles. The shared model template is not played. Global/individual pause uses existing controllers and starts late attachments paused. Deleted-object handle leakage is not established by inspection; inspect live UUID/controller counts and retain paths after operations, especially builder exit. Model templates remaining cached after Clear can be normal warm-cache retention rather than cycle-by-cycle growth.

**First trace to collect:** builder exit/re-entry retention, because it can affect AR-session lifetime as well as memory. **Next independent trace:** thumbnail decode and collision preparation during browsing/restore. Their relative impact remains unknown; do not combine speculative fixes.

## Repeatable physical-iPhone baseline

This procedure is pending, not a record of completed runs. Use one iPhone and exact iOS version, one Xcode version, the same signed Release configuration/optimization flags, fixed app settings (occlusion, mesh reconstruction/debug), grid settings, screen brightness/refresh rate, physical test area and camera route. Record device model, OS build, app commit, Instruments template/version, thermal state (`ProcessInfo.processInfo.thermalState`) at the start/end of **each** run, Low Power Mode, and power/charging state. Cool back to the same state between comparisons. Do not combine Debug diagnostic logging with Release results. Keep profiler settings/overhead identical between paired runs.

### Scene fixture

Create and save a dedicated disposable profiling world using the existing UI, separate from personal worlds. Keep the resulting schema-v2 JSON and its SHA-256 with the traces; reuse that exact snapshot before/after instead of hand-rebuilding it. Record every instance UUID and its root-local position/quaternion/scale. The source does not guarantee a particular island is multilevel; select and record the one whose low beach and higher plateau are visibly verified on this device.

| Contents | Count | Setup |
| --- | ---: | --- |
| Verified multilevel island | 1 | Record catalog ID; retain low beach, middle, high and cliff targets. |
| Water | 3 | `calm_low_level_water`, `shallow_lagoon_ripples`, `choppy_storm_seas`; raise one above the floor. |
| Boats | 5 | `fishing_boat` (`fishingboat.usdz`), `pirate_ship`, `raft`, `rowboat`, `sailboat`; place on water. |
| Dock | 1 | `dock`; keep a clear deck region. |
| Props | 5 | Two `tree`, one `rock`, one `flowers` at different island elevations, one `chest` on the Dock. |
| Animated repeated asset | 6 | Six `blacktip_shark` (`black_tip.usdz`), spaced apart at intentional heights. |
| **Registered objects total** | **21** | Temporary guides/helpers are excluded. |

Record **actual** animated instance and controller/clip counts from `WorldManager.animationControllers` in a separate inspection run; boats, props and water may also be animated, so six copies does not mean six total animated objects. Do not count animation resources as registered objects. If one candidate lacks a playable clip, record that result; use another already merged playable asset and record its ID rather than implement playback.

### Run sequence (three independent repetitions)

1. **Cold/warm browsing:** terminate/relaunch the app for each cold run (record that OS file caches may still be warm). Enter the builder, browse all categories along the same scroll route. Select the same Tree, boat, water and animated asset in the same order. Measure from the selection tap to the first valid guide and enabled Place action for that asset, including import/preparation; record time spent scanning for a plane separately. Repeat each selection in the same session for warm measurements. Test rapid A → B → A taps and dismiss Browse while loading; obsolete completions must not replace the latest selection or resurrect a dismissed guide.
2. **Guide and placement:** restore the fixed 21-object scene. Move the camera through a timed 30-second route over the low beach, high plateau, water, Dock deck and bare floor in Free, then Grid. Perform the same number of placements/deletions in a disposable copy. Capture frame intervals and main-thread stacks around selection, preview readiness, confirmation and collision readiness. Check local surface contact, horizontal Grid snap, final edge rejection and guide/Place parity with zero and explicit height offsets. Floor fallback must not retain island/water height.
3. **Steady state:** return to the exact saved scene. After 30 seconds settling, capture 60 seconds with animations running, then 60 seconds with Pause All, then 60 seconds after Resume All, using the same camera route. For each interval report frame-time p50, p95, p99, maximum and hitch count relative to the recorded display budget. Inspect rendering/animation CPU/GPU tracks rather than equating paused assets with a paused AR session.
4. **Memory cycles:** in a fresh app run, restore the fixture once and let loading/preparation settle. Save the fixture, Clear, restore at the same marked AR location, and wait the same 30 seconds; repeat **six** cycles. Capture peak physical footprint during every restore and settled footprint after each Clear and Restore, plus allocations by generation and live entities/controllers. Keep the same catalog/selection sequence. Evaluate the slope of cycles 3–6 after warm-up; a rising first cycle or stable high cache plateau alone does not establish a leak. Use identical profiler attachment and sampling when comparing after a fix.
5. **Cancellation and exit:** cold-restore the scene, cancel/clear during loading, and immediately start a different request. Verify no stale root appears, and inspect both final scene state and transient allocations/work from obsolete completions. Repeat leave/re-enter builder six times, taking settled memory/live AR-view/session/subscription/controller counts after each exit and entry. Distinguish deliberately retained templates from views/sessions still doing work. Use Memory Graph retain paths before choosing a teardown fix.
6. **Pause correctness:** pause one of two identical instances; Pause All; place a third animated instance and perform a restore while paused. All new/restored clips must remain held. Resume All must leave the individually paused object held and resume other handles from their held time without jumping. Delete and Clear must release their handles. Exiting/re-entering resets the session-level pause. Do not introduce a missing control if this baseline changes.
7. **Persistence/edit compatibility:** rotate, scale and raise selected objects independently; save the mixed scene, Clear, restore at a different AR location and compare transforms/instance IDs. A deleted instance stays deleted. Validate island contact, boat waterlines and Dock deck support after restore. Stored transforms remain authoritative; no re-grounding or re-snapping.

Use Instruments Time Profiler plus Animation Hitches/Core Animation or the available RealityKit/game-performance template for frames, and Allocations/VM Tracker/Memory Graph for retention. If separate recordings are needed, perform the same route three times **per** template. Retain raw `.trace` files externally rather than commit binaries. Record frame intervals as frame time, not just average FPS; record physical footprint separately from Allocations live heap bytes. Measure preview latency from actual UI/trace events with a stated measurement method; import completion alone is not a usable preview. Prefer existing tracing/debugger inspection; any later signposts must remain narrow and text-only.

### Before/after results to fill from traces

No scenario below has been run on a physical iPhone in this pass. There is no optimized build, no thermal-state reading, and no before/after delta to report.

| Metric | Before (`443d94d`) | After | Status |
| --- | --- | --- | --- |
| Cold/warm first usable preview, per asset (ms) | Not measured | Not measured | Device required |
| Browse/switch/Free/Grid frame p50/p95/p99/max and hitches (ms/count) | Not measured | Not measured | Device required |
| Running / Pause All / resumed steady-state frame distributions | Not measured | Not measured | Device required |
| Restore peak footprint, cycles 1–6 (MiB) | Not measured | Not measured | Device required |
| Settled Clear/Restore and builder-exit footprint/live counts, cycles 1–6 | Not measured | Not measured | Device required |
| Memory/load-latency/frame-time tradeoffs | Unknown | Unknown | No optimization evaluated |

Keep one row per repetition, scenario and cycle in exported results (include commit, device, OS, configuration, thermal start/end, object/animated/controller counts, sample duration and profiler). Preserve raw results rather than only their averages. If thermal state, scene or counts differ, flag the pair as incomparable and repeat. Choose one bottleneck from attributed traces; after the smallest fix, repeat the entire same sequence to check for regressions elsewhere.

## Mac verification before any optimization merge

On a Mac with Xcode 16+ / iOS 18+ SDK:

```sh
python3 Scripts/validate_assets.py
xcodebuild -list -project "Little World Builder.xcodeproj"
xcodebuild -showdestinations -project "Little World Builder.xcodeproj" -scheme "Little World Builder"
```

Choose a concrete available iOS Simulator UUID from the last command, then run:

```sh
xcodebuild test -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -destination "platform=iOS Simulator,id=<SIMULATOR-UUID>"
xcodebuild build -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -configuration Debug -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO
xcodebuild build -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -configuration Release -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO
xcodebuild build -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -configuration Release -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO
git diff --check
```

The full `Little_World_BuilderTests` suite includes shared publisher/retry tests, latest-selection and stale-restore rejection, cached bounds, precise native support contact, water/deck edge resolution and capture parity, schema-v2 restore, save failure/retry, and per-instance/global animation pause. These checks exist but were **not executed** on this host. For a measured loading/cancellation/cleanup fix, add a focused failing-before/passing-after test using the existing injected loader/temporary store patterns, not real saved worlds. A simulator pass does not establish physical AR performance.

**Confirmed cause:** none reproduced. **Change:** this investigation and reproducible device procedure only. **Before/after evidence:** host asset validation and inventory above; no iPhone timing or memory measurements. **Next investigation:** trace builder exit/re-entry ownership first, then independently attribute thumbnail and collision-preparation spikes. Production optimization remains gated on those measurements.
