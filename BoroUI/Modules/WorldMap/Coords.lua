local _, ns = ...
local L = ns.L

-- Coordinate line at the lower edge of the world map (player and pointer). The pointer's place is
-- computed from BoroUI's own mirror frame; nothing of the map is read. Refreshed every 0.1 s only
-- while the map is open.
local M = ns:GetModule("MapExtras")
local Theme = ns.Theme
local C = Theme.color

local P = M.AddPart({})
M.Coords = P

-- Settings: worldmap.coords, worldmap.coordDecimals.
local function cfg() return ns.Config:Get("worldmap") end

local DASH = "\226\128\147"
local FORMATS = { [0] = "%d, %d", [1] = "%.1f, %.1f", [2] = "%.2f, %.2f" }

-- "45.2, 61.8" from a map position (0 - 1), or the dash.
function P.Format(x, y)
    if type(x) ~= "number" or type(y) ~= "number" then return DASH end
    local d = tonumber(cfg().coordDecimals) or 1
    if d == 0 then return FORMATS[0]:format(math.floor(x * 100 + 0.5), math.floor(y * 100 + 0.5)) end
    return (FORMATS[d] or FORMATS[1]):format(x * 100, y * 100)
end

-- The player's place on `mapID` (0 - 1), or nil.
function P.Player(mapID)
    if not (mapID and C_Map and C_Map.GetPlayerMapPosition) then return end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not ok or not pos or not pos.GetXY then return end
    local x, y = pos:GetXY()
    if not (ns.IsPlain(x) and ns.IsPlain(y)) then return end
    return x, y
end

-- The pointer's place on the shown map (0 - 1), nil while not over it.
function P.Cursor()
    local map, canvas = M.ShownMap()
    if not map then return end
    local o = M.LayerFor(map, canvas)
    if not o.clip:IsMouseOver() then return end
    local mirror = o.mirror
    local scale = mirror:GetEffectiveScale()
    local left, top, w, h = mirror:GetLeft(), mirror:GetTop(), mirror:GetWidth(), mirror:GetHeight()
    if not (scale and scale > 0 and left and top and w and w > 0 and h and h > 0) then return end
    local cx, cy = GetCursorPosition()
    local x, y = (cx / scale - left) / w, (top - cy / scale) / h
    if x < 0 or x > 1 or y < 0 or y > 1 then return end
    return x, y
end

local bars = setmetatable({}, { __mode = "k" })   -- overlay -> the line's frame
-- Also for the picture on the settings page, like P.Text.
function P.Make(parent)
    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(10, 20)
    b:SetPoint("BOTTOM", parent, "BOTTOM", 0, 6)
    b:EnableMouse(false)
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.82, ring = C.hairStrong,
        keepRing = true })
    b.text = Theme:Text(b, nil, C.inkSoft, "label")
    b.text:SetPoint("CENTER", 0, 0)
    return b
end
function P.Text(px, py, cx, cy)
    return L("Spieler") .. " " .. P.Format(px, py) .. "   " .. L("Maus") .. " " .. P.Format(cx, cy)
end
local function bar(o)
    local b = bars[o] or P.Make(o.clip)
    bars[o] = b
    return b
end
P.Bar = function(canvas)   -- tests
    local o = M.Layer(canvas)
    return o and bars[o]
end

-- A position as a whole number, one digit finer than shown (-1: none); the line is rebuilt only
-- when it changes.
local function grain(v, f) return type(v) == "number" and math.floor(v * f + 0.5) or -1 end
local handle, last
local q1, q2, q3, q4, qd
local function tick()
    local map, canvas, mapID = M.ShownMap()
    if not map then return end
    local b = bar(M.LayerFor(map, canvas))
    local px, py = P.Player(mapID)
    local cx, cy = P.Cursor()
    local d = tonumber(cfg().coordDecimals) or 1
    local f = 1000 * 10 ^ d
    local a1, a2, a3, a4 = grain(px, f), grain(py, f), grain(cx, f), grain(cy, f)
    if last and a1 == q1 and a2 == q2 and a3 == q3 and a4 == q4 and d == qd and b:IsShown() then return end
    q1, q2, q3, q4, qd = a1, a2, a3, a4, d
    local text = P.Text(px, py, cx, cy)
    if text == last and b:IsShown() then return end
    last = text
    b.text:SetText(text)
    b:SetWidth((b.text:GetStringWidth() or 150) + 20)
end
P.Tick = tick   -- tests

local function stop()
    if handle then ns.Scheduler:Cancel(handle) end
    handle, last = nil, nil
end

-- True while the addon OpenMap shows its own coordinates in the same place; then ours stay off.
local function openMapShows()
    local addon = rawget(_G, "OpenMap")
    local mod = type(addon) == "table" and type(addon.modules) == "table" and addon.modules.worldmap
    local theirs = type(mod) == "table" and type(mod.CoordsBar) == "function" and mod.CoordsBar()
    return type(theirs) == "table" and theirs:IsShown() == true
end
P.OpenMapShows = openMapShows

-- The addon UnrealWorld shows its own coordinates and keeps a button in the middle of the lower edge.
local function unrealWorld() return rawget(_G, "UnrealWorldAPI") ~= nil end
P.UnrealWorld = unrealWorld

-- Schedules the tick only while the map is open and the line is wanted.
local function update()
    local map, canvas = M.ShownMap()
    local on = map ~= nil and cfg().coords and not openMapShows() and not unrealWorld()
    local o = map and M.Layer(canvas)
    if not on then
        stop()
        if o and bars[o] then bars[o]:Hide() end
        return
    end
    local b = bar(M.LayerFor(map, canvas))
    b:SetFrameLevel(canvas:GetFrameLevel() + 2100)
    b:Show()
    last = nil
    tick()
    if not handle then handle = ns.Scheduler:Every(0.1, tick, P) end
end
P.Running = function() return handle ~= nil end   -- tests

P.Refresh = update
function P.Enable()
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("WorldMapOnHide", stop, P)
    end
end
