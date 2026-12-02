# Concurrent Bus Boarding

A Cities: Skylines II code mod that lets more than one bus board at the same stop.

Install the latest release from [Paradox Mods](https://mods.paradoxplaza.com/mods/152153/Windows).
Questions, feedback, and bug reports are welcome in the
[Concurrent Bus Boarding forum thread](https://forum.paradoxplaza.com/forum/threads/mod-concurrent-bus-boarding-allow-several-buses-use-the-same-stop-at-the-same-time.1935925/).

## Intended behaviour

- The native bus-stop position is always the forward edge of the boarding zone. Ordinary curbside zones extend 26 m backward; edited zones extend 6–200 m backward, and can never be moved ahead of the stop.
- Pull-in stops are detected generically from the resolved and route lane entities: native secondary-lane metadata identifies purpose-built bays, a route that changes lanes within the same road edge identifies an inset stop lane, and split-and-merge topology identifies branch-and-rejoin bays. Their automatic zone uses the available physical lane behind the stop, with bus count limited by usable length.
- A bus may join concurrent boarding when its centre is in the local boarding zone and its speed is at most 1.0 m/s. Native traffic AI provides collision spacing; the lane projection has a 2 m tolerance.
- An eligible bus already inside its target stop's zone receives the game's native `RequireStop` request before vehicle AI advances the route waypoint. This closes the resident-update timing gap that could let even an empty first bus pass waiting passengers; native AI still owns braking and first-bus boarding.
- Buses keep the game's native lane direction, collision avoidance, transforms, current-lane occupancy, and navigation endpoints. The mod never moves a bus toward a synthetic packed position; native traffic simply queues following buses behind the stop.
- Once a bus is admitted, it remains stopped at that exact queue position, even if space opens ahead. A follower uses the game's dwell, waiting-distance, and onboard-passenger readiness checks; only after all three finish does the mod advance a synthetic session to a validated next route waypoint. A session begun by vehicle AI stays on the native completion path.
- Bus boarding zones are learned from approaching buses and shown as a translucent overlay on the road at the stop. The game options page provides the game's native colour wheel for the global overlay colour plus a 5–60% opacity slider, defaulting to a more transparent 18%. A bus within 40 m of its target waypoint makes its actual current lane authoritative; that physical observation remains cached over inferred route lanes. This keeps paired pull-in stops on their own side while preventing a distant junction or driveway from moving the zone.
- The game options page provides an **Enable concurrent boarding** toggle, on by default. With it off, every bus is handed straight back to the game while the overlays, the zone editor and the stop repair keep working. It takes effect immediately, so a city can be compared with and without it in one session.
- A managed session gives back the line time it consumed while holding a bus. When a bus reaches its next stop the game records that segment's travel time, in seconds, as the time since the bus's scheduled departure (`PublicTransport.m_DepartureFrame`), into the next waypoint's `VehicleTiming.m_AverageTravelTime`, which acts as a floor on the segment's duration in `RefreshLineSegments`. A held bus leaves after that scheduled departure, so without correction the mod's own lines would look permanently slower to the pathfinder and residents would stop being routed to their stops. Since 1.7.3 a released bus has its departure frame set to the frame it actually leaves, so the game measures the true travel time itself; up to 1.7.2 the mod instead subtracted the hold, in frames, from the previous segment's average, which cleared that average to zero and left the next segment inflated.
- Versions 1.5.1 to 1.5.3 disabled concurrent boarding automatically because of that effect. Since 1.6.0 gives the time back, those cities are switched back on once through the hidden `SettingsVersion` field; any later choice by the player is kept.
- The first city loaded after upgrading to 1.6.0 also has its stop service history cleared once, so lines already degraded by an earlier version are re-costed and recover. This deliberately does not happen on every load, which would keep discarding the game's own honest measurements; other cities can be refreshed from the Options action at any time.
- Concurrent boarding engages only when two or more buses are actually at the same stop. A bus alone at its stop is left entirely to native AI, so the mod adds nothing to an ordinary stop visit.
- A managed session never inherits the game's far-future departure frame and never outlives its boarding window. Stop dwell is what the game uses to judge a line's waiting time, so a managed stop must not take materially longer than a native one.
- A stop reserved by a bus that is no longer there is released automatically: on load, periodically during play, and on demand from Options. The game refuses to begin boarding at a stop reserved by another boarding vehicle, so an orphaned reservation would otherwise stop that stop serving anyone permanently.
- The game options page provides an **Extra bus attractiveness** slider from 100% to 200%, defaulting to 100%. It scales only route costs used exclusively by bus lines, leaving trams, trains and ferries untouched, and stacks with the general slider below.
- The game options page provides a **Public transport attractiveness** slider from 50% to 200%. The default 100% preserves vanilla route costs; higher values make residents more likely to choose passenger public transport. Changes affect newly planned or recalculated trips.
- The game options page defaults **Only show the selected stop** on, hiding zone overlays until a bus stop is selected; map editing always keeps the active zone visible. Existing saved preferences are preserved.
- The game options page provides a **Default boarding zone length** slider from 6 m to 200 m, defaulting to 26 m. It sets `BoardingPolicy.OrdinaryZoneLength`, which is read by `GetZoneBounds`, so it decides which buses count as inside a zone and therefore affects admission rather than only the overlay. It is a global fallback and is never written to a stop, so no per-city data is created and moving the slider back restores the previous behaviour exactly. Pull-in bays continue to use their resolved physical lane length. Changing it drops every resolved zone, because rear geometry is collected only as far as a zone can display and a larger default has nothing cached behind the old rear edge. A settings file predating the option deserializes it as 0 and is repaired to 26 on load rather than clamped, which would otherwise shrink every ordinary stop to the 6 m minimum.
- The game options page also provides a confirmed **Use the default at every stop** action. It removes every saved per-stop zone length in the current city so those stops follow the default length above.
- A separate confirmed **Reset all stop overlay colours** action returns every served stop to its line colour without changing customized zone lengths.
- Select any served bus stop to open **Bus Boarding Zone** below the transit-lines section. Before a bus arrives, the initial zone is inferred from that stop's connected route waypoint; a nearby bus later confirms the exact physical driven lane. The **Length** slider sizes the rearward zone from 6 m to 200 m. Served stops use their native line colour by default. Choose **This stop** or **Whole line**, then use the adjacent colour wheel to save a custom RGB value for that scope. A stop-specific value wins over an inherited line value. For an individual stop, the compact **Global / Line colour** selector switches between the Options colour and its line colour; all sources share the global opacity slider. Both selectors are one button per choice and selecting the active choice does nothing, choices that cannot apply at a stop with no line are disabled, and the row reads **Colour source (custom)** while a stop holds its own colour, since neither source is then in use; selecting either one clears the custom colour. **Edit on map** focuses the camera on the stop and adds cyan handles at the rear edge; the stop-side edge remains fixed. The rear edge follows the line's native inbound lane path across ordinary road-segment and junction boundaries instead of stopping at the first lane curve. Right-click or press Escape to leave map editing. The edited length and colour choices are saved with the city; **Use automatic** removes only the length override. Existing saves retain their serialized offset field for compatibility, but it is intentionally ignored.
- A customized zone replaces automatic pull-in detection and the ordinary two-bus cap for that stop. Every bus whose centre is inside the edited zone and whose speed is at most 1.0 m/s may board concurrently. Editing the zone affects new admissions only; a bus already boarding remains held until its native session finishes.
- Passenger waiting positions remain native while this simplified boarding path is calibrated.
- The general attractiveness slider applies to every passenger public transport type. Cargo transport retains vanilla route costs.

- The simulation systems do their per-bus work in jobs, never through `EntityManager`. Reading or writing component data from the main thread inside `GameSimulation` completes every scheduled job that writes that component, once per simulation frame, which cost about 16 ms per frame and roughly doubled the worst stutters in a 1.17M-citizen city. `ConcurrentBoardingSystem`, `PassengerDistributionSystem`, `RouteHandoffSystem` and `BoardingHoldSystem` each schedule one job on `Dependency` that reads and writes through `ComponentLookup`, so ECS orders them against the game's own jobs instead. Ordering within a simulation frame is unchanged, because it follows from the components each job declares. A policy check fails the build if `EntityManager` reappears in those systems.
- `ConcurrentBoardingActive` and `ConcurrentRouteHandoff` are enableable components, provisioned disabled on every road public-transport vehicle by `BoardingStateProvisionSystem` in Modification1. Starting and ending a session is therefore an enable bit a job can write, visible immediately to every later system in the same simulation frame, rather than a structural change. Restoring a dropped `CurrentRoute` is still structural and goes through `EndFrameBarrier`, the barrier the native car AI itself uses to add and remove that component.

The mod keeps the game's passenger-transfer system in charge of route checks, capacity, fares, animations, and passenger buffers. It tracks naturally stopped buses independently of the stop's single native vehicle slot. The first bus at an otherwise idle stop always enters boarding through the game's native lifecycle; managed synthetic admission is reserved for followers behind an active boarding bus. One admitted bus owns the native slot during each vehicle-AI tick, then every admitted bus is restored to boarding before resident AI. The passenger-facing slot remains on one bus for the game's complete 16-frame resident update sweep, then rotates fairly; this lets every waiting-resident partition try each bus instead of repeatedly seeing a full lead bus. Native and synthetic sessions are tracked separately: only a native session is exposed to native completion, while a synthetic follower uses the equivalent readiness gate and a fully validated next route waypoint. Managed state is released without restoring the route when the bus is returning, disabled, out of control, reassigned, or no longer targets a live waypoint on that route.

## Build

The official modding toolchain and game assemblies come from a local Cities: Skylines II installation and are not included in this repository.

```powershell
Set-Location ConcurrentBusBoarding.UI
npm ci
npm test
Set-Location ..
dotnet build ConcurrentBusBoarding.slnx -c Release
```

Local diagnostic builds can retain the bounded crash breadcrumb log by adding
`-p:CbbDiagnostics=true`. Normal builds, including Paradox Mods releases, compile those calls out and perform no
breadcrumb file I/O.

The UI folder also includes a minimal Dockerfile for the portable `npm test` step. The managed Release still requires the locally installed official game toolchain and proprietary assemblies.

`npm test` is not optional before a managed build. `ConcurrentBusBoarding.mjs` is the entire frontend:
the game registers only a UI module's `.mjs` as a UI mod location, so the zone editor's stylesheet is
bundled into it and injected at runtime rather than shipped as a separate file. The two halves also
deploy independently, so a stale `.mjs` beside a freshly built `.dll` loads without complaint and
silently presents an out-of-date interface. Treat a failed UI build as blocking.

Run the dependency-free policy check with:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/test-policy.ps1
```

## Compatibility note

This mod integrates with internal ECS components from `Game.dll`. A game update can change those internals, so a Release build and an in-game bus-bay test should be repeated after each game update.

All Aboard 0.1.13 is supported. Concurrent Bus Boarding binds to All Aboard's replacement bus AI after mod loading completes and applies its configured maximum bus dwell time to managed follower buses.

Implementation and gameplay-calibration details are recorded in [docs/HANDOVER.md](docs/HANDOVER.md).
