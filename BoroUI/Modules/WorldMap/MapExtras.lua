local _, ns = ...
local L = ns.L

-- World map extras (wish 30.11.2026: dungeon entrances and ways to other zones; 02.12.2026: like
-- Leatrix Maps, but from the game's own data, never from Leatrix').
--   * Dungeon and raid entrances from Blizzard's journal data (C_EncounterJournal.
--     GetDungeonEntrancesForMap), drawn by BoroUI with a switch each (Blizzard's own pins hang on
--     the game setting showDungeonEntrancesOnMap, whose filter entry Forever hides; while they
--     show, BoroUI's step aside).
--   * Ways to other zones: Blizzard has no data for paths. BoroUI asks the continent which zone
--     lies where and marks every zone that touches the shown one with a small sign where the two
--     meet. A click opens that zone on the map. This gives the direction of a neighbour, not the
--     road. A neighbour that one of Blizzard's own map links (C_Map.GetMapLinksForMap, drawn by
--     Blizzard) leads to gets no second sign.
--   * What the game does not know the player collects himself: own points (Points.lua).
--   * Known places of the old world, which Forever's client does not know: Places.lua (entrances,
--     crossings, flight points, boats, portals, spirit healers), with BoroUI's own symbols. Known
--     crossings replace the border signs of their map.
--
-- How they hang on the map (redesign 02.12.2026; the map is the classic taint spot). BoroUI adds
-- no data provider and no pin (both would put BoroUI's tables into the map's own lists), hooks no
-- method of the map and calls none that changes its state:
--   * the signs are children of BoroUI's own overlay, a clipping frame over the map's scroll
--     container (child of WorldMapFrame, anchored to the container),
--   * the only thing inside the canvas is one inert frame of BoroUI ("mirror", all points of the
--     canvas) with one 1 px anchor frame per sign at the sign's map position, in canvas units.
--     It scales and scrolls with the canvas by itself; each sign is anchored to its anchor with
--     offset 0, so the engine keeps it in place while the map pans and zooms and the sign keeps
--     its size. No hook on OnCanvasScaleChanged, no OnUpdate. The canvas is a plain frame (not a
--     layout frame); Blizzard's map code never walks its children,
--   * a click asks the client to open the zone (C_Map.OpenWorldMap fires WORLD_MAP_OPEN, which
--     Blizzard's own handler turns into the map change); BoroUI never calls SetMapID,
--   * rebuilt on EventRegistry signals (MapCanvas.MapSet, WorldMapOnShow, WorldMapMinimized,
--     WorldMapMaximized); reads only GetCanvas, GetMapID and the list of Blizzard's entrance pins.
local M = ns:NewModule("MapExtras")
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("worldmap", {
    dungeons = true, neighbors = true,
    raids = true,            -- raid entrances apart from dungeons (02.12.2026)
    withLeatrix = false,     -- draw even where Leatrix Maps shows the same kind (LeatrixRead.lua)
    signStyle = "plate",     -- plate (quiet pitch plate) | text (name only, with an outline)
    pinScale = 1,            -- size of signs and entrance symbols (0.7 - 1.6)
    entranceNames = true,    -- the name under an entrance symbol
    textEdge = "all",        -- outline of the texts on the map: a key of Look.OUTLINE_LIST or "all"
    -- Paket 1 (02.12.2026), all additive:
    coords = true, coordDecimals = 1,   -- Coords.lua: the line with player and pointer, 0 | 1 | 2 decimals
    wayShort = true,                    -- Waypoint.lua: the short command /way, when no other addon has it
    smallScale = 1,                     -- MapWindow.lua: size of the small map (0.6 - 1.4)
    notes = true, noteAltClick = true,  -- Notes.lua: own notes, Alt+click on the map sets one
    points = true,                      -- Points.lua: own dungeon, raid and crossing points
    travel = true,                      -- Places.lua: flight points, boats / zeppelins / trams, portals
    spirits = true,                     -- Places.lua: spirit healers
})
local function cfg() return ns.Config:Get("worldmap") end

local SIGN_H, MARK = 18, 22

local function zoneType()
    return Enum.UIMapType and Enum.UIMapType.Zone or 3
end

-- The overlay over the map and the mirror inside the canvas, once per canvas.
local layers = setmetatable({}, { __mode = "k" })
local function layer(map, canvas)
    local o = layers[canvas]
    if o then return o end
    local sc = ns.Skin.IsWidget(map.ScrollContainer) and map.ScrollContainer or canvas:GetParent() or map
    local clip = CreateFrame("Frame", nil, map)
    clip:SetAllPoints(sc)
    clip:SetClipsChildren(true)
    local mirror = CreateFrame("Frame", nil, canvas)
    mirror:SetAllPoints(canvas)
    o = { clip = clip, mirror = mirror, anchors = {} }
    layers[canvas] = o
    return o
end
M.Layer = function(canvas) return layers[canvas] end   -- tests

-- The anchor of sign number i at the map position x, y (0 - 1): a child of the mirror, in canvas
-- units.
local function anchorAt(o, i, x, y, w, h)
    local a = o.anchors[i]
    if not a then
        a = CreateFrame("Frame", nil, o.mirror)
        a:SetSize(1, 1)
        o.anchors[i] = a
    end
    a:ClearAllPoints()
    a:SetPoint("CENTER", o.mirror, "TOPLEFT", x * w, -y * h)
    return a
end

local function scale()
    return math.max(0.7, math.min(1.6, tonumber(cfg().pinScale) or 1))
end

-- Texts on the map lie over a picture: the outline of the page, else a contour (plain text) or
-- the thin shadow (on a plate).
local function ink(fs, face, size, bare)
    local key = cfg().textEdge
    Theme:ApplyOutline(fs, face, size, key ~= "all" and key or nil, bare and "OUTLINE" or "", bare and 2 or 1)
end

-- Opens a zone on the map without touching the map: the client fires WORLD_MAP_OPEN and
-- Blizzard's own (secure) handler changes the map.
local function openZone(mapID)
    if not mapID or InCombatLockdown() then return false end
    local open = C_Map and C_Map.OpenWorldMap
    if type(open) ~= "function" then return false end
    return (pcall(open, mapID))
end
M.OpenZone = openZone

local signs = {}
local function hideSigns()
    for _, s in ipairs(signs) do s:Hide() end
end

local function paintSign(s, hover)
    local bare = cfg().signStyle == "text"
    s.plate:SetShown(not bare)
    s.plate:SetRing(hover and C.ctlEdgeHi or C.hairStrong)
    ink(s.text, Theme.bodyBold, Theme.fs.sm, bare)
    local c = hover and C.inkHi or (bare and C.text or C.inkSoft)
    s.text:SetTextColor(c[1], c[2], c[3], 1)
end

local function sign(i, parent)
    local s = signs[i]
    if not s then
        s = CreateFrame("Button", nil, parent)
        s:SetSize(10, SIGN_H)
        s.plate = Theme:Plate(s, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.82, ring = C.hairStrong,
            keepRing = true })
        s.text = Theme:Text(s, nil, C.inkSoft, "labelBold")
        s.text:SetPoint("CENTER", 0, 0)
        s:SetScript("OnEnter", function(self)
            paintSign(self, true)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.name or "", C.text[1], C.text[2], C.text[3])
            GameTooltip:AddLine(L("Angrenzendes Gebiet; Klick öffnet es auf der Karte"), C.dim[1], C.dim[2], C.dim[3], true)
            GameTooltip:Show()
        end)
        s:SetScript("OnLeave", function(self)
            paintSign(self, false)
            GameTooltip:Hide()
        end)
        s:SetScript("OnClick", function(self) openZone(self.mapID) end)
        signs[i] = s
    end
    if s:GetParent() ~= parent then s:SetParent(parent) end
    return s
