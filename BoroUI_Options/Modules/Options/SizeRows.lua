local ns = BoroUI_NS

-- The rows of the section "Größe und Platz", per element of the edit mode. One list for two places:
-- the element's settings page (s.rows) and the quick settings beside the element (QuickSettings.lua).
-- A row: kind, label, get, set, apply, and min, max, step, fmt or choices. More: help, when (works
-- only while it is true) with needs (the setting it needs), only (the picked windows that have it).
local R = {}
ns.SizeRows = R
local px, pct = ns.Theme.Px, ns.Theme.Pct

local function pxOff(v) return v == 0 and ns.L("Aus") or px(v) end

-- key: a window of BoroUI's unit frames or a function giving one.
function R.Unit(key)
    local OF = ns.OwnFramesModule
    local function frame() return OF.FrameConfig(type(key) == "function" and key() or key) end
    local function row(field, label, min, max, step, fmt, help)
        return { kind = "stepper", label = label, min = min, max = max, step = step, fmt = fmt, help = help,
            get = function() return frame()[field] or field == "scale" and 1 or 0 end,
            set = function(v) frame()[field] = v end, apply = function() OF:ApplyChanged() end }
    end
    return {
        row("width", "Breite", 40, 600, 1, px),
        row("health", "Lebensbalken", 6, 120, 1, px, "Höhe des Balkens"),
        row("power", "Kraftbalken", 0, 40, 1, pxOff, "Höhe des Balkens; 0 blendet ihn aus"),
        row("scale", "Größe dieses Fensters", 0.5, 2, 0.05, pct, "Wird mit „Größe aller Fenster“ malgenommen"),
        { kind = "stepper", label = "Abstand der Bossfenster", min = 0, max = 60, step = 1, fmt = px, only = { "boss" },
            get = function() return ns.Config:Get("ownframes").groupGap end,
            set = function(v) ns.Config:Get("ownframes").groupGap = v end, apply = function() OF:ApplyChanged() end },
    }
end

function R.InfoBar()
    local function bar() return ns.Config:Get("infobar") end
    local function row(field, label, min, max)
        return { kind = "stepper", label = label, min = min, max = max, step = 1, fmt = px,
            get = function() return bar()[field] end, set = function(v) bar()[field] = v end,
            apply = function() ns.InfoBar:Apply() end, when = function() return bar().enabled end, needs = "Infoleiste zeigen" }
    end
    return {
        row("height", "Höhe der Kacheln", 16, 48),
        row("space", "Abstand der Kacheln", 0, 30),
        { kind = "choice", label = "Richtung", choices = { { false, "Nebeneinander" }, { true, "Untereinander" } },
            get = function() return bar().vertical == true end, set = function(v) bar().vertical = v end,
            apply = function() ns.InfoBar:Apply() end, when = function() return bar().enabled end, needs = "Infoleiste zeigen" },
    }
end

-- A stepper or choice over one value of a config section; what: shape, label, limits and more.
local function field(section, key, apply, what)
    what.get = what.get or function() return ns.Config:Get(section)[key] end
    what.set = what.set or function(v) ns.Config:Get(section)[key] = v end
    what.apply = apply
    what.kind = what.choices and "choice" or "stepper"
    return what
end

function R.Minimap()
    local MO = ns.MinimapOptions
    local function cfg() return ns.Config:Get("minimap") end
    local function apply()
        if ns.MinimapTakeover and ns.MinimapTakeover.Layout then ns.MinimapTakeover:Layout() end
        MO.Apply()
    end
    local function own() return cfg().takeover end
    local OWN = "Minimap in BoroUIs Rahmen"
    local function row(key, def, fmt, what)
        what.label, what.min, what.max, what.step, what.fmt = def[1], def[2], def[3], def[4], fmt
        return field("minimap", key, apply, what)
    end
    return {
        field("minimap", "shape", apply, { label = "Form", choices = MO.SHAPES,
            help = "Rund: Kopf- und Fußleiste stehen als eigene Bänder über und unter dem Kreis, Knöpfe und Marken rücken auf den Kreis." }),
        row("mapSize", MO.MAP_SIZE, px, { when = own, needs = OWN }),
        -- The round map has no height of its own.
        row("mapHeight", MO.MAP_HEIGHT, px, { get = function() return select(2, ns.MinimapTakeover.Size()) end,
            when = function() return own() and cfg().shape ~= "round" end, needs = "eine Form außer „Rund“ und „Minimap in BoroUIs Rahmen“",
            help = "Rund ist immer so hoch wie breit. Sonst ist die lange Seite höchstens 2,5-mal so lang wie die kurze; mit runden Ecken gibt es fünf feste Seitenverhältnisse." }),
        row("mapScale", MO.MAP_SCALE, pct, { when = own, needs = OWN, more = true }),
        row("iconScale", MO.ICON_SCALE, pct, { help = "Bei 100\194\160% gilt Blizzards Wert aus dem Edit Mode (Minimap, Symbolgröße); jeder andere Wert ist BoroUIs und wird nach dem Edit Mode wieder gesetzt." }),
    }
