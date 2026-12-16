# Props on the Dock deck

Ground-snapping props (decor, trees, plants, creatures, misc) can be placed on the deck of an already-placed Dock. Only the Dock opts in. The land, boat-on-water and AR-plane paths are unchanged.

## Catalog opt-in

`AssetManifestEntry.supportsPlacedAssets` is optional and off when absent. Only `dock` sets it to `true`. It is valid only with `placementRole: structure`; both `validationErrors` and `Scripts/validate_assets.py` enforce this. The Dock keeps `snapBehavior: ground`. That field says where the Dock itself goes; the flag says whether a placed Dock offers its deck.

Islands, water, boats and structures are not deck props (`PlacementTargetPolicy.targetsStructureDeck`). There are no roofs, no general stacking and no occupancy checks.

## How the deck is identified

`dock.usdz` is not changed. When a Dock is placed or restored, `PlacementCollisionGeometry.prepareSupport(_:deck:)` collects the Dock's triangles in its root-local frame. `DeckSurfaceGeometry.select` then picks the deck:

1. Group horizontal, upward-wound triangles by height. Downward faces (undersides) are excluded.
2. The deck is the group with the largest area. It must be at least 2× the next upward sheet and cover at least 25% of the model's horizontal footprint. Otherwise selection fails and the Dock offers no deck. No bounds-top fallback exists.
3. Close narrow plank gaps on a 256-cell raster of that sheet (closing radius of 2 cells). The outer edge stays within half a cell of the planks. Holes wider than about 4 cells stay holes.

On the shipped Dock, inspected with usd-core in file units × 1000:

- **Deck:** the plank tops of `Mesh_7` and `Mesh_8`, at y 1.77, x −0.01…5.71, z ±1.28. Area 11.5, which is 8.0× the next sheet and 66% of the footprint.
- **Not selected:** the frame (`Mesh_2`, y 1.49/1.67), railings (`Mesh_5`, 2.13/2.48), posts and lamp (`Mesh_1`/`Mesh_3`/`Mesh_4`, up to 5.11) and the crate (`Mesh_6`, 2.23).
- **Plank gaps:** about 0.04 wide. They are closed.
- **Coverage:** about 93% of the deck rectangle after closing. The uncovered areas are where the crate and post bases stand.

The result becomes an unrendered child, `deck-placement-surface`, with `DeckSurfaceHitComponent` and a static-mesh collision. `DeckPlacementSurface` holds the geometry on the Dock root. Both are tied to the current `PlacementSupportCollision` preparation ID, are rebuilt on restore, and are never saved.

## Targeting and resolution

`NativePlacementManager.objectCandidate` walks hits in distance order and resolves each one to a registered direct child of `build-root`:

- **Deck surface:** a front-facing hit on the deck helper becomes a deck candidate.
- **Other Dock geometry:** a hit on a railing, post, crate, frame or the underside is skipped. It never supports a prop and never hides the deck behind it.
- **Foreground land:** still blocks the deck behind it, including a rejected side face.
- **Unready Dock:** blocks targeting; nothing behind it is revealed.
- **Stale instances:** stale preparations, disabled or removed Docks, and temporary visuals are rejected.

In `ARViewContainer.updateGridPreview`:

- **Free:** keep the hit's X/Z.
- **Grid:** keep the existing root-local X/Z and yaw snap.

Both modes then call `DeckSurfaceGeometry.resolving` at that final point. Off the deck shows "Move inside the dock deck" and the placement is invalid; the prop never drops to the floor. Bottom alignment, then the explicit height offset, are applied once. Contact adds yaw only, so props stay upright.

The guide and Place share one captured solution, which includes a `DeckPlacementSnapshot` (Dock ID, preparation ID, Dock transform). Confirmation rejects the solution if the Dock moved, was re-prepared or was deleted.

Props stay independent children of `build-root`. Moving or deleting the Dock does not move or delete them. Save/restore keeps their root-local transforms with no re-snap. The saved-world schema is unchanged. Saved-world root placement still uses AR planes only.

## Verification

The tests are in `Little World BuilderTests/Little_World_BuilderTests.swift` (`// MARK: - Dock deck support`):

- Dock-only opt-in, with other structures and an unflagged Dock disabled.
- Deck versus railing, underside, gaps, fixture holes and bounds.
- Grid snapping, with an off-deck point rejected.
- Hit ordering: land in front and behind, a boat, another structure, stale/unready/removed Docks.
- Capture parity for Chest and Rock in Free and Grid with −1/0/+2 height steps; prop independence; save/restore.
- The bundled `dock.usdz` prepared and targetable after both placement and restore.
- Preparation running only for opted-in structures.

Run on a Mac with Xcode 16+:
- `python3 Scripts/validate_assets.py`
- The unit suite.
- Debug/Release simulator builds and a generic iOS build with `CODE_SIGNING_ALLOWED=NO`.

iPhone checks:
1. Raise a Dock above the floor.
2. Place a Chest and a Rock on its deck in Free and Grid. Check that each sits on the planks, not the floor or the railing height.
3. Aim at a railing, the underside and past an edge. None of them should give a deck guide; in Grid, an edge snap that leaves the deck shows as invalid.
4. Near the Dock, place a boat on water and a prop on land.
5. Save → Clear → Restore at another location. The props keep their transforms, and the restored Dock accepts a new prop.
6. Move and delete the Dock. Its props stay where they are.
