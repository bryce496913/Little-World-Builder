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
