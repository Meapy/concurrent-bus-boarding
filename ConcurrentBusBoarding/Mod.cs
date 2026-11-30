using System;
using System.Reflection;
using Colossal.IO.AssetDatabase;
using Colossal.Logging;
using Game;
using Game.Modding;
using Game.Pathfind;
using Game.SceneFlow;
using Game.Simulation;
using Game.Tools;
using Game.UI;

namespace ConcurrentBusBoarding
{
    public sealed class Mod : IMod
    {
        internal static readonly ILog Log = LogManager
            .GetLogger($"{nameof(ConcurrentBusBoarding)}.{nameof(Mod)}")
            .SetShowsErrorsInUI(true);
        internal static ConcurrentBusBoardingSettings Settings { get; private set; }
        private static FieldInfo s_AllAboardSettings;
        private static PropertyInfo s_AllAboardBusDwellMinutes;

        /// <summary>
        /// Writes a log line, and never throws at the caller.
        ///
        /// Installed IL: <c>Colossal.Logging.UnityLogger</c> reopens the log file for every single
        /// message, because <c>keepStreamOpen</c> is false, and its <c>Open()</c> catches every
        /// exception and calls <c>Close()</c> - which leaves <c>m_StreamWriter</c> null.
        /// <c>Internal_WriteStream</c> then dereferences it without a null check, so a log call
        /// throws <c>NullReferenceException</c> whenever the file cannot be opened at that instant.
        /// Anything holding the file does it: a player tailing the log, a backup, a virus scanner.
        /// The callers here are game systems, where that aborts the rest of the update and shows the
        /// player an error, so a diagnostic line is never worth propagating.
        /// </summary>
        internal static void LogInfo(string message)
        {
            try
            {
                Log.Info(message);
            }
            catch
            {
                // Nowhere left to report it: the log is the thing that failed.
            }
        }

        internal static void LogWarn(string message)
        {
            try
            {
                Log.Warn(message);
            }
            catch
            {
            }
        }

