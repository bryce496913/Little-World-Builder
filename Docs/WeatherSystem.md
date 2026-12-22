# Weather system: agreed scope

This is the contract for the weather work, agreed with Bryce on 2026-12-22. Each phase below is a separate PR,
and each one is tested on iPhone before the next starts.

## Decisions

| Topic | Decision |
| --- | --- |
| Art style | Toy-like, matching the low-poly island assets. Not realistic. |
| Effect visuals | Built in Blender as animated USDZ. The app positions, fades and times them. |
| Tornado | Spins props in place, then returns them exactly. Never moves, deletes or saves a change. |
| Weather source | Fictional. No location or network access. |
| Rare-event chance | 10% each time the weather changes, but only when the event's conditions fit (below). |

## Effects

| Effect | Kind | Notes |
| --- | --- | --- |
| Rain | Weather state | Toy droplets/streaks falling over the island area. |
| Snow | Weather state | Chunky flakes drifting down. |
| Clouds | Weather state | A few puffy low-poly clouds drifting above the scene. |
| Storm clouds | Part of Storm | Darker, lower and denser clouds. |
| Lightning | Part of Storm | Bolt mesh plus a brief scene-light flash, at random intervals. |
| Low fog | Weather state | A thin drifting layer just above ground and water. |
| Rainbow | Rare event | Day only, right after Rain or Storm ends. Fades in, lasts ~45 s, fades out. |
| Northern lights | Rare event | Night only, during Clear or Snow. Slow ribbons high in the sky. |
| Tornado | Rare event | During Storm only. Lasts ~20 s, then dissipates. |

**Weather states:** Clear, Cloudy, Rain, Storm, Snow, Fog. Changing state fades over a few seconds. At most one rare
event runs at a time.

## Controller

- One `WeatherController`, built the same way as `SceneLightingController`. It owns the current state, the
  transition, the scheduling of rare events and lightning, and the shared clock. Effects never run their own timers.
- **Auto** cycles through fictional weather in randomized, weighted spells of a few minutes each. **Manual** holds
  whatever state is chosen.
- The random number source is injectable, so tests are deterministic.
- **Lighting:** weather adjusts the active lighting profile (dimming for clouds/storm, a lightning flash) and
  never replaces it. Default lighting plus Clear weather looks exactly like today.

## User controls

- A **Weather** menu beside the Lighting menu, offering Auto or any state.
- A toggle for each effect, a **Rare events** toggle, and **Pause Weather**, which freezes the effects like
  Pause All does for animations.
- **Preview event (Debug):** forces any rare event, for testing.
- Weather and these toggles reset when leaving the builder. Nothing is written to saved worlds (schema v2 is
  unchanged) or to preferences.

## Effects on placed objects (Phase 5)

| Effect on objects | Rule |
| --- | --- |
| Wet look in Rain/Storm | Raise surface shininess using the existing value-copy material approach. Restore exactly afterwards. |
| Snow cover | A snow cap on top surfaces of supported assets, building up and melting away. |
| Water and boats in Storm | Choppier motion. |
| Trees and plants | Stronger sway in wind. |
| Lightning | Sometimes aimed at tall assets (lighthouse, windmill, watch tower). Visual only. |
| Tornado | Spins nearby small props in place, then restores their exact saved transforms. |

These effects never change saved transforms, placement, collision or selection. Clear, Restore, Delete and exiting
the builder all return objects to their authored state.

## Blender assets

Sources go in `Animation/weather/<effect>/`, with exports and handoff following
`Docs/BlenderAnimationWorkflow.md`. Each effect is a seamless loop with its origin at ground contact (sky effects
at a documented height), toy palette and low poly count. Planned assets: `weather_rain`, `weather_snow`,
`weather_cloud`, `weather_storm_cloud`, `weather_lightning_bolt`, `weather_fog`, `weather_rainbow`,
`weather_tornado` and `weather_aurora`. They are not added to the build catalog. The weather system loads them
directly.

## Phases

1. Controller, Weather menu and toggles, with lighting dimming only. No visuals yet.
2. Blender assets and effects for Rain, Snow, Clouds and Fog.
3. Storm clouds and Lightning.
4. Rare events: Rainbow, Northern lights and Tornado.
5. Effects on placed objects.

Before Phase 2, check performance on iPhone with every effect on, using the scene from
`BuilderPerformanceBaseline.md`.

## Phase 1 implementation notes

