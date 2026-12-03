local _, ns = ...
local L = ns.L

-- Known places on the world map (03.12.2026): dungeon and raid entrances, zone crossings, flight
-- points, boats / zeppelins / trams, portals and spirit healers of the old world, which WoW
-- Forever's client does not know itself (C_EncounterJournal.GetDungeonEntrancesForMap stays empty
-- there, and the game has no data for paths between zones). The table of places is at the end of
-- this file; it is used with its author's permission and belongs to this file (do not move it
-- into a file of its own). The symbols are BoroUI's own: a quiet round plate with the kind's sign
-- in BoroUI's ink.
--   dungeon, raid: the game's map atlases "Dungeon" / "Raid" without colour
--   crossing: a drawn chevron turned like the path; a click opens the zone it leads to
--   flight point: the game's atlas "TaxiNode_Neutral" without colour
--   boat, zeppelin, tram: a drawn boat (hull and sail); a click opens the destination
--   portal: a drawn diamond; a click opens the destination
--   spirit healer: a small drawn cross
-- Switches: the page's switches (dungeons, raids, neighbours, travel, spirit healers). Flight
-- points, boats and portals of the other faction are left out. While Leatrix Maps is loaded and
-- shows a kind itself, BoroUI leaves that kind out (LeatrixRead.lua). A map with known crossings
-- gets no border signs from MapExtras.lua.
-- On the map like the entrance marks of MapExtras.lua: buttons on BoroUI's overlay, each on its
-- 1 px anchor in BoroUI's mirror frame inside the canvas. No pin, no data provider, no hook.
local M = ns:GetModule("MapExtras")
local Theme = ns.Theme
local C = Theme.color

local P = M.AddPart({})
ns.MapPlaces = P

local ANCHORS = 800   -- after signs (1+), entrances (100+), notes (300+) and own points (600+)
-- code -> kind, size of the mark, text of the kind
local KINDS = {
    d = { "dungeon", 20, "Dungeoneingang" }, r = { "raid", 20, "Raideingang" },
    b = { "both", 20, "Dungeons und Raids" }, c = { "crossing", 20, "Gebietsübergang" },
    f = { "flight", 16, "Flugpunkt" }, t = { "boat", 18, "Reiseverbindung" },
    p = { "portal", 16, "Portal" }, s = { "spirit", 12, "Geistheiler" },
}
P.KINDS = KINDS

local function cfg() return ns.Config:Get("worldmap") end

local faction
local function own(fac)
    if fac == nil or fac == "N" then return true end
    if faction == nil then
        local f = UnitFactionGroup and UnitFactionGroup("player")
        faction = f == "Alliance" and "A" or f == "Horde" and "H" or false
    end
    return not faction or fac == faction
end

-- Whether a kind is drawn now.
local function wanted(kind)
    local o, R = cfg(), ns.MapLeatrix
    if kind == "both" then
        return (o.dungeons and not R.Shows("dungeon")) or (o.raids and not R.Shows("raid"))
    end
    local on
    if kind == "raid" then on = o.raids
    elseif kind == "dungeon" then on = o.dungeons
    elseif kind == "crossing" then on = o.neighbors
    elseif kind == "spirit" then on = o.spirits
    else on = o.travel end
    return on and not R.Shows(kind)
end
P.Wanted = wanted

function P.List(mapID) return P.DATA[mapID] or {} end

-- MapExtras.lua asks: a map with known crossings needs no border signs.
function P.ReplacesSigns(mapID)
    for _, r in ipairs(P.List(mapID)) do
        if r[1] == "c" then return true end
    end
    return false
end

function P.Count(mapID)
    return #P.List(mapID)
end

-- The zone a row leads to, and the name shown for the row.
local function targetOf(r)
    local k = r[1]
    if k == "c" then return r[5] end
    if k == "t" or k == "p" then return r[6] end
end
local function nameOf(r)
    local k = r[1]
    if k == "s" then return L("Geistheiler") end
    if k == "c" then
        local n = r[5] and ns.Waypoint and ns.Waypoint.MapName(r[5])
        return (type(n) == "string" and n ~= "" and n) or r[4]
    end
    return r[4]
end

local function paint(b, hover)
    b.plate:SetRing(hover and C.ctlEdgeHi or C.hairStrong)
    local c = hover and C.inkHi or C.inkSoft
    b.icon:SetVertexColor(c[1], c[2], c[3], 1)
    for _, s in ipairs(b.strokes) do s:SetVertexColor(c[1], c[2], c[3], 1) end
end