end

-- Neighbour zones and entrances per map: Modules/WorldMap/MapData.lua (kept per mapID, the
-- neighbour grid asked in slices over several frames).
local Data = ns.MapData
M.Neighbors, M.Entrances = Data.Neighbors, Data.Entrances

local marks = {}
local function mark(i, parent)
    local m = marks[i]
    if not m then
        m = CreateFrame("Button", nil, parent)
        m:SetSize(MARK, MARK)
        m.icon = m:CreateTexture(nil, "ARTWORK")
        m.icon:SetAllPoints()
        m.label = Theme:Text(m, nil, C.inkSoft, "hint")
        m.label:SetPoint("TOP", m, "BOTTOM", 0, -1)
        m:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.name or "", C.text[1], C.text[2], C.text[3])
            GameTooltip:AddLine(L(self.raid and "Raideingang" or "Dungeoneingang"), C.dim[1], C.dim[2], C.dim[3])
            GameTooltip:Show()
        end)
        m:SetScript("OnLeave", function() GameTooltip:Hide() end)
        marks[i] = m
    end
    if m:GetParent() ~= parent then m:SetParent(parent) end
    return m
end

local function blizzardEntrancesShown(map)
    if type(map.EnumeratePinsByTemplate) ~= "function" then return false end
    for _ in map:EnumeratePinsByTemplate("DungeonEntrancePinTemplate") do return true end
    return false
end

