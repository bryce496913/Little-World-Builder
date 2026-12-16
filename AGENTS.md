# Little Island Builder: shared agent workflow

The repository and Xcode project are currently named **Little World Builder**. “Little Island Builder” names the product in this workflow; do not rename paths, targets, IDs, or saved data as part of agent setup.

## Start here

- Check `git status --short`, the branch, and current `main` before working. Preserve unrelated edits and inspect existing implementation before assuming a requested feature is missing.
- Read this file first. Claude Code also reads `CLAUDE.md`; Blender-specific instructions live there rather than being duplicated here.
- Read `Docs/ASSET_ONBOARDING.md` for binary handling and registration, `Docs/SurfacePlacementHeight.md` for current surface targeting, `Docs/HeightEditSessions.md` for height history, and `Docs/WorldSaveConfirmation.md` for save-result feedback, and `Docs/DockDeckPlacement.md` for props on the Dock deck, and `Docs/AnimationPause.md` for per-object animation pause.
- `Docs/GridPlacement.md` describes the original grid implementation; its historical statements about forcing ground/water Y to zero are superseded by the current surface-height code and documentation. Do not reintroduce that behavior.

## Verified project map

| Area | Repository path |
| --- | --- |
| iOS project / scheme | `Little World Builder.xcodeproj` / `Little World Builder` |
| App sources | `Little World Builder/` |
| Targeting, confirmation, restoration | `Little World Builder/NativePlacementManager.swift`, `Little World Builder/ARViewContainer.swift` |
| Editing and undo | `Little World Builder/WorldManager.swift`, `Little World Builder/VerticalAdjustment.swift`, `Little World Builder/EditView.swift` |
| Saved-world format / snapshot | `Little World Builder/SavedWorld.swift`, `Little World Builder/ScenePersistenceHelper.swift` |
| Store and save confirmation | `Little World Builder/WorldManager.swift`, `Little World Builder/ScenePersistenceHelper.swift`, `Little World Builder/ContentView.swift`, `Little World Builder/ControlView.swift` |
| Authoritative asset registration | `Little World Builder/AssetManifest.json`, `Little World Builder/AssetManifest.swift` |
| Bundle lookup / model loading and preparation | `Little World Builder/ModelsViewModel.swift`, `Little World Builder/Model.swift` |
| Live packaged models | `App Ready USDZ/` (manifest-listed USDZs at the folder root only) |
| Model source/archive exports | `3MF/USDZ/` (USDZ exports, not verified editable Blender sources) |
| Live thumbnails / app UI images | `Thumbnails/`, `Little World Builder/Assets.xcassets/` |
| Asset validator | `Scripts/validate_assets.py` |
| Unit tests | `Little World BuilderTests/Little_World_BuilderTests.swift` |

At setup, no tracked `.blend` sources or Blender export scripts were found. Bryce/Claude must identify the editable source location, whether it is outside this repo, and the agreed source/export/preview handoff location. Do not invent a source path or treat archived USDZs as original Blender sources.

## Ownership

| Owner | Responsibilities |
| --- | --- |
| Codex | iOS app, AR placement, editing/undo, world save/restore, asset registration, animation playback, and app-side verification. Confirm the import path and export requirements before Claude produces a batch. Own final exported-asset integration and all Swift/Xcode/manifest changes. |
| Claude Code | Blender sources, low-poly model cleanup, materials, rigs, animation clips, runtime exports, Blender validation, and preview delivery. Build on the existing models and preserve their visual style. |
| Bryce | Approve visual direction and validate the first animated asset on a real iPhone. Codex supplies a short checklist and records outstanding device checks. |

Use separate task branches or worktrees when working concurrently. Claude delivers source/export/preview artifacts on an asset branch or the explicitly agreed external handoff location. Codex incorporates the handoff through the app integration branch. Agree on ownership and sequence before either agent edits a shared file; do not overwrite or stage the other agent's work. Include base and head commit IDs in branch handoffs.

The existing onboarding policy keeps **Codex text-only**: Codex must not add, modify, rename, move, delete, regenerate, or stage binary assets. Codex coordinates final integration, registration, and verification; Bryce manages live packaged USDZ/PNG replacements with local Git. Claude is authorized to author Blender sources and runtime exports for this workflow on its asset branch/agreed handoff location, not to change Swift, Xcode configuration, the manifest, or silently replace live packaged models. Coordinate binary delivery with Bryce; follow `.gitattributes` rather than changing LFS tracking incidentally.

## Compatibility and app invariants

