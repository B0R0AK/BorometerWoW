local _, ns = ...

-- Protected frames cannot be changed in combat. Defer queues the call until it ends.
local Combat = {}
ns.Combat = Combat

local queue, n = {}, 0
-- A function deferred without arguments waits once however often it is asked for in one fight
-- (performance review 03.12.2026: "lay out again" came with every roster or form event and ran
-- as often after the fight). Calls with arguments all wait, each with its own.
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
