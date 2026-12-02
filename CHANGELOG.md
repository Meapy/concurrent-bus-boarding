# Changelog

## 1.7.3 - Unreleased

Checked against game version 1.7.0f1 (the Park Adventures free update). No API the mod uses
changed, every game UI module the zone editor attaches to is still present, and the listing now
declares compatibility with every 1.7.x game version.

- Fix the line time a held bus gives back. The game records how long a bus took between two stops
  when it reaches the second one, in seconds, measured from the departure time it was given at the
  first. A concurrent session holds a bus past that departure time, and the mod is meant to give
  the extra time back so the line is not priced as slower than it is. It instead subtracted the
  hold, counted in simulation frames, from the stop the bus was leaving: every correction wiped
  that stop's recorded travel time to zero, while the hold was still counted against the next
  stop. A released bus now has its departure time set to the moment it actually leaves, so the
  game measures the real travel time itself, on the right stop, in its own units.
- The health log line now reads "Line time given back" and reports the total in frames and in
  seconds of line travel time.
- Declare compatibility with game version 1.7.* (the store listing had been set to 1.6.* by hand;
  the repository still said 1.6.0*).

## 1.7.2 - 2026-09-24

Removes most of the mod's frame-time cost in large cities. Boarding behaves the same.

- Fix the mod making the game wait for its own simulation every simulation frame. The boarding
  systems read and wrote bus, stop and car data from the main thread, and each such access makes
  the main thread stop until every background job touching that data has finished. That includes
  the navigation job for every car in the city. Measured on a 1.17M-citizen city this was about
  16 ms per frame, roughly doubling the worst stutters, while the mod's own logic took almost
  nothing. The work now runs as background jobs that slot in alongside the game's own.
- Starting and ending a boarding session no longer restructures the bus entity. Each bus is given
  the mod's session data once, switched off, and sessions switch it on and off. This takes effect
  just as immediately, so held buses are released on exactly the same frame as before.
- A bus's line is still restored after a stop when the game drops it mid-session, but through the
  same end-of-frame step the game itself uses to change a bus's line.
- The health and engagement log lines are now one update behind. Their totals are cumulative, so
  nothing is lost.
- Measured in game: the three boarding systems cost 0.15 ms of a frame between them, down from
  39.6 ms, and their worst single update fell from 180 ms to 2.9 ms.
- Fix an error the mod could show you while writing its own log. The game's logger reopens the log
  file for every line it writes, and if anything else is holding that file at that moment — you
  reading it, a backup, a virus scanner — the failed write was passed on to the mod as an error
  instead of being dropped. A missing log line now stays a missing log line.

## 1.7.0 - 2026-08-08

Adds a default boarding zone length you can set once for the whole city.

- Add a **Default boarding zone length** slider to Options, from 6 m to 200 m, default 26 m. Every bus
  stop follows it unless you have given that stop its own length on the map or with its slider.
- Nothing is stored in your city, so moving the slider back undoes it exactly. There is no per-stop
  data to clean up afterwards and your save does not grow.
- This affects boarding, not only the overlay. A longer zone lets a second bus stop further behind
  the first and still board with it, up to the two-bus limit at an ordinary stop.
- Pull-in bays keep the length of their actual bay, since that is real geometry rather than a
  preference.
- **Reset all customized zones** is now **Use the default at every stop**. It does the same thing —
  removes every hand-edited stop length — which now means those stops follow the default above.
- The Options group holding these is renamed from "Overlay" to "Boarding zones", since it no longer
  only affects how they are drawn.

## 1.6.3 - 2026-08-08

Fixes the freeze of up to a second when selecting a bus stop, and a stutter while dragging Length.

- Fix the pause before a selected stop's boarding zone appears. Working out how far the zone extends
  behind a stop meant following the line's path backwards, and the search kept going until it had
  collected 200 m — the largest a zone can ever be — even at an ordinary stop whose zone is 26 m.
  Worse, if the path behind the stop broke at a junction the search could never reach 200 m, so it
  carried on through every remaining piece of the entire bus line before giving up. On a long line
  that is tens of thousands of lookups on the frame you click. It now collects only as much as the
  zone can actually show, and stops as soon as the path behind the stop runs out.
- Stop re-doing that search every frame at a stop where the zone cannot be worked out yet, which is
  what happens at a stop showing "Waiting for a bus to approach".
