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
