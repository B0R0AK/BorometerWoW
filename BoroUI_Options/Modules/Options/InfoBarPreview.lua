local ns = BoroUI_NS

-- The picture in the head of the page "Infoleiste": the tiles that are switched on, in their order,
-- fonts and grounds (InfoBar.lua), with invented numbers.
local V = {}
ns.InfoBarPreview = V
local Theme = ns.Theme
local C = Theme.color
local L = ns.L
local EDGE, GAP = 10, 4  -- as in InfoBar.lua
-- Number and unit of a field; what is not here shows its name.
local SAMPLES = { coords = { "42.1  63.8" }, fps = { "120", "fps" }, latency = { "24", "ms" }, gold = { "12.4k", "g" },
    bags = { "38", "Taschen" }, durability = { "86", "%" }, reset = { "5", "h" }, calendar = { "1" }, friends = { "7", "Freunde" },
    guild = { "23", "Gilde" }, ilvl = { "684", "Gst." }, xp = { "64", "%" }, memory = { "48", "MB" }, volume = { "70", "%" }, fight = { "4.1K", "DPS" } }

-- An invented value and its unit; without one the field's name.
function V.Sample(key)
    local def, s = ns.MinimapFields.DEFS[key], SAMPLES[key]
    local value, unit
    if key == "clock" then value, unit = def.parts(def)  -- no secret, and it follows the format
    elseif s then value, unit = s[1], s[2] and ns.MinimapFields.Unit(s[2]) end
    return value or L(def.label), unit or ""
end

local function tile(v)
    local b = CreateFrame("Frame", nil, v.stage)
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetPoint("LEFT", EDGE, 0)
    b.unitText = b:CreateFontString(nil, "OVERLAY")
    b.unitText:SetPoint("RIGHT", -EDGE, 0)
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, ring = C.hair, keepRing = true })
    return b
end
local function fontFile(key) return key == "body" and Theme.body or ns.Look:FontPath(key) end

function V.Build(head, page)
    local F = ns.MinimapFields
    local function draw(v)
        local o = ns.Config:Get("infobar")
        local n, wide = 0, 0
        for _, key in ipairs(F.Order()) do
            if o.fields[key] then
                n = n + 1
                local b = v.tiles[n] or tile(v)
                v.tiles[n] = b
                local def, value, unit = F.DEFS[key], V.Sample(key)
                b.key = key
                Theme:SetRole(b.text, "headline", def.parts and C.gold or C.text, o.size)
                Theme:ApplyOutline(b.text, fontFile(o.valueFont), o.size, o.outline)
                Theme:SetRole(b.unitText, "hint", C.dim, o.labelSize)
                Theme:ApplyOutline(b.unitText, fontFile(o.labelFont), o.labelSize, o.outline)
                b.text:SetText(value)
                b.unitText:SetText(unit)
                b.w = F.TextWidth(b.text, value) + (unit ~= "" and GAP + F.TextWidth(b.unitText, unit) or 0) + 2 * EDGE
                wide = math.max(wide, b.w)
                b.plate:SetShown(o.plate)
                b.plate:SetFill(C.pitch, o.alpha)
                b:Show()
            end
        end
        for i = n + 1, #v.tiles do v.tiles[i]:Hide() end
        local x, y = 0, 0
        for i = 1, n do
            local b = v.tiles[i]
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", v.stage, "TOPLEFT", x, -y)
            b:SetSize(o.vertical and wide or b.w, o.height)
            if o.vertical then y = y + o.height + o.space else x = x + b.w + o.space end
        end
        -- The first tile carries the parts "number", "unit" and "ground"; the clock its own.
        local Over, first, clock = ns.HeadPreview.Over, nil, nil
        for i = 1, n do
            local b = v.tiles[i]
            if b.key == "clock" then clock = b elseif not first and b.unitText:GetText() ~= "" then first = b end
        end
        Over(v.parts.value, first and first.text)
        Over(v.parts.unit, first and first.unitText)
        Over(v.parts.ground, first)
        Over(v.parts.clock, clock)
        return o.vertical and wide or x - o.space, o.vertical and y - o.space or o.height, nil,
            n == 0 and "Kein Feld gewählt. Die Felder stehen in der Tabelle „Felder“." or
            not o.enabled and "Die Infoleiste ist aus. Der Schalter steht oben neben dem Titel." or nil
    end
    local v = ns.HeadPreview.New(head, page, draw)
    v.tiles = {}
    v.Part("bar", "Größe und Platz"):SetAllPoints(v.stage)
    v.Part("ground", "Aussehen", "Hintergrund", { "Hintergrund" })
    v.Part("clock", "Uhr")
    v.Part("value", "Schrift", "Zahl", { "Schrift der Zahl", "Größe der Zahl", "Umriss" })
    v.Part("unit", "Schrift", "Bezeichnung", { "Schrift der Bezeichnung", "Größe der Bezeichnung", "Umriss" })
    return v
end
