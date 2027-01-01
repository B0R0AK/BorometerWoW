local _, ns = ...

-- The four designs of BoroUI's nameplates (the small frames over units): where each part stands.
-- All of them share one grid: GAP between the bar and a line of text, PAD between neighbours.
-- A layout returns `at`: where the name stands (namePoint on the bar's nameTo, nameX, nameY), `reserve`
-- (px of the plate's width the name must leave free), `inline` (the word "Elite" stands before the
-- name), `shiftX` (moves the plate so the whole picture is centred), `cast` (for Cast.lua), `auras`
-- (their place), `hit` (how far the click area reaches past the bar: left, top, right, bottom),
-- `nameFile` (the name's font), `comboLeft` (combo points from this x at the left end, not in the middle), `arrowY` (how far over the bar's middle the arrows stand) and
-- `arrowOut` (what stands left and right of the bar, px: the arrows go past it).
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local place, font, around = M.Place, M.Font, M.Around
local GAP, PAD = 3, 4
local CAP = 0.86  -- height of a capital, as a share of the font size
M.GAP, M.PAD = GAP, PAD

-- Room for a number in the display font: `chars` digits of this size.
local function digits(size, chars) return math.ceil(size * 0.5 * chars) end
-- Room the arrows take beside the bar (0 when the part is off).
local function arrowRoom(p) return p.arrows.show and (p.arrows.gap or 4) + p.arrows.size or 0 end

-- "Block" (BoroUI): everything as wide as the bar. Level, kind and name in a line over it, the percent
-- inside it at the right, the cast bar docked under it.
local function block(f, d)
    local p, h = d.parts, d.height
    around(f.rim, f, 1)
    around(f.glow, f, 3)
    f.band:ClearAllPoints()
    f.band:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    f.band:SetPoint("BOTTOMRIGHT", f, "RIGHT", 0, 1)
    font(f.level, Theme.display, p.level.size, C.dim)
    font(f.kind, Theme.caps, p.kind.size, C.dim)
    font(f.name, Theme.bodyBold, p.name.size, C.text)
    font(f.percent, Theme.display, p.percent.size, C.text)
    local levelRoom = p.level.show and digits(p.level.size, 2) + PAD or 0
    place(f, f.level, p.level, "BOTTOMLEFT", "TOPLEFT", 0, GAP)
    place(f, f.kind, p.kind, "BOTTOMLEFT", "TOPLEFT", levelRoom, GAP + 1)
    place(f, f.percent, p.percent, "RIGHT", "RIGHT", -GAP, 0)
    -- Raid mark and focus sign stand right of the bar, past the target's arrow: over it a long name would cover them.
    local arrow = arrowRoom(p)
    place(f, f.mark, p.mark, "LEFT", "RIGHT", math.max(12, arrow + PAD), 0)
    place(f, f.focus, p.focus, "LEFT", "RIGHT", math.max(12, arrow + PAD) + p.mark.size + PAD, 0)
    place(f, f.quest, p.quest, "RIGHT", "LEFT", -math.max(PAD + 8, arrow + PAD), 0)
    local at = { nameFile = Theme.bodyBold, namePoint = "BOTTOMLEFT", nameTo = "TOPLEFT", nameX = levelRoom, nameY = GAP, reserve = levelRoom,
        inline = true, shiftX = 0, cast = { mode = "inside", x = 0, y = -2, inset = 0 },
        auras = { "BOTTOMLEFT", "TOPLEFT", 0, GAP + p.name.size + PAD },
        hit = { 10, GAP + p.name.size, 10, h / 2 } }
    M.CastLayout(f, d, at.cast)
    return at
end

-- "Leiste" (BoroUI): the level in a small box left of the bar (its edge tells the kind of unit), the
-- percent in gold right of it, the name in the middle over it. Quiet and symmetric.
local function bar(f, d)
    local p, h = d.parts, d.height
    around(f.rim, f, 1)
    around(f.glow, f, 3)
    f.band:ClearAllPoints()
    f.band:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    f.band:SetPoint("BOTTOMRIGHT", f, "RIGHT", 0, 1)
    font(f.level, Theme.display, p.level.size, C.dim)
    font(f.name, Theme.bodyBold, p.name.size, C.text)
    font(f.percent, Theme.display, p.percent.size, C.gold)
    local side = math.max(h, p.level.size) + 6
    f.box:SetSize(side, side)
    place(f, f.box, p.level, "RIGHT", "LEFT", -PAD, 0)
    around(f.boxRim, f.box, 1)
    f.level:ClearAllPoints()
    f.level:SetPoint("CENTER", f.box, "CENTER", 0, 0)
    place(f, f.percent, p.percent, "LEFT", "RIGHT", PAD, 0)
    place(f, f.mark, p.mark, "BOTTOM", "TOP", 0, GAP + p.name.size + GAP)
    place(f, f.focus, p.focus, "BOTTOMRIGHT", "TOPRIGHT", 0, GAP + 2)
    local boxRoom = p.level.show and PAD + side or 0
    local numberRoom = p.percent.show and PAD + digits(p.percent.size, 3) or 0
    place(f, f.quest, p.quest, "RIGHT", "LEFT", -(PAD + side + PAD + arrowRoom(p)), 0)
    local at = { arrowOut = { boxRoom, numberRoom }, nameFile = Theme.bodyBold, namePoint = "BOTTOM", nameTo = "TOP", nameX = 0, nameY = GAP, reserve = 0, shiftX = 0,
        cast = { mode = "sides", x = 0, y = -GAP, inset = 0, side = side },
        auras = { "BOTTOMLEFT", "TOPLEFT", 0, GAP + p.name.size + PAD },
        hit = { side + PAD + 6, GAP + p.name.size, digits(p.percent.size, 3) + PAD + 6, h / 2 } }
    M.CastLayout(f, d, at.cast)
    return at
end

-- The cast bar of the slanted designs: as wide as the health bar, CAST_GAP under it and so far to
-- the left that its slanted ends go on where those of the health bar stop.
local CAST_GAP = 4
local function under(d)
    local high = math.max(2, d.parts.cast.height)
    return { mode = "line", x = -math.floor((CAST_GAP + high) * M.SLANT_PX / d.height + 0.5), y = -CAST_GAP, inset = 0, caps = true }
end

-- "Klinge" (BoroStyle): a large number left of a strong slanted bar, the name in capitals over the
-- bar, level and kind at its right end.
local function blade(f, d)
    local p, h = d.parts, d.height
    font(f.percent, Theme.display, p.percent.size, C.text)
    font(f.name, Theme.caps, p.name.size, C.text)
    font(f.level, Theme.caps, p.level.size, C.dim)
    local number = p.percent.show and digits(p.percent.size, 3) + PAD + 2 or 0
    local levelRoom = p.level.show and digits(p.level.size, p.kind.show and 8 or 3) + PAD or 0
    place(f, f.percent, p.percent, "BOTTOMRIGHT", "BOTTOMLEFT", -(PAD + 2), -2)
    place(f, f.level, p.level, "BOTTOMRIGHT", "TOPRIGHT", 0, GAP + 1)
    place(f, f.mark, p.mark, "BOTTOM", "TOPLEFT", -(PAD + 2) - number / 2 + PAD, math.ceil(p.percent.size * CAP) - h + GAP)
    place(f, f.focus, p.focus, "LEFT", "RIGHT", PAD + 2 + arrowRoom(p), GAP + 6)
    place(f, f.quest, p.quest, "RIGHT", "LEFT", -(PAD + 2) - number - PAD - 4 - arrowRoom(p), GAP + 2)  -- left of the number, with air
    local at = { arrowOut = { number, 0 }, nameFile = Theme.caps, namePoint = "BOTTOMLEFT", nameTo = "TOPLEFT", nameX = PAD, nameY = GAP + 1, reserve = PAD + levelRoom,
        shiftX = math.floor(number / 2), cast = under(d),
        auras = { "BOTTOMLEFT", "TOPLEFT", PAD, GAP + p.name.size + PAD + 1 },
        hit = { number + 6, math.max(p.name.size + GAP, p.percent.size - h), 10, 6 } }
    M.CastLayout(f, d, at.cast)
    return at
end

-- "Plakat" (BoroStyle): a large number, beside it a block of level line and name, and one fine
-- slanted line under all of it.
local function poster(f, d, o)
    local p, h = d.parts, d.height
    local big = o.target and 1.25 or 1  -- room for the larger number of the target
    font(f.percent, Theme.display, p.percent.size, C.text)
    font(f.name, Theme.caps, p.name.size, C.text)
    font(f.level, Theme.caps, p.level.size, C.dim)
    local number = p.percent.show and math.ceil(digits(p.percent.size, 3) * big) + PAD or 0
    local nameHigh = p.name.show and math.ceil(p.name.size * CAP) + GAP or 0
    -- The number ends at the text block: its digits are hidden from addons in a fight, so its width is unknown.
    place(f, f.percent, p.percent, "BOTTOMRIGHT", "TOPLEFT", number - PAD, GAP + 1)
    place(f, f.level, p.level, "BOTTOMLEFT", "TOPLEFT", number, GAP + 2 + nameHigh)
    -- The raid mark stands at the height of the short level line: a long name cannot reach it there.
    place(f, f.mark, p.mark, "BOTTOMRIGHT", "TOPRIGHT", 0, GAP + 2 + nameHigh)
    place(f, f.focus, p.focus, "LEFT", "RIGHT", PAD + 2, GAP + 6)
    place(f, f.quest, p.quest, "RIGHT", "TOPLEFT", -(PAD + 6), GAP + 1 + math.ceil(p.percent.size * CAP / 2))  -- left of the number, with air
    local high = math.max(p.percent.size * big, nameHigh + p.level.size + GAP)
    -- The arrows point at the ends of the line, a little over it: the loot sign hangs under its left end.
    local at = { nameFile = Theme.caps, arrowY = 2, comboLeft = -2, namePoint = "BOTTOMLEFT", nameTo = "TOPLEFT",
        nameX = number, nameY = GAP + 2, reserve = number, shiftX = 0,
        cast = under(d),
        auras = { "BOTTOMLEFT", "TOPLEFT", number, math.ceil(high) + GAP + PAD + 2 },
        hit = { 6, math.ceil(high), 6, 6 } }
    M.CastLayout(f, d, at.cast)
    return at
end

M.DESIGN_LAYOUT = { boro = block, bar = bar, blade = blade, slant = poster }
