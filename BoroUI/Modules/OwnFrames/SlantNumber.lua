local _, ns = ...

-- Design "Plakat 2": a large number, the name below it, and the health as a thin slanted line under
-- both. Slant.lua cuts the bars; here are only the places. Everything hangs on the frame's top edge.
local OF = ns.OwnFramesModule
local Slant = OF.Slant
local L = ns.L
local CAP = 0.86  -- height of a capital, as a share of the font size
local SIGNS = 36  -- room for two signs at the end of a text row

local function clamp(v, lo, hi) return math.floor(math.max(lo, math.min(hi, v))) end

-- Does the design hold for unit frames.
function Slant.IsNumberForm() return OF.DesignName() == "poster2" end
-- For this frame: raid and party tiles keep the strong bar.
function Slant.IsStack(key)
    if not Slant.IsNumberForm() or key:find("^raid") then return false end
    return not key:find("^party") or ns.Config:Get("ownframes").partyStyle ~= "tiles"
end
-- The second line of a party member says its role, so the role sign can rest.
function Slant.RoleWord(key)
    return key:find("^party") ~= nil and Slant.IsStack(key) and Slant.StackShown(OF.FrameConfig(key), "showLevel", "level")
end

local function entry(o, key)
    local e = type(o.elements) == "table" and o.elements[key]
    return type(e) == "table" and e or nil
end
-- Is a text on: the designer's switch comes before the page's.
function Slant.StackShown(o, field, key)
    local e = entry(o, key)
    if e and e.show ~= nil then return e.show end
    return o[field] ~= false
end
-- Font size: the player's own, or automatic.
local function sizeOf(o, key, auto)
    local e = entry(o, key)
    return e and e.size or key == "name" and (o.textSize or 0) > 0 and o.textSize or auto
end

-- Line and power strip, `top` below the frame's edge.
local function bars(g, o, top)
    local line, gap = g.health, g.power > 0 and 3 or 0
    local shorter = g.power > 0 and Slant.Lean(line) - Slant.Lean(g.power) or 0
    g.barY, g.head, g.h = -top, top, top + line + gap + g.power
    g.powerX, g.powerY = g.barX + (g.mirror and g.inset + shorter or -g.inset), -top - line - gap
    g.powerW, g.extra = g.barW - shorter, gap - 1
    return g
end

