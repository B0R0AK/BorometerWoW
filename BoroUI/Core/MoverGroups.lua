local _, ns = ...

-- Groups of handles in the move mode.
local G = {}
ns.MoverGroups = G
local Mover = ns.Mover

-- key, label, patterns of the mover ids (first match wins; the last takes the rest).
G.LIST = {
    { key = "unit", label = "Unitframes", "^Unit_" },
    { key = "cast", label = "Zauberleisten", "^CastBar_" },
    { key = "bars", label = "Aktionsleisten", "^ActionBar", "^VehicleLeave$" },
    { key = "auras", label = "Buffs und Debuffs", "^PlayerAuras_" },
    { key = "map", label = "Karte und Tracker", "^Minimap$", "^QuestTracker$" },
    { key = "holders", label = "Blizzard-Rahmen", "^Holder_" },
    { key = "other", label = "Sonstiges" },
}

function G.Of(id)
    for _, g in ipairs(G.LIST) do
        for _, pattern in ipairs(g) do
            if id:find(pattern) then return g.key end
        end
    end
    return "other"
end

local function hidden() return ns.Config:Get("moverOptions").hidden end

local filter = false
function G.IsShown(key) return hidden()[key] ~= true end
function G.SetShown(key, on)
    hidden()[key] = (not on) or nil
    Mover.RefreshHandles()
end
function G.SetAll(on)
    for _, g in ipairs(G.LIST) do hidden()[g.key] = (not on) or nil end
    Mover.RefreshHandles()
end
-- The groups only count while Edit Mode is open (Hub.lua switches this with EditMode.Enter/Exit).
function G.SetFilter(on)
    filter = on and true or false
    Mover.RefreshHandles()
end

Mover.Hides = function(id) return filter and hidden()[G.Of(id)] == true end

-- Elements of a module switched off in this session stay registered until /reload.
local OWNERS = {
    { "^Unit_", "OwnFrames", "ownframes" }, { "^CastBar_", "CastBar", "ownframes" },
    { "^PlayerAuras_", "PlayerAuras", "playerauras" }, { "^ActionBar", "ActionBars" },
    { "^Minimap$", "Minimap" }, { "^XPBar$", "XPBar" }, { "^QuestTracker$", "QuestTracker", "questtracker" },
    { "^RaidControl$", "RaidControl" }, { "^Holder_", "Holders" },
    -- No module of their own: only the section's switch counts.
    { "^InfoBar$", nil, "infobar" }, { "^Feed$", nil, "feed" },
}
Mover.Unused = function(id)
    for _, o in ipairs(OWNERS) do
        if id:find(o[1]) then
            if o[2] and not ns.Config:IsModuleEnabled(o[2]) then return true end
            local section = o[3] and ns.Config:Get(o[3])
            if type(section) == "table" and section.enabled == false then return true end
            if o[2] == "Holders" then
                local h = ns.Config:Get("holders")[id:sub(8)]
                if type(h) == "table" and h.enabled == false then return true end
            end
            return false
        end
    end
    return false
end
