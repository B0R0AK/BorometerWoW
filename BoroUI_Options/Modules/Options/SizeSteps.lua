local ns = BoroUI_NS
local L = ns.L

-- Ready sizes: one row "Schlank · Standard · Groß" that sets several values at once. "Standard" is read
-- from the defaults; the other two stand in this table as { Schlank, Groß }. A field that is missing here is
-- left alone. 0 as a text or portrait size means automatic: it follows the bars.
local T = {}
ns.SizeSteps = T

local BIG = { width = { 190, 280 }, health = { 20, 30 }, power = { 5, 7 }, text = { 0, 0 }, portrait = { 0, 0 } }
local BAR = { size = { 32, 44 }, spacing = { 3, 5 } }
local SMALL_BAR = { size = { 26, 36 }, spacing = { 3, 5 } }
local CAST = { width = { 190, 280 }, height = { 12, 17 } }
T.VALUES = {
    unit = {
        player = BIG, target = BIG, focus = BIG,
        tot = { width = { 140, 210 }, health = { 15, 22 }, text = { 0, 0 }, portrait = { 0, 0 } },
        pet = { width = { 140, 210 }, health = { 15, 22 }, power = { 3, 5 }, text = { 0, 0 }, portrait = { 0, 0 } },
        boss = { width = { 150, 220 }, health = { 18, 27 }, power = { 4, 6 }, gap = { 6, 10 }, text = { 0, 0 }, portrait = { 0, 0 } },
        party = { width = { 150, 220 }, health = { 18, 27 }, power = { 4, 6 }, gap = { 6, 10 }, text = { 0, 0 } },
    },
    -- Tiers the player made take the values of the first one, like their defaults.
    raid = {
        raid20 = { width = { 76, 110 }, health = { 36, 54 }, power = { 3, 5 }, gap = { 2, 4 }, groupGap = { 6, 10 } },
        raid30 = { width = { 66, 96 }, health = { 32, 46 }, power = { 3, 5 }, gap = { 2, 4 }, groupGap = { 6, 10 } },
        raid40 = { width = { 60, 88 }, health = { 27, 39 }, power = { 3, 5 }, gap = { 2, 4 }, groupGap = { 6, 10 } },
    },
    cast = { player = CAST, target = CAST, focus = CAST,
        pet = { width = { 110, 160 }, height = { 12, 17 } }, boss = { width = { 150, 220 }, height = { 12, 17 } } },
    -- The bars' default places are 44 px apart: larger buttons would overlap.
    bars = { BAR, BAR, BAR, BAR, BAR, BAR, BAR, BAR, SMALL_BAR, SMALL_BAR },
    auras = {
        buffs = { size = { 26, 38 }, spacing = { 3, 5 }, timer = { 10, 12 } },
        debuffs = { size = { 34, 48 }, spacing = { 4, 6 }, timer = { 11, 13 } },
        highlight = { size = { 38, 56 }, spacing = { 5, 7 }, timer = { 13, 15 } },
    },
    minimap = { width = { 180, 270 }, height = { 180, 270 }, icons = { 0.85, 1.2 } },
    questtracker = { width = { 230, 320 }, density = { "compact", "airy" }, head = { 14, 16 }, title = { 12, 14 }, line = { 11, 13 } },
    infobar = { height = { 20, 29 }, space = { 5, 8 }, size = { 12, 16 }, labelSize = { 10, 12 } },
    xpbar = { width = { 440, 640 }, height = { 14, 20 } },
    tooltip = { scale = { 0.9, 1.1 }, size = { 10, 12 }, lineGap = { 2, 3 } },
    meter = { lines = { 12, 15 }, title = { 12, 15 } },
}
T.STEPS = { { "slim", "Schlank" }, { "standard", "Standard" }, { "large", "Groß" } }

-- o.values(): the entry of the table above for the picked element; o.parts: { field, row } in the order of the
-- tooltip, a row as in SizeRows.lua (label, get, set, fmt or choices, when); o.apply, o.when, o.needs.
function T.Of(o)
    -- Calls fn(row, value) for all a step sets. A row that has no effect right now (when) is left out.
    local function each(step, fn)
        local values = o.values()
        for _, p in ipairs(o.parts) do
            local pair, r = values[p[1]], p[2]
            if pair and (not r.when or r.when()) then
                if step == "standard" then
                    local ok, v = ns.FlatRow.Default(r.get)
                    if ok then fn(r, v) end
                else
                    fn(r, pair[step == "slim" and 1 or 2])
                end
            end
        end
    end
    o.label, o.Each = "Fertige Größe", each
    -- The step whose values all stand right now, or nil.
    function o.get()
        for _, s in ipairs(T.STEPS) do
            local n, fits = 0, true
            each(s[1], function(r, v) n, fits = n + 1, fits and ns.FlatRow.Same(r.get(), v) end)
            if n > 0 and fits then return s[1] end
        end
        return nil
    end
    function o.set(step)
        each(step, function(r, v) if not ns.FlatRow.Same(r.get(), v) then r.set(v) end end)
    end
    return o
end

local function valueText(r, v)
    if r.fmt then return r.fmt(v) end
    for _, c in ipairs(r.choices) do if c[1] == v then return L(c[2]) end end
end

-- The three fields. bare: without the words "Eigene Werte" beside them (quick settings).
function T.Control(parent, o, apply, bare)
    local box = CreateFrame("Frame", nil, parent)
    box.isChoice, box.choices, box.get, box.set, box.onChange = true, T.STEPS, o.get, o.set, apply  -- search, ApplyAll.lua
    local pick = ns.UI.Choice(box, T.STEPS, o.get, o.set, function()
        apply()
        if box.changed then box.changed() end
    end)
    pick:SetPoint("LEFT")
    box.items, box.steps = pick.items, o  -- tests
    box:SetSize(pick.natural + (bare and 0 or 92), pick:GetHeight())
    local own = ns.Theme:Text(box, nil, ns.Theme.color.dim, "hint")
    own:SetPoint("LEFT", pick, "RIGHT", 10, 0)
    own:SetText(L("Eigene Werte"))
    box.own = own
    local function note()
        local any = bare or box.disabled
        for _, b in ipairs(pick.items) do any = any or b.active end
        own:SetShown(not any)
    end
    for _, b in ipairs(pick.items) do
        b:HookScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:SetText(b.searchText)
            o.Each(b.value, function(r, v) ns.Theme:TipLine(GameTooltip, L(r.label) .. ": " .. valueText(r, v)) end)
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    function box:Refresh()
        pick:Refresh()
        note()
    end
    function box:SetEnabled(on)
        self.disabled = on == false
        pick:SetEnabled(on)
        note()
    end
    return box
end