- `WeatherController` (in `CustomARView.swift`, next to the lighting controller) lives on `SceneManager`. It is
  started in `ARViewContainer.makeUIView` and ended on builder exit.
- It has no timer of its own: `tick(deltaTime)` runs from the existing `SceneEvents.Update` subscription. Frame
  steps are capped at 0.5 s, so a stall can't skip a whole Auto spell.
- **Lighting:** `SceneLightingController.applyWeather` multiplies the light intensity and offsets the virtual
  environment intensity. It is gentle (storm: light × 0.45). Under **Default** lighting there is no profile, so
  weather changes nothing.
- **Dimming toggles:** Cloudy, Rain and Snow dim only when **Clouds** is on. Storm dims only when **Storm Clouds**
  is on, and Fog only when **Low Fog** is on. Rain, Snow and Lightning toggles take effect in Phases 2 and 3.
- **Night:** for rare events, night means the resolved light intensity is below 400 (Night, or Auto lighting late
  evening). Northern lights duration is 90 s.
- **Auto:** weighted Clear 35, Cloudy 25, Rain 15, Fog 10, Snow 8, Storm 7, with spells of 120–300 s.
- **Menu:** Weather menu under Lighting, with Auto, the six states, effect toggles, Rare Events, Pause Weather, and
  Debug-only Preview Event. The label shows the active rare event; it has no visual until Phase 4.

### iPhone checks (Phase 1)
1. Lighting set to Day: pick Storm. The scene dims smoothly over about 4 s, and Clear brightens it back.
2. Turn Storm Clouds off during Storm: brightness returns. Turn it on, then Pause Weather: the fade holds.
3. Default lighting: weather causes no change.
4. Auto: the label changes state after a few minutes. Leave and re-enter: weather is back to Clear and toggles are on.
5. Debug Preview Event: the label shows the event and clears after its duration.

## Phase 2 implementation notes

**Blender:** `Scripts/blender/build_weather_effects.py` (Blender 5.3.1 `bpy`) builds all four effects reproducibly
from code. There's no hand-modelled source.
- Sources: `Animation/weather/<id>/<id>.blend`, with the matching `.usdz` export alongside (LFS).
- Shipped copies: `Weather USDZ/` (ordinary blobs), bundled as an Xcode folder reference like `Thumbnails`. The
  validator's `App Ready USDZ` checks are unaffected.

| Asset | Clip | Loop | Content |
| --- | --- | --- | --- |
| `weather_rain` | `weather_rain_fall` | 1 s (24 f) | 90 short pale-blue drops (2 cm) falling 0.9 m |
| `weather_snow` | `weather_snow_fall` | 8 s | 70 chunky white low-poly flakes with a gentle wobble |
| `weather_cloud` | `weather_cloud_drift` | 60 s | 5 puffy clouds circling slowly at about 1.05 m |
| `weather_fog` | `weather_fog_drift` | 30 s | v4: mist bank of 110 irregular flat wisps in 3 bands (dense low, thin high), up to ~9 cm |

**Rig and export:**
- One joined mesh with one bone per particle and rigid weights.
- Y-up, meters, origin at ground centre, 1 m × 1 m footprint.
- Drops hide at scale 0.001 across the bottom-to-top wrap. Exactly 0 makes the USD exporter drop the whole frame.

**Host checks (usd-core):**
- Stage is Y-up, meters.
- One clip per file.
- First and last frames identical (zero seam).
- Every vertex skinned.
- Re-importing each file into a fresh Blender scene recovers its clip.
- Preview renders were checked by eye.

**App:**
- `WeatherVisuals` loads each effect lazily the first time it is needed, keeps one clone per effect under a
  non-selectable `weather-effects` root on the world anchor, and loops its clip.
- Effects fade with `OpacityComponent` over the same 4 s transition as the lighting. Pause Weather pauses them.
- When an effect appears, the layer is centred on the placed content and scaled to cover it (0.5–3 m).
- Clear detaches the layer. Exiting the builder removes everything. Effects are not registered with
  `WorldManager`, so they are never selected, hit-tested or saved.
- Shown by state: Rain shows rain + clouds; Snow shows snow + clouds; Cloudy shows clouds; Fog shows low fog.
  Storm will show rain + storm clouds once Phase 3 adds storm clouds.

**Not verified here:** RealityKit loading and playback of these skinned exports, opacity on the translucent fog and
rain materials, and the look and scale in AR.