- Fix the stutter while dragging **Length**. Every frame of the drag rebuilt zone geometry for every
  bus in the city, even though the length is applied when the overlay is drawn and cannot change the
  underlying geometry. The rebuild now happens once, when a stop first becomes custom.
- Only work out geometry for stops that can actually be shown, rather than for every bus in the city.
- Stop re-deriving each stop's overlay colour for every frame it is drawn, which walked its line list
  each time. It is now worked out once and reused until something changes it.
- Cap the remembered zone list. It grew for every stop visited in a session and was walked in full
  each refresh.

- Fix an error the boarding zone panel logged every time a stop was selected. The two-choice
  selectors added in 1.6.2 put two buttons in a row that can only hold one, so the game's focus
  system rejected the second and recorded a full error report each time. The selectors look and
  behave the same.

Boarding behaviour, saved data and the interface are otherwise unchanged.

## 1.6.2 - 2026-08-08

Fixes the Bus Boarding Zone panel, which had been rendering without any of its styling.

- Fix the two-choice selectors running their labels together, so **This stop** and **Whole line**
  appeared as "THIS STOPWHOLE LINE" and **Global** and **Line colour** as "GLOBALLINE COLOUR".
  The panel's stylesheet was being written next to the interface bundle rather than inside it, and
  the game only ever loads the bundle, so every rule in it was quietly discarded.
- Make both selectors work as selectors. They were a single button holding two labels, so pressing
  the choice that was already active switched to the other one. Each choice is now its own button
  and pressing it selects that choice.
- Grey out **Whole line** and **Line colour** at a stop that is not served by a line, instead of
  offering choices that cannot apply.
- Show the colour source as **Colour source (custom)** while a stop has its own custom colour, since
  neither Global nor Line colour is in use then. Pressing either one still clears the custom colour.
- Show the **Right-click or Esc** hint only while map editing is actually open.
- The panel can no longer take the rest of the interface down with it. If it fails, it hides itself
  and reports the reason to the log rather than leaving a bare map with no menus.

## 1.6.1 - 2026-07-29

Housekeeping after the 1.6.0 fix. No change to boarding behaviour.

- Remove the **Spread waiting passengers** option and the system behind it. It never had any
  effect: the game decides where a waiting cim stands, and a mod cannot move it. The queue area
  a mod can write only controls where queuing is permitted, and the cim's navigation target is
  recomputed by the game every frame. See `.agent/ridership-decay-analysis.md` for the
  measurements, so this is not attempted again.
- Remove the helpers and tests that existed only to serve that option.

## 1.6.0 - 2026-07-28

Bus lines no longer lose their passengers over a long session.

The cause was that holding a bus at a stop is counted by the game as part of that line's travel
time, which is what it uses to decide whether residents choose the line at all. Boarding itself
always worked, so the buses looked fine while fewer and fewer people were routed to the stops.
Every concurrent boarding session now gives that time back, and **Repair stuck bus stops**
clears the history a damaged city has already accumulated.

- Give back the line time consumed while holding a bus, so a line the mod helps is costed as if it had not been held.
- Concurrent boarding is on by default again. Cities where 1.5.1 to 1.5.3 switched it off automatically get it switched back on once, since the reason for disabling it is fixed; turn it off in Options if you prefer, and that choice is kept.
- The first city loaded after updating has its stop service history cleared automatically, so lines already damaged by an earlier version recover on their own.
- **Repair stuck bus stops** now also clears each stop's recorded service history and forces the line to be re-costed, so a city degraded by an earlier version recovers instead of staying unpopular. It acts immediately rather than gradually, and can be used on any other city.
- Release stops reserved by a bus that has been removed or replaced, continuously rather than only when a city loads.
- Report bus ridership, waiting passengers and per-stop service to the log, and add a **Write bus line report to log** action, to make this class of problem visible rather than invisible.
- Add an optional **Spread waiting passengers along the zone** setting, off by default. Waiting passengers stand back along the boarding zone instead of crowding at the stop marker, so a second bus is not loading from a queue standing ahead of it. Appearance only, and it applies only where two buses are actually sharing a stop.
- Remove a system that had been left in place but never ran, along with unused markers and helpers.
- Further reduce the mod's cost. Boarding-zone geometry is no longer rebuilt for every bus in the city when no zone is on screen, which is the normal case with the default overlay setting; the diagnostic systems no longer run every frame; and the whole-city passenger scan now runs only when a report is requested rather than on a timer.

