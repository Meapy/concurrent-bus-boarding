$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$output = Join-Path $root 'artifacts\checks'
New-Item -ItemType Directory -Force $output | Out-Null
$compiler = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $compiler)) {
    throw 'The .NET Framework C# compiler was not found.'
}
& $compiler /nologo /out:"$output\BoardingPolicyCheck.exe" `
    "$root\ConcurrentBusBoarding\BoardingPolicy.cs" `
    "$root\tests\BoardingPolicyCheck.cs"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& "$output\BoardingPolicyCheck.exe"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$boardingSystems = Get-Content -Raw "$root\ConcurrentBusBoarding\BoardingSystems.cs"
$settings = Get-Content -Raw "$root\ConcurrentBusBoarding\ConcurrentBusBoardingSettings.cs"
$mod = Get-Content -Raw "$root\ConcurrentBusBoarding\Mod.cs"
$zoneEditor = Get-Content -Raw "$root\ConcurrentBusBoarding\BoardingZoneEditorUISystem.cs"
$zoneRenderer = Get-Content -Raw "$root\ConcurrentBusBoarding\BoardingZoneRenderSystem.cs"
$zoneTool = Get-Content -Raw "$root\ConcurrentBusBoarding\BoardingZoneToolSystem.cs"
$policy = Get-Content -Raw "$root\ConcurrentBusBoarding\BoardingPolicy.cs"
$colorOverride = Get-Content -Raw "$root\ConcurrentBusBoarding\BoardingZoneColorOverride.cs"
$customColor = Get-Content -Raw "$root\ConcurrentBusBoarding\BoardingZoneCustomColor.cs"
$transitAttractiveness = Get-Content -Raw "$root\ConcurrentBusBoarding\PublicTransportAttractivenessSystem.cs"
$project = Get-Content -Raw "$root\ConcurrentBusBoarding\ConcurrentBusBoarding.csproj"
$breadcrumbs = Get-Content -Raw "$root\ConcurrentBusBoarding\CrashBreadcrumbs.cs"
$repair = Get-Content -Raw "$root\ConcurrentBusBoarding\BoardingRepairSystem.cs"
$diagnostics = Get-Content -Raw "$root\ConcurrentBusBoarding\LineDiagnosticsSystem.cs"
if ($boardingSystems -match 'm_DepartureFrame = math\.max') {
    throw 'A synthetic session must open its dwell window from the current frame, as native StartBoarding does.'
}
# Native StartBoarding begins with the window CLOSED at 0 and widens it each tick from
# m_MinWaitingDistance. Opening it fully at admission destroys that ratchet.
if ($boardingSystems -notmatch 'private void BeginBoarding[\s\S]*?m_MaxBoardingDistance = 0f;') {
    throw 'A boarding session must start with the native closed window, not a fully open one.'
}
# Closing the doors on a quiet passenger count fires before the ratchet has admitted anyone.
if ($boardingSystems -match 'ShouldCloseDoors\([^)]*exchangeSettled') {
    throw 'Doors must not close on a settled passenger count; the window needs time to widen.'
}
# Inflated dwell raises a line's measured waiting time, which is what drives cims away from buses.
if ($boardingSystems -notmatch 'BoardingPolicy\.ClampManagedDeparture\(') {
    throw 'A managed session must not inherit the native far-future departure frame.'
}
# Held time is measured by the game as line travel time and prices the line out of residents'
# route choices, so every session must give it back. The game records a segment's travel time from
# the bus's m_DepartureFrame, in seconds, on the NEXT waypoint; subtracting frames from the current
# waypoint's average (up to 1.7.2) cleared the wrong segment's history instead.
if ($boardingSystems -notmatch 'GiveBackHeldTime\(' -or
    $boardingSystems -notmatch 'BoardingPolicy\.DepartureOverrun\(' -or
    $boardingSystems -notmatch 'transport\.m_DepartureFrame = frame;') {
    throw 'A managed session must give back the line time it consumed while holding a bus.'
}
if ($boardingSystems -match 'm_AverageTravelTime =') {
    throw 'Do not edit VehicleTiming from a session: restamp the departure frame and let the game measure.'
}
if ($repair -notmatch 'RefreshStopHistory' -or
    $repair -notmatch 'm_AverageTravelTime = 0f') {
    throw 'Repair must clear the recorded service history that keeps a degraded line unpopular.'
}
# Clearing the history on every load would keep discarding the game's own honest measurements.
if ($repair -notmatch 'refreshHistory \? RefreshStopHistory\(\) : 0' -or
    $mod -notmatch 'BoardingRepairSystem\.RequestHistoryRefresh\(\)') {
    throw 'The service-history refresh must run once after an upgrade, not on every load.'
}
# Rebuilding zone geometry walks every bus's route segments, so it must not run when nothing will
# be drawn, and the whole-city cim scan must not run on a timer.
if ($zoneRenderer -notmatch 'anythingToDraw && m_RefreshIn-- <= 0') {
    throw 'Zone geometry must only be rebuilt when a zone will actually be drawn.'
}
# "When something will be drawn" is not enough on its own: selected-only mode draws at most the
# selected and editing stops, so an unrestricted scan resolved every bus in the city and discarded it.
if ($zoneRenderer -notmatch 'showSelectedOnly \? selected : Entity\.Null' -or
    $zoneRenderer -notmatch 'showSelectedOnly \? editing : Entity\.Null') {
    throw 'Selected-only display must restrict the observed-zone scan to the stops it can draw.'
}
if ($boardingSystems -notmatch 'internal static void FindObservedZones' -or
    $boardingSystems -notmatch 'restricted && stop != restrictToA && stop != restrictToB') {
    throw 'FindObservedZones must accept a stop restriction and fill a reused dictionary.'
}
# The Length slider fires SetZone on every frame of a drag, and a length override is read from its
# component on every draw. Invalidating resolved geometry there rebuilt zones for the whole city,
# every frame, for as long as the handle was held.
if ($zoneEditor -match '\bRefresh\(\);') {
    throw 'Use RefreshBinding, RefreshColors, or RefreshGeometry so a length or colour change cannot rebuild geometry.'
}
if ($zoneEditor -notmatch 'private void RefreshBinding\(\) => m_Frame = UpdateEveryFrames;' -or
    $zoneEditor -notmatch 'if \(wasCustom\)\s+RefreshBinding\(\);') {
    throw 'A Length drag on an already-custom stop must refresh only the UI binding, not the cached geometry.'
}
# The rear walk collects only what the zone can display, so the automatic-to-custom transition has to
# re-resolve once - and only once, or the drag is back to rebuilding geometry every frame.
if ($boardingSystems -notmatch 'zone\.IsCustom\s*\r?\n?\s*\? BoardingPolicy\.MaximumCustomZoneLength' -or
    $boardingSystems -notmatch 'available < needed') {
    throw 'The rear-geometry walk must be bounded by the requested zone length, not the 200 m maximum.'
}
if ($boardingSystems -notmatch 'chainEstablished && zone\.Pieces\.Count == piecesBefore' -or
    $boardingSystems -notmatch 'examined < MaximumRearWalkElements') {
    throw 'The rear-geometry walk must stop when the contiguous chain breaks, and have a hard element bound.'
}
if ($zoneTool -notmatch 'EntityManager\.AddComponentData\(m_EditingStop, custom\);\s*\r?\n\s*renderSystem\.Invalidate\(\);') {
    throw 'A map drag that first makes a zone custom must re-resolve geometry once, on that transition.'
}
# Failed resolution is not stored in m_Zones, so without a negative cache an unresolvable selected
# stop re-ran the whole route walk on every frame it stayed selected.
if ($zoneRenderer -notmatch 'm_Unresolved\.Contains\(stop\)' -or
    $zoneRenderer -notmatch 'm_Unresolved\.Add\(stop\)') {
    throw 'A stop that cannot be resolved must not be re-resolved every frame while it is selected.'
}
if ($zoneRenderer -notmatch '!m_Zones\.ContainsKey\(selected\)\)\s*\r?\n\s*TryGetObservedZone\(selected, out _\)') {
    throw 'The selected stop must only be resolved on demand; DrawZone already validates a cached zone.'
}
# An overlay colour is resolved per drawn zone per frame and walks the stop's ConnectedRoute buffer.
if ($zoneRenderer -notmatch 'm_OverlayColors\.TryGetValue\(stop, out UnityColor cached\)' -or
    $zoneRenderer -notmatch 'internal void InvalidateColors\(\) => m_OverlayColors\.Clear\(\);') {
    throw 'Overlay colours must be memoized between invalidations rather than re-resolved every frame.'
}
# A cached physical observation outlives its selection deliberately, so the cache needs a bound.
if ($zoneRenderer -notmatch 'MaxCachedZones') {
    throw 'The observed-zone cache must be bounded; it is walked in full by every prune.'
}
# The default zone length is a global fallback, never per-stop data: it must stay out of the save so
# moving the slider back undoes it exactly, and so no component is written to every stop in a city.
if ($policy -notmatch 'internal static float OrdinaryZoneLength' -or
    $policy -match 'internal const float OrdinaryZoneLength') {
    throw 'The ordinary zone length must be a configurable static, not a compile-time constant.'
}
# This file is compiled on its own by the csc.exe invocation at the top of this script, so it must
# stay dependency-free and within C# 5. An expression-bodied member or a Unity type fails there while
# building perfectly well in the real project, which makes it an easy trap to walk into.
if ($policy -match '(?m)^\s*using ' -or $policy -match '=>' -or $policy -match '\bmath\.') {
    throw 'BoardingPolicy.cs must stay dependency-free and C# 5 compatible: no usings, no expression-bodied members, no Unity.Mathematics.'
}
if ($settings -notmatch 'BoardingPolicy\.SetOrdinaryZoneLength\(value\)' -or
    $settings -notmatch 'BoardingZoneEditorUISystem\.RequestZoneGeometryRefresh\(\)') {
    throw 'Changing the default zone length must apply it and re-resolve zone geometry.'
}
if ($settings -match 'DefaultZoneLength\s*\{\s*get;\s*set;\s*\}') {
    throw 'DefaultZoneLength needs a real setter; an auto-property cannot apply the value.'
}
# Zero is what an older settings file deserializes to, and clamping it silently would shrink every
# ordinary stop in the city from 26 m to the 6 m minimum.
if ($mod -notmatch 'Settings\.DefaultZoneLength < \(int\)BoardingPolicy\.MinimumCustomZoneLength' -or
    $mod -notmatch 'Settings\.DefaultZoneLength = \(int\)BoardingPolicy\.DefaultOrdinaryZoneLength') {
    throw 'A settings file predating the default-length option must be repaired, not clamped.'
}
# Pieces are collected only as far as a zone can display, so a larger default has no geometry behind
# the old rear edge and cannot simply be redrawn from cache.
if ($zoneRenderer -notmatch 'internal void InvalidateGeometry\(\)' -or
    $zoneRenderer -notmatch 'InvalidateGeometry\(\)\s*\{\s*\r?\n\s*m_Zones\.Clear\(\);') {
    throw 'A default-length change must drop resolved zones, not only reset the refresh timer.'
}
if ($diagnostics -notmatch 'if \(manual\)\s*\r?\n\s*ReportCims\(frame\)') {
    throw 'The whole-city cim scan must only run when a report is explicitly requested.'
}
# Diagnosing lost ridership needs per-stop evidence over time, not only session counters.
if ($diagnostics -notmatch 'm_SuccessAccumulation' -or
    $diagnostics -notmatch 'stalled' -or
    $diagnostics -notmatch 'ReportIntervalFrames') {
    throw 'Stop diagnosis must track per-stop boarding progress over time.'
}
# Emptier stops have two opposite causes. Only per-cim outcomes separate them.
if ($diagnostics -notmatch 'gaveUp' -or
    $diagnostics -notmatch 'arrived' -or
    $diagnostics -notmatch 'riders=') {
    throw 'Diagnosis must report cim arrivals, boardings, give-ups and live rider counts.'
}
if ($boardingSystems -notmatch 'm_DepartureFrame = m_Frame \+ 64u' -or
    $boardingSystems -notmatch 'm_MaxBoardingDistance = float\.MaxValue' -or
    $boardingSystems -notmatch 'm_MinWaitingDistance = float\.MaxValue') {
    throw 'Stopped buses must retain the boarding dwell handshake with an open first window.'
}
if ($boardingSystems -notmatch 'internal uint AdmittedFrame;' -or
    $boardingSystems -notmatch 'BoardingPolicy\.HasSessionExpired\(' -or
    $boardingSystems -notmatch 'ForceReleaseConcurrentBoarding\(ref m_Lookups, ref m_Active, bus, active\)') {
    throw 'Every managed session must be released by an unconditional admission-frame deadline.'
}
if ($boardingSystems -notmatch 'internal byte SelectedForPassengers;' -or
    $boardingSystems -notmatch 'SelectedForPassengers != 0' -or
    $boardingSystems -match 'PassengerSelectionTurn') {
    throw 'The passenger stop slot must follow the car-AI tick selection, not a free-running frame counter.'
}
if ($boardingSystems -notmatch 'ShouldExposeBoardingToVehicleAi\(active\.UsesNativeBoarding != 0\)') {
    throw 'A native boarding session must stay continuously visible to the car AI.'
}
if ($boardingSystems -notmatch 'BoardingPolicy\.NativeCompletionGraceFrames' -or
    $boardingSystems -notmatch 'm_Counters\[NativeCompletions\]\+\+' -or
    $boardingSystems -notmatch 'm_Counters\[ManagedCompletions\]\+\+') {
    throw 'A follower the native lifecycle cannot finish must reach managed completion before the dwell deadline.'
}
if ($boardingSystems -match '\.BeginBoarding\(') {
    throw 'The native boarding queue must not admit secondary buses before passenger exchange.'
}
if ($boardingSystems -notmatch 'if \(!foundCurrentLane\)[\s\S]*?if \(element\.m_Target == zone\.Lane\)[\s\S]*?continue;') {
    throw 'Rear-zone pieces must not start before the physical lane is found in the route path.'
}
if ($boardingSystems -notmatch 'ConsiderLane\(ref data, routeLane\.m_EndLane[\s\S]*?if \(lane == Entity\.Null\)[\s\S]*?ConsiderLane\(ref data, routeLane\.m_StartLane') {
    throw 'The stop-side route end lane must remain authoritative over the approach lane.'
}
if ($boardingSystems -notmatch 'transport\.m_State \|= PublicTransportFlags\.EnRoute \| PublicTransportFlags\.Boarding;[\s\S]*?boarding\.Add\(stop, bus\);') {
    throw 'Passenger distribution must expose every active bus for concurrent boarding.'
}
if ($boardingSystems -notmatch 'internal Entity Stop;' -or
    $boardingSystems -notmatch 'if \(active\.Stop != stop\)') {
    throw 'An admitted bus must remain held until its route target advances to another stop.'
}
if ($boardingSystems -match 'active\.SelectedForVehicleAi != 0[\s\S]*?slot\.m_Vehicle != bus') {
    throw 'Shared stop-slot rotation must not release another bus from its boarding hold.'
}
# The mod writes BoardingVehicle.m_Vehicle for every active session, so every release path must
# clear it. Leaving it set points the stop at a departed bus and blocks that stop permanently.
if ($boardingSystems -match 'UsesNativeBoarding == 0[\s\S]{0,600}?slot\.m_Vehicle = Entity\.Null') {
    throw 'Stop-slot release must not be conditional on the session kind.'
}
if ($boardingSystems -notmatch 'ArePassengersReady\(' -or
    $boardingSystems -notmatch 'BoardingPolicy\.CanFinishBoarding\(' -or
    $boardingSystems -notmatch 'VehicleUtils\.SetTarget') {
    throw 'A completed follower must use the passenger-ready gate and next waypoint.'
}
if ($boardingSystems -notmatch 'BoardingPolicy\.IdleAttemptsBeforeDeparture' -or
    $boardingSystems -notmatch 'internal byte IdleAttempts;') {
    throw 'A concurrent bus must be able to finish on its own exchange, not only on the shared queue ratchet.'
}
if ($boardingSystems -match 'else if \(!passengersReady && !timedOut\)' -or
    $boardingSystems -notmatch 'CountUnreadyPassengers\(ref m_Lookups, bus,' -or
    $boardingSystems -notmatch 'm_Counters\[SessionsThatSawAWaitingCim\]\+\+') {
    throw 'Completion gates must be measured independently; a chained counter hides every gate after the first.'
}
# Players auto-disabled by 1.5.1-1.5.3 are switched back on exactly once, because the reason for
# disabling is fixed and they never chose it themselves.
if ($settings -notmatch 'CurrentSettingsVersion' -or
    $settings -notmatch 'public int SettingsVersion' -or
    $mod -notmatch 'Settings\.SettingsVersion < ConcurrentBusBoardingSettings\.CurrentSettingsVersion' -or
    $mod -notmatch 'Settings\.EnableConcurrentBoarding = true;') {
    throw 'Players disabled by an earlier version must be migrated back exactly once.'
}
# Admission stops on the main thread; the distribution job is handed the flag and releases every
# session when it is off.
if ($settings -notmatch 'public bool EnableConcurrentBoarding' -or
    $boardingSystems -notmatch 'Mod\.Settings != null && !Mod\.Settings\.EnableConcurrentBoarding\)\s*\r?\n\s*return;' -or
    $boardingSystems -notmatch 'm_Enabled = Mod\.Settings == null \|\| Mod\.Settings\.EnableConcurrentBoarding' -or
    $boardingSystems -notmatch 'if \(!m_Enabled\)\s*\r?\n\s*\{\s*\r?\n\s*BoardingHelpers\.ForceReleaseConcurrentBoarding\([^;]*;\s*\r?\n\s*GiveBackHeldTime\(bus\);') {
    throw 'Concurrent boarding must have a runtime kill switch that also releases active sessions.'
}
if ($boardingSystems -notmatch 'BoardingPolicy\.ShouldEngageConcurrentBoarding\(contenders\)' -or
    $boardingSystems -notmatch 'if \(!engage \|\|') {
    throw 'A single bus at a stop must be left entirely to native AI; the mod only resolves contention.'
}
if ($boardingSystems -notmatch 'BoardingPolicy\.ShouldCloseDoors\(' -or
    $boardingSystems -notmatch 'internal byte DoorsClosing;' -or
    $boardingSystems -notmatch 'transport\.m_MaxBoardingDistance = 0f;') {
    throw 'A boarding session must stop admitting new passengers before it can require them all to be ready.'
}
if ($boardingSystems -notmatch 'Contains\(buses, slot\.m_Vehicle\)' -or
    $boardingSystems -notmatch '!BoardingHelpers\.ArePassengersReady\(ref m_Lookups, slot\.m_Vehicle\)') {
    throw 'Stop-slot rotation must not strand a cim that is still climbing aboard the current bus.'
}
# Zone geometry walks route segment and path-element buffers and allocates, so it must be resolved
# once per candidate stop, never once per bus, and never for a stop the mod will not manage.
if ($boardingSystems -notmatch 'buses\.Length <= 1 && !hasSession' -or
    $boardingSystems -notmatch 'ObserveZone\(ref m_Lookups, stop, bus, ref hasZone, ref zone\)') {
    throw 'Boarding-zone geometry must be resolved per contended stop, after the single-bus gate.'
}
# The grouping runs over every bus several times a second, so it must not allocate managed memory.
if ($boardingSystems -notmatch 'new StopGroups\(Allocator\.Temp\)' -or
    $boardingSystems -match 'new Dictionary<Entity, List<Entity>>') {
    throw 'Per-update stop grouping must use temporary native collections, not managed allocations.'
}
# The simulation systems must never touch EntityManager: every call there is a sync point that makes
# the main thread wait for the simulation's jobs, once per simulation frame. That wait was ~16 ms of
# frame time and double the worst stutters. The logic runs in jobs scheduled on Dependency instead.
$simulationSystems = [regex]::Match($boardingSystems,
    'public partial class ConcurrentBoardingSystem[\s\S]*?internal static class BoardingHelpers').Value
