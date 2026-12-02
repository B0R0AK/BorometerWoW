local _, ns = ...
local L = ns.L

-- Waypoints by command (Paket 1, 02.12.2026): /boro way x y (the zone you stand in),
-- /boro way <zone name or map ID> x y, /boro way clear; the short /way only while no other addon
-- has it. Blizzard's own map pin is used (one waypoint, the arrow of super tracking); nothing is
-- drawn or stored by BoroUI. Read in Forever's sources (1.60.1):
--   * C_Map.CanSetUserWaypointOnMap(mapID), C_Map.SetUserWaypoint(UiMapPoint), ClearUserWaypoint,
--     HasUserWaypoint (MapDocumentation.lua); UiMapPoint.CreateFromCoordinates
--     (Blizzard_ObjectAPI/Mainline/UiMapPoint.lua); C_SuperTrack.SetSuperTrackedUserWaypoint.
--     Blizzard's own callers: WaypointLocationDataProvider.lua (Ctrl+click on the map) and the
--     "worldmap" hyperlink handler.
--   * the game rule Enum.GameRule.WorldMapTrackingPinDisabled removes Blizzard's pin button and its
--     click handler (Blizzard_WorldMap.lua, AddOverlayFrames); with it active BoroUI sets none either.
--   * slash commands: ChatFrameUtil.ImportAllListsToHash runs before every command, so a command
--     registered at login is found; hash_SlashCmdList keeps an entry until /reload.
-- Zone names come from the client (C_Map.GetMapChildrenInfo), no table of BoroUI's own.
local W = {}
ns.Waypoint = W

local function cfg() return ns.Config:Get("worldmap") end
local function say(text, ...) ns.Debug.Print(L(text):format(...)) end

-- "45.2" or "45,2" (German keyboard) or "45.2," -> 45.2
local function number(token)
    if not token then return end
    token = token:gsub(",$", ""):gsub(",", ".")
    if not token:match("^%d+%.?%d*$") then return end
    return tonumber(token)
end

-- msg -> map reference (nil: where the player stands; a number: map ID; else a name), x, y (0 - 1).
-- nil when the text holds no two coordinates between 0 and 100.
function W.Parse(msg)
    local tokens = {}
    for t in tostring(msg or ""):gmatch("%S+") do tokens[#tokens + 1] = t end
    local n = #tokens
    local x, y = number(tokens[n - 1]), number(tokens[n])
    if not x or not y or x > 100 or y > 100 then return end
    local ref
    if n > 2 then
        ref = table.concat(tokens, " ", 1, n - 2):gsub("^#", "")
        if ref:match("^%d+$") then ref = tonumber(ref) end
    end
    return ref, x / 100, y / 100
end

local function mapName(mapID)
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name or tostring(mapID)
end
W.MapName = mapName

-- All maps the client lists under the world of the player, once per session: lower name -> list.
local index
local function names()
    if index then return index end
    index = {}
    if not (C_Map and C_Map.GetMapChildrenInfo and C_Map.GetMapInfo) then return index end
    local root = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        or (C_Map.GetFallbackWorldMapID and C_Map.GetFallbackWorldMapID())
    for _ = 1, 10 do
        local info = root and C_Map.GetMapInfo(root)
        if not info or not info.parentMapID or info.parentMapID == 0 then break end
        root = info.parentMapID
    end
    if not root then return index end
    for _, info in ipairs(C_Map.GetMapChildrenInfo(root, nil, true) or {}) do
        if type(info.name) == "string" and info.name ~= "" then
            local key = info.name:lower()
            index[key] = index[key] or {}
            table.insert(index[key], info)
        end
    end
    return index
end
function W.ForgetNames() index = nil end   -- tests

-- A zone before any other kind of map of the same name.
local function best(list)
    local zone = Enum.UIMapType and Enum.UIMapType.Zone or 3
    for _, info in ipairs(list) do if info.mapType == zone then return info end end
    return list[1]
end

-- name -> mapID, or nil and the names that fit (several) or nothing (none).
function W.FindMap(name)
    local want = tostring(name):lower()
    local idx = names()
    if idx[want] then return best(idx[want]).mapID end
    local hits, shown = {}, {}
    for key, list in pairs(idx) do
        if key:find(want, 1, true) then
            hits[#hits + 1] = best(list)
            shown[#shown + 1] = hits[#hits].name
        end
    end
    if #hits == 1 then return hits[1].mapID end
    table.sort(shown)
    return nil, shown
end

local function ruleForbids()
    local rule = Enum.GameRule and Enum.GameRule.WorldMapTrackingPinDisabled
    return rule ~= nil and C_GameRules and C_GameRules.IsGameRuleActive and C_GameRules.IsGameRuleActive(rule) and true or false
end

-- Sets Blizzard's waypoint. "ok" | "api" (the client has no map pins) | "rule" (a game rule
-- forbids them) | "nomap" (not on this map) | "failed" (the client refused).
function W.Set(mapID, x, y)
    if not (C_Map and C_Map.SetUserWaypoint and C_Map.CanSetUserWaypointOnMap and UiMapPoint
        and UiMapPoint.CreateFromCoordinates) then return "api" end
    if ruleForbids() then return "rule" end
    if not C_Map.CanSetUserWaypointOnMap(mapID) then return "nomap" end
    local ok, set = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(mapID, x, y))
    if not ok or set == false then return "failed" end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    return "ok"
end

function W.Clear()
    if not (C_Map and C_Map.ClearUserWaypoint) then return "api" end
    if C_Map.HasUserWaypoint and not C_Map.HasUserWaypoint() then return "none" end
    C_Map.ClearUserWaypoint()
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false)
    end
    return "ok"
