local _, ns = ...

-- Reads (never writes) Leatrix Maps' saved switches in LeaMapsDB, so a kind of symbol it shows is
-- not drawn twice. A kind shows when the switch for all points and the kind's own are both on;
-- nothing saved counts as shown.
local R = {}
ns.MapLeatrix = R

R.ALL = "ShowPointsOfInterest"
R.KEYS = { dungeon = "ShowDungeonIcons", raid = "ShowDungeonIcons", crossing = "ShowZoneCrossings",
    flight = "ShowFlightPoints", boat = "ShowBoatZeppTram", portal = "ShowPortals", spirit = "ShowSpiritHealers" }

local function loaded(name)
    local f = C_AddOns and C_AddOns.IsAddOnLoaded
    return type(f) == "function" and f(name) and true or false
end

-- "maps" (Leatrix Maps), "plus" (Leatrix Plus only) or nil.
function R.Which()
    if loaded("Leatrix_Maps") then return "maps" end
    if loaded("Leatrix_Plus") then return "plus" end
end

-- true / false from the switches, nil when none is saved.
function R.Setting(kind)
    local db = rawget(_G, "LeaMapsDB")
    if type(db) ~= "table" then return nil end
    local function read(key)
        local v = key and rawget(db, key)
        if v == "On" or v == true then return true end
        if v == "Off" or v == false then return false end
    end
    local all, one = read(R.ALL), read(R.KEYS[kind])
    if all == nil and one == nil then return nil end
    return all ~= false and one ~= false
end

-- Whether BoroUI leaves `kind` to Leatrix.
function R.Shows(kind)
    local o = ns.Config:Get("worldmap")
    if o.withLeatrix then return false end
    local which = R.Which()
    if not which then return false end
    if which == "plus" then return true end
    local s = R.Setting(kind)
    if s == nil then return true end
    return s
end