local function tooltip(self)
    paint(self, true)
    local r = self.row
    if not r then return end
    local kind = KINDS[r[1]]
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(nameOf(r) or L(kind[3]), C.text[1], C.text[2], C.text[3], 1, true)
    if r[1] ~= "s" then GameTooltip:AddLine(L(kind[3]), C.dim[1], C.dim[2], C.dim[3]) end
    if r[1] == "d" or r[1] == "r" or r[1] == "b" then
        if r[1] == "b" and r[7] then GameTooltip:AddLine(r[7], C.inkSoft[1], C.inkSoft[2], C.inkSoft[3], true) end
        local lo, hi = r[5], r[6]
        if lo and hi then
            GameTooltip:AddLine(lo == hi and L("Stufe %d"):format(lo) or L("Stufe %d bis %d"):format(lo, hi),
                C.dim[1], C.dim[2], C.dim[3])
        end
    end
    local target = targetOf(r)
    if target and ns.Waypoint then
        GameTooltip:AddLine(L("Klick öffnet %s"):format(ns.Waypoint.MapName(target) or ""), C.dim[1], C.dim[2], C.dim[3], true)
    end
    GameTooltip:Show()
end

-- Marks like MapExtras.lua's entrance marks: made once per number, as children of the overlay.
local marks = {}
local function mark(i, parent)
    local b = marks[i]
    if not b then
        b = CreateFrame("Button", nil, parent)
        b.plate = Theme:Plate(b, { radius = Theme.radius.surface, fill = C.pitch, alpha = 0.82, ring = C.hairStrong,
            keepRing = true })
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("CENTER")
        if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
        b.strokes = {}
        for n = 1, 4 do
            local t = b:CreateTexture(nil, "OVERLAY")
            t:SetTexture(Theme.bar)
            if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
            if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
            b.strokes[n] = t
        end
        b.label = Theme:Text(b, nil, C.inkSoft, "hint")
        b.label:SetPoint("TOP", b, "BOTTOM", 0, -1)
        b:SetScript("OnEnter", tooltip)
        b:SetScript("OnLeave", function(self)
            paint(self, false)
            GameTooltip:Hide()
        end)
        b:SetScript("OnClick", function(self)
            local target = self.row and targetOf(self.row)
            if target then M.OpenZone(target) end
        end)
        marks[i] = b
    end
    if b:GetParent() ~= parent then b:SetParent(parent) end
    return b
end

