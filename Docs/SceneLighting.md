# Session virtual-object lighting and local time

Foundation: PR #69 (`28f3988` merged), with the readable header control from PR #71 (`9d764e8` merged). PR #72 added local-time and manual modes. Pass 072B.3 builds on the same owner on `codex/production-environmental-emission`, reviewed from main `21d292e`; it does not introduce another lighting system.

## Confirmed foundation and remaining visual gate

**On-device AR light contribution confirmed by Bryce on 2026-12-16.** Bryce reported that the existing lighting toggle correctly switches objects within the scene between light and dark on a physical iPhone. This confirms visible virtual-content lighting in the app's actual AR mode and satisfies the foundation's device-visibility prerequisite.

The iPhone model, iOS version, exact tested build commit, ambient lighting and toggle count were not supplied. Repository state when that confirmation was recorded was `main` at `9d764e8`; that is context, not an assertion of which binary Bryce tested. The confirmation does not cover the new four profiles, Auto sampling, environment-intensity adjustment or their lifecycle/material behavior. Those are pending the iPhone checklist below. No new device checks were performed by Codex.

## Current rendering and owner

`ARViewContainer.makeUIView` creates `CustomARView`, an `ARView` in its existing AR camera mode. `CustomARView.configure` runs the existing world-tracking configuration with horizontal/vertical plane detection and supported scene reconstruction. The app continues using automatic AR lighting; it does not change light-estimation flags, camera background/exposure, AR tracking or environment resources.

The existing main-actor `SceneManager.lighting` / `SceneLightingController` remains the single owner. `apply(_:)` selects a mode; `reset()` selects Default. One shadow-free `DirectionalLight` attaches to the existing world anchor alongside `build-root`, never to placed objects. Its color/intensity update in place, so existing, new and restored objects need no rebuild, material replacement or reparenting. There is no extra world anchor, shadow component, asset file, location permission or persisted lighting value.

For dim night, the same owner also adjusts **virtual environment lighting** through `ARView.environment.lighting.intensityExponent`, relative to the view's original value. This is not camera exposure. The original value is captured once when the view binds; Default and session teardown restore it exactly. The live AR contribution and night readability of this adjustment still require device testing. Additive directional light alone cannot darken the estimated ambient environment, so a cool low-intensity key alone would not guarantee a dim night.

Unlit/emissive materials may show little or no response. Transparent/reflective materials can respond differently from opaque props. Placement-guide code/materials are unchanged; its unlit outlines should remain stable, but verify the existing lit native indicator while changing virtual environment intensity. No workaround may tint the feed or replace asset materials if a visual issue is found.

## Modes and shared profiles

The accessible **Lighting** menu occupies its own row below the builder header, before save feedback, and remains available without an object selection. The button displays the active mode and, for Manual, its selected period. These controls are available in Release as well as Debug; only the original Warm Test entry remains Debug-only.

- **Default:** starting state of every builder session. No custom light is attached; original virtual environment intensity and automatic AR appearance are restored.
- **Auto — Follow iPhone Time:** samples `Date()` with `Calendar.autoupdatingCurrent`, using the iPhone's local hour/minute/second. It never accumulates or accelerates simulation time. Switching from Manual to Auto samples the current clock immediately.
- **Manual — Morning / Day / Evening / Night:** applies the chosen shared profile immediately and holds it as wall time advances. Manual has no running clock timer/notification observers.

| Shared profile | RGB | Key intensity (lux) | Environment exponent offset |
| --- | --- | ---: | ---: |
| Morning | 1, 0.76, 0.50 | 1300 | 0 |
| Day | 1, 0.98, 0.92 | 1000 | 0 |
| Evening | 1, 0.56, 0.30 | 1100 | −0.3 |
| Night | 0.48, 0.62, 1 | 160 | −1.5 |

These are initial visual values, not device-calibrated measurements. Night retains a nonzero key light and some estimated environment light; readability across real rooms is still a physical-iPhone acceptance check.

Auto linearly blends the same profiles at local keyframes: Night 00:00–05:00, Morning 07:00, Day 12:00–15:00, Evening 18:00, Night 22:00–24:00. Identical Night endpoints make midnight continuous. Exact anchor times return the Manual profile unchanged. This is a fixed local-clock schedule, not sunrise/sunset/location logic.

## Clock and session lifetime

Auto refreshes once per minute, outside the AR frame callback. It also resamples on app activation, significant time change, system-clock change and system-time-zone change. The calendar provider is evaluated again for each sample. An injected clock, calendar provider and notification center make tests deterministic.

Selecting a different mode cancels the previous timer/subscriptions. Leaving the builder cancels them, detaches/releases the light, restores the view's environment intensity and resets Default. Observers use weak captures, and queued refreshes are rejected after session end. A new session starts at Default with no clock work.

Clear detaches the light while keeping the mode and Auto clock within the current builder session. A newly placed or restored world's existing anchor receives the active light. Repeated toggles and anchor assignments reuse one entity. Lighting is not registered, selectable or collision-enabled and cannot become a support or a saved object. Schema-v2 root-relative transforms remain authoritative.

Animation pause controls only asset playback handles, not the lighting owner/timer. Global and individual pause therefore do not freeze Auto; applying/resetting lighting does not change pause state. No saved-world or preferences writes are added. General AR-view/subscription teardown remains a separate performance investigation.

## Verification

