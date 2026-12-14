# Register the 37 existing asset pairs

Historical PR #61 handoff (64 entries). The four formerly thumbnail-only models were subsequently supplied and registered; see [Four additional structures](FourStructureRegistration.md) for the current 68-entry catalog and device checklist.

## Reviewed baseline and scope

Reviewed and implemented from `main` at `cd62fae3e79615f5489ba28681015a3a123cd9b6` (More Assets), matching remote main at the start of this pass. Branch: `codex/register-37-assets`. The older `codex/world-save-confirmation` checkout at `a3e38d2` has unrelated edits and is preserved in its original worktree. This work uses a separate clean baseline worktree.

`Little World Builder/AssetManifest.json` is authoritative: **27 existing + 37 new = 64 entries, for 64 app-ready USDZs**. The original 27 objects and their order are unchanged; a text baseline fixture guards every existing field. This pass changes no runtime, Xcode wiring, placement support rules, save schema, USDZ, PNG, or animation. Only existing island `land/base` assets remain eligible placement supports. No asset requires a water tile or island.

Catalog IDs are permanent save identifiers. Readable IDs `fence`, `fishing_boat`, `jellyfish`, `blacktip_shark`, `great_white_shark`, and `hammerhead_shark` intentionally differ from their exact file stems. In particular, `fence` resolves **`fench.usdz` and `fench.png`**; neither binary is renamed. Single and grouped variants have different IDs.

## Placement decisions and limits

Each of the 37 USDZ archives was opened and its USDA point arrays, axis declaration, units, and absence of xformOps inspected. **Every new file explicitly declares Y-up, metersPerUnit 1, and has no authored transform operations or time samples.** Thumbnails were decoded and visually inspected; vertical trunks, roofs, lighthouse tower, masts, and penguins agree with +Y, while swimmers extend horizontally. Thus each row below explicitly uses `rotationXDegrees: 0`; this is a per-file finding, not a copied correction from the older Z-up Tree/Whale (`-90`, unchanged). Authored millimetre-scale dimensions are normalized by the existing loader; defaultScale controls miniature size, not units.

The point-derived XYZ extents below are in **millimetres** (source coordinates are metres). They document each orientation/shape decision and seed the actual RealityKit preparation regression test. The prepared dimensions are an **analytic calculation**, not a RealityKit or device measurement: rotate by 0, uniformly scale the largest dimension to the target, then subtract bottom-center. The mathematical prepared bottom is zero for all 37. `testNewModelsLoadPrepareAndRestoreThroughExistingPath` must still verify real imported bounds/contact and ratios on Xcode.

- **Seal: floating / creature.** The thumbnail and low Y thickness show a horizontal swimmer with extended flippers, not a seated land seal. It retains the target height like other swimmers.
- **Dock: ground / structure.** The model is a raised plank pier with posts beneath the deck and tall fishing rods. Seat the post bottoms on a beach/seabed/surface target; the deck remains above that target. It is not a floating raft or a new placement support. Its 3×1 footprint and 0.65 scale give a 0.351 m maximum span, below a 0.54 m 3×3 island.
- **Boats: water / vehicle.** This selects existing water behavior, not an explicit authored hull-waterline correction. The preparer always bottom-centers visual bounds, including oars, hull, posts and keel. In particular the sailboat has geometry down to about -0.0008 m before preparation: its keel may need an intentional negative height adjustment on device. Confirm the Fishing Boat hull and Dock deck/piles at the intended waterline. No blanket sinking offset or runtime change is included.
- Land penguins (including their ice floe) use ground; swimming penguins use floating. Flying butterflies and all other swimmers retain target height.
- Footprints follow horizontal shape coarsely, not exact mesh coverage: Fence is extremely thin, Rowboat is wider in Z because of its oars, and clustered trees need two cells each way. Tall models normalize by height, so their horizontal coverage is smaller than the footprint. Mast/rod height can affect boat/dock size. These are **provisional AR visual sizes**.
- Reference largest dimensions: Tree 0.090 m, Tree Cluster 0.180 m, Whale 0.243 m, 3×3 island 0.540 m. Palm/Pine singles are 0.108 m, their clusters 0.180 m, Whale Shark 0.243 m. No existing reference scale changes.

