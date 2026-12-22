# Pass 072D.3 — Material production promotion, and 072E.1 — Lighthouse spotlight

Based on `main` at `55d29fd`. Written by Claude; Codex/Bryce verify on Apple tooling and iPhone.

## 072D.3 — production promotion

Bryce accepted 072D.2A (architectural, 18/18) and 072D.2B (natural/magical) on iPhone. All 16 mappings are now in
`EnvironmentalMaterialConfiguration.registry` for **Debug and Release**, with indices, colours, maxima and response
curves unchanged from the previews (see `ArchitecturalIllumination.md` and `NaturalMagicalIllumination.md`).

- `registry` = the original five exact-layout entries + `promoted` (16). Release now has the natural roles,
  `NaturalEmissionLevels` and the `.baseColour` colour mode; these were Debug-only.
- Promoted entries have `materialCount: nil`: the root material count is captured at registration rather than
  pinned. Each still requires the exact shipped file name and SHA-256 and the active registration identity. The
  index must exist and be `PhysicallyBasedMaterial`, with no fallback slot. Later layout changes still disable the
  override (existing fail-closed path). `filename` covers `fishingboat.usdz` and `jelly_fish.usdz`.
- Lighthouse has two production slots: searchlight beam 6 (unchanged) and windows/lantern 2.
- The Debug candidate lists are now empty, because listing a promoted asset would double-bind its production slot.
  The preview machinery is kept for future proposals. The two Debug preview toggles and their reports were removed
  from the Lighting menu. Saves, schema v2, assets and placement are unchanged.

## 072E.1 — lighthouse spotlight synchronization

The lighthouse localized light is now a native `SpotLight` that follows the asset's own animated
`root/searchBeam` joint. There is no second clock.

- At registration, the placed root `ModelEntity` must expose `root` and `root/searchBeam` in `jointNames`.
  Otherwise the source is rejected with `Spotlight disabled: root ModelEntity exposes no root/searchBeam joint`,
  as before, with no static or independently rotating fallback.
- Every AR frame, but only for lighthouse bindings, the pose is read from `jointTransforms`. The beam joint is
  composed with its parent joint, and the light aims along the beam mesh's joint-space direction `(0.008, -0.00115, 0)`.
- Visibility follows the clip's skeletal scale. The light is off while the beam is hidden (scale ≤ 0.05, the last
  270 of 300 seconds). Pause and Pause All freeze the pose, so the light holds the same phase.
- The light counts against the existing 0–3 local-light budget. It is off in Day/Default via the existing
  searchlight response. It has a 120 lm maximum, 0.6 m world-meter radius and 8°/18° cone. These are provisional
  art values. It remains part of the Debug localized-lighting experiment and is not promoted.
- Diagnostics add `beamVisible` and `beamYawDegrees`. **Copy twice a few seconds apart during the sweep: a
  changing yaw proves RealityKit exposes the live animated pose.** If yaw never changes, `jointTransforms` is not
  evaluated through this path. In that case, report it so the spotlight can be blocked again.

## Not verified here

No Xcode/iPhone on this Linux host: not compiled, tests not run, no visual check. The key unverified assumption is
that `ModelEntity.jointTransforms` reflects the playing skeletal clip on the placed clone.

### iPhone checks

1. Release/Debug at Night: all 16 promoted assets glow as accepted in the previews, with no Debug toggle needed.
   Day/Default restore authored. Save → Clear → Restore keeps them working.
2. Debug, Localized Lighting on, Night, Lighthouse near virtual objects: the spot sweeps with the visible beam and
   disappears when the beam hides. Pause the Lighthouse, then Pause All: the light freezes in place, and resumes
   in sync. Rotate/scale/raise the lighthouse: the light follows. Copy the diagnostics twice to confirm the yaw
   changes.
