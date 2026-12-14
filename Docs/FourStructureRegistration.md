# Four additional structures

Base: `main` at `3f409d8` (Additional Assets), after PR #61. Task branch: `codex/register-four-structures`. Register the four previously thumbnail-only pairs through the existing manifest, exact bundle lookup, model preparation and schema-v2 restore flow. The previous 64 entries remain unchanged. The catalog now contains **68 entries for 68 app-ready USDZs and 68 matching PNGs**.

| Stable ID / exact USDZ and PNG stem | Display name | Category / role | Snap | X rotation | Footprint W×D | defaultScale | Largest prepared dimension |
| --- | --- | --- | --- | ---: | --- | ---: | ---: |
| `ancient_stone_ruins` | Ancient Stone Ruins | structures / structure | ground | 0° | 2×2 | 0.65 | 0.234 m |
| `watch_tower` | Watch Tower | structures / structure | ground | 0° | 1×1 | 1.10 | 0.198 m |
| `well` | Well | structures / structure | ground | 0° | 1×1 | 0.55 | 0.099 m |
| `windmill` | Windmill | structures / structure | ground | 0° | 2×2 | 0.65 | 0.234 m |

Each exact stem maps to `App Ready USDZ/<stem>.usdz` and `Thumbnails/<stem>.png`. All four USDA scenes explicitly declare Y-up and metres, have no authored xformOps, and begin at Y=0. Point-derived XYZ bounds in millimetres are respectively 7.107×6.230×5.451, 3.740×10.825×3.627, 2.570×2.990×2.536 and 5.373×10.494×8.288. Upright thumbnail inspection agrees with the geometry: standing columns, vertical tower legs, well supports and windmill tower. Zero catalog rotation preserves those orientations. No exporter-unit scale correction is added.

The largest dimensions above follow the existing `0.18 m × max(width, depth) × defaultScale` rule. The broad ruins need two cells each way; the tower is tall and narrow; the well is smaller than a hut; the windmill's horizontal footprint includes the blades. The 0.54 m 3×3 island, 0.09 m Tree and 0.171 m Lighthouse remain unchanged. All visual sizing is provisional until checked in AR. Static registration does not animate the windmill.

Ground placement uses the captured eligible surface and existing bottom-centering. These structures do **not** become eligible placement supports: native support detection still accepts only land/base assets. Water-tile targeting also remains unsupported; boats from PR #61 still need Grid/manual-height positioning. No placement policy, runtime, schema, Xcode wiring, USDZ or PNG changes are included.

## Verification

The pre-pass validator reports 64 entries / 68 files and exactly four unlisted models. After registration `python3 Scripts/validate_assets.py` passes at **68 / 68**. Full PNG decoding, ZIP CRC validation, live LFS-pointer checks, all prior 64 manifest objects, and byte-for-byte comparison of all 136 live USDZ/PNG files to the base commit pass. `git diff --check` passes.

Existing catalog completeness and app-bundle tests now require 68, and the old missing-model assertions are replaced with exact registration/metadata assertions. The existing actual-loader → preparation/orientation/contact → edited schema-v2 save/restore regression now includes these four alongside the prior 37 (41 total); original-entry and prior 37 metadata assertions remain intact.

**XCTest and Xcode builds are unexecuted:** this Linux host lacks Xcode and Apple SDKs. The test/build commands report `xcodebuild: command not found`. No built app bundle or installation was verified. No physical iPhone checks were performed. These remain pending, rather than passing based on static resource validation.

On a Mac with Xcode 16+ and iOS 18+ SDKs:

```sh
python3 Scripts/validate_assets.py
xcodebuild -list -project "Little World Builder.xcodeproj"
xcodebuild test -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:'Little World BuilderTests'
xcodebuild -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -configuration Debug -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

Choose an available simulator destination. Inspect the built app for the exact 68 models and thumbnails through the existing folder references; run `testAppBundleResolvesAll68ExactCatalogResources`. A generic signing-disabled build does not prove device installation or AR behavior. Use normal development signing and Build & Run for the physical iPhone.

## Short iPhone checklist

1. Open Structures and confirm the four names/thumbnails. Load each once; check upright orientation, base contact and relative size beside an existing Tree, Lighthouse and 3×3 island. Check the windmill blade footprint.
2. Place each on floor/eligible island surfaces in Free and Grid. Rotate, scale and change height; confirm guide and placement agree and structures do not become support surfaces.
3. Save, clear and restore the mixed scene at a new AR location. Confirm all four resolve by stable ID/exact filename and preserve root-local position, rotation, scale and edited heights.