- Preserve stable manifest asset IDs and exact filenames referenced by saved islands. Preserve placement origins, unit assumptions, orientation, and expected contact points/waterlines. Flag any origin/scale/orientation correction affecting existing placements **before** replacing a packaged model; Codex verifies saved-world compatibility.
- Keep schema-v2 saved transforms authoritative. Preserve one world anchor, one generic `build-root`, direct build-root children, root-relative transforms, asynchronous restore, and independent editing.
- Do not parent a crab/tree/other object to its supporting island or introduce persistent support relationships. “Stays on the correct surface” means correct visible contact through placement/restore, not island-following behavior.
- Ground-object visible bottom Y must use the eligible local surface hit plus user height offset, not the supporting island's bounds maximum. Preserve native targeting, AR-plane fallback, Free/Grid behavior, model normalization, catalog rotation, and one application of manifest scale.
- Do not use the manifest's `defaultScale` as an authoring-unit correction. Read the current normalization in `Model.swift`; a corrective export must not silently change existing saved-instance placement or scale.
- Keep follow-up scopes separate: placement/contact, height history, save feedback, and animation integration are independent passes. Do not redesign persistence or add unrelated features to an asset pass.

## Runtime import gate and handoff

The verified current path is manifest lookup in `ModelsViewModel.swift` followed by RealityKit `ModelEntity.loadModelAsync(contentsOf:)` in `Model.swift`, using `App Ready USDZ/`. Static USDZ import is established. No animation playback calls were found during setup; **animated export compatibility is not yet established**. Do not infer that a Blender exporter or every USDZ rig/clip will survive the current loader and cloning/restoration path.

Before batch production, Codex verifies a single test export and gives Claude an explicit contract: runtime format, exporter/version and conversion steps, units/axes, root hierarchy/origin, materials/textures, rig/animation representation, clip naming/range/frame rate, looping/root motion, and any measured size/performance constraints. Verify clip discovery/playback on newly placed and restored clones, including whether `ModelEntity` loading preserves the required hierarchy. Record unverified requirements rather than guessing that FBX, glTF/GLB, or an arbitrary USDZ animation path is supported.

For **each** asset, Claude supplies:

1. Existing asset ID, editable Blender source location, runtime export path, and asset-branch commit or agreed handoff location.
2. Units, orientation, placement origin, and expected contact point/waterline; note any difference from the existing asset.
3. Clip name, duration, loop behavior, and whether the root moves.
4. A short preview and known import/playback issues, plus export settings needed to reproduce the file.

Codex acknowledges the handoff, checks compatibility before registration/replacement, integrates the agreed exports with Bryce's binary handling, and reports app/build/device results. Bryce approves the visual direction and first asset on iPhone before batch expansion.

## First follow-up passes (not part of setup)

1. **Codex — Placement and import verification.** Prioritize the multilevel contact issue: a ground object on a lower beach below a hill must use the guide's local hit. Inspect the existing native static-mesh fix before proposing changes. Keep the slight contact-gap investigation separate. Consecutive height Undo/Reset and world-save success/error confirmation already have implementations; track their remaining verification or defects as separate app-side tasks, not automatic reimplementations. Verify animation import and send Claude the export contract.
2. **Claude Code — One existing crab idle.** Use existing asset ID `crabs`, packaged file `App Ready USDZ/crabs.usdz`, and its `crabs.png` thumbnail. Confirm the editable source first. Animate one existing crab with subtle claw movement, a short seamless idle, and stationary root. Preserve style and ground-contact origin. Deliver source, runtime export, and preview; do not batch-produce assets.
3. **Codex — Crab integration and verification.** Verify animation and contact at multiple elevations, rotate/scale, save, clear/reload, and place the saved island at a new AR location. Confirm correct visible surface contact, independent build-root parenting, and animation after reload. Give Bryce this short iPhone checklist and record pending checks. Expand to plant sway and an aquatic idle only after the crab passes on-device testing and visual approval.

## Verification and PR handoff

- Follow the existing task-branch → focused PR → review workflow; do not merge without authorization. Commit only the task's files. Prefer a separate worktree to stashing or disturbing unrelated changes.
- For app/asset integration, run `python3 Scripts/validate_assets.py`, relevant tests, and the full suite as appropriate. On a Mac with Xcode 16+ and iOS 18+ support, use `xcodebuild -list -project "Little World Builder.xcodeproj"`, scheme `Little World Builder`, an available simulator destination for tests, Debug/Release simulator builds, and generic iOS compilation with `CODE_SIGNING_ALLOWED=NO` where applicable.
- For instructions-only changes, review paths and ownership rules and run `git diff --check`; do not modify app or asset files just to validate documentation.
- Report changed files, branch, commit, PR/push status, test/build outcomes, handoff artifacts, and unresolved import/source-location questions. Distinguish Blender validation, automated app checks, and real-iPhone results. Never claim an unavailable Xcode or physical-device check passed.
