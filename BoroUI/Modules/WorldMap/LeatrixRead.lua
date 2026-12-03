local _, ns = ...

-- Whether Leatrix already shows a kind of map symbol (wish 02.12.2026: "Dungeoneingänge/
-- Raideingänge Gebietsdurchgänge von Leatrix Maps in BoroUI", BoroUI's own and without Leatrix'
-- data). Leatrix Maps draws dungeon and raid entrances and zone crossings from its own,
-- hand-placed table; BoroUI never copies that table into its files. Here it only reads Leatrix' saved
-- switches (the global LeaMapsDB, values "On" / "Off"), never writes them, so a kind Leatrix
-- shows is not drawn twice.
-- The key names are those of the player's own copy (read 03.12.2026): one switch for all points
-- and one per kind. Leatrix shows a kind when both are "On"; one of them "Off" means it does not;
-- neither saved (nothing saved yet, another build) means it is taken to show it, as before.
-- Leatrix Plus has no such switches BoroUI knows of; with it loaded BoroUI stays out as before.
-- The page's switch "Auch mit Leatrix zeigen" (worldmap.withLeatrix) lets BoroUI draw anyway.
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

-- true / false from Leatrix Maps' switches, nil when none of the candidates is saved.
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

-- Whether BoroUI leaves `kind` ("dungeon" | "raid" | "crossing") to Leatrix.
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
