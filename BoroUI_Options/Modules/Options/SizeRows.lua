local ns = BoroUI_NS

-- The rows of the section "Größe und Platz", per element of the edit mode. One list for two places:
-- the element's settings page (s.rows) and the quick settings beside the element (QuickSettings.lua).
-- A row: kind, label, get, set, apply, and min, max, step, fmt or choices. More: help, when (works
-- only while it is true) with needs (the setting it needs), only (the picked windows that have it),
-- part (a part of the stage that has the value: the page leaves the row out).
-- list.steps: the ready sizes over these rows (SizeSteps.lua). list.switch, list.design: the element's
-- switch and its design, for the card beside the element; they write what the page's own rows write.
local R = {}
ns.SizeRows = R
local px, pct = ns.Theme.Px, ns.Theme.Pct
local Steps = ns.SizeSteps
local V = Steps.VALUES
local function pt(v) return ("%s pt"):format(v) end
local function autoPt(v) return v == 0 and ns.L("Automatisch") or pt(v) end
local function autoPx(v) return v == 0 and ns.L("Automatisch") or px(v) end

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
    local function k() return type(key) == "function" and key() or key end
    local function frame() return OF.FrameConfig(k()) end
    local rows = {
        frameRow(frame, "width", "Breite", 40, 600, 1, px),
        frameRow(frame, "health", "Lebensbalken", 6, 120, 1, px, { help = BAR }),
        frameRow(frame, "power", "Kraftbalken", 0, 40, 1, pxOff, { help = BAR .. "; 0 blendet ihn aus", part = "powerbar",
            only = { "player", "target", "focus", "pet", "boss", "party" } }),  -- the target's target has none
        frameRow(frame, "scale", "Größe dieses Fensters", 0.5, 2, 0.05, pct, { help = "Wird mit „Größe aller Fenster“ malgenommen" }),
        { kind = "stepper", label = "Abstand der Bossfenster", min = 0, max = 60, step = 1, fmt = px, only = { "boss" },
            get = function() return ns.Config:Get("ownframes").groupGap end,
            set = function(v) ns.Config:Get("ownframes").groupGap = v end, apply = function() OF:ApplyChanged() end },
    }
    rows.steps = Steps.Of({ values = function() return V.unit[k()] end, apply = rows[1].apply, parts = {
        { "width", rows[1] }, { "health", rows[2] }, { "power", rows[3] }, { "gap", rows[5] },
        { "text", frameRow(frame, "textSize", "Schriftgröße", 0, 30, 1, autoPt) },
        { "portrait", frameRow(frame, "portraitSize", "Größe des Porträts", 0, 160, 1, autoPx,
            { when = function() return OF.DesignName() == "round" end }) },
        { "number", frameRow(frame, "numberSize", "Größe der Zahl", 0, 120, 1, autoPt,
            { when = OF.IsPoster }) } } })
    rows.design = { kind = "choice", label = "Design", choices = OF.DesignChoices("player"), get = OF.DesignName, set = OF.PickDesign,
        apply = rows[1].apply }
    return rows
end

function R.InfoBar()
    local function bar() return ns.Config:Get("infobar") end
    local function row(field, label, min, max, fmt)
        return { kind = "stepper", label = label, min = min, max = max, step = 1, fmt = fmt or px,
            get = function() return bar()[field] end, set = function(v) bar()[field] = v end,
            apply = function() ns.InfoBar:Apply() end, when = function() return bar().enabled end, needs = "Infoleiste zeigen" }
    end
    local rows = {
        row("height", "Höhe der Kacheln", 16, 48),
        row("space", "Abstand der Kacheln", 0, 30),
        { kind = "choice", label = "Richtung", choices = { { false, "Nebeneinander" }, { true, "Untereinander" } },
            get = function() return bar().vertical == true end, set = function(v) bar().vertical = v end,
            apply = function() ns.InfoBar:Apply() end, when = function() return bar().enabled end, needs = "Infoleiste zeigen" },
    }
    rows.switch = { kind = "check", label = "Infoleiste zeigen", get = function() return bar().enabled end,
        set = function(v) bar().enabled = v end, apply = rows[1].apply }
    rows.steps = Steps.Of({ values = function() return V.infobar end, apply = rows[1].apply, when = rows[1].when, needs = rows[1].needs,
        parts = { { "height", rows[1] }, { "space", rows[2] }, { "size", row("size", "Größe der Zahl", 9, 24, pt) },
            { "labelSize", row("labelSize", "Größe der Bezeichnung", 8, 18, pt) } } })
    return rows
