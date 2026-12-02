local _, ns = ...

-- Groups of handles in the move mode (02.12.2026: in Edit Mode the screen stood full of handles).
-- In Edit Mode the docked BoroUI panel (Modules/Options/EditDock.lua) switches whole groups of
-- handles off; the choice is kept per profile (moverOptions.hidden[<group>] = true). Outside Edit
-- Mode ("Rahmen verschieben") every handle shows as before: there the panel with the switches
-- is not on screen.
local G = {}
ns.MoverGroups = G
local Mover = ns.Mover

-- key, label, patterns of the mover ids (the first group that matches wins; the last takes the rest).
G.LIST = {
    { key = "unit", label = "Unitframes", "^Unit_" },
    { key = "cast", label = "Zauberleisten", "^CastBar_" },
    { key = "bars", label = "Aktionsleisten", "^ActionBar" },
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
function G.Filtering() return filter end

Mover.Hides = function(id) return filter and hidden()[G.Of(id)] == true end