With thanks to **CheeseBunny_Gaming**, **Eiden3000** and **Minimumderp** for reporting the
problem and sticking with the diagnosis.

## 1.5.3 - 2026-07-27

- Greatly reduce the mod's simulation cost. Boarding-zone geometry was rebuilt for every bus in the city several times a second, walking each route's segment and path-element buffers; it is now resolved only for stops where two or more buses are actually present, and the working collections are reused instead of reallocated every update. On a large city this was enough to make the simulation stutter, and the critical error reported in 1.5.0 and 1.5.2 was the game reacting to that stutter rather than a fault of its own.

## 1.5.2 - 2026-07-27

- Fix a critical simulation error introduced in 1.5.0. The stuck-stop repair and the line report ran in the wrong update phase and changed entities while the game was mid-simulation, which stopped the game obtaining an internal command buffer.

## 1.5.1 - 2026-07-27

- Concurrent boarding is now off by default and must be switched on in Options. A bus held at a stop takes a little longer than the game's own boarding, and the game uses stop waiting times when residents choose a route, so on a busy network it can cost passengers.
- Updating from an earlier version switches it off once, even if it was previously on. Turn it back on in Options if you want it; the choice is then remembered.
- Fix residents gradually giving up on bus lines the mod was helping. Holding a bus at a stop was counted by the game as part of the line's travel time, which made the line look permanently slower and pushed residents onto other options, even though boarding itself worked fine. Each concurrent boarding session now gives that time back.
- **Repair stuck bus stops** also clears each stop's recorded service history, so a line degraded by an earlier version is costed as if newly built and residents start choosing it again.
- **Repair stuck bus stops** in Options now frees every blocked stop at once instead of recovering gradually. Use it if a line has stopped carrying passengers and it should pick up again straight away.
- Everything else works either way: the boarding-zone overlays, the per-stop zone editor, the stuck-stop repair, and the fixes from 1.5.0.

## 1.5.0 - 2026-07-27

Fixes bus lines steadily losing their passengers over a long session. Several separate faults
combined so that stops quietly stopped serving anyone and buses spent far too long parked, and
because the game uses stop waiting times when residents choose a route, whole lines emptied.

- Fix bus lines losing all their passengers over time. When a bus finished boarding and moved on, the stop was left reserved for it. The game refuses to start boarding at a stop reserved by another bus that is still boarding elsewhere, so that stop could never board anyone again, and lines died stop by stop until nobody could use them.
- Add an extra bus attractiveness setting, 100-200% and defaulting to 100%, that makes residents prefer buses specifically. It scales only route costs used exclusively by bus lines, so trams, trains and ferries are unaffected, and it stacks with the existing public transport setting. At the 100% default nothing is changed.
- Fix buses becoming stuck at a stop until their dwell limit expired. A concurrently boarding bus could keep its native boarding session re-armed indefinitely and never depart.
- Keep a native boarding session continuously visible to the vehicle AI instead of hiding it between rotations.
- Hold the passenger-facing stop slot for a whole vehicle-AI tick so a boarding bus can actually complete and leave.
- Release any concurrent boarding session that exceeds the configured dwell limit, whatever state it is in.
- Let a following bus finish boarding on its own passenger and dwell gates. A follower is held short of the native stop marker, so the native lifecycle could never complete it and it previously sat at the stop until the dwell limit expired.
- Let a following bus accept passengers from the moment it is admitted rather than only from its first completion attempt.
- Continuously release stops still reserved by a bus that is no longer there. A bus removed or replaced while boarding could leave its stop reserved forever, and the game will not start boarding at a reserved stop, so that stop quietly stopped serving anyone.
- Repair cities saved with an earlier version. Stops still reserved for a bus that has gone, and buses left unable to accept passengers or depart, are cleared automatically each time a city loads, and on demand from a new Options button.
- Leave a lone bus at a stop entirely to the game. Concurrent boarding now engages only when two or more buses are actually at the same stop, which is the situation it exists to resolve. Previously every bus at every stop was taken over and held, replacing a short native dwell with a longer managed one and inflating journey times across every line.
- Close a boarding bus's doors before requiring every passenger to be aboard. At a busy stop the arrival stream never stops on its own, so the bus kept accepting new boarders, always had someone still climbing aboard, and could never depart until its dwell limit expired.
- Leave waiting cims where the game puts them. Displacing them along the boarding zone had no measured benefit and coincided with cims abandoning the wait before their bus arrived.
- Stop stranding cims halfway aboard. Rotating the shared stop slot away from a bus while a cim was still climbing into it left that cim unable to finish and its bus unable to depart until the dwell limit expired. The slot now waits for boarding cims to finish before it moves on.
- Fix buses leaving stops empty while passengers waited. The game admits waiting passengers in waves, widening the boarding range a little at a time from zero. A managed bus was opening that range fully at once and then treating the first quiet moment as "boarding finished", so it could close its doors and depart before anyone had been admitted.
- Recompute public transport attractiveness from the true vanilla baseline when the slider changes after new lines are loaded.
- Log active concurrent-boarding session counts and ages periodically to make this class of problem visible in the game log.