end

-- The last row (opacity) stands on the page under "Hintergrund".
function R.QuestTracker()
    local function apply() if ns.QuestTrackerModule then ns.QuestTrackerModule:Apply() end end
    local function row(key, what) return field("questtracker", key, apply, what) end
    return {
        row("width", { label = "Breite", min = 180, max = 420, step = 10, fmt = px }),
        row("maxHeight", { label = "Höchste Höhe", min = 200, max = 1000, step = 20, fmt = px,
            help = "Der Tracker wächst mit den Quests bis hierher. Eine längere Liste scrollt mit dem Mausrad." }),
        row("style", { label = "Aufbau", choices = { { "list", "Liste" }, { "thread", "Faden" } },
            get = function() return ns.QuestTrackerRows.Style(ns.Config:Get("questtracker")) end,
            help = "Liste: eine Karte, unter jeder Quest eine feine Spur für ihren ganzen Fortschritt. "
                .. "Faden: ohne Fläche, je Quest ein Ring, der sich mit dem Fortschritt füllt." }),
        row("density", { label = "Dichte", choices = { { "airy", "Luftig" }, { "compact", "Kompakt" } } }),
        row("bgAlpha", { label = "Deckkraft", min = 0.1, max = 1, step = 0.05, fmt = pct,
            when = function() return ns.Config:Get("questtracker").background ~= "none" end, needs = "Hintergrund" }),
    }
end

function R.Tooltip()
    return { field("tooltips", "scale", function() if ns.TooltipSkin then ns.TooltipSkin.Apply() end end,
        { label = "Größe der Tooltips", min = 0.6, max = 1.6, step = 0.05, fmt = pct,
            when = function() return ns.ModulesPage.FeatureOn("Tooltips") end, needs = "Tooltips mit BoroUI-Skin",
            help = "Gilt für den Tooltip, die Vergleichs-Tooltips und angeklickte Links." }) }
end

-- Blizzard's own player, target and focus frame in BoroUI's holder.
R.HOLDERS = { player = "Größe des Spielerfensters", target = "Größe des Zielfensters", focus = "Größe des Fokusfensters" }
function R.Holder(key)
    return { { kind = "stepper", label = R.HOLDERS[key], min = 0.4, max = 2.5, step = 0.05, fmt = pct,
        -- Read plainly: Holder:Config would store an entry.
        get = function() local o = ns.Config:Get("holders")[key] return o and o.scale or 1 end,
        set = function(v) ns.Holder:Config(key).scale = v end,
        apply = function() ns.Holder:Apply(key) end,
        when = function() return ns.BlizzardPage.HolderOn(key) end, needs = "BoroUI platziert das Fenster (Seite „Verschieben“)" } }
end

-- Element of the edit mode -> its rows, nil for one that has no list here yet.
local LISTS = {
    { "^Unit_(player)$", R.Unit }, { "^Unit_(target)$", R.Unit }, { "^Unit_(tot)$", R.Unit },
    { "^Unit_(focus)$", R.Unit }, { "^Unit_(pet)$", R.Unit }, { "^Unit_(boss)", R.Unit },
    { "^InfoBar$", R.InfoBar },
    { "^Minimap$", R.Minimap }, { "^QuestTracker$", R.QuestTracker }, { "^Tooltip$", R.Tooltip },
    { "^Holder_(player)$", R.Holder }, { "^Holder_(target)$", R.Holder }, { "^Holder_(focus)$", R.Holder },
}
function R.For(id)
    for _, e in ipairs(LISTS) do
        local key = id:match(e[1])
        if key then
            local out = {}
            for _, r in ipairs(e[2](key)) do
                local fits = r.only == nil
                for _, k in ipairs(r.only or {}) do fits = fits or k == key end
                if fits then out[#out + 1] = r end
            end
            return out
        end
    end
end
