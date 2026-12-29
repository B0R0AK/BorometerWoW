local _, ns = ...

-- Three free text slots per frame. Health and power can be secret: numbers are only
-- formatted (allowed with secrets), never compared or computed. Event driven, no poll.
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
-- Samples for the designer: the longest usual text, so nothing runs over an edge later.
local SAMPLES = { hp_value = "12.3K", hp_percent = "100\194\160%", hp_missing = "-1.7K", hp_both = "12.3K · 100\194\160%",
    power_value = "4.2K", power_percent = "100\194\160%", name = "Name", name_short = "Nam", class = "Priest",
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

-- Slot settings of a frame.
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

-- Font and outline per text; without an entry the text keeps the layout's font.
function OF.StyleText(fs, e)
    local has = type(e) == "table" and (e.size or e.font or e.outline)
    if not has and not ns.Look.Touched(fs) then return end
    local file, size, flags = fs:GetFont()
    if not file then return end
    size = (type(e) == "table" and e.size) or size
    if type(size) ~= "number" or size < 1 then return end
    if type(e) == "table" and e.font then file = ns.Look:FontPath(e.font) end
    if type(e) == "table" and e.outline then
        Theme:ApplyOutline(fs, file, size, e.outline)
    else
        -- The layout's flags stay.
        fs:SetFont(file, size, flags or "")
        if ns.Look.Touched(fs) then Theme:ApplyOutline(fs, file, size, nil, flags or "", 1) end
    end
end

-- Default place of a slot: stacked from the frame's bottom left, beside a portrait on the left.
function OF.TextDefault(index, w, h, key)
    local g = key and OF.Geometry(key)
    -- "Plakat 2": the free half beside the number.
    if g and g.stack then return g.mirror and 6 or math.floor(g.w / 2), -14 * (index - 1) end
    local x = (g and (g.portrait > 0 or g.slant) and not g.mirror) and (g.barX + (g.under or 0)) or 0
    return x + 6, -math.max(4, h - 14 * index)
end

function OF.LayoutTexts(f, o)
    if not f.texts then return end
    local h = f:GetHeight() or o.health
    local any = false
    for i, key in ipairs(SLOTS) do
        local fs, e = f.texts[key], slot(o, key)
        local x, y = OF.TextDefault(i, f:GetWidth() or o.width, h, f.key)
        if type(e) == "table" and e.x then x, y = e.x, e.y end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        local t = type(e) == "table" and e or nil
        local file = t and t.font and ns.Look:FontPath(t.font) or Theme.bodyBold
        Theme:ApplyOutline(fs, file, t and t.size or 11, t and t.outline, "", 1)
        local on = type(e) == "table" and e.show == true and e.content ~= nil
        fs:SetShown(on)
        any = any or on
    end
    -- Kept for the events: a frame without free texts skips them.
    f.textsOn = any
end

-- Fills the slots; kind "health" / "power" / "other" only the matching ones, nil all.
function OF.UpdateTexts(f, kind)
    if not f.texts or f.textsOn == false then return end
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

-- Does a frame show a power text in a slot?
function OF.WantsPowerText(o)
    for _, key in ipairs(SLOTS) do
        local e = slot(o, key)
        if type(e) == "table" and e.show and KIND[e.content] == "power" then return true end
    end
    return false
end

-- Element register: the other slots follow the name and level events.
local function updateOther(f) OF.UpdateTexts(f, "other") end
OF.Elements:Register({ name = "texts", order = 100, buildOrder = 30, layoutOrder = 40, build = OF.BuildTexts,
    layout = OF.LayoutTexts, update = updateOther, events = { UNIT_NAME_UPDATE = true, UNIT_LEVEL = true } })

-- Colour of every text. The player's choice stands in the text's designer entry:
-- e.color = "custom" (with e.rgb), "class" or "power"; nil = the standard colour below.
local INK = { name = "text", health = "inkHi", level = "lite", power = "inkHi", text1 = "text", text2 = "text",
    text3 = "text" }

-- Class colour of the unit, nil for anything but a player. In combat the answers can be secret
-- (hidden from addons): the same unit then keeps the colour it had.
local function classColor(f)
    local u, guid = f.unit, f.guid
    -- With a secret GUID only frames whose unit does not change in combat (player, group).
    local same = f.paintedGuid ~= nil and (f.paintedGuid == guid
        or (guid == nil and f.guidHidden and (f.key == "player" or f.isGroup)))
    local isPlayer = UnitIsPlayer(u)
    if not plain(isPlayer) and same then return f.classInk end
    if plain(isPlayer) and isPlayer then
        local _, class = UnitClass(u)
        if not plain(class) and same then return f.classInk end
        local cc = plain(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if cc then
            f.paintedGuid, f.classInk = guid or f.paintedGuid, cc
            return cc
        end
    end
    f.paintedGuid, f.classInk = nil, nil
end

local function paintTexts(f)
    if not f.inkTexts then
        f.inkTexts = OF.TextElements(f)
        for key, fs in pairs(f.texts or {}) do f.inkTexts[key] = fs end
    end
    local o = OF.FrameConfig(f.key)
    for key, fs in pairs(f.inkTexts) do
        local e = slot(o, key)
        local mode, c = type(e) == "table" and e.color, nil
        if mode == "custom" then c = e.rgb
        elseif mode == "power" then c = OF.PowerColor(f.unit)
        elseif mode == "class" or (key == "name" and ns.Config:Get("ownframes").nameColor == "class") then
            c = classColor(f)
        end
        c = c or f.slant and OF.Slant.Ink(f, key) or C[INK[key]]
        fs:SetTextColor(c.r or c[1], c.g or c[2], c.b or c[3])
    end
    if f.lowInk then OF.Slant.LowInk(f) end
end

OF.PaintTexts = paintTexts

-- The same choice in the designer's preview, shown for the player.
function OF.SampleColor(e)
    local mode = type(e) == "table" and e.color
    if mode == "custom" and e.rgb then return e.rgb end
    if mode == "power" then return OF.PowerColor("player") end
    local _, class = UnitClass("player")
    local c = mode == "class" and plain(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and { c.r, c.g, c.b } or C.text
end

-- Only frames with a text in the power's colour listen for a new kind of power.
OF.Elements:Register({ name = "textColors", order = 11, layoutOrder = 45, update = paintTexts,
    layout = function(f, o)
        f.powerInk = false
        for key in pairs(INK) do
            local e = slot(o, key)
            if type(e) == "table" and e.color == "power" then f.powerInk = true end
        end
        paintTexts(f)
    end,
    wanted = function(f) return f.powerInk end,
    events = { UNIT_NAME_UPDATE = true, UNIT_DISPLAYPOWER = true } })
