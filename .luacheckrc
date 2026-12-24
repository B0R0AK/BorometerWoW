std = "lua51"
max_line_length = 140
exclude_files = {}
ignore = { "212/self", "212/_.*", "611" }
globals = { "BorometerDB", "SlashCmdList", "SLASH_BOROMETER1", "SLASH_BOROMETER2", "GetMinimapShape",
    "Borometer_OnAddonCompartmentClick", "BoroUI_NS" }
read_globals = {
    "CreateFrame", "UIParent", "C_Timer", "C_AddOns", "InCombatLockdown", "Mixin", "wipe", "strtrim", "strsplit",
    "BackdropTemplateMixin", "STANDARD_TEXT_FONT", "GetRealmName", "UnitName", "ReloadUI", "debugprofilestop",
    "issecretvalue", "RegisterUnitWatch", "UnitHealth", "UnitHealthMax", "UnitHealthPercent", "UnitPower",
    "UnitPowerMax", "UnitPowerType", "UnitGetTotalAbsorbs", "UnitIsPlayer", "UnitClass", "UnitReaction",
    "AbbreviateNumbers", "Enum", "C_StringUtil", "CurveConstants", "RAID_CLASS_COLORS", "FACTION_BAR_COLORS", "PowerBarColor",
    "PlayerFrame", "TargetFrame", "FocusFrame", "BossTargetFrameContainer",
    "GetCVar", "SetCVar", "GetPhysicalScreenSize", "UpdateUIPanelPositions",
    "IsShiftKeyDown", "IsControlKeyDown", "IsAltKeyDown", "UnitXP", "UnitXPMax", "GetXPExhaustion",
    "UnitLevel", "IsXPUserDisabled", "GameRulesUtil", "BreakUpLargeNumbers", "ScrollUtil",
    "Minimap", "MinimapCluster", "MinimapCompassTexture", "MinimapCompassTextureUnderlay", "MinimapZoneText",
    "TimeManagerClockButton", "TimeManagerClockTicker", "CharacterFrame", "PaperDollFrame", "CharacterStatsPane",
    "CharacterStatsPaneScrollBox", "CharacterStatsPanePetScrollBox", "CharacterModelScene", "CharacterLevelText",
    "PlayerSpellsFrame", "PanelTemplates_SelectTab", "PanelTemplates_DeselectTab", "SharedTooltip_SetBackdropStyle",
    "GameTooltipStatusBar", "NUM_CONTAINER_FRAMES", "ContainerFrameCombinedBags", "WorldMapFrame", "Baganator", "EventRegistry", "CreateFont", "PlayerName", "PlayerLevelText", "MainActionBar", "MicroMenu", "LibStub", "UISpecialFrames",
    "StatusTrackingBarManager", "QuestMapFrame", "NavBar_AddButton", "ObjectiveTrackerFrame", "ObjectiveTrackerManager",
    "ObjectiveTrackerLineFont", "ObjectiveTrackerHeaderFont", "GameTimeFrame", "AddonCompartmentFrame", "ReloadUI", "CreateColor", "GetTime", "AbbreviateNumbers", "LOCALIZED_CLASS_NAMES_MALE",
}