-- One stroke: length, middle (dx, dy from the mark's middle, y up) and turn in radians.
local function stroke(b, n, len, dx, dy, turn)
    local t = b.strokes[n]
    t:SetSize(len, 1.6)
    t:ClearAllPoints()
    t:SetPoint("CENTER", b, "CENTER", dx, dy)
    t:SetRotation(turn)
    t:Show()
end

-- A chevron ">" turned to `dir` (radians on the screen, 0 = right): strokes n and n + 1.
local function chevron(b, n, size, dir, dx, dy)
    local q, d = math.rad(45), size * 0.12
    local s, c = math.sin(dir), math.cos(dir)
    stroke(b, n, size * 0.36, (dx or 0) - d * s, (dy or 0) + d * c, dir - q)
    stroke(b, n + 1, size * 0.36, (dx or 0) + d * s, (dy or 0) - d * c, dir + q)
end

local function dress(b, r)
    local kind = KINDS[r[1]]
    local size = kind[2]
    b:SetSize(size, size)
    b.icon:Hide()
    b.label:Hide()
    for _, s in ipairs(b.strokes) do s:Hide() end
    local k = r[1]
    if k == "d" or k == "r" or k == "b" or k == "f" then
        b.icon:SetSize(size - 6, size - 6)
        b.icon:SetAtlas(k == "d" and "Dungeon" or k == "f" and "TaxiNode_Neutral" or "Raid")
        b.icon:Show()
        if k ~= "f" and cfg().entranceNames and r[4] then
            b.label:SetText(r[4])
            M.Ink(b.label, Theme.body, Theme.fs.xs, true)
            b.label:Show()
        end
    elseif k == "c" then
        -- The row's turn counts from "up" (0), BoroUI's chevron from the right.
        chevron(b, 1, size, (r[6] or 0) + math.pi / 2)
    elseif k == "t" then
        -- A boat: the hull, and a sail above it.
        stroke(b, 1, size * 0.5, 0, -size * 0.16, 0)
        chevron(b, 2, size * 0.8, math.pi / 2, 0, size * 0.1)
    elseif k == "p" then
        -- A diamond: two chevrons back to back.
        chevron(b, 1, size * 0.8, 0, size * 0.08, 0)
        chevron(b, 3, size * 0.8, math.pi, -size * 0.08, 0)
    else
        -- A small cross.
        stroke(b, 1, size * 0.5, 0, 0, 0)
        stroke(b, 2, size * 0.5, 0, 0, math.pi / 2)
    end
    paint(b, false)
end

-- A journal entrance of the game at the same place is drawn by MapExtras.lua already.
local function inJournal(mapID, r, x, y)
    if r[1] ~= "d" and r[1] ~= "r" and r[1] ~= "b" then return false end
    for _, e in ipairs(M.Entrances(mapID)) do
        if math.abs((e.x or -1) - x) < 0.02 and math.abs((e.y or -1) - y) < 0.02 then return true end
    end
    return false
end

local shown = {}   -- row -> its mark, while drawn
function P.Button(row) return shown[row] end

local function draw()
    for _, b in ipairs(marks) do
        b:Hide()
        b.row = nil
    end
    wipe(shown)
    local map, canvas, mapID, w, h = M.ShownMap()
    if not map then return end
    local o
    local level = canvas:GetFrameLevel() + 2001
    local i = 0
    for _, r in ipairs(P.List(mapID)) do
        local kind = KINDS[r[1]]
        local x, y = r[2] / 100, r[3] / 100
        local fac = (r[1] == "f" or r[1] == "t" or r[1] == "p") and r[5] or nil
        if kind and wanted(kind[1]) and own(fac) and not inJournal(mapID, r, x, y) then
            o = o or M.LayerFor(map, canvas)
            i = i + 1
            local b = mark(i, o.clip)
            b.row = r
            dress(b, r)
            M.Place(b, o, ANCHORS + i, x, y, w, h, level)
            shown[r] = b
        end
    end
end
P.Draw = draw
function P.Refresh() draw() end
function P.Apply() draw() end

-- The places: [uiMapID] = rows. A row starts with its kind and its place in percent of the map:
--   d, r: name, level from, level to           b: name, level from, level to, what is inside
--   c: name of the zone, its uiMapID, turn of the path (radians, 0 = up, counter-clockwise)
--   f, t, p: name, faction (A, H, N), uiMapID of the destination        s: nothing more
P.DATA = {
    [1411] = {
        { "t", 50.5, 12.7, "Zeppelin to Grom'gol, Stranglethorn", "H", 1434 },
        { "t", 51, 13.9, "Zeppelin to Undercity, Tirisfal", "H", 1420 },
        { "s", 44.2, 69.4 },
        { "s", 47, 17.5 },
        { "s", 53.5, 44.5 },
        { "s", 57.5, 73.2 },
        { "c", 35.1, 42.4, "The Barrens", 1413, 1.5 },
        { "c", 45.5, 12.3, "Orgrimmar", 1454, 0 },
    },
    [1412] = {
        { "s", 42.6, 78 },
        { "s", 46.5, 55.5 },
        { "c", 64.9, 64, "The Barrens", 1413, 4.8 },
        { "c", 38.4, 40.8, "Thunder Bluff", 1456, 0.7 },
        { "c", 39.5, 29.4, "Thunder Bluff", 1456, 3.7 },
        { "c", 42.3, 29.8, "Thunder Bluff", 1456, 2.8 },
        { "c", 35.5, 36, "Thunder Bluff", 1456, 4.3 },
        { "t", 34.3, 26.1, "Zeppelin to Zephras Isle", "H", 2521 },
    },
    [1413] = {
        { "d", 46, 36.4, "Wailing Caverns", 17, 24 },
        { "d", 42.9, 90.2, "Razorfen Kraul", 29, 38 },
        { "d", 49, 93.9, "Razorfen Downs", 37, 46 },
        { "f", 44.5, 59.1, "Camp Taurajo, The Barrens", "H", nil },
        { "f", 51.5, 30.4, "Crossroads, The Barrens", "H", nil },
        { "f", 63.1, 37.1, "Ratchet, The Barrens", "N", nil },
        { "t", 63.8, 38.8, "Boat to Booty Bay, Stranglethorn", "N", 1434 },
        { "s", 45.2, 61 },
        { "s", 50.7, 32.5 },
        { "s", 60.2, 39.8 },
        { "c", 41.2, 58.6, "Mulgore", 1412, 1.6 },
        { "c", 49.8, 78.4, "Dustwallow Marsh", 1445, 4.7 },
        { "c", 44.1, 91.5, "Thousand Needles", 1441, 3 },
        { "c", 36.3, 27.5, "Stonetalon Mountains", 1442, 1.5 },
        { "c", 48.8, 7.1, "Ashenvale", 1440, 0 },
        { "c", 62.6, 19.2, "Durotar", 1411, 4.6 },
    },
    [1416] = {
        { "t", 12.8, 51.2, "Boat to Zephras Isle", "A", 2521 },
        { "c", 80.7, 34.2, "Western Plaguelands", 1422, 0 },
        { "c", 51.8, 68.8, "Hillsbrad Foothills", 1424, 3 },
        { "c", 81.7, 77.5, "Hillsbrad Foothills", 1424, 2.2 },
        { "p", 12, 56.2, "Portal to Stormwind", "A", 1453 },
        { "d", 8.5, 59.3, "City of Dalaran", 28, 33 },
    },
    [1417] = {
        { "f", 45.8, 46.1, "Refuge Pointe, Arathi", "A", nil },
        { "f", 73.1, 32.6, "Hammerfall, Arathi", "H", nil },
        { "s", 48.7, 55.5 },
        { "c", 45.4, 88.9, "Wetlands", 1437, 3.2 },
        { "c", 20.9, 30.6, "Hillsbrad Foothills", 1424, 1 },
        { "c", 29.6, 67.5, "Faldir's Cove", 1417, 1.9 },
    },
    [1418] = {
        { "d", 44.6, 12.1, "Uldaman", 41, 51 },
        { "f", 4.1, 44.9, "Kargath, Badlands", "H", nil },
        { "s", 8.2, 55.5 },
        { "s", 56.9, 24.5 },
        { "c", 51.1, 14.8, "Loch Modan", 1432, 0.8 },
        { "c", 5.3, 61.1, "Searing Gorge", 1427, 1.5 },
        { "c", 54.8, 92.5, "Riverglades", 2548, 3.1 },
    },
    [1419] = {
        { "f", 65.5, 24.4, "Nethergarde Keep, Blasted Lands", "A", nil },
        { "s", 51, 12.2 },
        { "c", 52.2, 10.7, "Swamp of Sorrows", 1435, 0 },
    },
    [1420] = {
        { "d", 82.6, 33.8, "Scarlet Monastery", 34, 45 },
        { "t", 61.9, 58.9, "Zeppelin to Grom'gol, Stranglethorn", "H", 1434 },
        { "t", 60.6, 58.9, "Zeppelin to Orgrimmar, Durotar", "H", 1411 },
        { "s", 31.2, 64.8 },
        { "s", 56.2, 49.4 },
        { "s", 79, 40.8 },
        { "s", 82, 69.5 },
        { "c", 83.4, 70.6, "Western Plaguelands", 1422, 4.7 },
        { "c", 61.9, 65, "Undercity", 1458, 3 },
        { "c", 54.9, 72.7, "Silverpine Forest", 1421, 3 },
    },
    [1421] = {
        { "d", 44.8, 67.8, "Shadowfang Keep", 22, 30 },
        { "f", 45.6, 42.4, "The Sepulcher, Silverpine Forest", "H", nil },
        { "s", 44.2, 41.5 },
        { "c", 66.3, 79.8, "Hillsbrad Foothills", 1424, 4.3 },
        { "c", 67.7, 5, "Tirisfal Glades", 1420, 5.7 },
    },
    [1422] = {
        { "d", 69.7, 73.2, "Scholomance", 58, 60 },
        { "f", 42.9, 85, "Chillwind Camp, Western Plaguelands", "A", nil },
        { "s", 45.5, 85.5 },
        { "s", 65.5, 74.6 },
        { "c", 44.1, 87.1, "Alterac Mountains", 1416, 3 },
        { "c", 28.6, 57.5, "Tirisfal Glades", 1420, 1.6 },
        { "c", 69.7, 50.3, "Eastern Plaguelands", 1423, 4.7 },
        { "c", 65.3, 86.4, "The Hinterlands", 1425, 3 },
    },
    [1423] = {
        { "d", 27.8, 11.6, "Stratholme (Main Gate)", 58, 60 },
        { "d", 43.6, 19.5, "Stratholme (Service Gate)", 58, 60 },
        { "r", 33.7, 20.7, "Naxxramas", 60, 60 },
        { "f", 71.7, 49.6, "Light's Hope Chapel, Eastern Plaguelands", "A", nil },
        { "f", 70.4, 47.6, "Light's Hope Chapel, Eastern Plaguelands", "H", nil },
        { "s", 38.2, 70.5 },
        { "s", 39, 92.5 },
        { "s", 47.2, 44.4 },
        { "s", 80, 64.5 },
        { "s", 96.5, 91.5 },
        { "c", 11.8, 61.5, "Western Plaguelands", 1422, 1.6 },
    },
    [1424] = {
        { "f", 49.4, 52.1, "Southshore, Hillsbrad", "A", nil },
        { "f", 60.2, 18.8, "Tarren Mill, Hillsbrad", "H", nil },
        { "s", 51.6, 52.5 },
        { "s", 63.5, 19.5 },
        { "c", 84.6, 31.8, "The Hinterlands", 1425, 5.4 },
        { "c", 54.8, 11.3, "Alterac Mountains", 1416, 0 },
        { "c", 13.7, 46.2, "Silverpine Forest", 1421, 1.5 },
        { "c", 81, 56.1, "Arathi Highlands", 1417, 4.1 },
        { "c", 75.5, 24.6, "Alterac Mountains", 1416, 0 },
        { "t", 50.7, 70.4, "Boat to Auberdine, Darkshore and onto Menethil Harbor, Wetlands", "A", 1439 },
    },
    [1425] = {
        { "f", 11.1, 46.1, "Aerie Peak, The Hinterlands", "A", nil },
        { "f", 81.7, 81.9, "Revantusk Village, The Hinterlands", "H", nil },
        { "s", 16.8, 44.6 },
        { "s", 60.5, 38.6 },
        { "s", 62, 26.8 },
        { "s", 72.6, 68 },
        { "c", 24.1, 30.4, "Western Plaguelands", 1422, 0 },
        { "c", 6.4, 61.5, "Hillsbrad Foothills", 1424, 2.3 },
        { "c", 70.6, 63.7, "The Overlook Cliffs", 1425, 4.1 },
        { "c", 76.9, 61, "The Hinterlands", 1425, 1.8 },
    },
    [1426] = {
        { "d", 24.3, 39.8, "Gnomeregan", 29, 38 },
        { "s", 29.5, 69.8 },
        { "s", 47, 55 },
        { "s", 54.2, 39 },
        { "c", 84.3, 31.1, "Loch Modan", 1432, 0 },
        { "c", 82.2, 53.5, "Loch Modan", 1432, 5 },
        { "c", 30.5, 34.5, "Wetlands", 1437, 6.2 },
        { "c", 53.3, 35.1, "Ironforge", 1455, 5.4 },
    },
    [1427] = {
        { "b", 34.8, 85.3, "Blackrock Mountain", 52, 60, "Blackrock Depths, Lower Blackrock Spire, Upper Blackrock Spire, Molten Core, Blackwing Lair" },
        { "f", 37.9, 30.4, "Thorium Point, Searing Gorge", "A", nil },
        { "f", 34.8, 30.6, "Thorium Point, Searing Gorge", "H", nil },
        { "s", 35.5, 22.6 },
        { "c", 78.5, 17.4, "Loch Modan", 1432, 5.4 },
        { "c", 33.6, 79, "Burning Steppes", 1428, 3 },
        { "c", 68.8, 53.9, "Badlands", 1418, 4.5 },
    },
    [1428] = {
        { "b", 29.4, 38.3, "Blackrock Mountain", 52, 60, "Blackrock Depths, Lower Blackrock Spire, Upper Blackrock Spire, Molten Core, Blackwing Lair" },
        { "f", 84.4, 68.3, "Morgan's Vigil, Burning Steppes", "A", nil },
        { "f", 65.6, 24.2, "Flame Crest, Burning Steppes", "H", nil },
        { "s", 63.2, 23.5 },
        { "c", 78.3, 77.8, "Redridge Mountains", 1433, 3.3 },
        { "c", 31.9, 50.4, "Searing Gorge", 1427, 0.8 },
    },
    [1429] = {
        { "s", 39.5, 60.5 },
        { "s", 49.5, 43.4 },
        { "s", 83.5, 69.5 },
        { "c", 21, 79.6, "Westfall", 1436, 2.2 },
        { "c", 93.2, 72.3, "Redridge Mountains", 1433, 4.7 },
        { "c", 32.2, 49.7, "Stormwind City", 1453, 0.6 },
    },
    [1430] = {
        { "s", 40, 75.3 },
        { "c", 32, 35.3, "Duskwood", 1431, 1.5 },
        { "c", 58.8, 42.2, "Swamp of Sorrows", 1435, 5.2 },
    },
    [1431] = {
        { "f", 77.6, 44.4, "Darkshire, Duskwood", "A", nil },
        { "s", 20, 49.4 },
        { "s", 44.8, 67.2 },
        { "s", 47.8, 45.6 },
        { "s", 75, 59 },
        { "c", 7.9, 63.8, "Westfall", 1436, 1.7 },
        { "c", 44.6, 87.9, "Stranglethorn Vale", 1434, 3 },
        { "c", 94.2, 10.3, "Redridge Mountains", 1433, 5.8 },
        { "c", 88.4, 40.9, "Deadwind Pass", 1430, 4.6 },
    },
    [1432] = {
        { "f", 33.9, 50.8, "Thelsamar, Loch Modan", "A", nil },
        { "s", 32.5, 46.7 },
        { "c", 18.4, 83, "Searing Gorge", 1427, 2.6 },
        { "c", 20.4, 17.4, "Dun Morogh", 1426, 1.1 },
        { "c", 46.8, 76.9, "Badlands", 1418, 3.2 },
        { "c", 21.5, 66.2, "Dun Morogh", 1426, 0.5 },
        { "c", 25.4, 10.9, "Wetlands", 1437, 0.1 },
    },
    [1433] = {
        { "f", 25.3, 59, "Lakeshire, Redridge", "A", nil },
        { "c", 2.2, 90.6, "Duskwood", 1431, 2.4 },
        { "c", 3, 72.3, "Elwynn Forest", 1429, 1.65 },
        { "c", 41.7, 7.1, "Burning Steppes", 1428, 0 },
        { "c", 44.8, 9.8, "Riverglades", 2548, 5.5 },
        { "c", 66.4, 18.6, "Riverglades", 2548, 0.3 },
        { "c", 96.5, 70.1, "Swamp of Sorrows", 1435, 2.7 },
        { "s", 20.8, 56.5 },
    },
    [1434] = {
        { "r", 53.9, 17.6, "Zul'Gurub", 60, 60 },
        { "f", 27.5, 77.7, "Booty Bay, Stranglethorn", "A", nil },
        { "f", 26.8, 77, "Booty Bay, Stranglethorn", "H", nil },
        { "f", 32.5, 29.3, "Grom'gol, Stranglethorn", "H", nil },
        { "t", 31.2, 30.4, "Zeppelin to Orgrimmar, Durotar", "H", 1411 },
        { "t", 31.5, 29.1, "Zeppelin to Undercity, Tirisfal", "H", 1420 },
        { "t", 25.7, 73.1, "Boat to Ratchet, The Barrens", "N", 1413 },
        { "s", 30, 73 },
        { "s", 38.4, 8.8 },
        { "c", 39.2, 6.5, "Duskwood", 1431, 0 },
        { "d", 21.3, 27.8, "The Drowned City", 35, 40 },
    },
    [1435] = {
        { "d", 69.9, 53.6, "Temple of Atal'Hakkar", 50, 60 },
        { "f", 46.1, 54.7, "Stonard, Swamp of Sorrows", "H", nil },
        { "s", 50.2, 62.2 },
        { "c", 3.7, 61.1, "Deadwind Pass", 1430, 1.5 },
        { "c", 33.4, 74.8, "Blasted Lands", 1419, 3.1 },
    },
    [1436] = {
        { "d", 42.5, 71.7, "The Deadmines", 17, 26 },
        { "f", 56.6, 52.7, "Sentinel Hill, Westfall", "A", nil },
        { "s", 51.6, 49.6 },
        { "c", 62, 17.9, "Elwynn Forest", 1429, 5.4 },
        { "c", 67.9, 62.8, "Duskwood", 1431, 4.7 },
    },
    [1437] = {
        { "f", 9.5, 59.7, "Menethil Harbor, Wetlands", "A", nil },
        { "t", 4.5, 56.7, "Boat to Southshore, Hillsbrad and onto Auberdine, Darkshore", "A", 1424 },
        { "t", 4.7, 63.8, "Boat to Theramore, Dustwallow Marsh", "A", 1445 },
        { "s", 11.5, 43.4 },
        { "s", 49.5, 41.5 },
        { "c", 51.3, 10.3, "Arathi Highlands", 1417, 0 },
        { "c", 56, 70.3, "Loch Modan", 1432, 1.8 },
        { "d", 47.8, 56.2, "Excavation Site: Wetlands", 24, 29 },
    },
    [1438] = {
        { "f", 58.4, 93.9, "Rut'theran Village, Teldrassil", "A", nil },
        { "t", 54.8, 97.2, "Boat to Auberdine, Darkshore", "A", 1439 },
        { "s", 56.2, 63.2 },
        { "s", 58.7, 42.5 },
        { "c", 55.9, 89.7, "Darnassus", 1457, 0.3 },
        { "c", 36.2, 54.4, "Darnassus", 1457, 1.5 },
    },
    [1439] = {
        { "f", 36.4, 45.6, "Auberdine, Darkshore", "A", nil },
        { "s", 41.8, 36.5 },
        { "s", 43.5, 92.3 },
        { "c", 43.3, 94, "Ashenvale", 1440, 4 },
        { "c", 37.5, 94.8, "Ashenvale", 1440, 3.1 },
        { "c", 27.7, 92.9, "Ashenvale", 1440, 2.5 },
        { "t", 32.3, 44.1, "Boat to Menethil Harbor, Wetlands and onto Southshore, Hillsbrad", "A", 1437 },
        { "t", 33.3, 39.8, "Boat to Rut'theran Village, Teldrassil", "A", 1438 },
        { "t", 30.5, 40.9, "Boat to Stormwind City", "A", 1453 },
    },
    [1440] = {
        { "d", 14.5, 14.2, "Blackfathom Deeps", 24, 32 },
        { "f", 34.5, 48, "Astranaar, Ashenvale", "A", nil },
        { "f", 73.3, 61.7, "Splintertree Post, Ashenvale", "H", nil },
        { "f", 12.2, 33.8, "Zoram'gar Outpost, Ashenvale", "H", nil },
        { "s", 17.8, 11 },
        { "s", 22.2, 28.2 },
        { "s", 40.2, 53 },
        { "s", 51.5, 63.2 },
        { "s", 80.6, 58 },
        { "s", 84.2, 56.8 },
        { "s", 93.2, 42.2 },
        { "c", 29.1, 14.8, "Darkshore", 1439, 0 },
        { "c", 42.3, 71.1, "Stonetalon Mountains", 1442, 2.7 },
        { "c", 55.8, 30.2, "Felwood", 1448, 0 },
        { "c", 94.2, 47.3, "Azshara", 1447, 4.4 },
        { "c", 68.6, 86.8, "The Barrens", 1413, 3.2 },
        { "c", 20.6, 16.1, "Darkshore", 1439, 6.1 },
        { "c", 9.5, 10.7, "Darkshore", 1439, 5.3 },
    },
    [1441] = {
        { "f", 45, 49.1, "Freewind Post, Thousand Needles", "H", nil },
        { "s", 30.5, 23.5 },
        { "s", 69.1, 53.5 },
        { "c", 74.9, 93.3, "Tanaris", 1446, 3.2 },
        { "c", 8.3, 11.9, "Feralas", 1444, 0.7 },
        { "c", 32.2, 23.9, "The Barrens", 1413, 5.4 },
    },
    [1442] = {
        { "f", 36.5, 7.2, "Stonetalon Peak, Stonetalon Mountains", "A", nil },
        { "f", 45.2, 59.9, "Sun Rock Retreat, Stonetalon Mountains", "H", nil },
        { "s", 57.5, 62 },
        { "c", 80.2, 92.4, "The Barrens", 1413, 3.4 },
        { "c", 30.4, 75.4, "Desolace", 1443, 2.7 },
        { "c", 78.2, 42.8, "Ashenvale", 1440, 6.1 },
        { "c", 37.9, 67.8, "Sun Rock Retreat", 1442, 4.1 },
    },
    [1443] = {
        { "d", 29.1, 62.5, "Maraudon", 46, 55 },
        { "f", 64.7, 10.4, "Nijel's Point, Desolace", "A", nil },
        { "f", 21.6, 74, "Shadowprey Village, Desolace", "H", nil },
        { "s", 50.2, 62.8 },
        { "c", 53.4, 5.9, "Stonetalon Mountains", 1442, 5.9 },
        { "c", 41.6, 94.4, "Feralas", 1444, 3.3 },
    },
    [1444] = {
        { "f", 30.3, 43.3, "Feathermoon, Feralas", "A", nil },
        { "f", 89.5, 45.9, "Thalanaar, Feralas", "A", nil },
        { "f", 75.4, 44.3, "Camp Mojache, Feralas", "H", nil },
        { "d", 62.5, 24.9, "Dire Maul (North)", 56, 60 },
        { "d", 60.3, 30.2, "Dire Maul (West)", 56, 60 },
        { "d", 64.8, 30.2, "Dire Maul (East)", 56, 60 },
        { "t", 43.1, 42.8, "Boat to Feathermoon, Feralas", "A", 1444 },
        { "t", 31, 39.5, "Boat to Feralas", "A", 1444 },
        { "s", 31.5, 48 },
        { "s", 44, 7.4 },
        { "s", 50.4, 13.4 },
        { "s", 54.8, 47.6 },
        { "s", 73, 44.8 },
        { "c", 44.9, 7.7, "Desolace", 1443, 6 },
        { "c", 88.7, 41.1, "Thousand Needles", 1441, 4.5 },
    },
    [1445] = {
        { "d", 75.3, 14.1, "Alcaz Prison", 48, 53 },
        { "r", 52.6, 76.8, "Onyxia's Lair", 60, 60 },
        { "f", 67.5, 51.2, "Theramore, Dustwallow Marsh", "A", nil },
        { "f", 35.6, 31.8, "Brackenwall Village, Dustwallow Marsh", "H", nil },
        { "t", 71.7, 56.7, "Boat to Menethil Harbor, Wetlands", "A", 1437 },
        { "s", 39.6, 30.8 },
        { "s", 63.5, 43 },
        { "c", 30, 47.1, "The Barrens", 1413, 1.6 },
    },
    [1446] = {
        { "d", 38.7, 20, "Zul'Farrak", 44, 54 },
        { "f", 51, 29.3, "Gadgetzan, Tanaris", "A", nil },
        { "f", 51.6, 25.5, "Gadgetzan, Tanaris", "H", nil },
        { "s", 54, 28.6 },
        { "c", 50.6, 24.4, "Thousand Needles", 1441, 5.7 },
        { "c", 27.1, 57.7, "Un'Goro Crater", 1449, 0.5 },
        { "t", 68.6, 23, "Boat to Riverglades", "N", 2548 },
    },
    [1447] = {
        { "d", 38.6, 33.2, "Blackmaw Hold", 55, 60 },
        { "f", 11.9, 77.5, "Talrendis Point, Azshara", "A", nil },
        { "f", 22, 49.7, "Valormok, Azshara", "H", nil },
        { "s", 14.5, 78.5 },
        { "s", 54.2, 71.4 },
        { "s", 70.4, 15.6 },
        { "c", 10.6, 75.3, "Ashenvale", 1440, 0.9 },
    },
    [1448] = {
        { "f", 62.5, 24.2, "Talonbranch Glade, Felwood", "A", nil },
        { "f", 34.4, 53.9, "Bloodvenom Post, Felwood", "H", nil },
        { "s", 49.5, 30.6 },
        { "s", 56.2, 86.6 },
        { "c", 65, 8.3, "Winterspring", 1452, 5.9 },
        { "c", 54.5, 89.2, "Ashenvale", 1440, 3 },
    },
    [1449] = {
        { "f", 45.3, 6, "Marshal's Refuge, Un'Goro Crater", "N", nil },
        { "d", 48.1, 6.1, "Shaper's Terrace", 58, 60 },
        { "s", 80, 49.8 },
        { "c", 70.5, 78.6, "Tanaris", 1446, 3.3 },
        { "c", 29.4, 22.3, "Silithus", 1451, 0.9 },
    },
    [1450] = {
        { "f", 47.9, 67.1, "Moonglade", "A", nil },
        { "f", 32.2, 66.3, "Moonglade", "H", nil },
        { "s", 62, 69.5 },
        { "c", 35.7, 72.4, "Felwood, Winterspring", 1448, 3 },
    },
    [1451] = {
        { "r", 28.6, 92.4, "Ahn'Qiraj", 60, 60 },
        { "f", 50.7, 34.6, "Cenarion Hold, Silithus", "A", nil },
        { "f", 48.8, 36.7, "Cenarion Hold, Silithus", "H", nil },
        { "s", 28, 87.5 },
        { "s", 47, 38.5 },
        { "s", 80.6, 19.8 },
        { "c", 82.4, 16, "Un'Goro Crater", 1449, 5.4 },
    },
    [1452] = {
        { "f", 62.3, 36.6, "Everlook, Winterspring", "A", nil },
        { "f", 60.5, 36.3, "Everlook, Winterspring", "H", nil },
        { "s", 61.2, 34.8 },
        { "c", 27.9, 34.5, "Felwood", 1448, 0.7 },
    },
    [1453] = {
        { "d", 52.4, 70, "The Stockade", 22, 30 },
        { "f", 71.6, 72.3, "Stormwind, Elwynn", "A", nil },
        { "t", 66.6, 34.7, "Tram to Tinker Town, Ironforge", "A", 1455 },
        { "c", 74.5, 92.3, "Elwynn Forest", 1429, 3.8 },
        { "t", 21.8, 56.9, "Boat to Auberdine, Darkshore", "A", 1439 },
    },
    [1454] = {
        { "d", 52.6, 49, "Ragefire Chasm", 13, 18 },
        { "f", 45.3, 63.7, "Orgrimmar, Durotar", "H", nil },
        { "c", 52.4, 83.7, "Durotar", 1411, 3 },
        { "c", 18.1, 60.6, "The Barrens", 1413, 2.1 },
    },
    [1455] = {
        { "f", 55.9, 47.9, "Ironforge, Dun Morogh", "A", nil },
        { "t", 73, 50.2, "Tram to Dwarven District, Stormwind", "A", 1453 },
        { "c", 21.9, 77.5, "Dun Morogh", 1426, 2.2 },
        { "d", 27.7, 47.9, "The Hall of Thanes", 13, 18 },
    },
    [1456] = {
        { "f", 46.7, 49.9, "Thunder Bluff, Mulgore", "H", nil },
        { "s", 56.5, 17.9 },
        { "c", 35.7, 62.8, "Mulgore", 1412, 2 },
        { "c", 51.3, 31.3, "Mulgore", 1412, 5.7 },
    },
    [1457] = {
        { "s", 77.2, 26.7 },
        { "c", 30.3, 41.4, "Teldrassil", 1438, 1.5 },
        { "c", 86.9, 35.8, "Teldrassil", 1438, 4.8 },
    },
    [1458] = {
        { "f", 63.1, 48.3, "Undercity, Tirisfal", "H", nil },
        { "s", 67.7, 14.2 },
        { "c", 66.2, 5.2, "Tirisfal Glades", 1420, 0 },
        { "d", 72.5, 11.4, "The Ruins of Lordaeron", 15, 20 },
    },
    [2482] = {
        { "f", 68.6, 44.1, "Summit of Eternity, Mount Hyjal", "N", nil },
        { "f", 55.1, 82.5, "Tainted Foothills, Mount Hyjal", "N", nil },
    },
    [2521] = {
        { "t", 65.8, 83.8, "Boat to Alterac Mountains", "A", 1416 },
        { "t", 57.7, 81, "Zeppelin to Thunder Bluff, Mulgore", "H", 1412 },
    },
    [2548] = {
        { "d", 37.5, 37.3, "Krol'dok Stronghold", 40, 45 },
        { "f", 60.6, 81.6, "Farholde Keep, Riverglades", "A", nil },
        { "f", 59.6, 45.1, "Rog'mar, Riverglades", "H", nil },
        { "t", 80.6, 54.6, "Boat to Tanaris", "N", 1446 },
        { "c", 32, 30.2, "Badlands", 1418, 0 },
        { "c", 16.3, 69, "Redridge Mountains", 1433, 1.8 },
        { "c", 25.3, 72.8, "Redridge Mountains", 1433, 3.2 },
    },
}