## New catalog metadata

Each stem maps exactly to `App Ready USDZ/<stem>.usdz` and `Thumbnails/<stem>.png`. The final column is the intended **largest prepared dimension**, including height: `0.18 m × max(width, depth) × defaultScale`. All dimensions and contacts remain provisional until the real importer and AR checks pass.

| Stable ID | Exact stem | Display name | Category / role | Snap | X rotation ° | Footprint W×D | Scale | Target m | Authored XYZ mm |
| --- | --- | --- | --- | --- | ---: | --- | ---: | ---: | --- |
| `palm_tree` | `palm_tree` | Palm Tree | trees / tree | ground | 0 | 1×1 | 0.6 | 0.108 | 4.646 × 5.351 × 4.646 |
| `palm_trees` | `palm_trees` | Palm Trees | trees / tree | ground | 0 | 2×2 | 0.5 | 0.180 | 9.044 × 5.618 × 9.395 |
| `pine_tree` | `pine_tree` | Pine Tree | trees / tree | ground | 0 | 1×1 | 0.6 | 0.108 | 3.100 × 5.327 × 2.685 |
| `pine_trees` | `pine_trees` | Pine Trees | trees / tree | ground | 0 | 2×2 | 0.5 | 0.180 | 5.608 × 6.126 × 5.321 |
| `bamboo` | `bamboo` | Bamboo | plants / plant | ground | 0 | 1×1 | 0.55 | 0.099 | 4.795 × 6.426 × 3.932 |
| `bush` | `bush` | Bush | plants / plant | ground | 0 | 1×1 | 0.4 | 0.072 | 2.999 × 1.137 × 2.000 |
| `cacti` | `cacti` | Cacti | plants / plant | ground | 0 | 2×1 | 0.35 | 0.126 | 3.200 × 3.933 × 2.514 |
| `cactus` | `cactus` | Cactus | plants / plant | ground | 0 | 1×1 | 0.45 | 0.081 | 1.939 × 3.832 × 0.796 |
| `large_mushroom` | `large_mushroom` | Large Mushroom | plants / plant | ground | 0 | 1×1 | 0.6 | 0.108 | 3.745 × 5.555 × 3.772 |
| `mushrooms` | `mushrooms` | Mushrooms | plants / plant | ground | 0 | 1×1 | 0.5 | 0.090 | 2.463 × 1.871 × 1.686 |
| `blacktip_shark` | `black_tip` | Blacktip Shark | creatures / creature | floating | 0 | 2×1 | 0.45 | 0.162 | 2.624 × 0.800 × 1.293 |
| `butterflies` | `butterflies` | Butterflies | creatures / creature | floating | 0 | 2×2 | 0.4 | 0.144 | 4.916 × 2.116 × 5.113 |
| `dolphins` | `dolphins` | Dolphins | creatures / creature | floating | 0 | 2×1 | 0.5 | 0.180 | 3.299 × 1.438 × 1.918 |
| `great_white_shark` | `great_white` | Great White Shark | creatures / creature | floating | 0 | 3×2 | 0.4 | 0.216 | 3.557 × 1.340 × 1.892 |
| `hammerhead_shark` | `hammerhead` | Hammerhead Shark | creatures / creature | floating | 0 | 3×1 | 0.35 | 0.189 | 2.893 × 0.950 × 1.192 |
| `jellyfish` | `jelly_fish` | Jellyfish | creatures / creature | floating | 0 | 2×2 | 0.45 | 0.162 | 5.520 × 2.771 × 5.417 |
| `land_penguins` | `land_penguins` | Land Penguins | creatures / creature | ground | 0 | 1×1 | 0.5 | 0.090 | 2.357 × 1.210 × 2.418 |
| `seal` | `seal` | Seal | creatures / creature | floating | 0 | 2×1 | 0.4 | 0.144 | 2.655 × 0.524 × 1.129 |
| `swimming_penguins` | `swimming_penguins` | Swimming Penguins | creatures / creature | floating | 0 | 2×2 | 0.4 | 0.144 | 2.767 × 0.944 × 2.288 |
| `whale_shark` | `whale_shark` | Whale Shark | creatures / creature | floating | 0 | 3×2 | 0.45 | 0.243 | 4.228 × 1.380 × 2.671 |
| `beach_hut` | `beach_hut` | Beach Hut | structures / structure | ground | 0 | 2×1 | 0.55 | 0.198 | 4.890 × 5.080 × 3.066 |
| `dock` | `dock` | Dock | structures / structure | ground | 0 | 3×1 | 0.65 | 0.351 | 6.211 × 5.434 × 2.791 |
| `fence` | `fench` | Fence | structures / structure | ground | 0 | 2×1 | 0.5 | 0.180 | 3.698 × 1.384 × 0.357 |
| `fishing_shack` | `fishing_shack` | Fishing Shack | structures / structure | ground | 0 | 2×1 | 0.6 | 0.216 | 5.825 × 4.690 × 2.899 |
| `lighthouse` | `lighthouse` | Lighthouse | structures / structure | ground | 0 | 1×1 | 0.95 | 0.171 | 4.943 × 11.675 × 5.070 |
| `log_cabin` | `log_cabin` | Log Cabin | structures / structure | ground | 0 | 2×1 | 0.65 | 0.234 | 5.850 × 5.130 × 3.834 |
| `small_cottage` | `small_cottage` | Small Cottage | structures / structure | ground | 0 | 2×1 | 0.55 | 0.198 | 5.027 × 5.440 × 3.574 |
| `fishing_boat` | `fishingboat` | Fishing Boat | vehicles / vehicle | water | 0 | 3×1 | 0.5 | 0.270 | 5.024 × 2.887 × 2.031 |
| `pirate_ship` | `pirate_ship` | Pirate Ship | vehicles / vehicle | water | 0 | 3×1 | 0.6 | 0.324 | 8.293 × 7.003 × 2.850 |
| `raft` | `raft` | Raft | vehicles / vehicle | water | 0 | 2×1 | 0.5 | 0.180 | 4.295 × 3.500 × 2.880 |
| `rowboat` | `rowboat` | Rowboat | vehicles / vehicle | water | 0 | 1×2 | 0.5 | 0.180 | 3.862 × 0.908 × 4.487 |
| `sailboat` | `sailboat` | Sailboat | vehicles / vehicle | water | 0 | 3×1 | 0.55 | 0.297 | 5.058 × 6.350 × 1.661 |
| `campfire` | `campfire` | Campfire | decor / decor | ground | 0 | 1×1 | 0.45 | 0.081 | 2.788 × 1.986 × 2.967 |
| `chest` | `chest` | Chest | decor / decor | ground | 0 | 1×1 | 0.4 | 0.072 | 1.648 × 1.546 × 1.526 |
| `hammock` | `hammock` | Hammock | decor / decor | ground | 0 | 3×1 | 0.4 | 0.216 | 6.118 × 4.044 × 2.106 |
| `table` | `table` | Table | decor / decor | ground | 0 | 1×1 | 0.5 | 0.090 | 2.170 × 1.031 × 1.756 |
| `tent` | `tent` | Tent | decor / decor | ground | 0 | 1×2 | 0.5 | 0.180 | 2.858 × 1.669 × 3.755 |

