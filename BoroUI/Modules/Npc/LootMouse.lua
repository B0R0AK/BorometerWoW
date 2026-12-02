local _, ns = ...

-- "Beutefenster an der Maus": Blizzard's own CVar lootUnderMouse as a switch on BoroUI's page
-- (LootFrameMixin:Open reads it: the window opens at the pointer instead of at its Edit Mode
-- place). Nothing is stored by BoroUI; the CVar is the setting. It is set outside of combat.
local M = {}
ns.LootMouse = M
M.CVAR = "lootUnderMouse"

function M.Get()
    return type(GetCVar) == "function" and GetCVar(M.CVAR) == "1"
end

function M.Set(on)
    if type(SetCVar) ~= "function" then return end
    ns.Combat:Defer(SetCVar, M.CVAR, on and "1" or "0")
end
