local _, ns = ...

-- Blizzard's own settings of the three swing timer bars (the seven rows of their dialog in Edit
-- Mode: Scale, Opacity, Width, Height, Show Bar Title, Show Time, Visibility) for BoroUI's page:
-- read always, written only behind the switch swing.blizzWrite (default off). Everything else is
-- Core/EditLayout.lua, the building block the damage meter uses too.
--
-- From Blizzard's source (forever branch): the bars are ONE system (Enum.EditModeSystem.SwingTimer
-- = 29) with three indices (Enum.EditModeSwingTimerSystemIndices: MainHand 1, OffHand 2, Ranged
-- 3), see Blizzard_SwingTimer.xml (systemIndex per frame) and EditModePresetLayouts.lua. Rows and
-- conversion from EditModeSettingDisplayInfo.lua: Scale 50-200 % in steps of 10 and Opacity
-- 50-100 % (ConvertValueDefault), Width 213-852 and Height 15-60 (ConvertValueDiffFromMin; the
-- dialog hides the number, BoroUI shows it).
local SETTINGS = {
    { key = "width", enum = "Width", id = 3, area = "swing", kind = "slider", global = "WIDTH", de = "Breite",
        min = 213, max = 852, step = 10, conv = "diff", unit = "px" },
    { key = "height", enum = "Height", id = 4, area = "swing", kind = "slider", global = "HEIGHT", de = "Höhe",
        min = 15, max = 60, step = 1, conv = "diff", unit = "px" },
    { key = "scale", enum = "Scale", id = 0, area = "swing", kind = "slider", global = "SCALE", de = "Skalierung",
        min = 50, max = 200, step = 10, conv = "scale", unit = "pct" },
    { key = "opacity", enum = "Opacity", id = 1, area = "swing", kind = "slider", global = "OPACITY", de = "Deckkraft",
        min = 50, max = 100, step = 1, conv = "scale", unit = "pct" },
    { key = "showTitle", enum = "ShowBarTitle", id = 5, area = "swing", kind = "check", global = "SHOW_BAR_TITLE",
        de = "Beschriftung zeigen (Blizzard)" },
    { key = "showTime", enum = "ShowTime", id = 6, area = "swing", kind = "check", global = "SHOW_TIME",
        de = "Zeit zeigen (Blizzard)" },
    { key = "visibility", enum = "Visibility", id = 2, area = "swing", kind = "choice", global = "VISIBLE_SETTING",
        de = "Sichtbarkeit", options = { { 0, "VISIBLE_SETTING_ALWAYS", "Immer" },
            { 1, "VISIBLE_SETTING_IN_COMBAT", "Im Kampf" }, { 2, "VISIBLE_SETTING_HIDDEN", "Versteckt" } } },
}
-- Raw values of Blizzard's presets (EditModePresetLayouts.lua, the same for all three bars).
local PRESET_RAW = { scale = 5, opacity = 50, visibility = 0, width = 213, height = 15, showTitle = 1, showTime = 1 }
local REASONS = {
    off = "Gesperrt. Im Edit Mode ändern oder darüber das Ändern einschalten.",
    preset = "Vorlage von Blizzard, nicht änderbar. Lege darunter ein eigenes Layout an.",
    missing = "Dieses Layout hat keinen Eintrag für diesen Balken.",
}

local SL = { SETTINGS = SETTINGS }
ns.SwingLayout = SL
for _, b in ipairs({ { "main", "MainHand", 1 }, { "off", "OffHand", 2 }, { "ranged", "Ranged", 3 } }) do
    SL[b[1]] = ns.EditLayout.New({
        system = { enum = "SwingTimer", id = 29 },
        index = { enum = "EditModeSwingTimerSystemIndices", name = b[2], id = b[3] },
        settingEnum = "EditModeSwingTimerSetting",
        prefix = "HUD_EDIT_MODE_SETTING_SWING_TIMER_",
        settings = SETTINGS, presetRaw = PRESET_RAW, reasons = REASONS, title = "Swingtimer-Layout", lazy = true,
        writeOn = function() return ns.Config:Get("swing").blizzWrite end,
    })
end