## Thumbnail-only files: Bryce follow-up

`ancient_stone_ruins.png`, `watch_tower.png`, `well.png`, and `windmill.png` are present but their corresponding app-ready USDZs are absent. They were deliberately unregistered in PR #61. The subsequent `3f409d8` asset commit supplied the exact models; [FourStructureRegistration.md](FourStructureRegistration.md) records their registration. No binary was renamed or substituted.

## Validation and build handoff

- Before changes: validator failed only for the 37 unlisted bundled USDZs (27 manifest / 64 models). This is a baseline failure, resolved by registration.
- After changes: `python3 Scripts/validate_assets.py` passes, **64 entries / 64 models**. A separate full Pillow decode of all 64 referenced PNGs, ZIP CRC/resource/pointer audit, catalog uniqueness check, source-axis/point preparation calculation, and comparison of original manifest objects pass. All **132** live USDZ/PNG hashes match the reviewed commit; no binary diff or staging is permitted.
- Existing XCTest count expectation updated from 27 to 64; no existing assertions removed. Added exact 37-entry mapping/metadata coverage, original-27 snapshot equality, exact bundled lookup through ModelsViewModel, and real asynchronous Model loader → prepared orientation/size/bottom → placement → schema-v2 encoded/decoded restore at another root after a height/scale edit test for all new assets. Tests preserve instance ID, catalog ID, filename, position, rotation, scale and direct root parenting.
- **XCTest, simulator runs, Xcode builds, and built `.app` inspection were not performed.** This host is Linux without Xcode, Swift or iOS SDKs. `xcodebuild -list`, the XCTest command, and generic iOS build each report `xcodebuild: command not found`. No installable build is produced or claimed.
- Static Xcode inspection confirms existing `App Ready USDZ` and `Thumbnails` folder references in the Resources phase and exact subdirectory lookup in ModelsViewModel/Model. No project edit is justified without a demonstrated bundle problem. The new bundled-resource test checks these paths on a real Xcode test run.
- **No physical-iPhone checks performed.** The earlier device report about whale transparency is unrelated to this static registration pass.

