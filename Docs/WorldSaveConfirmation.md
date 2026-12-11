# World save confirmation

The Save button now invokes `WorldSaveConfirmation.save` on the main actor rather than setting a flag for a later AR frame. It retains the existing snapshot/encode/atomic-write path:

`ScenePersistenceHelper.saveWorld` → `WorldManager.save` → `SavedWorldStore.save` → `Data.write(options: .atomic)`.

The store returns `Result<Void, Error>` only after encoding, directory creation, and the atomic write complete. Errors previously caught and only logged now propagate to the confirmation controller. No success is published while a write is running. A missing active world also reports failure. The synchronous operation is guarded against reentrant saves, and the Save button reflects the in-progress state.

The controller is owned by ContentView, above the AR controls. The purple/pink banner therefore does not depend on a control panel or sheet remaining open. This version has no save-name field or save sheet; none is introduced. Success dismisses after three seconds. Failure remains until another attempt begins. Each attempt clears old feedback, cancels the old timer, and has a unique ID; an old dismissal cannot remove a newer result. VoiceOver receives an announcement without a screen-change notification or focus movement. No raw error or file path appears in the banner.

Scene state, Edit selection, registered root transforms, and schema v2 are unchanged by saving. No placement or surface-gap behavior changes are included.

## Verification

Four focused tests in the existing unit-test file cover completed atomic writes, feedback absence before completion, reentrant duplicate prevention, a filesystem write failure in unique temporary storage, unchanged scene/selection on failure, retry replacing the old error, fresh result IDs, stale dismissals, and a missing active world. They never alter real saved worlds. The temporary saved JSON is decoded to check schema 2 and the fractional local Y.

Asset validation and `git diff --check` pass. All 220 USDZ/PNG hashes match the pre-pass baseline. This Linux environment has no Xcode, Swift, simulator, or iPhone. Focused/full XCTest and Xcode build commands cannot execute; no passing compilation or XCTest result is claimed.

The user previously verified on a real iPhone that save, clear, and restore work. That is persistence evidence for the previous version, not a device test of this banner.

## Pending physical-iPhone check

1. Save a world; confirm the success banner appears after completion and remains visible independently of controls or any presentation dismissal.
2. Confirm VoiceOver announces the full result without moving focus.
3. Confirm success disappears after about three seconds.
4. Clear the scene, restore the saved world, and compare layout, heights, rotations, and scales.
5. Save again and confirm a fresh banner with its own three-second lifetime.
6. Where a failure can be reproduced safely in a development build, confirm the error persists, the scene remains intact, and normal Save retries successfully. Do not damage or change real saved-world files to induce failure.

No surface-contact gap changes are included; those remain a separate PR.
