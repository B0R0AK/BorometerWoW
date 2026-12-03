local _, ns = ...

-- Leatrix Maps as the source of the map symbols (wish 03.12.2026: its licence allows no copy of
-- its data, so the addon itself stays installed and draws the dungeon and raid entrances and the
-- zone crossings; everything else it does is switched off, BoroUI does those things itself).
-- BoroUI never does this by itself: only the button on the page "Weltkarte", with a second click.
--
-- The addon has no function for this from outside. It keeps its switches in the global saved
-- table LeaMapsDB ("On" / "Off") and writes its working copy back over that table when the
-- interface unloads. So BoroUI writes at that very moment, after the addon: the button registers
-- PLAYER_LOGOUT on a new frame (registered after the addon's own, so called after it) and reloads
-- the interface. No list of the addon's switches is kept here: every switch found "On" in its
-- table goes "Off", except the few named in KEEP. After the reload BoroUI looks whether it held
-- and says so in the chat.
local Setup = {}
ns.MapLeatrixSetup = Setup

-- All points, entrances, crossings, and also those in areas not yet discovered.
Setup.KEEP = { ShowPointsOfInterest = true, ShowDungeonIcons = true, ShowZoneCrossings = true,
    ShowUndiscoveredPoi = true }
-- Left as the player has them (03.12.2026: "dürfen an bleiben"): flight points, boats, zeppelins
-- and trams, portals, spirit healers.
Setup.LEAVE = { ShowFlightPoints = true, ShowBoatZeppTram = true, ShowPortals = true, ShowSpiritHealers = true }

local function db()
    local t = rawget(_G, "LeaMapsDB")
    return type(t) == "table" and t or nil
end

function Setup.Available()
    return ns.MapLeatrix.Which() == "maps" and db() ~= nil
end

-- What would change: { [key] = "On" | "Off" }, and how many.
function Setup.Plan()
    local t, plan, n = db(), {}, 0
    if not t then return plan, 0 end
    for key, v in pairs(t) do
        if type(key) == "string" and v == "On" and not Setup.KEEP[key] and not Setup.LEAVE[key] then
            plan[key] = "Off"
            n = n + 1
        end
    end
    for key in pairs(Setup.KEEP) do
        if rawget(t, key) ~= "On" then
            plan[key] = "On"
            n = n + 1
        end
    end
    return plan, n
end

local function write()
    local t = db()
    if not t then return end
    local plan = Setup.Plan()
    for key, v in pairs(plan) do t[key] = v end
end
Setup._write = write   -- tests

local frame
-- The button's second click. Returns false and the reason when it cannot run.
function Setup.Apply()
    if not Setup.Available() then return false, "missing" end
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    BorometerDB = BorometerDB or {}
    BorometerDB.leatrixSetup = { pending = true }
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function() ns.Debug.Guard("LeatrixSetup", write) end)
    end
    frame:RegisterEvent("PLAYER_LOGOUT")
    ReloadUI()
    return true
end

-- After the reload: did it hold?
function Setup.Check()
    local mark = BorometerDB and BorometerDB.leatrixSetup
    if type(mark) ~= "table" or not mark.pending then return end
    BorometerDB.leatrixSetup = nil
    local L, P = ns.L, ns.Debug.Print
    if not Setup.Available() then return end
    local _, left = Setup.Plan()
    if left == 0 then
        P(L("Leatrix Maps zeigt jetzt nur noch seine Kartensymbole."))
    else
        P(L("Leatrix Maps hat die Umstellung nicht übernommen (%d Schalter offen). Bitte dort selbst abschalten: /ltm")
            :format(left))
    end
end

ns.Events:Register("PLAYER_ENTERING_WORLD", Setup, function()
    ns.Events:Unregister("PLAYER_ENTERING_WORLD", Setup)
    Setup.Check()
end)