end

-- The party: the sizes of its four windows and their gap.
function R.Party()
    local rows = R.Unit("party")
    rows.design = nil  -- the party's page has no design of its own
    local function o() return ns.Config:Get("ownframes") end
    rows[4].more = true
    rows[5] = { kind = "stepper", label = "Abstand der Fenster", min = 0, max = 60, step = 1, fmt = px,
        get = function() return o().partyGap or 8 end, set = function(v) o().partyGap = v end, apply = rows[1].apply }
    for _, r in ipairs(rows) do r.when, r.needs = function() return o().party end, "Gruppenfenster zeigen" end
    -- The values are bars of a list; tiles have a shape of their own.
    local st = rows.steps
    st.parts[4][2] = rows[5]
    st.when, st.needs = function() return o().party and o().partyStyle ~= "tiles" end, "Anordnung: Liste"
    return rows
end

-- The blocks of a raid tier. tier: its id or a function giving it.
function R.Raid(tier)
    local OF = ns.OwnFramesModule
    local function id() return type(tier) == "function" and tier() or tier end
    local function frame() return OF.FrameConfig(id()) end
    local rows = {
        frameRow(frame, "width", "Kachelbreite", 30, 300, 1, px),
        frameRow(frame, "health", "Kachelhöhe", 12, 120, 1, px),
        { kind = "choice", label = "Raidgruppen", choices = { { "columns", "Nebeneinander" }, { "rows", "Untereinander" } },
            get = function() return frame().orient end, set = function(v) frame().orient = v end,
            apply = function() OF:ApplyChanged() end },
        frameRow(frame, "perLine", "Gruppen je Reihe", 1, OF.Raid.GROUPS, 1, tostring, { more = true }),
        frameRow(frame, "gap", "Abstand der Kacheln", 0, 30, 1, px),
        frameRow(frame, "groupGap", "Gruppenabstand", 0, 80, 1, px),
        frameRow(frame, "power", "Kraftbalken", 0, 20, 1, pxOff, { help = BAR .. "; 0 blendet ihn aus", more = true, part = "powerbar" }),
        frameRow(frame, "scale", "Größe der Stufe", 0.5, 2, 0.05, pct, { help = "Wird mit „Größe aller Fenster“ malgenommen", more = true }),
    }
    for _, r in ipairs(rows) do r.when, r.needs = function() return OF.Raid.Config().enabled end, "Raidfenster zeigen" end
    rows.design = { kind = "choice", label = "Design", choices = OF.TIER_DESIGNS, get = function() return OF.DesignOf(id()) end,
        set = function(v) OF.SetDesign(id(), v) end, apply = rows[1].apply, when = rows[1].when, needs = rows[1].needs }
    rows.steps = Steps.Of({ values = function() return V.raid[id()] or V.raid.raid20 end, apply = rows[1].apply,
        when = rows[1].when, needs = rows[1].needs, parts = { { "width", rows[1] }, { "health", rows[2] }, { "power", rows[7] },
            { "gap", rows[5] }, { "groupGap", rows[6] } } })
    return rows
end
-- In the edit mode: the tier of this place, or the tier in use.
local function raidBlock(key)
    local Raid = ns.OwnFramesModule.Raid
    local id = Raid.IsActive() and (Raid.IsTier(key) and key or Raid.Active())
    -- A new profile does not know a tier the player made: its first one gives the defaults, as on the page.
    return id and R.Raid(function() return Raid.IsTier(id) and id or Raid.Tiers()[1].id end) or {}
