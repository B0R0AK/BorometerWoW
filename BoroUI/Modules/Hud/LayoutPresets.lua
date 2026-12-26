local _, ns = ...

-- Layout presets for wide screens: one click moves BoroUI's elements towards the middle
-- 16:9 area of the screen. Only elements BoroUI places itself (its movers) are moved.
local LP = {}
ns.LayoutPresets = LP

LP.LIST = { { "wings", "Flügel" }, { "center", "Mitte" }, { "arc", "Bogen" } }

local M = 16  -- gap to the edge of the middle area

-- Places per preset: mover ids, the frame's point, and where that point goes, counted from
-- the screen centre. g.half: half the width of the middle area; g.top: half the screen height.
local function left(g) return -g.half + M end
local function right(g) return g.half - M end
local function bottom(g) return -g.top + M end
local CHAT = { ids = { "Holder_chat" }, point = "BOTTOMLEFT", x = left, y = bottom }
local METER = { ids = { "Holder_meter" }, point = "BOTTOMRIGHT", x = right, y = bottom }
local function at(ids, point, x, y)
    return { ids = ids, point = point, x = function() return x end, y = function() return y end }
end
-- From the top right corner of the middle area, as the defaults stand from the screen's corner.
local function corner(ids, dx, dy)
    return { ids = ids, point = "TOPRIGHT", x = function(g) return right(g) - dx end, y = function(g) return g.top - M - dy end }
end
LP.PLANS = {
    wings = { CHAT, METER },
    center = { CHAT, METER, corner({ "Minimap" }, 0, 0), corner({ "PlayerAuras_buffs", "Holder_buffs" }, 224, 0),
        corner({ "PlayerAuras_debuffs", "Holder_debuffs" }, 224, 134), corner({ "QuestTracker" }, 24, 244) },
    arc = { at({ "Unit_player", "Holder_player" }, "CENTER", -210, -110), at({ "Unit_target", "Holder_target" }, "CENTER", 210, -110),
        at({ "Unit_tot" }, "CENTER", 400, -110), at({ "Unit_focus" }, "CENTER", 210, -10), at({ "Unit_pet" }, "CENTER", -210, -170) },
}

-- Half the width of the middle 16:9 area and half the screen height, in the screen's units.
local function geometry()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    return { half = math.min(w, h * 16 / 9) / 2, top = h / 2 }
end

-- Is the screen wider than 16:9? Only then "Flügel" and "Mitte" change anything.
function LP.Wide()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    return w > h * 16 / 9 + 1
end

-- The new places of preset `key`: { id = { point, "CENTER", x, y } }, only for elements in use.
function LP.Plan(key)
    local plan, out, g = LP.PLANS[key], {}, geometry()
    if not plan then return out end
    local used = {}
    ns.Mover.Each(function(id, entry) used[id] = entry end)
    for _, item in ipairs(plan) do
        for _, id in ipairs(item.ids) do
            local entry = used[id]
            if entry then
                -- A scaled element counts in its own units.
                local fs, us = entry.frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
                local s = (fs and us and us > 0) and fs / us or 1
                out[id] = { item.point, "CENTER", item.x(g) / s, item.y(g) / s }
            end
        end
    end
    return out
end

-- Moves the elements; the places before are kept for LP.Undo. Returns how many moved.
function LP.Apply(key)
    if InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return 0
    end
    local movers = ns.Config:Get("movers")
    local plan, n = LP.Plan(key), 0
    if next(plan) == nil then return 0 end
    ns.Config:Backup("vor: Anordnung anwenden")
    LP.undo = ns.Copy(movers)
    for id, pos in pairs(plan) do
        movers[id] = pos
        n = n + 1
    end
    ns.Mover:Reapply()
    return n
end

function LP.CanUndo() return LP.undo ~= nil end

-- Back to the places before the last preset.
function LP.Undo()
    if not LP.undo or InCombatLockdown() then return false end
    local movers = ns.Config:Get("movers")
    wipe(movers)
    for id, pos in pairs(LP.undo) do movers[id] = pos end
    LP.undo = nil
    ns.Mover:Reapply()
    return true
end