Existing foundation tests remain. Added deterministic XCTest coverage in `Little World BuilderTests/Little_World_BuilderTests.swift` covers all four profiles, shared Auto/Manual anchors, morning interpolation, midnight continuity, local time-zone conversion, Manual holding while time advances, switching to Auto's current clock, Default/session reset, clock/foreground/time-zone notifications and observer cleanup, one-light reuse through mode changes/Clear/Restore, pause independence and unchanged object transforms/persistence count. A non-AR test checks exact restoration of a pre-existing environment intensity; this is a state/API test, not proof of physical AR appearance.

Host validation: `python3 Scripts/validate_assets.py` passed (68 entries / 68 models, referenced PNG decode, no live LFS pointers); `git diff --check` passed. XCTest and generic iOS Debug/Release build commands could not start because `xcodebuild` is unavailable on this Linux host (exit 127). No passing compilation/XCTest/Simulator result is claimed. No USDZ/PNG/catalog/project/save-format changes.

On a Mac with Xcode 16+ and iOS 18+ SDK, run the full `Little_World_BuilderTests` suite using a concrete available Simulator destination, Debug/Release Simulator builds, and Debug/Release generic iOS builds with `CODE_SIGNING_ALLOWED=NO`. Install a signed build on iPhone for the visual checks.

## Pending iPhone checklist for the new controls

Record iPhone model, iOS version, tested commit and ambient room lighting.

1. Place an island, Tree, water tile and boat. Try Default and each Manual profile. Confirm warm Morning/Evening, neutral Day, and cool dim but readable Night. Inspect transparent water at close/grazing angles. Default must restore the original look. Compare the camera feed/exposure/tracking and guide/indicator; they must remain unchanged. Confirm the purple Lighting label is readable and menus/VoiceOver expose the active mode and Manual choice.
2. Select Auto and compare with current local time. Select a Manual period, wait, then return to Auto; it must use the current clock. Background/foreground the app and change device time/time zone in a controlled test; Auto must resample. Restore normal clock settings afterward. Manual must hold through those events. No accelerated timer is involved.
3. Pause one animated object and Pause All. Auto must keep following the clock while the objects stay paused; lighting changes must not resume them.
4. With a Manual profile active, place another object, Save, Clear and Restore at a different AR location. Compare root-local position, rotation, scale and instance IDs. The active Manual profile and its label must remain, and restored/new objects must use it without reconstruction or saved-light records.
5. Leave/reopen the builder. Default must return, no old timer/light may remain, and repeated toggles/restore must not duplicate lights. Repeat with Auto active before leaving. Release must offer Default/Auto/Manual but no Warm Test entry.

Status: **foundation AR visibility confirmed by Bryce; new time-of-day implementation prepared, with Mac build/XCTest and new iPhone appearance/lifecycle checks pending**.

## Production environmental materials (Pass 072B.3)

Bryce reported all 30 Pass 072B.2 iPhone checks passed on December 16, 2026 (Cottage 6, Campfire 9, Lighthouse 7, persistence/regression 8); device/OS/tested commit/logs were unspecified. The verified flattened RealityKit selectors are Root materials 4 for Cottage windows, 4/5/6 for Campfire flame/inner fire/sparks, and 6 for Lighthouse beam. Only these five regions are S1. Bryce subsequently reported all 33 consolidated production checks passed; the three pilots are device-accepted. See `EnvironmentalMaterials.md` for the category counts, confirmed behaviors and reporting limits.

`SceneLightingProfile.emission` now shares normalized values with the existing Auto interpolation: Morning (0.15, 0.45, 0.55, 0.35, 0.15), Day (0, 0.30, 0.40, 0.20, 0), Evening (0.65, 0.80, 0.90, 0.65, 0.65), Night (1, 1, 1, 1, 1), ordered windows/flame/inner fire/sparks/searchlight. No directional lighting or environment-exponent values changed. The same once-per-minute/clock-event mechanism updates materials, independently of playback pause.

The existing lighting owner drives `WorldManager.environmentalMaterials`, a timer-free binding/lifetime service. Registration captures genuine authored PBR values on placed/restored clones and applies the active levels before animation startup. Clear retains the mode; session end restores/releases materials and rejects late registrations. Default restores authored appearance, including original beam emission. Debug Warm Test uses authored emission. Inspector previews temporarily take precedence through that same owner; other profile changes update the underlying state, dismissal restores the current profile, and Default cancels previews.

Package hashes, root array counts, PBR types and the five indices fail closed on mismatch. Only emissive properties are changed by value copy; no material replacement, geometry, camera setting, transform, collision, animation or save-data change is involved. See `EnvironmentalMaterials.md` for exact registry/response maxima, preserved properties, tests and the historical **55-step granular checklist** (not individually signed off). Production acceptance comes from the separate consolidated 33/33 report, giving 63 reported successful device checks including B.2. Exact device, iOS version and tested commit remain unspecified. Apple builds/tests remain unavailable on the Linux host.

## Pass 072D.2B Debug response extension

The existing emission values now carry Debug-only natural response strengths through the same profile interpolation/local clock. The new five semantic response roles and seven candidate mappings are absent in Release. No scene light, time observer or timer is added. Architecture’s reported 18/18 acceptance is recorded in `ArchitecturalIllumination.md`; both batches await joint 072D.3 production promotion. See `NaturalMagicalIllumination.md` for the provisional strengths and device checks.