## 1.4.2 - 2026-07-26

- Fix the public transport attractiveness slider so it applies after native passenger pathfind data becomes available.
- Refresh passenger route costs before residents plan paths and log the number of active transport cost profiles.

## 1.4.1 - 2026-07-26

- Integrate with All Aboard 0.1.13 even when it loads after Concurrent Bus Boarding.
- Apply All Aboard's configured maximum bus dwell time to managed follower buses.
- Let a managed follower leave after that dwell limit when a stale passenger-ready flag would otherwise keep it stuck in Boarding.

## 1.4.0 - 2026-07-25

- Add a 50–200% public transport attractiveness slider; 100% preserves vanilla passenger-route costs.
- Initialize the slider at 100% for existing settings files that predate the option.

## 1.3.0 - 2026-07-25

- Add a colour wheel for the global boarding-zone overlay colour.
- Use each served bus stop's first line colour by default while retaining global transparency.
- Add a separate confirmed action that resets all per-stop colour choices without changing customized zone lengths.
- Persist the global colour as primitive RGBA channels so the Options page saves reliably and existing settings cannot make overlays transparent.
- Show the native game colour wheel both in Options and beside a selected stop's Global/Line colour choice.
- Separate overlay opacity from RGB so the colour wheel cannot force zones opaque; default opacity is now 18% and Options provides a 5–60% slider.
- Let the selected-stop colour wheel save a custom colour either for that stop or for its whole first served line.

## 1.2.0 - 2026-07-23

- Show mod-reported errors in the in-game error UI.
- Keep synthetic follower sessions out of native boarding completion unless vehicle AI explicitly adopts them.
- Stop managed boarding and route restoration when a bus retires, changes route, loses its target, or references stale route data.
- Validate both current and next route waypoints before changing a completed follower's target.
- Remove deleted stops from the boarding-zone render cache and reject stale or non-finite lane geometry before drawing.
- Add a confirmed settings action that resets every customized zone in the current city to automatic sizing.
- Keep the stop's passenger-facing bus fixed for a complete resident update sweep so passengers retry buses behind a full lead bus.
- Preserve the native boarding lifecycle for the first bus while managed concurrent boarding remains reserved for followers.
- Request the native stop signal for eligible buses inside their target zone so they cannot skip waiting passengers and advance to the next stop.

## 1.1.0 — 2026-07-22

- Allow stopped buses within the same boarding zone to board and unload concurrently.
- Keep each bus stationary until its own dwell and passenger transfers finish, even after the bus ahead departs.
- Advance completed follower buses directly to their next route waypoint instead of making them crawl toward the old stop.
- Anchor every zone at the stop and extend it backward along connected inbound lane segments.
- Preserve the detected physical pull-in lane and prevent inferred main-road or driveway overlays from replacing it.
- Keep automatic curbside stops at two buses; size automatic pull-ins by usable lane length; allow all contained buses in customized zones.
- Default overlays to the selected stop and retain the in-map rear-edge zone editor.
- Remove temporary crash breadcrumb logging from release builds.
- Add the official Paradox Forums support and feedback thread to the mod listing.

## 1.0.1 — 2026-07-21

- Improved boarding-zone overlays and per-stop editing.
- Added selected-stop-only overlay settings and Paradox Mods media.
- Removed unsafe physical bus repositioning that could cause reversing.

## 1.0.0 — 2026-07-21

- Initial public release.