On a Mac with Xcode 16+ / iOS 18+ SDKs, compile this branch and inspect the actual app bundle before device testing:

```sh
python3 Scripts/validate_assets.py
xcodebuild -list -project "Little World Builder.xcodeproj"
xcodebuild test -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:'Little World BuilderTests'
xcodebuild -project "Little World Builder.xcodeproj" -scheme "Little World Builder" -configuration Debug -destination 'generic/platform=iOS' -derivedDataPath /tmp/lwb-registration-build CODE_SIGNING_ALLOWED=NO build
```

Use an available simulator name from Xcode rather than assuming iPhone 16 exists. Run the full suite and Debug/Release simulator builds as supported. In the resulting `Little World Builder.app`, compare bundled AssetManifest.json against exactly 64 `App Ready USDZ/*.usdz`, verify each exact PNG in `Thumbnails`, and run `testAppBundleResolvesAll64ExactCatalogResources`. Extra thumbnail-only files remain allowed and unregistered. A signing-disabled generic compile does **not** demonstrate installation or AR behavior. To install on Bryce's iPhone, select the normal development team/device signing settings and Build & Run; this pass does not change signing.

## Short physical-iPhone checklist (all pending)

1. Browse Trees, Plants, Creatures, Structures, Vehicles, Decor; confirm all new names/thumbnails and separate single/grouped variants. Load each of the 37 models once and check upright orientation, relative size and visible contact. Watch for rod/mast/keel bounds changing apparent size.
2. In both Free and Grid modes, place Fence or Beach Hut on land; Dock and Fishing Boat at the waterline; Palm Trees cluster; Hammerhead Shark at an adjusted height; Land Penguins and Swimming Penguins with their different height behavior. Check previews match confirmation and positive/negative height adjustments remain usable. Adjust boat height deliberately if the keel needs to sit below the water plane; report exact asset/offset needed rather than changing all boats.
3. Rotate/scale representative objects and give swimmers distinct heights. Save → Clear → Restore the mixed scene at another physical AR location. Confirm every asset returns, IDs resolve, and root-local position/rotation/scale and intentional heights survive.

Before device testing, Bryce needs a Mac/Xcode build and bundle/test results. During testing, confirm provisional visual sizes, Dock post/deck placement, Seal's swimming intent, and boat waterlines. The four missing model pairs need a separate owner asset handoff, not changes to this PR.