end

-- key: a cast bar or a function giving one. The width counts for a bar of its own only.
function R.CastBar(key)
    local CL = ns.CastLayout
    local function k() return type(key) == "function" and key() or key end
    local function on() return CL.Config()[k()] and true or false end
    local function apply() if ns.CastBarModule then ns.CastBarModule:Apply() end end
    local rows = {
        { kind = "choice", label = "Platz", choices = CL.PLACE_CHOICES, help = CL.PLACE_HELP, when = on, needs = "Zauberleiste zeigen",
            get = function() return CL.PlaceChoice(k()) end, set = function(v) CL.SetPlaceChoice(k(), v) end, apply = apply },
        { kind = "stepper", label = "Breite", min = 40, max = 800, step = 1, fmt = px, needs = "Platz: Eigenständig",
            when = function() return on() and CL.PlaceChoice(k()) == "free" end,
            get = function() return CL.Place(k()).width end, set = function(v) CL.Place(k()).width = v end, apply = apply },
        { kind = "stepper", label = "Höhe", part = "bar", min = 4, max = 60, step = 1, fmt = px, when = on, needs = "Zauberleiste zeigen",
            help = "Gilt für alle Zauberleisten, solange sie aussehen wie die des Spielers",
            get = function() return CL.Layout(k()).height end, set = function(v) CL.Layout(k()).height = v end, apply = apply },
    }
    rows.switch = { kind = "check", label = "Zauberleiste zeigen", get = on, set = function(v) CL.Config()[k()] = v end, apply = apply }
    rows.steps = Steps.Of({ values = function() return V.cast[k()] end, apply = apply, when = on, needs = "Zauberleiste zeigen",
        parts = { { "width", rows[2] }, { "height", rows[3] } } })
    return rows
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
    local list = {
        row("Symbolgröße", 16, 64, px, function() return o().size end, function(v) o().size = v end),
        row("Je Reihe", 1, 24, tostring, function() return o().perRow end, function(v)
            local w = o()
            w.max, w.perRow = v * rows(), v
        end),
        row("Reihen", 1, 10, tostring, rows, function(v) o().max = v * o().perRow end),
        row("Abstand der Symbole", 0, 20, px, function() return o().spacing end, function(v) o().spacing = v end),
    }
    list.steps = Steps.Of({ values = function() return V.auras[k()] end, apply = list[1].apply, when = list[1].when, needs = list[1].needs,
        parts = { { "size", list[1] }, { "spacing", list[4] }, { "timer", row("Schriftgröße der Restzeit", 8, 20, pt,
            function() return o().timerSize end, function(v) o().timerSize = v end) } } })
    return list
end

-- Blizzard's own player, target and focus frame stand on one page: their rows are named after them.
R.HOLDERS = { player = "Größe des Spielerfensters", target = "Größe des Zielfensters", focus = "Größe des Fokusfensters" }
-- key: a frame of Blizzard's that BoroUI holds (Core/Holder.lua); some have no scale.
function R.Holder(key)
    local H = ns.Holder
    if not H:Scales(key) then return {} end
    return { { kind = "stepper", label = R.HOLDERS[key] or "Größe", min = 0.4, max = 2.5, step = 0.05, fmt = pct,
        -- Read plainly: Holder:Config would store an entry.
        get = function() local o = ns.Config:Get("holders")[key] return o and o.scale or 1 end, set = function(v) H:Config(key).scale = v end,
        apply = function() H:Apply(key) end,
        needs = R.HOLDERS[key] and "BoroUI platziert das Fenster (Seite „Allgemein“)" or "Von BoroUI platziert", when = function() return ns.BlizzardPage.HolderOn(key) and true or false end } }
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
    local rows = {
        row("count", "Knöpfe", 1, most, 1, tostring),
        row("columns", "Je Reihe", 1, most, 1, tostring),
        row("size", "Knopfgröße", 20, 64, 1, px),
        row("spacing", "Abstand der Knöpfe", 0, 16, 1, px),
        { kind = "choice", label = "Wachsen nach", choices = AB.GROWS, more = true, when = on, needs = "Diese Leiste anordnen",
            get = function() return o().grow or "right_down" end, set = function(v) o().grow = v end,
            apply = function() AB:Layout(bar()) end },
        row("alpha", "Deckkraft im Kampf", 0.1, 1, 0.05, pct),
    }
    rows.steps = Steps.Of({ values = function() return V.bars[bar()] end, apply = rows[3].apply, when = on, needs = rows[3].needs,
        parts = { { "size", rows[3] }, { "spacing", rows[4] } } })
    return rows
