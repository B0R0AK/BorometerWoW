local _, ns = ...

-- Protected frames cannot be changed in combat. Defer queues the call until it ends.
local Combat = {}
ns.Combat = Combat

local queue, n = {}, 0
-- A function deferred without arguments waits once however often it is asked for in one fight.
local waiting = {}

function Combat:Defer(fn, ...)
    if not InCombatLockdown() then
        fn(...)
        return
    end
    local nargs = select("#", ...)
    if nargs == 0 then
        if waiting[fn] then return end
        waiting[fn] = true
    end
    n = n + 1
    queue[n] = { fn = fn, nargs = nargs, ... }
end

function Combat:Pending()
    return n
end

ns.Events:Register("PLAYER_REGEN_ENABLED", Combat, function()
    local run, count = queue, n
    queue, n = {}, 0
    wipe(waiting)
    for i = 1, count do
        local job = run[i]
        ns.Debug.Guard("Combat:Defer", job.fn, unpack(job, 1, job.nargs))
    end
end)

-- Opens the world map without "taint" (the mark the game puts on everything addon code touches).
-- Showing the map from addon code builds its quest pins tainted, and Blizzard then blocks them in
-- combat. C_Map.OpenWorldMap only asks the client; Blizzard's own code opens the map.
function ns.OpenMap(mapID)
    if InCombatLockdown() then return false end
    local open = C_Map and C_Map.OpenWorldMap
    if type(open) ~= "function" then return false end
    if mapID == nil and C_Map.GetBestMapForUnit then mapID = C_Map.GetBestMapForUnit("player") end
    if type(mapID) ~= "number" or not ns.IsPlain(mapID) then return false end
    return (pcall(open, mapID))
end
