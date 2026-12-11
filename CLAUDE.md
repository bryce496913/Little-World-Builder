# Claude Code: Blender asset workflow

Read root `AGENTS.md` first. It is the single source of shared project context, ownership, compatibility rules, verified app paths, runtime-import gate, handoff requirements, and PR procedure. Do not duplicate or override those rules here.

## Blender work

- Follow `Docs/BlenderAnimationWorkflow.md` for the repeatable source → rig → clip → export → check recipe. The crab pilot and its handoff are in `Animation/crabs/`; the water pass and its per-asset status are in `Animation/water/`.

- Own editable Blender sources, model cleanup, materials, rigs, animation clips, runtime exports, and a short preview. Codex owns the app and final integration; Bryce approves the look and tests the first asset on iPhone.
- Locate the original editable source with Bryce before working. No tracked `.blend` sources or Blender exporter scripts were found during setup. `3MF/USDZ/` contains exports, and `App Ready USDZ/` is the live packaged library, not an agreed Blender working directory. If the source lives outside Git, record its exact agreed location and how Codex/Bryce receive it.
- Work on an asset branch or agreed handoff location, separate from Codex's app branch. Do not edit Swift, Xcode configuration, manifest registration, or live app binaries as an incidental part of Blender work. Coordinate shared files before editing.
- Wait for Codex's verified animation import/export contract before choosing a runtime export pipeline or producing a batch. Static USDZ loading does not prove animated USDZ compatibility. Flag missing exporter/version, conversion, rig, material, clip, or playback requirements.
- Start with one existing crab from asset ID `crabs`. Confirm which editable crab corresponds to the packaged model. Build on the existing low-poly mesh and materials rather than replacing its style. Make a short seamless idle with subtle claw movement and a stationary root; preserve the ground-contact origin.
- Inspect appearance, scale, orientation, origin/contact, materials, rig deformation, and the entire loop in Blender. Check the wrap from last frame to first and verify the root does not drift. When supported, reimport the runtime export into a fresh scene to check the exported result; distinguish that from source-scene validation and from RealityKit/iPhone verification.
- Preserve source editability and record Blender/exporter versions and reproducible settings. If a correction would change existing origin, scale, orientation, or saved-placement compatibility, flag it before delivery for replacement approval and Codex verification.
- Deliver the complete per-asset handoff listed in `AGENTS.md`, including source, runtime export, clip details, and a short preview. Record unresolved issues explicitly; Codex verifies actual import, playback, placement, and restored instances.

Stop after the first crab handoff until Codex/Bryce report integration results and the crab passes the on-device gate. Plant sway and an aquatic idle are later passes, not part of workflow setup or the initial crab delivery.