-- Leatrix Maps / Leatrix Plus draw dungeon entrances and zone crossings from their own,
-- hand-placed data (wish 30.11.2026). M.Leatrix: one of them is loaded (the window's size stays
-- theirs, MapWindow.lua). Which kinds of symbols they show is read from their saved switches
-- (LeatrixRead.lua); BoroUI leaves exactly those out, so nothing shows twice. Their data stays
-- theirs.
local function leatrix()
    return ns.MapLeatrix.Which() ~= nil
end
M.Leatrix = leatrix
local function leaves(kind) return ns.MapLeatrix.Shows(kind) end

-- The shown map, its canvas and the canvas size; nil while the map is closed.
local function shownMap()
    local map = WorldMapFrame
    if not map or not map:IsShown() then return end
    local canvas = map.GetCanvas and map:GetCanvas()
    local mapID = map.GetMapID and map:GetMapID()
    if not canvas or not mapID then return end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if not w or w == 0 or not h or h == 0 then return end
    return map, canvas, mapID, w, h
end

local function place(f, o, i, x, y, w, h, level)
    f:SetScale(scale())
    f:SetFrameLevel(level)
    f:ClearAllPoints()
    f:SetPoint("CENTER", anchorAt(o, i, x, y, w, h), "CENTER", 0, 0)
    f:Show()
end

-- A map with known crossings (Places.lua) needs no sign in the middle of a border.
local function learnedCrossings(mapID)
    return ns.MapPlaces ~= nil and cfg().neighbors and ns.MapPlaces.ReplacesSigns(mapID)
end

local function drawSigns(list, mapID0)
    hideSigns()
    if leaves("crossing") or not cfg().neighbors then return end
    local map, canvas, mapID, w, h = shownMap()
    if not map or mapID ~= mapID0 or learnedCrossings(mapID) then return end
    local o = layer(map, canvas)
    local level = canvas:GetFrameLevel() + 2000
    o.clip:SetFrameLevel(level)
    -- A neighbour that Blizzard's own map link already leads to (its pin, drawn by Blizzard) gets
    -- no second sign.
    local linked = Data.Links(mapID)
    local i = 0
    for _, n in ipairs(list) do
        if not linked[n.mapID] then
            i = i + 1
            local s = sign(i, o.clip)
            s.mapID, s.name = n.mapID, n.name
            s.text:SetText("› " .. (n.name or ""))
            paintSign(s, false)
            s:SetSize((s.text:GetStringWidth() or 40) + 14, SIGN_H)
            place(s, o, i, n.x, n.y, w, h, level)
        end
    end
end

-- The zone still wanted: the map is open and shows it (a closed map stops the slices).
local function stillShown(mapID)
    local map, _, shown = shownMap()
    return map ~= nil and shown == mapID and cfg().neighbors and not leaves("crossing") and not learnedCrossings(mapID)
end

local function refreshSigns()
    hideSigns()
    if leaves("crossing") or not cfg().neighbors then return end
    local map, _, mapID = shownMap()
    if not map or learnedCrossings(mapID) then return end
    -- A known zone draws at once; a new one after its slices (signs appear a few frames later).
    Data.NeighborsAsync(mapID, drawSigns, stillShown)
end

local ENTRANCE_ANCHORS = 100   -- anchors of entrances start here, after those of the signs
-- Whether an entrance of this kind is wanted: the page's switch, and Leatrix does not show it.
local function wantEntrance(raid)
    local o = cfg()
    if raid then return o.raids and not leaves("raid") end
    return o.dungeons and not leaves("dungeon")
end
M.WantEntrance = wantEntrance

local function refreshEntrances()
    for _, m in ipairs(marks) do m:Hide() end
    local wantDungeon, wantRaid = wantEntrance(false), wantEntrance(true)   -- once per draw, not per entrance
    if not (wantDungeon or wantRaid) then return end
    local map, canvas, mapID, w, h = shownMap()
    if not map or blizzardEntrancesShown(map) then return end
    local o = layer(map, canvas)
    local level = canvas:GetFrameLevel() + 2001
    local names = cfg().entranceNames
    local i = 0
    for _, e in ipairs(M.Entrances(mapID)) do
        if (e.raid and wantRaid) or (not e.raid and wantDungeon) then
            i = i + 1
            local m = mark(i, o.clip)
            m.name, m.raid = e.name, e.raid
            if not (e.atlas and pcall(m.icon.SetAtlas, m.icon, e.atlas)) then
                m.icon:SetAtlas(e.raid and "Raid" or "Dungeon")
            end
            m.label:SetShown(names and true or false)
            if names then
                m.label:SetText(e.name or "")
                ink(m.label, Theme.body, Theme.fs.xs, true)
            end
            place(m, o, ENTRANCE_ANCHORS + i, e.x, e.y, w, h, level)
        end
    end
end

