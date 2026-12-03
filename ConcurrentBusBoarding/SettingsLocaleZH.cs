using System.Collections.Generic;
using System.Globalization;
using Colossal;
using Colossal.IO.AssetDatabase;
using Game.Modding;
using Game.Settings;
using Unity.Mathematics;
using UnityColor = UnityEngine.Color;

namespace ConcurrentBusBoarding
{
    // Simplified Chinese (zh-HANS) strings, translated from the en-US source.
    internal sealed class SettingsLocaleZH : IDictionarySource
    {
        private readonly ConcurrentBusBoardingSettings m_Settings;

        internal SettingsLocaleZH(ConcurrentBusBoardingSettings settings)
        {
            m_Settings = settings;
        }

        public IEnumerable<KeyValuePair<string, string>> ReadEntries(IList<IDictionaryEntryError> errors,
            Dictionary<string, int> indexCounts)
        {
            return new Dictionary<string, string>
            {
                { m_Settings.GetSettingsLocaleID(), "公交同时上客" },
                { m_Settings.GetOptionTabLocaleID(ConcurrentBusBoardingSettings.MainSection), "主要" },
                { m_Settings.GetOptionGroupLocaleID(ConcurrentBusBoardingSettings.TransportGroup), "公共交通" },
                { m_Settings.GetOptionGroupLocaleID(ConcurrentBusBoardingSettings.DisplayGroup), "上客区" },
                { m_Settings.GetOptionLabelLocaleID(
                        nameof(ConcurrentBusBoardingSettings.PublicTransportAttractiveness)), "公共交通吸引力" },
                { m_Settings.GetOptionDescLocaleID(
                        nameof(ConcurrentBusBoardingSettings.PublicTransportAttractiveness)), "调整居民规划路线时对客运公共交通的偏好程度。100% 为原版成本，数值越高公共交通越有吸引力。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.EnableConcurrentBoarding)), "启用同时上客" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.EnableConcurrentBoarding)), "两辆公交车停在同一站点时，让第二辆与第一辆同时上客。关闭后公交车完全交由游戏处理，但仍保留叠加层、上客区编辑器和卡站修复。立即生效，方便对比开关前后的效果。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.BusAttractiveness)), "公交额外吸引力" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.BusAttractiveness)), "在上方公共交通设置的基础上，让居民更偏好公交车。仅作用于公交线路专用的路线成本，不影响其他交通方式。100% 为原版公交成本。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.ReportBusLines)), "将公交线路报告写入日志" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.ReportBusLines)), "向 mod 日志写入诊断信息：多少站点有市民等候、多少站点卡住无人上车，以及每个卡住站点的上客位状态和所有驶向该站的公交车状态。也会自动定期写入，便于观察变化。不会改动城市。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.RepairBoardingState)), "修复卡住的公交站" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.RepairBoardingState)), "立即释放仍被已离开车辆占用的公交站，重置无法再载客或发车的公交车，并清除各站点的服务历史，使线路按新建线路重新计算成本。某条线路不再载客时使用，居民会重新选择它。每次载入城市时也会自动执行。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.OnlyShowSelectedStop)), "仅显示选中的站点" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.OnlyShowSelectedStop)), "未选中公交站时隐藏上客区叠加层。在地图上编辑时上客区保持可见。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.ChooseGlobalOverlayColor)), "全局叠加层颜色" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.ChooseGlobalOverlayColor)), "为指定使用全局颜色或没有有效线路的站点选择备用颜色。所有颜色都使用全局不透明度。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.OverlayOpacity)), "叠加层不透明度" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.OverlayOpacity)), "设置上客区的不透明度。百分比越低叠加层越透明。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.DefaultZoneLength)), "默认上客区长度" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.DefaultZoneLength)), "未单独设置长度的公交站，其上客区沿道路向后延伸的距离。所有站点立即生效，且不写入存档，滑块拉回即可完全还原。上客区越长，第二辆车停得越靠后也能上客，因此会影响上客而不只是叠加层显示。港湾式站台保持其实际长度。手动编辑过的站点保留各自长度，直到使用下方操作。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.ResetAllZones)), "所有站点使用默认值" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.ResetAllZones)), "清除当前城市所有手动设置的站点长度，使所有站点使用上方的默认长度。单独设置的长度将被丢弃且无法恢复。" },
                { m_Settings.GetOptionLabelLocaleID(nameof(ConcurrentBusBoardingSettings.ResetAllZoneColors)), "重置所有站点叠加层颜色" },
                { m_Settings.GetOptionDescLocaleID(nameof(ConcurrentBusBoardingSettings.ResetAllZoneColors)), "将当前城市所有公交站恢复为线路颜色，不改变自定义的上客区长度。" }
            };
        }

        public void Unload()
        {
        }
    }
}
