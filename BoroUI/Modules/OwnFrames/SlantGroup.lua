local _, ns = ...

-- Design "Plakat" for party and raid (Slant.lua has the rest). Party: a small sister of the player's
-- frame, all of it inside the set size. Raid: the whole tile is one slanted bar.
local OF = ns.OwnFramesModule
local Slant = OF.Slant
local C = ns.Theme.color
local CELL_SLOPE = 0.4  -- a tile leans less than a bar: its corners hold text

local function clamp(v, lo, hi) return math.floor(math.max(lo, math.min(hi, v))) end

-- Room a sign (role) takes in the bar: none when it is off or stands elsewhere.
local function signRoom(o, key, size)
    local e = type(o.elements) == "table" and o.elements[key]
    if type(e) ~= "table" then return size + 1 end
    return (e.show == false or e.x) and 0 or (e.size or size) + 1
end
-- The room inside the edges of the flat design, whose size the frame keeps.
local function inner(o) return o.health + (o.power > 0 and o.power + 1 or 0) end

-- A raid tile: as large as in the flat design, so the raid keeps its place.
local function cell(o)
    local power = o.power > 0 and o.power or 0
    local body = inner(o)
    local own = Slant.Number(o)
    local number = Slant.Shown(o, "showHealth", "health") and (own > 0 and own or clamp(o.health * 0.4, 10, 22)) or 0
    return { cell = true, slope = CELL_SLOPE, lean = Slant.Lean(body * CELL_SLOPE), body = body,
        w = o.width, h = body + 4, pad = 2, head = 0, portrait = 0, power = power, health = o.health,
        size = clamp(math.min(o.width / 6.5, o.health * 0.36), 9, 14), number = number, word = 1, levelSize = 9,
        sign = signRoom(o, "role", 12),  -- before the name
        barX = 2, barY = -2, barW = math.max(1, o.width - 4),
        powerX = 2, powerY = -3 - o.health, powerW = math.max(1, o.width - 4) }
end

-- Width and height of an aura block with the place "inside", nil for any other.
local function auraBlock(o, key)
    local e = type(o.elements) == "table" and o.elements[key]
    if type(e) ~= "table" or e.show == false or e.x or e.side ~= "inside" then return end
    local w, h = OF.AuraBlock(e, key)
    return w, h + math.max(0, (tonumber(e.ownSize) or 0) - OF.AuraValue(e, key, "size"))  -- own debuffs may be larger
end

Slant.AuraBlock = auraBlock

-- What stands above the bar: aura blocks, else class and level. full: height of the bar with nothing
-- above it; right: its right end. Returns the height of that line, which blocks are in it, whether the
-- level is, and the height the bar needs for the blocks inside it.
local BAR, WIDE = 16, 110  -- least height of the bar; its least width beside a number of automatic size
local OVER = 6  -- from the bar to the symbols above it: the target's edge (3.5), their own edge (1) and a gap
local function above(o, full, barW, right)
    local dw, dh = auraBlock(o, "debuffs")
    local bw, bh = auraBlock(o, "buffs")
    local free = full - BAR
    -- Whole inside a bar `high` high: up to two pixels under it, one for its edge, and between the slanted ends.
    local function fits(w, h, high) return not w or h + 3 <= high and w + 2 * Slant.Lean(high) + 4 <= barW end
    local over = { buffs = bw ~= nil }
    -- The last place where the debuffs still end before the buffs.
    if dw then over.debuffs = right - dw - (bw or 0) end
    local beside = not (bw and dw) or over.debuffs >= 2
    local tall = math.max(dh or 0, bh or 0)
    if tall > 0 then
        if beside and tall + OVER <= free then return tall + OVER, over, false, 0 end
        if not beside and bh + OVER <= free and fits(dw, dh, full - bh - OVER) then
            return bh + OVER, { buffs = true }, false, dh + 3
        end
        if not (fits(dw, dh, full) and fits(bw, bh, full)) then
            -- No room at all: above the bar all the same, out of the frame, never on the bar's edge.
            if not beside then over.debuffs, over.lift = right - dw, bh + 3 end
            return math.max(0, free), over, false, 0
        end
    end
    if Slant.Shown(o, "showLevel", "level") and free >= 12 and fits(dw, dh, full - 12) and fits(bw, bh, full - 12) then
        return 12, {}, true, tall + 3
    end
    return 0, {}, false, tall + 3
end