### iPhone checks (Phase 2)
1. Build a small island, choose Rain. Drops and clouds fade in over the island, loop smoothly, and fade out on Clear.
2. Repeat with Snow, Cloudy and Fog. Check that fog sits on the ground and isn't floating.
3. Effect toggles hide each layer. Pause Weather freezes drops in mid-air; turn it off to resume.
4. Tap through rain onto objects: you can still select and place, and effects can't be selected.
5. Save → Clear → Restore: the weather reappears for the restored scene, and the save contains no weather.
6. Note frame rate with Rain + Clouds over the baseline scene.

### Phase 2 iPhone review (Bryce)
- **Snow:** good.
- **Rain:** drops too long. Shortened from 4.5 cm to 2 cm.
- **Fog:** read as large solid grey slabs, because the USD material alpha didn't survive. Rebuilt as 60 small soft
  puffs. Translucency now comes from `OpacityComponent`: fog capped at 0.5 opacity, rain at 0.8.
- **Fog v3:** Bryce supplied a reference of a soft white mist bank, densest at the ground with objects showing
  through. Fog is now 3 bands of wide, very flat, overlapping puffs (55 low, 35 mid, 20 high). The app renders them
  with an unlit white material at 0.16 opacity, so overlap builds density near the ground with no grey shading.
- **Fog v4:** puffs are no longer circles. Each wisp is 2–4 lumpy lobes with random size, offset and stretch, jittered vertices, a random flatness and a random turn.
- **Fog v4:** approved on iPhone. **Rain** opacity lowered from 0.8 to 0.45 at Bryce's request.

## Phase 3 implementation notes

**Blender** (same script; `python Scripts/blender/build_weather_effects.py storm_clouds .` builds one effect):

| Asset | Clip | Content |
| --- | --- | --- |
| `weather_storm_cloud` | `weather_storm_cloud_drift`, 90 s loop | 9 big, dark slate-grey, lumpy low-poly clouds at about 0.8–0.9 m, in two slowly circling rings |
| `weather_lightning_bolt` | none (static) | Toy zigzag bolt, 0.85 m tall, tip at the origin, glowing pale yellow |

Storm clouds have a zero seam and full skinning. Both previews were checked by eye.

**App:**
- **Storm** shows rain + storm clouds; white clouds are not shown during a storm.
- **Strikes:** once the Lightning layer is more than half faded in, strikes come every 4–12 s at random.
- **Flash:** each strike is a 0.35 s toy double flicker (bright, dip, bright, fade). It adds up to ×1.2 to the light
  scale and +0.8 to the environment intensity on top of the storm look.
- **Bolt:** one reused bolt entity appears at a random spot and turn within the footprint for the flash, then hides.
  It loads in advance once Storm starts.
- **Lightning toggle off** stops strikes and ends any flash in progress. **Pause Weather** ends the flash, so the
  scene is never held bright, and holds the strike countdown. Leaving Storm ends everything.
- **Under Default lighting** the bolt still shows, but there is no scene flash, because there's no light profile to
  brighten. This is the same rule as dimming.

### iPhone checks (Phase 3)
1. Lighting Day or Night, choose Storm. Dark storm clouds and rain fade in over about 4 s, and white clouds don't
   appear.
2. Within about 12 s, a bolt appears with a flicker flash, then disappears. Strikes repeat at varied spots.
3. Turn Lightning off: strikes stop. Turn Storm Clouds off: clouds fade out and the dimming lifts.
4. Pause Weather mid-storm: no frozen flash, and no strikes while paused.
5. Leave Storm or leave the builder: no leftover bolt. Bolts can't be selected and don't block placing.

## Phase 4 implementation notes

**Blender** (same script; e.g. `python Scripts/blender/build_weather_effects.py tornado .`):

| Asset | Clip | Content |
| --- | --- | --- |
| `weather_rainbow` | none (static) | Six-band toy arc, 0.55 m radius, standing across the island |
| `weather_aurora` | `weather_aurora_shimmer`, 12 s loop | v3: five curtains of 34 tapered rays at about 1.1–1.5 m. Each ray blends four colours, lime/green at the base through teal/indigo to violet, magenta or rose at the top. Rays rise, fall, stretch and sway in a wave along each curtain |
| `weather_tornado` | `weather_tornado_spin`, 1.5 s loop | Funnel of 12 lumpy grey rings, narrow at the ground, writhing |

Loops have zero seams and full skinning. The aurora's first version read as boxy panels and was redone as
tapered rays before delivery. All three were previewed by eye.

