local _, ns = ...

-- Blizzard's own damage meter settings (Edit Mode) for BoroUI's meter page; reading and writing go
-- through Core/EditLayout.lua.

-- Per setting: key, enum name, fallback value, page area, label; sliders with min, max, step;
-- choices in Blizzard's order; own = our label.
-- Blizzard's "Transparency" is an opacity: 100 % is solid.
local SETTINGS = {
    { key = "width", enum = "FrameWidth", id = 3, area = "window", kind = "slider", global = "FRAME_WIDTH",
        de = "Breite", min = 200, max = 600, step = 1, conv = "diff", unit = "px" },
    { key = "height", enum = "FrameHeight", id = 4, area = "window", kind = "slider", global = "FRAME_HEIGHT",
        de = "Höhe", min = 120, max = 400, step = 1, conv = "diff", unit = "px" },
    { key = "transparency", enum = "Transparency", id = 6, area = "window", kind = "slider", global = "TRANSPARENCY",
        de = "Transparenz", own = "Deckkraft", min = 50, max = 100, step = 1, conv = "scale", unit = "pct" },
    { key = "background", enum = "BackgroundTransparency", id = 12, area = "window", kind = "slider",
        global = "BACKGROUND", de = "Hintergrund", min = 0, max = 100, step = 1, conv = "scale", unit = "pct" },
    { key = "style", enum = "Style", id = 1, area = "window", kind = "choice", global = "STYLE", de = "Stil",
        options = { { 0, "STYLE_DEFAULT", "Standard" }, { 2, "STYLE_BORDERED", "Mit Rahmen" }, { 1, "STYLE_THIN", "Schmal" } } },
    { key = "visibility", enum = "Visibility", id = 0, area = "window", kind = "choice", global = "VISIBILITY",
        de = "Sichtbarkeit", options = { { 0, "VISIBILITY_ALWAYS", "Immer" }, { 1, "VISIBILITY_IN_COMBAT", "Im Kampf" },
            { 2, "VISIBILITY_HIDDEN", "Versteckt" }, { 3, "VISIBILITY_IN_GROUP", "In Gruppe" } } },
    { key = "barHeight", enum = "BarHeight", id = 10, area = "rows", kind = "slider", global = "BAR_HEIGHT",
        de = "Balkenhöhe", min = 15, max = 40, step = 1, conv = "diff", unit = "px" },
    { key = "padding", enum = "Padding", id = 5, area = "rows", kind = "slider", global = "PADDING",
        de = "Abstand", min = 2, max = 10, step = 1, conv = "scale", unit = "px" },
    { key = "textSize", enum = "TextSize", id = 11, area = "rows", kind = "slider", global = "TEXT_SIZE",
        de = "Textgröße", min = 50, max = 150, step = 10, conv = "scale", unit = "pct" },
    { key = "numbers", enum = "Numbers", id = 2, area = "rows", kind = "choice", global = "NUMBERS", de = "Zahlen",
        options = { { 0, "NUMBERS_MINIMAL", "Minimal" }, { 1, "NUMBERS_COMPACT", "Kompakt" },
            { 2, "NUMBERS_COMPLETE", "Vollständig" } } },
    { key = "specIcon", enum = "ShowSpecIcon", id = 8, area = "rows", kind = "check", global = "SHOW_SPEC_ICON",
        de = "Spec-Symbol zeigen" },
    { key = "classColor", enum = "ShowClassColor", id = 9, area = "rows", kind = "check", global = "SHOW_CLASS_COLOR",
        de = "Klassenfarbe zeigen" },
}
-- Raw preset values, used only when the preset tables cannot be read.
local PRESET_RAW = { width = 200, height = 20, transparency = 50, background = 50, style = 0, visibility = 0,
    barHeight = 1, padding = 2, textSize = 5, numbers = 1, specIcon = 1, classColor = 1 }

ns.MeterLayout = ns.EditLayout.New({
    system = { enum = "DamageMeter", id = 23 },
    settingEnum = "EditModeDamageMeterSetting",
    prefix = "HUD_EDIT_MODE_SETTING_DAMAGE_METER_",
    settings = SETTINGS, presetRaw = PRESET_RAW, title = "Meter-Layout",
    reasons = {
        off = "Gesperrt. Im Edit Mode ändern oder darüber das Ändern einschalten.",
        preset = "Vorlage von Blizzard, nicht änderbar. Lege darunter ein eigenes Layout an.",
    },
    writeOn = function() return ns.Config:Get("meter").blizzWrite end,
})
