local _, ns = ...

-- The settings window, the designers and the welcome assistant are a second addon, BoroUI_Options.
-- It is "LoadOnDemand": the game reads its files only when an addon asks for it, not at login.
-- Its files find BoroUI's tables through the global BoroUI_NS (Init.lua).
-- Rule: code in BoroUI reaches those windows only through the two functions here.
local NAME = "BoroUI_Options"
local loaded, told, waiting

-- Loads the options. True: they are there. False: they cannot be loaded (said once in the chat).
-- Nil: in combat; the first load waits, reading that many files would stall the fight.
function ns.LoadOptions()
    if loaded then return true end
    if InCombatLockdown() then return nil end
    local ok, reason = C_AddOns.LoadAddOn(NAME)
    if ok then
        loaded = true
        return true
    end
    if not told then
        told = true
        ns.Debug.Print(ns.L("BoroUI_Options ist nicht installiert oder ausgeschaltet (%s)."):format(tostring(reason)))
    end
    return false
end

local function runWaiting()
    local fn = waiting
    waiting = nil
    if fn then ns.WithOptions(fn) end
end

-- Runs fn with the options loaded: now, or after the fight when they still have to load (only
-- the last call waits). Returns what LoadOptions returns.
function ns.WithOptions(fn)
    local ok = ns.LoadOptions()
    if ok then
        fn()
    elseif ok == nil then
        waiting = fn
        ns.Debug.Print("Die Einstellungen öffnen sich nach dem Kampf.")
        ns.Combat:Defer(runWaiting)
    end
    return ok
end
