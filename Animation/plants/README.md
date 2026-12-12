# Plant wind idles (Codex-authored)

Installed in `App Ready USDZ/` under the shipped filenames, so manifest entries, thumbnails and saved worlds are unchanged. The app loops bundled clips on placed and restored instances (`Model.startBundledAnimations`).

| Asset ID | File (size) | Clip | Check result (Claude) | Status |
| --- | --- | --- | --- | --- |
| `grass` | `App Ready USDZ/grass.usdz` (201,450 B) | `grass_wind_idle`, 0–192 @ 24 fps = 8 s | Real USDZ, USD validators clean. Z-up, mm, default prim `Grass` and 10 meshes, all matching shipped. Frame-0 skinned bounds == shipped (11.54 mm largest); sway ≤ ~0.07 mm; base Z unchanged (−0.108 mm) | **Installed**: awaiting build + iPhone check |
| `flowers` | `App Ready USDZ/flowers.usdz` (262,068 B) | `flowers_wind_idle`, 0–192 = 8 s | Real USDZ, validators clean. Z-up, mm, default prim `Flowers` and 30 meshes, all matching shipped. Frame-0 bounds == shipped (16.25 mm largest); sway ≤ ~0.15 mm; base Z unchanged (−0.039 mm) | **Installed**: awaiting build + iPhone check |

Catalog `rotationXDegrees: -90` still applies (files are Z-up, as before). The sway slightly exceeds the rest bounds (≤ 0.15 mm), but the app measures size at load, so placement size is unaffected.

## Trees (2026-12-12)

| Asset | Clip | Status | Notes |
|---|---|---|---|
| tree | tree_canopy_wind_idle, 12 s | Installed | Frame 0 matches shipped exactly. The canopy sways about 0.2 mm, and the base stays at the same contact height (z −0.25). |
| tree_cluster | tree_cluster_canopy_wind_idle, 12 s | Installed | Frame 0 matches shipped exactly. Same small sway, contact kept. |
