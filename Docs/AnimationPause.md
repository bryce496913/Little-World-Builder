# Pausing one object's animation

The Edit controls show **Pause Animation** or **Resume Animation** for the selected placed object when it has bundled clips. The button reports Playing or Paused to accessibility. Static assets have no control, and placement previews are never selected, so they never show it.

- **Playback owner:** `WorldManager`. `startAnimations(on:)` replaces the old `Model.startBundledAnimations`. It loops each clip on the registered placed root and keeps the `AnimationPlaybackController`s, keyed by instance ID. The shared model template is never played or paused.
- **Pause and resume:** `setAnimationPaused(_:instanceID:)` pauses every handle at its current pose. Resume continues the same handles from the same time, so nothing restarts.
- **Independent copies:** two copies of one asset have separate instance IDs and separate pause state.
- **Selection:** deselecting and reselecting an object keeps its pause state.
- **Late or repeated start:** a playback start that happens after a pause starts with `startsPaused: true`, so the pose never advances.
- **Cleanup:** `removeSelected`, `remove(entity:)` and `resetActiveWorld` (Clear, and activation of a new world) stop the handles and drop the pause state.
- **Not saved:** pause state and playback time are never written. A restored world plays its animations.
- **Edits still work:** rotate, scale, height and delete are unaffected while paused.

The tests are under `// MARK: - Per-instance animation pause` in `Little World BuilderTests/Little_World_BuilderTests.swift`.

iPhone checks still pending:
1. Place two copies of one animated asset (for example crabs).
2. Pause one; the other keeps moving.
3. Select the other copy, then reselect the first. It is still paused at the same pose.
4. Resume it. It continues from that pose without jumping.
5. While paused, rotate, scale, raise/lower and delete. Edits work and deletion leaves no stale control.
6. A static asset (Rock) shows no animation control.
7. Clear the scene and restore a saved world. Everything plays and nothing stays paused.

## Scene-level pause (Pass 2)

**Scene → Pause All / Resume All** sits in the builder's Scene controls. It works with no selection and in an empty scene.

- **Rule:** `WorldManager.sceneAnimationsPaused` is separate from per-instance pause: `effectivePaused = sceneAnimationsPaused || instanceAnimationsPaused`.
  - `setSceneAnimationsPaused` re-applies that rule to every placed instance's handles at their current pose.
  - Resume All restarts only the instances that aren't individually paused, from where they were held.
- **New objects:** `startAnimations(on:)` reads the effective state when playback attaches, including restores that finish loading asynchronously. A clip attached during a scene pause starts with `startsPaused: true`, so it never advances a frame.
- **Object control while the scene is paused:** the Edit button still sets that object's own preference. A note and the accessibility hint say the scene pause is holding playback.
- **Lifetime:** the scene pause survives Clear and Restore (`resetActiveWorld`/`activate` leave it alone). `resetBuilderSessionAnimationState()` resets it when the builder session starts (`ARViewContainer.makeUIView`) and ends (`ContentView.onDisappear`). It is not stored in world files or preferences.
- **What it doesn't pause:** only asset animation handles are paused. The RealityKit scene, AR session, placement, gestures and UI keep running.

**Playback mechanisms covered:** every asset animation in the app is a bundled USDZ clip (skeletal or transform, including the water, plant, creature and structure idles) played with `playAnimation`. There are no time-driven effects, custom systems, timers or shader-time materials to hold.

The tests are under `// MARK: - Scene-level animation pause`.

iPhone checks still pending:
1. Place two animated objects and pause one individually.
2. Pause All, then place a third animated object. All three stay still.
3. Resume All. The individually paused object stays still, the other resumes from its held pose, and the new object starts playing.
4. Repeat with Save → Clear → Restore while Pause All is on.
5. Leave the builder and return. Animations play.
6. AR tracking, placement, gestures and editing stay usable throughout.