-- A party frame, list and tiles alike: the number beside the bar, or in it when the frame is narrow.
local function party(o)
    local w, high = o.width, inner(o)
    local power = o.power > 0 and clamp(o.power, 4, math.max(4, high / 4)) or 0
    local gap = power > 0 and 3 or 0
    local shift = power > 0 and Slant.Lean(gap + power) or 0
    local own, wide = Slant.Number(o)
    local shown, number, room = Slant.Shown(o, "showHealth", "health"), 0, 0
    if shown then
        -- A capital takes 0.86 of the size.
        number = own > 0 and own or math.floor(math.min(high / 0.86, w * 0.18, (w - WIDE - 6) / wide))
        room = math.ceil(number * wide) + 6
    end
    local inBar = shown and (own == 0 and number < 14 or w - room < 84)
    if inBar then room = 0 end
    -- The dark edge is 3 wide at the sides and 2 high.
    local barX = math.max(room, 3) + shift
    local barW = math.max(1, w - 3 - barX)
    local head, over, levelUp, need = above(o, high - gap - power, barW, barX + barW)
    local health = math.max(1, high - gap - power - head)
    local rest = 0
    if not inBar then  -- a bar, not a block
        local most = math.max(BAR, need, math.floor(barW * 0.28))
        health, rest = math.min(health, most), math.max(0, health - most)
    end
    local two = inBar and health >= 24  -- name above, number below
    if inBar then number = math.min(own > 0 and own or clamp(health * (two and 0.45 or 0.6), 9, 16), math.floor(health / 0.86)) end
    local size = two and clamp(math.min(w / 6.5, health * 0.4), 9, 14) or clamp(math.min(health * 0.6, barW / 8), 9, 16)
    -- Icons above may reach over the number.
    if not inBar and own == 0 and head > 0 then number = math.min(number, math.floor((high - head) / 0.86)) end
    -- From the bar's right end: the number (one line only), the role sign, the level, then the name.
    local lean = Slant.Lean(health)
    if over.debuffs then over.debuffs = math.max(0, math.min(over.debuffs, barX + lean)) end
    local signAt = lean + 2 + (inBar and not two and math.ceil(number * wide) + 2 or 0)
    local levelAt = signAt + signRoom(o, "role", 12)
    local levelIn = Slant.Shown(o, "showLevel", "level") and not levelUp
    local barY = -2 - head - math.floor(rest / 2)
    return { party = true, inBar = inBar, two = two, over = over, levelUp = levelUp, lean = lean, body = health,
        w = w, h = high + 4, pad = 0, head = head, portrait = 0, power = power, health = health, size = size, levelSize = 9,
        number = number, room = room, signAt = signAt, levelAt = levelAt, nameEnd = levelAt + (levelIn and not two and 16 or 0),
        lineY = two and math.floor(health / 2 - 3 - size / 2) or 0,
        -- "Offline" is 3.5 times as wide as its size.
        word = number > 0 and math.min(1, math.max(7, math.min(10, inBar and 9 or (room - 6) / 3.5)) / number) or 1,
        barX = barX, barY = barY, barW = barW, powerX = barX - shift, powerY = barY - health - gap,
        powerW = barW - (power > 0 and Slant.Lean(health) - Slant.Lean(power) or 0), extra = gap - 1 }
end

function Slant.GroupGeometry(key, o)
    local g = key:find("^raid") and cell(o) or party(o)
    g.slant, g.small, g.mirror = true, false, false
    g.portraitX, g.portraitY, g.portraitSize = 0, 0, 0
    return g
end

function Slant.GroupTexts(f, g)
    f.name:SetJustifyH("LEFT")
    if g.cell then
        -- Name at the top, number at the lower right, where the empty part of the bar begins.
        local y = g.number > 0 and -3 or -math.floor((g.health - g.size) / 2)
        f.name:SetPoint("TOPLEFT", f.health, "TOPLEFT", g.lean + 2 + g.sign, y)
        f.name:SetPoint("TOPRIGHT", f.health, "TOPRIGHT", -3, y)
        f.level:SetPoint("BOTTOMLEFT", f.health, "BOTTOMLEFT", 5, 2)
        f.hpText:SetPoint("BOTTOMRIGHT", f.health, "BOTTOMRIGHT", -g.lean - 2, 2)
        return
    end
    f.name:SetPoint("LEFT", f.health, "LEFT", g.lean + (g.two and 2 or 4), g.lineY)
    f.name:SetPoint("RIGHT", f.health, "RIGHT", -g.nameEnd, g.lineY)
    if g.levelUp then
        f.level:SetPoint("BOTTOMLEFT", f.health, "TOPLEFT", g.lean, 2)
    elseif g.two then
        f.level:SetPoint("BOTTOMLEFT", f.health, "BOTTOMLEFT", 4, 2)
    else
        f.level:SetPoint("RIGHT", f.health, "RIGHT", -g.levelAt, 0)
    end
    if g.two then
        f.hpText:SetPoint("BOTTOMRIGHT", f.health, "BOTTOMRIGHT", -g.lean - 2, 1)
    elseif g.inBar then
        f.hpText:SetPoint("RIGHT", f.health, "RIGHT", -g.lean - 2, 0)
    else
        -- As high as the middle of both bars.
        f.hpText:SetPoint("RIGHT", f, "TOPLEFT", g.room - 6, (g.barY + g.powerY - g.power) / 2)
    end
end