        public void OnLoad(UpdateSystem updateSystem)
        {
            CrashBreadcrumbs.Start();
            CrashBreadcrumbs.Write("mod-onload before-settings");
            LogInfo(nameof(OnLoad));
            if (GameManager.instance.modManager.TryGetExecutableAsset(this, out var asset))
                LogInfo($"Current mod asset at {asset.path}");

            Settings = new ConcurrentBusBoardingSettings(this);
            Settings.RegisterInOptionsUI();
            GameManager.instance.localizationManager.AddSource("en-US", new SettingsLocale(Settings));
            GameManager.instance.localizationManager.AddSource("zh-HANS", new SettingsLocaleZH(Settings));
            AssetDatabase.global.LoadSettings("ConcurrentBusBoarding", Settings,
                new ConcurrentBusBoardingSettings(this));
            // A settings file written before this option existed deserializes it as 0. Zero is not a
            // usable zone length, and clamping it silently would shrink every ordinary stop in the
            // city from 26 m to the 6 m minimum, so repair the stored value rather than the derived
            // one. Assigning through the property also applies it to BoardingPolicy.
            if (Settings.DefaultZoneLength < (int)BoardingPolicy.MinimumCustomZoneLength)
            {
                Settings.DefaultZoneLength = (int)BoardingPolicy.DefaultOrdinaryZoneLength;
                Settings.ApplyAndSave();
            }
            else
            {
                BoardingPolicy.SetOrdinaryZoneLength(Settings.DefaultZoneLength);
            }

            // One-time migration. 1.5.1 to 1.5.3 switched concurrent boarding off automatically,
            // because holding a bus made its own line look slower to the pathfinder. 1.6.0 repays
            // that time, so the reason is gone and those players are switched back on - they never
            // chose off, the mod chose for them. Anyone who prefers it off can turn it off again
            // and the choice sticks, because the version stamp only advances once.
            if (Settings.SettingsVersion < ConcurrentBusBoardingSettings.CurrentSettingsVersion)
            {
                bool wasDisabled = !Settings.EnableConcurrentBoarding;
                Settings.EnableConcurrentBoarding = true;
                Settings.SettingsVersion = ConcurrentBusBoardingSettings.CurrentSettingsVersion;
                Settings.ApplyAndSave();
                // A city saved by an earlier version carries inflated stop timing that keeps its
                // lines unpopular even now the cause is fixed, so clear it once on the first city
                // loaded after the upgrade. Other cities can be repaired from Options.
                BoardingRepairSystem.RequestHistoryRefresh();
                if (wasDisabled)
                {
                    LogInfo("Concurrent boarding has been switched back on: the problem that " +
                        "caused it to be disabled is fixed. Turn it off in Options if you prefer.");
                }
            }
            CrashBreadcrumbs.Write("mod-onload after-settings");
#if CBB_OBSERVER_ONLY
            LogWarn("Observer-only diagnostic build: no simulation systems are registered. " +
                "Boarding, holding, passenger distribution and transport attractiveness are all inactive.");
#else
            updateSystem.UpdateBefore<PublicTransportAttractivenessSystem, ResidentAISystem>(
                SystemUpdatePhase.GameSimulation);
            // No approach/front-position or passenger-spread system: native traffic owns movement and
            // the native queue owns where cims wait. Spreading waiting cims along the boarding zone
            // was attempted and removed; see .agent/ridership-decay-analysis.md for the measurements.
            // Both candidate fields were tested and neither can position a cim from a managed system,
            // so do not reintroduce this without a working mechanism rather than a new formula.
            BoardingSystemRegistrationSystem.Configure(updateSystem);
            updateSystem.UpdateAt<BoardingSystemRegistrationSystem>(SystemUpdatePhase.Modification1);
            updateSystem.UpdateAfter<BoardingHoldSystem, CarNavigationSystem>(SystemUpdatePhase.GameSimulation);
            // Gives buses the session components, disabled, so the simulation jobs above never make a
            // structural change. Modification1 for the same reason as the repair system below.
            updateSystem.UpdateAt<BoardingStateProvisionSystem>(SystemUpdatePhase.Modification1);
#endif
            // Modification1, not GameSimulation: both perform structural changes, and doing that
            // inside the simulation phase makes the game's own UpdateGroupSystem fail to obtain an
            // EntityCommandBuffer. Registered in observer-only builds too, because repairing residue
            // left by earlier versions is independent of whether concurrent boarding is active.
            updateSystem.UpdateAt<BoardingRepairSystem>(SystemUpdatePhase.Modification1);
            updateSystem.UpdateAt<LineDiagnosticsSystem>(SystemUpdatePhase.Modification1);
            updateSystem.UpdateAt<BoardingZoneToolSystem>(SystemUpdatePhase.ToolUpdate);
            updateSystem.UpdateAt<BoardingZoneRenderSystem>(SystemUpdatePhase.Rendering);
            updateSystem.UpdateAt<BoardingZoneEditorUISystem>(SystemUpdatePhase.UIUpdate);
            CrashBreadcrumbs.Write("mod-onload rear-zone-boarding-systems-registered");
        }

