local _, ns = ...

-- Design "Plakat" for party and raid (Slant.lua has the rest). Party: a number, the name beside it and
-- two thin slanted bars below. Tiles (raid, party tiles): the whole tile is one slanted bar.
local OF = ns.OwnFramesModule
local Slant = OF.Slant
local C = ns.Theme.color
local CELL_SLOPE = 0.4  -- a tile leans less than a bar: its corners hold text

local function clamp(v, lo, hi) return math.floor(math.max(lo, math.min(hi, v))) end

-- A tile: as large as in the flat design, so the raid keeps its place.
local function cell(o)
    local power = o.power > 0 and o.power or 0
    local body = o.health + (power > 0 and power + 1 or 0)
    local own = Slant.Number(o)
    local number = Slant.Shown(o, "showHealth", "health") and (own > 0 and own or clamp(o.health * 0.4, 10, 22)) or 0
    -- Room for the role sign before the name, unless it is off or stands elsewhere.
    local role = type(o.elements) == "table" and type(o.elements.role) == "table" and o.elements.role or {}
    return { cell = true, slope = CELL_SLOPE, lean = Slant.Lean(body * CELL_SLOPE), body = body,
        w = o.width, h = body + 4, pad = 2, head = 0, portrait = 0, power = power, health = o.health,
        size = clamp(math.min(o.width / 6.5, o.health * 0.36), 9, 14), number = number, word = 1, levelSize = 9,
        sign = (role.show == false or role.x) and 0 or (role.size or 12) + 1,
        barX = 2, barY = -2, barW = math.max(1, o.width - 4),
        powerX = 2, powerY = -3 - o.health, powerW = math.max(1, o.width - 4) }
end

-- A party row. The bars are thin: they take a part of the set heights, number and name follow them too.
local function row(o)
    local size = clamp(o.health * 0.6, 9, 20)
    local own, wide = Slant.Number(o)
    local number = Slant.Shown(o, "showHealth", "health") and (own > 0 and own or clamp(o.health * 1.2, 16, 60)) or 0
    -- A capital takes 0.86 of the size.
    local second = Slant.Shown(o, "showLevel", "level")
    local head = math.ceil(math.max(number * 0.86, second and size + 10 or size)) + 3
    local health = clamp(o.health * 0.4, 4, 48)
    local power = o.power > 0 and clamp(o.power * 0.5 + 0.5, 2, 20) or 0
    local gap = power > 0 and 3 or 0
    local lean = power > 0 and Slant.Lean(gap + power) or 0
    local barW = math.max(1, o.width - lean)
    return { row = true, second = second, lean = Slant.Lean(health), body = health, w = o.width, h = head + health + gap + power,
        pad = 0, head = head, portrait = 0, power = power, health = health, size = size, levelSize = clamp(size * 0.7, 8, 12),
        number = number, word = number > 0 and math.min(1, 10 / number) or 1,
        room = number > 0 and math.min(math.ceil(number * wide) + 8, math.floor(o.width * 0.6)) or 0,
        barX = lean, barY = -head, barW = barW, powerX = 0, powerY = -head - health - gap, powerW = barW, extra = gap - 1 }
end

function Slant.GroupGeometry(key, o)
    local tile = key:find("^raid") or ns.Config:Get("ownframes").partyStyle == "tiles"
    local g = tile and cell(o) or row(o)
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
    local mid = -(g.head - 3) / 2
    -- The signs stand at the right end (Icons.lua).
    local signs = math.min(46, math.floor(g.w * 0.28))
    local up = g.second and g.levelSize / 2 or 0  -- the level stands under the name
    f.name:SetPoint("LEFT", f, "TOPLEFT", g.room, mid + up)
    f.name:SetPoint("RIGHT", f, "TOPRIGHT", -signs, mid + up)
    f.level:SetPoint("LEFT", f, "TOPLEFT", g.room, mid - g.size / 2)
    f.hpText:SetPoint("LEFT", f, "TOPLEFT", 0, mid)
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
    -- What a party row has besides (the party can change between list and tiles).
    for _, t in ipairs(kit.tail or {}) do t:Hide() end
    if kit.rims.power then kit.rims.power:Hide() end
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
    if not (g.row or g.cell) then return nil end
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
    if not (g and (g.row or g.cell)) then return false end
    top:ClearAllPoints()
    top:SetPoint("TOPLEFT", f.health, "TOPLEFT", g.lean, 2)
    top:SetPoint("TOPRIGHT", f.health, "TOPRIGHT", 2, 2)
    bottom:ClearAllPoints()
    bottom:SetPoint("BOTTOMLEFT", f.health, "TOPLEFT", -2, -g.body - 2)
    bottom:SetPoint("BOTTOMRIGHT", f.health, "TOPRIGHT", -g.lean, -g.body - 2)
    return true
end