end

function R.XPBar()
    local function o() return ns.Config:Get("xpbar") end
    local function apply() if ns.XPBar then ns.XPBar:Apply() end end
    local function row(field, label, min, max, step)
        return { kind = "stepper", label = label, min = min, max = max, step = step, fmt = px, apply = apply,
            get = function() return o()[field] end, set = function(v) o()[field] = v end }
    end
    local rows = {
        row("width", "Breite", 200, 1600, 20),
        row("height", "Höhe", 6, 30, 2),
        { kind = "choice", label = "Ausrichtung", choices = { { "horizontal", "Waagerecht" }, { "vertical", "Senkrecht" } },
            get = function() return o().orientation end, set = function(v) o().orientation = v end, apply = apply },
    }
    -- The look "Linie" has a thickness of its own on the page (XPBar/Options.lua).
    rows[2].when, rows[2].needs = function() return o().design ~= "line" end, "Design: Balken"
    rows.steps = Steps.Of({ values = function() return V.xpbar end, apply = apply, parts = { { "width", rows[1] }, { "height", rows[2] } } })
    return rows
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
    local rows = {
        field("minimap", "shape", apply, { label = "Form", choices = MO.SHAPES,
            help = "Rund: Kopf- und Fußleiste stehen als eigene Bänder über und unter dem Kreis, Knöpfe und Marken rücken auf den Kreis. "
                .. "Schräg: passend zum Design „Plakat“, ohne Kasten, Name und Uhr frei an der Karte." }),
        row("mapSize", MO.MAP_SIZE, px, { when = own, needs = OWN }),
        -- Round and slanted maps have no height of their own.
        row("mapHeight", MO.MAP_HEIGHT, px, { get = function() return select(2, ns.MinimapTakeover.Size()) end,
            when = function() return own() and cfg().shape ~= "round" and cfg().shape ~= "slant" end,
            needs = "„Eckig“ oder „Abgerundet“ und „Minimap in BoroUIs Rahmen“",
            help = "Rund und Schräg haben keine eigene Höhe. Sonst ist die lange Seite höchstens 2,5-mal so lang wie die kurze; mit runden Ecken gibt es fünf feste Seitenverhältnisse." }),
        row("mapScale", MO.MAP_SCALE, pct, { when = own, needs = OWN, more = true }),
        row("iconScale", MO.ICON_SCALE, pct, { help = "Bei 100\194\160% gilt Blizzards Wert aus dem Edit Mode (Minimap, Symbolgröße); jeder andere Wert ist BoroUIs und wird nach dem Edit Mode wieder gesetzt." }),
    }
    -- The height goes back to "as high as wide", so it follows the width again.
    local height = field("minimap", "mapHeight", apply, { label = "Höhe", fmt = px, get = rows[3].get, when = rows[3].when,
        set = function() cfg().mapHeight = nil end })
    rows.steps = Steps.Of({ values = function() return V.minimap end, apply = apply, when = own, needs = OWN,
        parts = { { "width", rows[2] }, { "height", height }, { "icons", rows[5] } } })
    return rows