-- Sizes and places (Slant.Geometry). y values of the texts are the middles of their rows.
function Slant.StackGeometry(key, o)
    local party, boss = key:find("^party") ~= nil, key:find("^boss") ~= nil
    local list, small = party or boss, key == "tot" or key == "pet"
    local w, mirror = o.width, key == "target" or key == "focus"
    local line = math.max(6, math.floor(o.health * 0.4))
    local power = o.power > 0 and key ~= "tot" and clamp(o.power, 3, math.max(3, line / 2)) or 0
    local inset = power > 0 and Slant.Lean(3 + power) or 0  -- the strip runs on along the slant
    local own, wide = Slant.Number(o)
    local number = Slant.StackShown(o, "showHealth", "health")
        and (own > 0 and own or clamp(w * (list and 0.165 or small and 0.25 or 0.21), 16, 120)) or 0
    local name = Slant.StackShown(o, "showName", "name")
        and sizeOf(o, "name", list and clamp(w * 0.079, 11, 24) or small and clamp(w * 0.1, 9, 14) or clamp(w * 0.063, 11, 30)) or 0
    local level = Slant.StackShown(o, "showLevel", "level") and sizeOf(o, "level", clamp(name * (list and 0.66 or 0.56), 9, 16)) or 0
    local nh, wh, lh = math.ceil(number * CAP), math.ceil(name * CAP), math.ceil(level * 0.75)
    local gap = math.max(4, math.floor(number * 0.16))
    local g = { slant = true, stack = true, party = party, list = list, small = small, mirror = mirror, pad = 0, portrait = 0,
        w = w, power = power, health = line, body = line, lean = Slant.Lean(line), inset = inset, room = 0,
        barX = mirror and 0 or inset, barW = math.max(1, w - inset), number = number, size = math.max(1, name),
        levelSize = math.max(1, level), word = 0.55, portraitX = 0, portraitY = 0, portraitSize = 0 }
    if not list then
        local y = 0
        local function row(high)
            local middle = y + high / 2
            if high > 0 then y = y + high + gap end
            return middle
        end
        g.numberY, g.nameY, g.levelY = row(nh), row(wh), row(lh)
        g.nameX, g.nameEnd = inset, (level == 0 or number == 0) and SIGNS or 0
        g.rowTop, g.rowEnd = 0, nh > 0 and nh or wh
        return bars(g, o, math.max(y, 4))
    end
    -- A row: the number, beside it name and second line, auras at the end of the row or above it.
    local dw, dh = Slant.AuraBlock(o, "debuffs")
    local bw, bh = Slant.AuraBlock(o, "buffs")
    local auras, tall = (dw or 0) + (bw or 0), math.max(dh or 0, bh or 0)
    g.nameX = inset + (number > 0 and math.ceil(number * math.max(2.1, wide + 0.3)) or 0)
    local step = lh > 0 and wh > 0 and math.max(3, math.floor(name * 0.3)) or 0
    local block = wh + step + lh
    local high, top = math.max(nh, block, 12), 0
    if auras == 0 then g.signEnd = 0
    elseif auras + SIGNS + 110 <= w - g.nameX then  -- beside the name, which keeps room for about ten letters
        high, g.signEnd = math.max(high, tall), auras + 2
    else
        g.signEnd = 0
        local stacked = dw and bw and auras > w
        g.debuffTop = stacked and bh + 2 or 0
        top = (stacked and dh + g.debuffTop or tall) + 4
    end
    g.rowTop, g.rowEnd, g.auraRow = top, top + high, top > 0 and top - 4 or nil
    g.debuffX = g.auraRow and inset or w - auras
    g.numberY = top + high / 2
    g.nameY = top + (high - block) / 2 + wh / 2
    g.levelY = top + (high + block) / 2 - lh / 2
    g.nameEnd = g.signEnd + SIGNS
    return bars(g, o, top + high + gap)
end

function Slant.StackTexts(f, g)
    local near, far, sign = g.mirror and "RIGHT" or "LEFT", g.mirror and "LEFT" or "RIGHT", g.mirror and -1 or 1
    f.hpText:SetPoint(near, f, "TOP" .. near, g.inset * sign, -g.numberY)
    f.name:SetPoint(near, f, "TOP" .. near, g.nameX * sign, -g.nameY)
    f.name:SetPoint(far, f, "TOP" .. far, -g.nameEnd * sign, -g.nameY)
    f.name:SetJustifyH(near)
    f.level:SetPoint(near, f, "TOP" .. near, g.nameX * sign, -g.levelY)
end

-- "HEILER", "HEILER · 80" in a party row; without a readable role the class. Nil on other frames.
local ROLE = { TANK = "Tank", HEALER = "Heiler", DAMAGER = "Schaden" }
function Slant.RoleLine(unit, g)
    if not (g and g.stack and g.party) then return end
    local role, word = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit), nil
    if ns.IsPlain(role) and ROLE[role] then word = L(ROLE[role]) else word = UnitClass(unit) end
    if not (ns.IsPlain(word) and word) then word = "" end
    word = ns.Theme.Upper(word)
    if OF.FrameConfig("party").showLevel == false then return word end
    return ("%s · %s"):format(word, UnitLevel(unit))
end

-- Place of a sign (left, top): two at the far end of the upper text row, the others above the line.
local UPPER = { raidtarget = 0, ready = 18, otherparty = 18, status = 18 }
local LOWER = { leader = 0, assist = 0, role = 14, combat = 28, resting = 28, pvp = 44 }
function Slant.StackSign(g, key, size)
    local off = (UPPER[key] or LOWER[key] or 0) + (g.signEnd or 2)
    local x = g.mirror and off or g.w - off - size
    if UPPER[key] then return x, 2 - g.rowTop end
    return x, g.list and size - g.rowEnd or g.barY + size + 4
end

-- Place of an aura block "inside" a row.
function Slant.StackAura(g, key, wide, high)
    local top = g.auraRow and (key == "debuffs" and g.debuffTop or 0) or g.rowTop + math.floor((g.rowEnd - g.rowTop - high) / 2)
    return key == "debuffs" and g.debuffX or g.w - wide, -top
end
