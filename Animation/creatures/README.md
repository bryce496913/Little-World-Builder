# Creature animations (Codex-authored)

Checked 2026-12-12: USD validators, up axis Z, 0.001 m/unit, default prim, meshes, clips and skinned bounds (mm) against the shipped still models.

| Asset | Clip | Status | Notes |
|---|---|---|---|
| crabs | crabs_idle, 8 s | Installed | Frame 0 matches shipped exactly. Contact kept. |
| birds | birds_flight_idle, 12 s | Installed | Rest pose differs: frame-0 largest dimension 8.14 vs 9.63 shipped, so it shows about 18% larger in-app. |
| fish | fish_swim_idle, 12 s | Installed | Frame-0 largest 9.67 vs 11.00 shipped, so it shows about 14% larger in-app. |
| manta | manta_figure_eight_idle, 40 s | Installed for on-device testing (Bryce, 2026-12-12) | Missing the tail mesh (2 meshes vs 3). It travels a figure-eight over x −7.8..19.2, y −10.1..11.0, far outside its placement. Frame-0 extent 10.0 vs 24.6, so it shows about 2.4× larger. |
| turtle | turtle_peaceful_swim, 40 s | Installed for on-device testing (Bryce, 2026-12-12) | It travels x −8.6..11.6 (root motion) and starts off-centre. Frame-0 extent 6.5 vs 9.7, so it shows about 1.5× larger. |
| whale | whale_dive_return_idle, 50 s | Held | It travels x −20.7..19.9 and dives to z −4.3, below the ground plane. Frame-0 extent 13.3 vs 24.6 shipped, so it shows about 1.9× larger. |

App size is measured on frame 0, so a creature that shows a smaller rest pose shows larger in-app, and saved placements restore at the new size. Manta, turtle and whale need Codex to keep the motion local (stationary root, centred on the shipped pivot), and manta needs its tail mesh restored.
Not yet build- or device-tested.

## Batch 2 (2026-12-15)

Same checks. All five keep the shipped up axis (Y), units (1 m/unit), default prim and mesh count, and pass the validators. Units below are file units.

| Asset | Clip | Status | Notes |
|---|---|---|---|
| rowboat | rowboat_small_waves_idle, 12 s | Installed | Frame 0 matches shipped. Bobs about 0.04 below its base. |
| sailboat | sailboat_small_waves_idle, 12 s | Installed | Frame 0 matches shipped. Small rock and bob. |
| windmill | windmill_sails_idle, 12 s | Installed | Frame 0 matches shipped. Base stays put; only the sails turn. |
| seal | seal_out_and_back_idle, 40 s | Installed for on-device testing | Frame-0 size matches shipped, but it starts offset (x −4.2..−1.6 vs shipped −1.6..1.0) and swims x ±4.4, z ±1.7. That is far beyond its 2.7-wide body, so it leaves its placement. |
| whale_shark | whale_shark_slow_swim_idle, 80 s | Installed for on-device testing | Frame-0 size matches shipped, but it starts offset (x −7.3..−4.7 vs shipped −2.3..1.9) and swims x ±7.4, z ±5.9, far beyond its 4.2 length. |

For the seal and whale shark, size normalization is unaffected. The placed pivot, however, no longer sits on the animal, so tap-to-select and placement may feel off.

## Batch 3 (2026-12-15)

Same checks. All five keep up axis Y, 1 m/unit, default prim `Asset`, and pass the validators. Mesh counts match shipped except lighthouse.

| Asset | Clip | Status | Notes |
|---|---|---|---|
| hammock | hammock_gentle_sway_idle, 12 s | Installed | Frame 0 matches shipped. Small sway, base fixed. |
| pirate_ship | pirate_ship_small_waves_idle, 12 s | Installed | Frame 0 matches shipped. Rocks and bobs about 0.08 below its base. |
| jelly_fish | jellyfish_gentle_bob_idle, 12 s | Installed | Same largest dimension as shipped (5.52). The frame-0 bell sits slightly lower (y −0.16..2.65 vs −0.08..2.70). It bobs in place. |
| lighthouse | lighthouse_search_idle, 300 s | Installed | Frame 0 matches shipped. Adds a 7th mesh, `SearchBeam`, which sweeps to ±8.2 (about 3× the tower's width) during the loop. The tower stays put. Check the beam's look and its 5-minute loop on device. |
| hammerhead | hammerhead_patrol_idle, 72 s | Installed for on-device testing | Frame-0 size matches shipped, but it starts offset (x −5.4..−4.2 vs shipped −1.6..1.3) and circles ±5.5 in x and z, far beyond its 2.9 length. |

## Batch 4 (2026-12-15)

Same checks. All five keep up axis Y, 1 m/unit, default prim `Asset` and the shipped mesh count, and pass the validators.

| Asset | Clip | Status | Notes |
|---|---|---|---|
| campfire | campfire_flicker_idle, 6 s | Installed | Frame 0 matches shipped, and the bounds don't change during the loop. The flicker is small. |
| butterflies | butterflies_flight_idle, 20 s | Installed | Flutter stays within the shipped bounds. The frame-0 largest dimension is 4.19 vs 5.11, so they show about 22% larger in-app. |
| dolphins | dolphins_figure_eight_idle, 48 s | Installed for on-device testing | Frame-0 largest dimension 4.32 vs 3.30, so they show about 24% smaller. They swim a figure-eight over x ±4.6 and dip to y −0.69, below the shipped base (−0.18). |
| black_tip | blacktip_slow_swim_idle, 60 s | Installed for on-device testing | Frame-0 size matches, but it starts offset (x −5.4..−4.1 vs shipped −1.4..1.2) and swims x ±5.4, z ±3.0. |
| great_white | great_white_patrol_idle, 72 s | Installed for on-device testing | Frame-0 size matches, but it starts offset (x −5.7..−3.9 vs shipped −1.9..1.7) and circles ±5.8 in x and z. |