end

-- The last row (opacity) stands on the page under "Hintergrund".
function R.QuestTracker()
    local function apply() if ns.QuestTrackerModule then ns.QuestTrackerModule:Apply() end end
    local function row(key, what) return field("questtracker", key, apply, what) end
    local rows = {
        row("width", { label = "Breite", min = 180, max = 420, step = 10, fmt = px }),
        row("maxHeight", { label = "Höchste Höhe", min = 200, max = 1000, step = 20, fmt = px,
            help = "Der Tracker wächst mit den Quests bis hierher. Eine längere Liste scrollt mit dem Mausrad." }),
        row("style", { label = "Aufbau", choices = { { "list", "Liste" }, { "thread", "Faden" }, { "poster", "Plakat" } },
            get = function() return ns.QuestTrackerRows.Style(ns.Config:Get("questtracker")) end,
            help = "Liste: eine Karte, unter jeder Quest eine feine Spur für ihren ganzen Fortschritt. "
                .. "Faden: ohne Fläche, je Quest ein Ring, der sich mit dem Fortschritt füllt. "
                .. "Plakat: nur Schrift, Zähler in Gold; in der rechten Hälfte des Bildschirms rechtsbündig." }),
        row("density", { label = "Dichte", choices = { { "airy", "Luftig" }, { "compact", "Kompakt" } } }),
        row("bgAlpha", { label = "Deckkraft", min = 0.1, max = 1, step = 0.05, fmt = pct,
            when = function() return ns.Config:Get("questtracker").background ~= "none" end, needs = "Hintergrund" }),
    }
    rows.steps = Steps.Of({ values = function() return V.questtracker end, apply = apply, parts = { { "width", rows[1] }, { "density", rows[4] },
        { "head", row("headSize", { label = "Überschrift", min = 11, max = 24, step = 0.5, fmt = pt }) },
        { "title", row("titleSize", { label = "Questtitel", min = 10, max = 22, step = 0.5, fmt = pt }) },
        { "line", row("lineSize", { label = "Ziele", min = 9, max = 20, step = 0.5, fmt = pt }) } } })
    return rows
end

function R.Tooltip()
    local function apply() if ns.TooltipSkin then ns.TooltipSkin.Apply() end end
    local function cfg() return ns.Config:Get("tooltips") end
    local rows = { field("tooltips", "scale", apply,
        { label = "Größe der Tooltips", min = 0.6, max = 1.6, step = 0.05, fmt = pct,
            when = function() return ns.ModulesPage.FeatureOn("Tooltips") end, needs = "Tooltips mit BoroUI-Skin",
            help = "Gilt für den Tooltip, die Vergleichs-Tooltips und angeklickte Links." }) }
    rows.steps = Steps.Of({ values = function() return V.tooltip end, apply = apply, when = rows[1].when, needs = rows[1].needs, parts = {
        { "scale", rows[1] },
        { "size", field("tooltips", "size", apply, { label = "Schriftgröße", min = 10, max = 18, step = 1, fmt = pt,
            when = function() return cfg().font end }) },
        { "lineGap", field("tooltips", "lineGap", apply, { label = "Zeilenabstand", min = 2, max = 8, step = 1, fmt = px,
            when = function() return cfg().band or cfg().design == "poster" end }) } } })
    return rows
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
    { "^Minimap$", R.Minimap }, { "^QuestTracker$", R.QuestTracker }, { "^Tooltip$", R.Tooltip },
}
function R.For(id)
    for _, e in ipairs(LISTS) do
        local key = id:match(e[1])
        if key then
            local rows = e[2](key)
            local out = { steps = rows.steps, switch = rows.switch, design = rows.design }
            for _, r in ipairs(rows) do
                local fits = r.only == nil
                for _, k in ipairs(r.only or {}) do fits = fits or k == key end
                if fits then out[#out + 1] = r end
            end
            return out
        end
    end
end