**App:**
- Each event fades in over 3 s and out over its last 3 s. Durations: rainbow 45 s, northern lights 90 s,
  tornado 20 s.
- The rainbow and the northern lights are drawn unlit and translucent, so they glow in any lighting:
  - rainbow: 0.4 opacity, keeping each band's colour;
  - northern lights: 0.38 opacity, keeping every colour; overlapping rays brighten.
- The tornado keeps its shaded material and wanders on a 0.25 m circle around the island while its clip spins.
- Pause Weather holds the event, its fade and its animation. Turning Rare Events off ends the event at once.
- Debug **Preview Event** shows any event immediately, for testing. Tornado spinning nearby props in place is Phase 5.

### iPhone checks (Phase 4)
1. Debug → Preview Event → Rainbow: the arc fades in over the island, stays, then fades out after about 45 s.
2. Night lighting → Preview Northern Lights: green glowing rays sway high above the island.
3. Storm → Preview Tornado: a grey funnel spins and slowly circles the island, then fades.
4. Pause Weather during an event: it holds. Rare Events off: it ends. Events can't be selected and don't block placing.
5. Natural rolls: with Auto on for a while, events should appear only rarely, and only where they fit
   (rainbow after rain in daytime, northern lights at night, tornado in a storm).

### Phase 4 review (Bryce)
- **Rainbow:** too solid. Opacity lowered from 0.75 to 0.4.
- **Northern lights:** asked for rise-and-fall motion, purples, reds and varied greens, and a "magical" feel even
  if it's more detailed than the other effects. These came with three photo references. Rebuilt as v3:
  - five curtains of multi-colour rays (`build()` now accepts per-mesh materials);
  - vertical bob, plus a 0.65–1.35× stretch pulse, travelling along each curtain;
  - unlit translucent glow that keeps each colour.

## Phase 5 implementation notes

`WeatherObjectEffects` belongs to the weather controller and is bound to `WorldManager` for the session. It works
only on registered placed objects, never searching the scene, and refreshes at 2 Hz. Every effect is reversible.

| Effect | Implementation |
| --- | --- |
| Wet look | With rain at full weight, roughness drops to ×0.45 on placed land, trees, plants, structures, decor, misc and vehicles. Originals are copied by value and restored exactly when rain ends, on delete, on Clear and on exit. Objects whose materials the emission owner manages (`isManaging`) are skipped, so the two never write the same material. |
| Storm motion | Existing clips play faster in Storm: trees/plants ×1.8, water/vehicles ×1.6 at full storm. This uses `AnimationPlaybackController.speed`, so Pause and Pause All are untouched. Speeds go back to 1 afterwards. |
| Snow caps | Builds over 30 s of snow and melts over 20 s. Each structure gets a rounded white cap over its top, sized to its bounds. Caps are children of the world anchor, never of placed objects, so they don't affect object bounds, selection, collision or saves. They are non-selectable and follow edits at 2 Hz. |
| Lightning | Half the strikes hit the top of a placed lighthouse, windmill or watch tower when one exists. Visual only. |
| Tornado | Decor, plants and misc within 0.12 m (× footprint scale) of the funnel spin in place, rotation only. They stop spinning, restored exactly, when the funnel moves away, the event ends, Pause Weather is turned on, or the object is selected. If the user edits or deletes a spinning object, weather releases it without overwriting the change. |

**Saves never see weather.** While a prop spins, its authored transform is registered in
`WorldManager.weatherBaselines`, and `ScenePersistenceHelper.makeWorld` saves `persistentTransform(for:)` (that
baseline, otherwise the live transform). Baselines are cleared on restore, delete/Clear (`resetActiveWorld`) and
session end. Materials, speeds and caps were never saved. Schema v2 is unchanged.

### iPhone checks (Phase 5)
1. Rain on an island with trees and a hut: surfaces turn shinier over about 4 s, and Clear returns the exact look.
   Campfire, cottage and lighthouse glow is unaffected.
2. Storm: trees and plants sway faster, and water and boats move choppier. Pause All still freezes them. Clear
   returns normal speed.
3. Snow for about 30 s: white caps build on buildings, then melt after the weather changes. Move or scale a building
   during snow: its cap follows.
4. Storm with a lighthouse: some bolts hit its top.
5. Preview Tornado beside small props: nearby props spin in place and stop exactly where they were. **Save during
   the spin**, then Clear → Restore: every prop restores unrotated. Selecting a spinning prop stops it straight away.
