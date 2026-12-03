local _, ns = ...

-- "Beutefenster an der Maus": Blizzard's own CVar lootUnderMouse as a switch on BoroUI's page.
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