-- Place of a sign (left, top) in a party frame. The role stands in the bar, leader and assistant above it.
function Slant.SignPlace(g, key, size)
    if g.stack then return Slant.StackSign(g, key, size) end
    local last = g.barX + g.barW
    if key == "ready" or key == "otherparty" then
        return math.floor(g.barX + (g.barW - size) / 2), g.barY - math.floor((g.health - size) / 2)
    elseif key == "raidtarget" then
        return math.floor(g.barX + (g.barW - size) / 2), 9
    elseif key == "leader" or key == "assist" then
        local off = key == "assist" and 14 or 0
        -- On the frame's top edge, or in the line above the bar, before the debuffs or behind the level.
        local y = g.head > 0 and g.barY + size + 3 or 7
        if g.over.debuffs then return math.max(0, g.over.debuffs - size - 2 - off), y end
        return g.levelUp and last - off - size or g.barX + g.lean + off, y
    end
    return last - (key == "role" and g.signAt or g.levelAt) - size, g.barY - math.floor((g.health - size) / 2) + g.lineY
end

-- Place of an aura block "inside" a party frame: in the line above the bar, else in the bar between its
-- slanted ends. Debuffs on the left, buffs on the right. left, up: the way the block grows.
function Slant.AuraPlace(key, g, wide, high, spacing, left, up)
    local debuffs = key == "debuffs"
    local x, y
    wide = wide - spacing  -- the block counts a gap after its last icon
    if g.stack then
        x, y = Slant.StackAura(g, key, wide, high)
    elseif g.over[key] then
        x = debuffs and g.over.debuffs or g.barX + g.barW - wide
        y = g.barY + OVER + high + (debuffs and g.over.lift or 0)
    else
        local edge = math.min(2, math.floor((g.health - high) / 2))
        x = debuffs and g.barX + g.lean + 2 or g.barX + g.barW - g.lean - 2 - wide
        y = debuffs and g.barY - g.health + edge + high or g.barY - edge
    end
    return left and x - spacing or x, up and y + spacing or y
end

-- Cuts a tile. Forty of them: two masks for everything on it and two per edge; the fill ends straight.
function Slant.CutCell(f, kit, g)
    local ends, plan = { Slant.Ends(kit, "health", f.health, g.body) }, {}
    local function cut(t) if t then plan[t] = ends end end
    for _, b in ipairs({ f.health, f.absorb, f.overAbsorb, f.myHeal, f.otherHeal, f.healAbsorb, f.power }) do
        cut(b:GetStatusBarTexture())
        cut(b.lane)
        for _, t in ipairs(b.shade or {}) do cut(t) end
    end
    cut(f.stripes)
    cut(f.overStripes)
    cut(f.overEdge)
    for _, t in pairs(OF.DispelGlow and not f.stage and OF.DispelGlow.Washes(f) or {}) do cut(t) end
    for _, b in ipairs(f.buffTint and f.buffTint.buttons or {}) do
        cut(b.bmFill)
        cut(b.bmWash)
    end
    local edge, masks = Slant.Rim(kit, "health", f.health, g.barW, g.body, 2)
    plan[edge] = masks
    if f.targetRing then
        edge, masks = Slant.Rim(kit, "ring", f.health, g.barW, g.body, 3.5, false, f.targetRing)
        edge:SetVertexColor(C.lite[1], C.lite[2], C.lite[3], 1)
        plan[edge] = masks
    end
    Slant.Cut(kit, plan)
end

-- Little health: the number turns red. Lua may not compare health in combat (a secret value), so a
-- colour curve answers: the game picks the colour, Lua only hands it on.
Slant.LOW = 0.35
local curve
function Slant.WantsLowInk(f, g)
    if not (g.party or g.cell) then return nil end
    local e = OF.FrameConfig(f.key).elements
    e = type(e) == "table" and e.health
    if type(e) == "table" and e.color then return nil end  -- the player chose a colour
    if not curve and C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor then
        curve = C_CurveUtil.CreateColorCurve()
        for _, p in ipairs({ { 0, C.neg }, { Slant.LOW, C.neg }, { Slant.LOW + 0.01, C.text }, { 1, C.text } }) do
            curve:AddPoint(p[1], CreateColor(p[2][1], p[2][2], p[2][3], 1))
        end
    end
    return true
end
function Slant.LowInk(f)
    if f.stage or not (curve and UnitHealthPercent and UnitExists(f.unit)) then return end
    local c = UnitHealthPercent(f.unit, true, curve)
    if c and c.GetRGBA then f.hpText:SetTextColor(c:GetRGBA()) end
end

-- Lines above and below the bar for a debuff to remove (DispelGlow.lua). Returns false on other frames.
function Slant.Lines(f, top, bottom)
    local g = f and f.slant and f.slantAt
    if not (g and (g.party or g.cell)) then return false end
    top:ClearAllPoints()
    top:SetPoint("TOPLEFT", f.health, "TOPLEFT", g.lean, 2)
    top:SetPoint("TOPRIGHT", f.health, "TOPRIGHT", 2, 2)
    bottom:ClearAllPoints()
    bottom:SetPoint("BOTTOMLEFT", f.health, "TOPLEFT", -2, -g.body - 2)
    bottom:SetPoint("BOTTOMRIGHT", f.health, "TOPRIGHT", -g.lean, -g.body - 2)
    return true
end