if ($simulationSystems.Length -eq 0 -or
    $simulationSystems -match 'EntityManager' -or
    $simulationSystems -match 'ToEntityArray\(' -or
    $simulationSystems -notmatch 'private struct AdmissionJob : IJob' -or
    $simulationSystems -notmatch 'private struct DistributionJob : IJob' -or
    $simulationSystems -notmatch 'private struct HandoffJob : IJob' -or
    $simulationSystems -notmatch 'private struct HoldJob : IJob') {
    throw 'Simulation systems must run their per-bus logic in jobs and never call EntityManager.'
}
# Starting or ending a session must not be a structural change: from the main thread it syncs the
# whole simulation, and through a command buffer it lands several simulation frames late.
if ($boardingSystems -notmatch 'struct ConcurrentBoardingActive : IComponentData, IEnableableComponent' -or
    $boardingSystems -notmatch 'struct ConcurrentRouteHandoff : IComponentData, IEnableableComponent' -or
    $boardingSystems -notmatch 'm_Active\.SetComponentEnabled\(bus, true\)' -or
    $boardingSystems -notmatch 'sessions\.SetComponentEnabled\(bus, false\)' -or
    $boardingSystems -match 'RemoveComponent<ConcurrentBoardingActive>' -or
    $mod -notmatch 'UpdateAt<BoardingStateProvisionSystem>\(SystemUpdatePhase\.Modification1\)' -or
    $boardingSystems -notmatch 'Absent = new\[\] \{ ComponentType\.ReadOnly<ConcurrentBoardingActive>\(\) \}') {
    throw 'Sessions must be enabled and disabled, with the components provisioned in Modification1.'
}
# Structural changes inside GameSimulation break the game's own command-buffer acquisition.
if ($mod -match 'UpdateAt<BoardingRepairSystem>\(SystemUpdatePhase\.GameSimulation\)' -or
    $mod -match 'UpdateAt<LineDiagnosticsSystem>\(SystemUpdatePhase\.GameSimulation\)') {
    throw 'Systems making structural changes must not run in the GameSimulation phase.'
}
if ($mod -notmatch 'UpdateAt<BoardingRepairSystem>' -or
    $repair -notmatch 'OnGameLoadingComplete' -or
    $repair -notmatch 'RequestRepair' -or
    $settings -notmatch 'RepairBoardingState') {
    throw 'Residue left in a saved city must be repaired on load and on demand.'
}
# A bus that is not boarding has a zero boarding distance and a stale departure frame by design.
# Repairing those would rewrite every healthy vehicle in the city instead of the stuck ones.
if ($repair -notmatch 'if \(boarding\)') {
    throw 'Vehicle repair must only touch buses that are actually stuck in Boarding.'
}
# One orphaned stop slot blocks that stop permanently, so it cannot wait for the next city load.
if ($repair -notmatch 'SweepIntervalFrames') {
    throw 'Orphaned stop slots must be swept continuously, not only when a city loads.'
}
# The sweep must never touch another transport mode's stop, and must never act on a single
# observation, which races the game's own asynchronous EndBoarding and steals live boardings.
if ($repair -notmatch 'IsPassengerBusStop\(EntityManager, stop\)' -or
    $repair -notmatch '!immediate && !m_StaleLastSweep\.Contains\(stop\)') {
    throw 'The sweep must cover bus stops only and require two consecutive stale observations.'
}
# An explicit repair must free every blocked stop at once, not wait for a second observation.
if ($repair -notmatch 'ClearStaleStopSlots\(true\)' -or
    $repair -notmatch 'ClearStaleStopSlots\(false\)') {
    throw 'An explicit repair must act immediately; only the routine sweep may defer.'
}
# Measurement disproved the reachability premise: concurrent buses board and unload normally at
# zone distances, so admission must not reject a contained bus on distance alone.
if ($boardingSystems -match 'IsWithinPassengerReach') {
    throw 'Admission must not reject a contained bus on distance; measurement disproved that premise.'
}
# Spreading waiting cims along the zone was implemented and removed. Both fields that could position
# a cim were measured: Creature.m_QueueArea persists but is ignored (it only bounds where queuing is
# allowed), and HumanNavigation.m_TargetPosition is recomputed by HumanNavigationSystem if written
# before it, while after it the queue link is already gone. Do not reintroduce this as a new formula.
if (Test-Path "$root\ConcurrentBusBoarding\PassengerWaitingSpreadSystem.cs") {
    throw 'PassengerWaitingSpreadSystem was removed: no managed system can position a waiting cim. See .agent/ridership-decay-analysis.md.'
}
if ($settings -match 'SpreadWaitingPassengers') {
    throw 'The passenger spread setting was removed along with the system that implemented it.'
}
if ($boardingSystems -match 'BoardingZoneApproachSystem' -or
    $boardingSystems -match 'struct BoardingZoneApproach' -or
    $boardingSystems -match 'struct BoardingZoneFallback') {
    throw 'The approach system and its markers were removed; do not reintroduce them unregistered.'
}
if ($project -notmatch 'CbbObserverOnly' -or
    $project -notmatch 'CBB_OBSERVER_ONLY' -or
    $mod -notmatch '#if CBB_OBSERVER_ONLY') {
    throw 'The observer-only A/B package must stay an opt-in build flag.'
}
if ($env:CbbObserverOnly -eq 'true') {
    throw 'Refusing to validate an observer-only build as a release package.'
}
if ($boardingSystems -match 'BoardingData|ScheduleBoarding|EndBoarding') {
    throw 'Synthetic follower sessions must not invoke an unmatched native boarding job.'
}
if ($boardingSystems -notmatch 'internal Entity Route;' -or
    $boardingSystems -notmatch 'EnsureRouteAssociation\(bus, active\)' -or
    $boardingSystems -notmatch 'm_CommandBuffer\.AddComponent\(bus, new CurrentRoute\(active\.Route\)\)' -or
    $boardingSystems -notmatch 'BeginRouteHandoff\(bus, active\.Route\)' -or
    $boardingSystems -notmatch 'class RouteHandoffSystem' -or
    $boardingSystems -notmatch 'm_CommandBuffer\.AddComponent\(bus, new CurrentRoute\(handoff\.Route\)\)' -or
    $boardingSystems -notmatch 'm_EndFrameBarrier\.AddJobHandleForProducer\(handle\)') {
    throw 'Managed boarding must preserve the bus line association across native stop completion.'
}
if ($boardingSystems -notmatch 'ComponentType\.ReadOnly<CurrentRoute>\(\),') {
    throw 'Concurrent admission must reject buses without a native line association.'
}
if (($boardingSystems | Select-String -Pattern 'm_Buses = GetEntityQuery' -AllMatches).Matches.Count -ne 4 -or
    ($boardingSystems | Select-String -Pattern 'ComponentType\.Exclude<Deleted>\(\)' -AllMatches).Matches.Count -lt 5 -or
    ($boardingSystems | Select-String -Pattern 'ComponentType\.Exclude<Game\.Tools\.Temp>\(\)' -AllMatches).Matches.Count -lt 5) {
    throw 'Simulation queries must exclude deleted and temporary buses and stops.'
}
if ($boardingSystems -notmatch 'ComponentType\.ReadOnly<Owner>\(\)' -or
    $boardingSystems -notmatch 'ComponentType\.ReadOnly<PathOwner>\(\)' -or
    $boardingSystems -notmatch 'ComponentType\.ReadOnly<CarCurrentLane>\(\)' -or
    $boardingSystems -notmatch 'ComponentType\.Exclude<TripSource>\(\)' -or
    $boardingSystems -notmatch 'ComponentType\.Exclude<OutOfControl>\(\)' -or
    $boardingSystems -notmatch 'm_PrefabData\.TryGetComponent\(prefab, out PrefabData prefabData\) &&\s*\r?\n\s*prefabData\.m_Index >= 0') {
    throw 'Admission candidates must match native transport-car safety requirements and have a loaded car prefab.'
}
# Installed IL: UnityLogger reopens the log file for every message (keepStreamOpen is false) and its
# Open() swallows the failure, leaving m_StreamWriter null for Internal_WriteStream to dereference. A
# log call therefore throws NullReferenceException at its caller whenever anything else holds the file,
# and these callers are game systems. Observed twice in one session while the log was being read.
if ($mod -notmatch 'internal static void LogInfo\(string message\)[\s\S]{0,400}?try[\s\S]{0,80}?Log\.Info\(message\);[\s\S]{0,200}?catch' -or
    $mod -notmatch 'internal static void LogWarn\(string message\)') {
    throw 'Mod.LogInfo and Mod.LogWarn must wrap the logger so a failed log line cannot throw at a system.'
}
foreach ($systemSource in @($boardingSystems, $repair, $diagnostics, $zoneEditor, $transitAttractiveness)) {
    if ($systemSource -match 'Mod\.Log\.') {
        throw 'Systems must log through Mod.LogInfo/Mod.LogWarn, never Mod.Log directly.'
    }
}
if ($project -notmatch 'CbbDiagnostics' -or
    $project -notmatch 'CBB_DIAGNOSTICS' -or
    $breadcrumbs -notmatch '\[Conditional\("CBB_DIAGNOSTICS"\)\][\s\S]*?void Start\(' -or
    $breadcrumbs -notmatch '\[Conditional\("CBB_DIAGNOSTICS"\)\][\s\S]*?void Write\(' -or
    $breadcrumbs -notmatch '\[Conditional\("CBB_DIAGNOSTICS"\)\][\s\S]*?void Stop\(') {
    throw 'Crash breadcrumbs must remain opt-in for local diagnostic builds only.'
}
if ($settings -notmatch '\[SettingsUIButton\][\s\S]*?\[SettingsUIConfirmation' -or
    $settings -notmatch 'public bool ResetAllZones' -or
    $settings -notmatch 'RequestResetAllZones\(\)' -or
    $zoneEditor -notmatch 'ComponentType\.ReadOnly<BoardingZoneOverride>\(\)' -or
    $zoneEditor -notmatch 'RemoveComponent<BoardingZoneOverride>\(m_ZoneOverrides\)') {
    throw 'The confirmed global reset must remove every live per-stop zone override through the UI system.'
}
if ($settings -match 'UnityColor GlobalOverlayColor' -or
    $settings -notmatch '\[SettingsUIHidden\][\s\S]*?GlobalOverlayRed' -or
    $settings -notmatch 'SettingsUISlider\(min = 5f, max = 60f, step = 1f, unit = "%"\)' -or
    $settings -notmatch 'public int OverlayOpacity' -or
    $settings -notmatch 'SetGlobalOverlayColor\(string rgb\)' -or
    $zoneEditor -notmatch 'TriggerBinding<string>\(BindingGroup, "setGlobalOverlayColor"' -or
    $zoneEditor -notmatch 'TriggerBinding<string, bool>\(BindingGroup, "setStopOverlayColor"' -or
    $settings -notmatch 'RequestResetAllZoneColors\(\)' -or
    $zoneEditor -notmatch 'RemoveComponent<BoardingZoneColorOverride>\(m_ColorOverrides\)' -or
    $zoneEditor -notmatch 'RemoveComponent<BoardingZoneCustomColor>\(m_CustomColors\)' -or
    $colorOverride -notmatch 'struct BoardingZoneColorOverride : IComponentData, ISerializable' -or
    $customColor -notmatch 'struct BoardingZoneCustomColor : IComponentData, ISerializable' -or
    $zoneRenderer -notmatch 'HasComponent<BoardingZoneCustomColor>\(route\)' -or
    $zoneRenderer -notmatch 'else if \(TryGetCustomRouteColor\(stop, global\.a, out UnityColor routeColor\)\)' -or
    $zoneRenderer -notmatch 'if \(!TryGetFirstRoute\(stop, out Entity nativeRoute\)' -or
    $zoneRenderer -notmatch 'nativeLine\.a = global\.a') {
    throw 'Overlay colours must use primitive settings, global opacity, default native line colours, saved stop/line custom colours, and separate colour reset.'
}
if ($settings -notmatch 'SettingsUISlider\(min = 50f, max = 200f, step = 5f, unit = "%"\)' -or
    $settings -notmatch 'public int PublicTransportAttractiveness \{ get; set; \} = 100;' -or
    $transitAttractiveness -notmatch 'line\.m_PassengerTransport' -or
    $transitAttractiveness -notmatch 'line\.m_PathfindPrefab' -or
    $transitAttractiveness -notmatch 'adjusted\.m_StartingCost\.m_Value' -or
    $transitAttractiveness -notmatch 'AddComponent<PathfindUpdated>\(m_RouteElements\)' -or
    $transitAttractiveness -match 'Game\.Citizens|TripNeeded|PublicTransportFlags') {
    throw 'Public transport attractiveness must adjust only native passenger-line starting costs and refresh route edges.'
}
# A pathfind prefab shared with another passenger mode must never receive the bus multiplier.
if ($settings -notmatch 'public int BusAttractiveness \{ get; set; \} = 100;' -or
    $transitAttractiveness -notmatch 'm_BusOnlyCosts' -or
    $transitAttractiveness -notmatch 'line\.m_TransportType == TransportType\.Bus' -or
    $transitAttractiveness -notmatch 'existing && isBus') {
    throw 'The bus multiplier must apply only to pathfind costs used exclusively by bus lines.'
}
