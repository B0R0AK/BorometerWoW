local _, ns = ...

-- More texts on the unit frames, designer step 3 (docs/vorhaben/2026-12-01-einheitenfenster-designer.md):
-- three free text slots per frame (text1..text3), each an element of the designer with a chosen
-- content. Health and power can be secret in combat: the engine hands out every number ready made
-- (UnitHealth, UnitHealthMissing, UnitHealthPercent with Blizzard's ScaleTo100 curve, UnitPower,
-- UnitPowerPercent); Borometer only formats them (AbbreviateLargeNumbers, string.format,
-- concatenation - all allowed with secrets) and never compares or computes. Updated with the
-- frame's own events (health or power), no poll.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local SLOTS = { "text1", "text2", "text3" }
OF.TEXT_SLOTS = SLOTS

OF.TEXT_CONTENTS = {
    { "hp_value", "Leben" }, { "hp_percent", "Leben %" }, { "hp_missing", "Fehlt" }, { "hp_both", "Leben · %" },
    { "power_value", "Kraft" }, { "power_percent", "Kraft %" }, { "name", "Name" }, { "name_short", "Name kurz" },
    { "class", "Klasse" }, { "level_class", "Stufe Klasse" },
}
local SAMPLES = { hp_value = "12.3K", hp_percent = "86\194\160%", hp_missing = "-1.7K", hp_both = "12.3K · 86\194\160%",
    power_value = "4.2K", power_percent = "72\194\160%", name = "Name", name_short = "Nam", class = "Priest",
    level_class = "60 Priest" }
OF.TextSample = function(content) return SAMPLES[content] or "Text" end

local KIND = { hp_value = "health", hp_percent = "health", hp_missing = "health", hp_both = "health",
    power_value = "power", power_percent = "power" }

local function abbreviate(v) return AbbreviateLargeNumbers and AbbreviateLargeNumbers(v) or v end
local function pct(v) return string.format("%.0f\194\160%%", v) end
local function scaleTo100() return CurveConstants and CurveConstants.ScaleTo100 end

local FORMAT = {
    hp_value = function(u) return abbreviate(UnitHealth(u)) end,
    hp_percent = function(u)
        local p = UnitHealthPercent and scaleTo100() and UnitHealthPercent(u, true, scaleTo100())
        return p and pct(p) or ""
    end,
    hp_missing = function(u)
        local m = UnitHealthMissing and UnitHealthMissing(u)
        return m and ("-" .. abbreviate(m)) or ""
    end,
    hp_both = function(u)
        local p = UnitHealthPercent and scaleTo100() and UnitHealthPercent(u, true, scaleTo100())
        return p and string.format("%s · %.0f\194\160%%", abbreviate(UnitHealth(u)), p) or abbreviate(UnitHealth(u))
    end,
    power_value = function(u) return abbreviate(UnitPower(u)) end,
    power_percent = function(u)
        local p = UnitPowerPercent and scaleTo100() and UnitPowerPercent(u, nil, false, scaleTo100())
        return p and pct(p) or ""
    end,
    name = function(u) return UnitName(u) or "" end,
    name_short = function(u)
        local n = UnitName(u)
        -- A secret name cannot be cut; it shows whole.
        if plain(n) and type(n) == "string" then
            return (utf8 and utf8.sub and utf8.sub(n, 1, 6)) or n:sub(1, 6)
        end
        return n or ""
    end,
    class = function(u)
        local c = UnitClass(u)
        return plain(c) and c or ""
    end,
    level_class = function(u)
        local l, c = UnitLevel(u), UnitClass(u)
        if plain(l) and plain(c) then return string.format("%s %s", l > 0 and l or "??", c) end
        return ""
    end,
}

-- Slot settings of a frame: designer entry (show, content, place, size).
local function slot(o, key)
    local els = o.elements
    return type(els) == "table" and els[key] or nil
end

function OF.BuildTexts(f, parent)
    f.texts = {}
    for _, key in ipairs(SLOTS) do
        local fs = Theme:Text(parent, nil, C.text, "labelBold")
        Theme:ApplyShadow(fs, Theme.outlineShadow or 1)
        fs:Hide()
        f.texts[key] = fs
    end
end

-- Font and outline per text (wish 02.12.2026: "für die Texte die Schriftart und Konturen
-- auswählen"): an element entry's font (a key of Look:TextFontChoices) and outline (a key of
-- Look.OUTLINE_LIST) over the font the layout gave the text; without them ("Wie alle") the text
-- keeps the layout's font, flags and shadow, so the design "Blizzard" keeps Blizzard's fonts.
function OF.StyleText(fs, e)
    local has = type(e) == "table" and (e.size or e.font or e.outline)
    if not has and not ns.Look.Touched(fs) then return end
    local file, size, flags = fs:GetFont()
    if not file then return end
    size = (type(e) == "table" and e.size) or size
    if type(e) == "table" and e.font then file = ns.Look:FontPath(e.font) end
    if type(e) == "table" and e.outline then
        Theme:ApplyOutline(fs, file, size, e.outline)
    else
        -- The layout's flags stay; only a shadow a per-text outline changed goes back.
        fs:SetFont(file, size, flags or "")
        if ns.Look.Touched(fs) then Theme:ApplyOutline(fs, file, size, nil, flags or "", 1) end
    end
end

-- Default place of a slot: stacked from the frame's bottom left.
function OF.TextDefault(index, w, h)
    return 6, -math.max(4, h - 14 * index)
end

function OF.LayoutTexts(f, o)
    if not f.texts then return end
    local h = f:GetHeight() or o.health
    for i, key in ipairs(SLOTS) do
        local fs, e = f.texts[key], slot(o, key)
        local x, y = OF.TextDefault(i, f:GetWidth() or o.width, h)
        if type(e) == "table" and e.x then x, y = e.x, e.y end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        local t = type(e) == "table" and e or nil
        local file = t and t.font and ns.Look:FontPath(t.font) or Theme.bodyBold
        Theme:ApplyOutline(fs, file, t and t.size or 11, t and t.outline, "", 1)
        fs:SetShown(type(e) == "table" and e.show == true and e.content ~= nil)
    end
end

-- Fills the slots; kind "health" / "power" / "other" only the matching ones (from those events,
-- "other" from the full update), nil all.
function OF.UpdateTexts(f, kind)
    if not f.texts then return end
    local o = OF.FrameConfig(f.key)
    local u = f.unit
    for _, key in ipairs(SLOTS) do
        local e = slot(o, key)
        local content = type(e) == "table" and e.show and e.content
        if content and (not kind or (KIND[content] or "other") == kind) then
            local fn = FORMAT[content]
            local ok, txt = pcall(fn, u)
            f.texts[key]:SetText(ok and txt or "")
        end
    end
end

-- Does a frame show a power text in one of its slots (it then listens to power events)?
function OF.WantsPowerText(o)
    for _, key in ipairs(SLOTS) do
        local e = slot(o, key)
        if type(e) == "table" and e.show and KIND[e.content] == "power" then return true end
    end
    return false
end

-- Element register (Elements.lua): the slots that are neither health nor power (name, class,
-- level) follow the name and level events; health and power slots are filled with those values
-- (OwnFrames.lua calls UpdateTexts with the kind).
local function updateOther(f) OF.UpdateTexts(f, "other") end
OF.Elements:Register({ name = "texts", order = 100, buildOrder = 30, layoutOrder = 40, build = OF.BuildTexts,
    layout = OF.LayoutTexts, update = updateOther, events = { UNIT_NAME_UPDATE = true, UNIT_LEVEL = true } })
