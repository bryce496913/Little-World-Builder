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