end

local REPLY = {
    api = "Wegpunkt: dieser Client kennt keine Kartenmarkierung.",
    rule = "Wegpunkt: in diesem Spielmodus hat Blizzard die Kartenmarkierung abgeschaltet.",
    nomap = "Wegpunkt: auf der Karte „%s“ nicht möglich.",
    failed = "Wegpunkt: das Spiel hat die Markierung auf „%s“ abgelehnt.",
}

-- Sets a waypoint and says what happened (also used by the notes).
function W.Go(mapID, x, y)
    local state = W.Set(mapID, x, y)
    local name = mapName(mapID)
    if state == "ok" then
        say("Wegpunkt gesetzt: %s %.1f, %.1f", name, x * 100, y * 100)
    else
        say(REPLY[state], name)
    end
    return state
end

function W.Command(msg)
    msg = strtrim(msg or "")
    local word = msg:lower()
    if word == "clear" or word == "off" or word == "weg" then
        local state = W.Clear()
        say(state == "ok" and "Wegpunkt entfernt." or state == "none" and "Es ist kein Wegpunkt gesetzt." or REPLY.api)
        return state
    end
    local ref, x, y = W.Parse(msg)
    if not x then
        say("Wegpunkt: /boro way x y (Gebiet, in dem du stehst), /boro way <Gebiet oder Karten-ID> x y, /boro way clear")
        return "usage"
    end
    local mapID
    if type(ref) == "number" then
        mapID = ref
    elseif ref then
        local found, several = W.FindMap(ref)
        if not found then
            if several and #several > 0 then
                say("Wegpunkt: „%s“ passt auf mehrere Gebiete: %s", ref, table.concat(several, ", ", 1, math.min(6, #several)))
                return "several"
            end
            say("Wegpunkt: Gebiet „%s“ nicht gefunden.", ref)
            return "unknown"
        end
        mapID = found
    else
        mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        if not mapID then
            say("Wegpunkt: für deinen Standort gibt es keine Karte.")
            return "nowhere"
        end
    end
    return W.Go(mapID, x, y)
end

-- The short command /way: only while no other addon has registered it (looked up at login, when
-- all addons are loaded), and only while the setting is on.
local scanned   -- the globals are walked once per session
local function taken()
    local hash = rawget(_G, "hash_SlashCmdList")
    if type(hash) == "table" and hash["/WAY"] ~= nil then return true end
    if scanned == nil then
        scanned = false
        for k, v in pairs(_G) do
            if type(k) == "string" and type(v) == "string" and k:find("^SLASH_") and v:lower() == "/way" then
                scanned = true
                break
            end
        end
    end
    return scanned
end

local short = "off"   -- off | on | taken
function W.ShortState() return short == "on" and not cfg().wayShort and "off" or short end
function W.ForgetShort() scanned, short = nil, "off" end   -- tests
function W.ClaimShort()
    if short == "on" then return short end
    if not cfg().wayShort then short = "off" return short end
    if taken() then short = "taken" return short end
    SLASH_BOROUIWAY1 = "/way"
    SlashCmdList.BOROUIWAY = function(msg)
        if not cfg().wayShort then
            say("Der kurze Befehl /way ist ausgeschaltet (Seite „Weltkarte“); /boro way geht weiter.")
            return
        end
        W.Command(msg)
    end
    short = "on"
    return short
end

local M = ns:GetModule("MapExtras")
M.AddPart({ Enable = W.ClaimShort, Apply = W.ClaimShort })
