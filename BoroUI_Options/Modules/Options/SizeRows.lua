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

-- Element of the edit mode -> its rows, nil for one that has no list here yet.
local LISTS = {
    { "^Unit_(player)$", R.Unit }, { "^Unit_(target)$", R.Unit }, { "^Unit_(tot)$", R.Unit },
    { "^Unit_(focus)$", R.Unit }, { "^Unit_(pet)$", R.Unit }, { "^Unit_(boss)", R.Unit },
    { "^InfoBar$", R.InfoBar },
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
