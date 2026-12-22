local _, ns = ...

-- Vehicle swap, like Blizzard's frames: while the player has a vehicle interface, the player
-- frame shows the vehicle and the pet frame shows the player. Clicks follow on their own: the
-- secure attribute "toggleForVehicle" (set when the frames are built) makes the button target
-- the swapped unit. Here only the shown unit and its events change, which is allowed in combat
-- lockdown (the time in combat when addons may not change secure frames).
local OF = ns.OwnFramesModule

local SWAP = { player = "vehicle", pet = "player" }

local function inVehicle()
    local v = UnitHasVehicleUI and UnitHasVehicleUI("player")
    return ns.IsPlain(v) and v == true
end

-- The aura containers of a frame follow its unit; in combat they skip that themselves.
local function containers(f)
    for _, fn in pairs({ OF.UpdateTint, OF.UpdateAuraElements, OF.UpdatePrivate,
        OF.DispelGlow and OF.DispelGlow.Refresh }) do
        ns.Debug.Guard("OwnFrames", fn, f)
    end
    if OF.UpdateBars then ns.Debug.Guard("OwnFrames", OF.UpdateBars, f, "other") end
end

-- Points the player and pet frame at the right units and redraws them when that changed.
function OF.SyncVehicle()
    if OF.IsPreview and OF.IsPreview() then return end
    local on = inVehicle()
    for key, swapped in pairs(SWAP) do
        local f = OF.GetFrame(key)
        local unit = f and f.def and (on and swapped or f.def.unit)
        if unit and f.unit ~= unit then
            f.unit = unit
            OF.WatchUnit(f, unit)
            OF.UpdateAll(f)
            -- In combat they stay on the old unit: once more after it.
            if InCombatLockdown() then ns.Combat:Defer(containers, f) else containers(f) end
        end
    end
end

-- Only the player's own vehicle events.
local watch = CreateFrame("Frame")
watch:RegisterUnitEvent("UNIT_ENTERED_VEHICLE", "player")
watch:RegisterUnitEvent("UNIT_EXITED_VEHICLE", "player")
watch:SetScript("OnEvent", function(_, _, unit)
    if unit == "player" then OF.SyncVehicle() end
end)
OF._vehicleWatch = watch  -- tests
ns.Events:Register("PLAYER_ENTERING_WORLD", watch, function() OF.SyncVehicle() end)
