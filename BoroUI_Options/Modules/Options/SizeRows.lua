local ns = BoroUI_NS

-- The rows of the section "Größe und Platz", per element of the edit mode. One list for two places:
-- the element's settings page (s.rows) and the quick settings beside the element (QuickSettings.lua).
-- A row: kind, label, get, set, apply, and min, max, step, fmt or choices. More: help, when (works
-- only while it is true) with needs (the setting it needs), only (the picked windows that have it).
local R = {}
ns.SizeRows = R
local px, pct = ns.Theme.Px, ns.Theme.Pct

local function pxOff(v) return v == 0 and ns.L("Aus") or px(v) end

-- One row over a field of a window's sizes. frame(): the window's settings. more: extra fields of the row.
local function frameRow(frame, field, label, min, max, step, fmt, more)
    local r = { kind = "stepper", label = label, min = min, max = max, step = step, fmt = fmt,
        get = function() return frame()[field] or field == "scale" and 1 or 0 end,
        set = function(v) frame()[field] = v end, apply = function() ns.OwnFramesModule:ApplyChanged() end }
    for k, v in pairs(more or {}) do r[k] = v end
    return r
end
local BAR = "Höhe des Balkens"

-- key: a window of BoroUI's unit frames or a function giving one.
function R.Unit(key)
    local OF = ns.OwnFramesModule
    local function frame() return OF.FrameConfig(type(key) == "function" and key() or key) end
    return {
        frameRow(frame, "width", "Breite", 40, 600, 1, px),
        frameRow(frame, "health", "Lebensbalken", 6, 120, 1, px, { help = BAR }),
        frameRow(frame, "power", "Kraftbalken", 0, 40, 1, pxOff, { help = BAR .. "; 0 blendet ihn aus" }),
        frameRow(frame, "scale", "Größe dieses Fensters", 0.5, 2, 0.05, pct, { help = "Wird mit „Größe aller Fenster“ malgenommen" }),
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

-- The party: the sizes of its four windows and their gap.
function R.Party()
    local rows = R.Unit("party")
    local function o() return ns.Config:Get("ownframes") end
    rows[4].more = true
    rows[5] = { kind = "stepper", label = "Abstand der Fenster", min = 0, max = 60, step = 1, fmt = px,
        get = function() return o().partyGap or 8 end, set = function(v) o().partyGap = v end, apply = rows[1].apply }
    for _, r in ipairs(rows) do r.when, r.needs = function() return o().party end, "Gruppenfenster zeigen" end
    return rows
end

-- The blocks of a raid tier. tier: its id or a function giving it.
function R.Raid(tier)
    local OF = ns.OwnFramesModule
    local function frame() return OF.FrameConfig(type(tier) == "function" and tier() or tier) end
    local rows = {
        frameRow(frame, "width", "Kachelbreite", 30, 300, 1, px),
        frameRow(frame, "health", "Kachelhöhe", 12, 120, 1, px),
        { kind = "choice", label = "Raidgruppen", choices = { { "columns", "Nebeneinander" }, { "rows", "Untereinander" } },
            get = function() return frame().orient end, set = function(v) frame().orient = v end,
            apply = function() OF:ApplyChanged() end },
        frameRow(frame, "perLine", "Gruppen je Reihe", 1, OF.Raid.GROUPS, 1, tostring, { more = true }),
        frameRow(frame, "gap", "Abstand der Kacheln", 0, 30, 1, px),
        frameRow(frame, "groupGap", "Gruppenabstand", 0, 80, 1, px),
        frameRow(frame, "power", "Kraftbalken", 0, 20, 1, pxOff, { help = BAR .. "; 0 blendet ihn aus", more = true }),
        frameRow(frame, "scale", "Größe der Stufe", 0.5, 2, 0.05, pct, { help = "Wird mit „Größe aller Fenster“ malgenommen", more = true }),
    }
    for _, r in ipairs(rows) do r.when, r.needs = function() return OF.Raid.Config().enabled end, "Raidfenster zeigen" end
    return rows
end
-- In the edit mode: the tier of this place, or the tier in use.
local function raidBlock(key)
    local Raid = ns.OwnFramesModule.Raid
    return Raid.IsActive() and R.Raid(Raid.IsTier(key) and key or Raid.Active()) or {}
end

-- key: a cast bar or a function giving one. The width counts for a bar of its own only.
function R.CastBar(key)
    local CL = ns.CastLayout
    local function k() return type(key) == "function" and key() or key end
    local function on() return CL.Config()[k()] and true or false end
    local function apply() if ns.CastBarModule then ns.CastBarModule:Apply() end end
    return {
        { kind = "choice", label = "Platz", choices = CL.PLACE_CHOICES, help = CL.PLACE_HELP, when = on, needs = "Zauberleiste zeigen",
            get = function() return CL.PlaceChoice(k()) end, set = function(v) CL.SetPlaceChoice(k(), v) end, apply = apply },
        { kind = "stepper", label = "Breite", min = 40, max = 800, step = 1, fmt = px, needs = "Platz: Eigenständig",
            when = function() return on() and CL.PlaceChoice(k()) == "free" end,
            get = function() return CL.Place(k()).width end, set = function(v) CL.Place(k()).width = v end, apply = apply },
        { kind = "stepper", label = "Höhe", min = 4, max = 60, step = 1, fmt = px, when = on, needs = "Zauberleiste zeigen",
            help = "Gilt für alle Zauberleisten, solange sie aussehen wie die des Spielers",
            get = function() return CL.Layout(k()).height end, set = function(v) CL.Layout(k()).height = v end, apply = apply },
    }
end

-- kind: a buff window or a function giving one. "max" is the number of icons: per row times rows.
function R.PlayerAuras(kind)
    local PA = ns.PlayerAurasModule
    local function k() return type(kind) == "function" and kind() or kind end
    local function o() return PA.KindConfig(k()) end
    local function rows() return math.max(1, math.ceil((o().max or 1) / math.max(1, o().perRow or 1))) end
    local function row(label, min, max, fmt, get, set)
        return { kind = "stepper", label = label, min = min, max = max, step = 1, fmt = fmt, get = get, set = set,
            apply = function() PA:Apply() end, needs = "Eigene Buff- und Debuff-Fenster", when = function()
                return ns.ModulesPage.FeatureOn("PlayerAuras") and (k() ~= "highlight" or ns.Config:Get("playerauras").highlightOn) and true or false
            end }
    end
    return {
        row("Symbolgröße", 16, 64, px, function() return o().size end, function(v) o().size = v end),
        row("Je Reihe", 1, 24, tostring, function() return o().perRow end, function(v)
            local w = o()
            w.max, w.perRow = v * rows(), v
        end),
        row("Reihen", 1, 10, tostring, rows, function(v) o().max = v * o().perRow end),
        row("Abstand der Symbole", 0, 20, px, function() return o().spacing end, function(v) o().spacing = v end),
    }
end

-- key: a frame of Blizzard's that BoroUI holds (Core/Holder.lua); some have no scale.
function R.Holder(key)
    local H = ns.Holder
    if not H:Scales(key) then return {} end
    return { { kind = "stepper", label = "Größe", min = 0.4, max = 2.5, step = 0.05, fmt = pct,
        get = function() return H:Config(key).scale or 1 end, set = function(v) H:Config(key).scale = v end,
        apply = function() H:Apply(key) end,
        needs = "Von BoroUI platziert", when = function() return ns.BlizzardPage.HolderOn(key) and true or false end } }
end

-- i: a bar's number or a function giving it. Stance and pet bar have ten buttons, the others twelve.
function R.ActionBar(i)
    local AB = ns.ActionBarsModule
    local function bar() return type(i) == "function" and i() or tonumber(i) end
    local function o() return AB.BarConfig(bar()) end
    local function on() return ns.ModulesPage.FeatureOn("ActionBars") and o().enabled and true or false end
    local function row(field, label, min, max, step, fmt, more)
        return { kind = "stepper", label = label, min = min, max = max, step = step, fmt = fmt, more = more,
            get = function() return o()[field] end, set = function(v)
                o()[field] = (field == "count" or field == "columns") and math.min(v, AB.Most(bar())) or v
            end, apply = function() AB:Layout(bar()) end, when = on, needs = "Diese Leiste anordnen" }
    end
    local most = type(i) == "function" and 12 or AB.Most(bar())
    return {
        row("count", "Knöpfe", 1, most, 1, tostring),
        row("columns", "Je Reihe", 1, most, 1, tostring),
        row("size", "Knopfgröße", 20, 64, 1, px),
        row("spacing", "Abstand der Knöpfe", 0, 16, 1, px),
        { kind = "choice", label = "Wachsen nach", choices = AB.GROWS, more = true, when = on, needs = "Diese Leiste anordnen",
            get = function() return o().grow or "right_down" end, set = function(v) o().grow = v end,
            apply = function() AB:Layout(bar()) end },
        row("alpha", "Deckkraft im Kampf", 0.1, 1, 0.05, pct),
    }
end

function R.XPBar()
    local function o() return ns.Config:Get("xpbar") end
    local function apply() if ns.XPBar then ns.XPBar:Apply() end end
    local function row(field, label, min, max, step)
        return { kind = "stepper", label = label, min = min, max = max, step = step, fmt = px, apply = apply,
            get = function() return o()[field] end, set = function(v) o()[field] = v end }
    end
    return {
        row("width", "Breite", 200, 1600, 20),
        row("height", "Höhe", 6, 30, 2),
        { kind = "choice", label = "Ausrichtung", choices = { { "horizontal", "Waagerecht" }, { "vertical", "Senkrecht" } },
            get = function() return o().orientation end, set = function(v) o().orientation = v end, apply = apply },
    }
end

-- Element of the edit mode -> its rows, nil for one that has no list here yet.
local LISTS = {
    { "^Unit_(player)$", R.Unit }, { "^Unit_(target)$", R.Unit }, { "^Unit_(tot)$", R.Unit },
    { "^Unit_(focus)$", R.Unit }, { "^Unit_(pet)$", R.Unit }, { "^Unit_(boss)", R.Unit },
    { "^InfoBar$", R.InfoBar },
    { "^Unit_(raid.*)$", raidBlock }, { "^Unit_(party)", R.Party },
    { "^CastBar_(%l+)$", R.CastBar },
    { "^PlayerAuras_(%l+)$", R.PlayerAuras },
    { "^Holder_(.+)$", R.Holder },
    { "^ActionBar(%d+)$", R.ActionBar },
    { "^XPBar$", R.XPBar },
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