-- Further parts of the module, each in its own file (coordinates, the window's size, notes): a
-- part may bring Enable() (once, with the module), Apply() (a setting changed) and Refresh() (the
-- map was shown, changed or resized). They share the overlay and the anchors of this file.
M.parts = {}
function M.AddPart(p)
    M.parts[#M.parts + 1] = p
    return p
end
local function each(method)
    for _, p in ipairs(M.parts) do
        if p[method] then ns.Debug.Guard("MapExtras", p[method]) end
    end
end
M.LayerFor, M.ShownMap, M.AnchorAt, M.Place, M.Ink = layer, shownMap, anchorAt, place, ink

-- What the last drawing saw: the map and the size of its canvas, or nothing (map closed, no map
-- ID yet, canvas without a size). The later looks of soon() draw again only when this changed or
-- the last drawing saw nothing.
local seenMap, seenW, seenH
local function refresh()
    local _, _, mapID, w, h = shownMap()
    seenMap, seenW, seenH = mapID, w, h
    refreshSigns()
    refreshEntrances()
    each("Refresh")
end
M.Refresh = function() refresh() end
M.Signs = function() return signs, marks end   -- tests

function M:Report()
    local P = ns.Debug.Print
    local map = WorldMapFrame
    local id = map and map.GetMapID and map:GetMapID()
    if not id then P(L("Weltkarte: keine Karte offen.")) return end
    local raids, links = 0, 0
    for _, e in ipairs(M.Entrances(id)) do if e.raid then raids = raids + 1 end end
    for _ in pairs(Data.Links(id)) do links = links + 1 end
    P(L("Weltkarte %d: %d Eingänge (davon %d Raids), %d angrenzende Gebiete, %d Kartenverbindungen, Blizzards Eingänge %s")
        :format(id, #M.Entrances(id), raids, #M.Neighbors(id), links, blizzardEntrancesShown(map) and L("an") or L("aus")))
    local which = ns.MapLeatrix.Which()
    if which then
        local function word(kind) return ns.MapLeatrix.Shows(kind) and L("Leatrix") or L("BoroUI") end
        P(L("Leatrix ist geladen. Dungeons: %s, Raids: %s, Gebietsübergänge: %s"):format(word("dungeon"), word("raid"),
            word("crossing")))
    end
    if ns.MapPoints then P(L("Eigene Punkte auf dieser Karte: %d"):format(ns.MapPoints.Count(id))) end
    if ns.MapPlaces then P(L("Bekannte Orte auf dieser Karte: %d"):format(ns.MapPlaces.Count(id))) end
end

-- Blizzard's own entrance symbols are the game's setting showDungeonEntrancesOnMap (Retail: the
-- map's filter menu; Forever hides that entry, Camelot/Blizzard_WorldMapTemplates.lua). BoroUI no
-- longer switches it on by itself (02.12.2026): its own symbols honour the switches for dungeons
-- and raids, Blizzard's do not. The page carries the game's setting as a switch of its own.
function M:Apply()
    each("Apply")
    refresh()
end

-- One frame after a signal the canvas usually has its size and the map its ID. Not always (test in
-- the game 03.12.2026: on first opening the marks were missing until the map was changed), so the
-- same map is drawn again twice a little later, only while the map is open. The newest signal wins.
-- Performance review 03.12.2026: a later look that finds the same map with the same canvas size as
-- the drawing before it would draw the very same marks again and is left out; it draws when the
-- drawing before saw nothing or something changed. And the signal comes from every map canvas of
-- the game (zone map, flight map): while the world map is closed and the last drawing already saw
-- it closed, nothing is drawn at all.
local LATER = { 0.2, 0.6 }
local turn, drawnOnce = 0, false
local function mapOpen() return WorldMapFrame ~= nil and WorldMapFrame:IsShown() and true or false end
local function soon()
    turn = turn + 1
    local mine = turn
    C_Timer.After(0, function()
        if mine ~= turn then return end
        if not mapOpen() and drawnOnce and seenMap == nil then return end
        drawnOnce = true
        refresh()
    end)
    for _, t in ipairs(LATER) do
        C_Timer.After(t, function()
            if mine ~= turn or not mapOpen() then return end
            local _, _, mapID, w, h = shownMap()
            if mapID ~= nil and mapID == seenMap and w == seenW and h == seenH then return end
            refresh()
        end)
    end
end

function M:OnEnable()
    if EventRegistry and EventRegistry.RegisterCallback then
        -- Canvas size and scale are set after these signals; one frame later they are final.
        for _, e in ipairs({ "MapCanvas.MapSet", "WorldMapOnShow", "WorldMapMinimized", "WorldMapMaximized" }) do
            EventRegistry:RegisterCallback(e, soon, M)
        end
    end
    each("Enable")
end