        internal static void RegisterBoardingSystems(UpdateSystem updateSystem)
        {
            Type replacement = Type.GetType(
                "AllAboard.System.Patched.PatchedTransportCarAISystem, AllAboard", false);
            if (replacement == null)
            {
                updateSystem.UpdateBefore<ConcurrentBoardingSystem, TransportCarAISystem>(
                    SystemUpdatePhase.GameSimulation);
                updateSystem.UpdateAfter<RouteHandoffSystem, TransportCarAISystem>(
                    SystemUpdatePhase.GameSimulation);
                updateSystem.UpdateAfter<PassengerDistributionSystem, TransportCarAISystem>(
                    SystemUpdatePhase.GameSimulation);
                LogInfo("Ordered boarding systems around the native car AI.");
                return;
            }

            try
            {
                MethodInfo before = FindRelativeUpdateMethod(nameof(UpdateSystem.UpdateBefore));
                MethodInfo after = FindRelativeUpdateMethod(nameof(UpdateSystem.UpdateAfter));
                object[] phase = { SystemUpdatePhase.GameSimulation };
                before.MakeGenericMethod(typeof(ConcurrentBoardingSystem), replacement)
                    .Invoke(updateSystem, phase);
                after.MakeGenericMethod(typeof(RouteHandoffSystem), replacement)
                    .Invoke(updateSystem, phase);
                after.MakeGenericMethod(typeof(PassengerDistributionSystem), replacement)
                    .Invoke(updateSystem, phase);
                Type allAboard = replacement.Assembly.GetType("AllAboard.AllAboard");
                Type settings = replacement.Assembly.GetType("AllAboard.AllAboardSettings");
                s_AllAboardSettings = allAboard?.GetField("m_AllAboardSettings",
                    BindingFlags.Public | BindingFlags.Static);
                s_AllAboardBusDwellMinutes = settings?.GetProperty("BusMaxDwellDelaySlider",
                    BindingFlags.Public | BindingFlags.Instance);
                LogInfo("Ordered boarding systems around All Aboard's replacement car AI.");
                LogInfo($"Managed follower dwell limit: {GetManagedBoardingTimeoutFrames()} frames.");
            }
            catch (Exception exception)
            {
                LogWarn($"Could not register All Aboard compatibility ordering: {exception.Message}");
                updateSystem.UpdateBefore<ConcurrentBoardingSystem, TransportCarAISystem>(
                    SystemUpdatePhase.GameSimulation);
                updateSystem.UpdateAfter<RouteHandoffSystem, TransportCarAISystem>(
                    SystemUpdatePhase.GameSimulation);
                updateSystem.UpdateAfter<PassengerDistributionSystem, TransportCarAISystem>(
                    SystemUpdatePhase.GameSimulation);
            }
        }

        internal static uint GetManagedBoardingTimeoutFrames()
        {
            try
            {
                object settings = s_AllAboardSettings?.GetValue(null);
                object minutes = settings == null ? null : s_AllAboardBusDwellMinutes?.GetValue(settings);
                return minutes is int value
                    ? BoardingPolicy.BoardingTimeoutFrames(value)
                    : BoardingPolicy.ManagedBoardingTimeoutFrames;
            }
            catch
            {
                return BoardingPolicy.ManagedBoardingTimeoutFrames;
            }
        }

        private static MethodInfo FindRelativeUpdateMethod(string name)
        {
            foreach (MethodInfo method in typeof(UpdateSystem).GetMethods(BindingFlags.Instance |
                         BindingFlags.Public))
            {
                if (method.Name == name && method.IsGenericMethodDefinition &&
                    method.GetGenericArguments().Length == 2)
                    return method;
            }
            throw new MissingMethodException(typeof(UpdateSystem).FullName, name);
        }

        public void OnDispose()
        {
            CrashBreadcrumbs.Write("mod-dispose");
            LogInfo(nameof(OnDispose));
            if (Settings != null)
            {
                Settings.UnregisterInOptionsUI();
                Settings = null;
            }
            CrashBreadcrumbs.Stop();
        }
    }

    public partial class BoardingSystemRegistrationSystem : GameSystemBase
    {
        private static UpdateSystem s_UpdateSystem;

        internal static void Configure(UpdateSystem updateSystem)
        {
            s_UpdateSystem = updateSystem;
        }

        // Deferred to the first Modification1 update so every other mod's OnLoad has completed and
        // All Aboard's replacement car AI can be detected. Shipped in 1.4.1; leave the timing alone
        // unless there is direct evidence against it.
        protected override void OnUpdate()
        {
            if (s_UpdateSystem != null)
                Mod.RegisterBoardingSystems(s_UpdateSystem);
            Enabled = false;
        }
    }
}
