local _, ns = ...
local L = ns.L

-- World map extras (wish 30.11.2026: dungeon entrances and ways to other zones).
--   * Dungeon entrances from Blizzard's journal data, drawn by BoroUI (Blizzard's own pins depend
--     on a map filter the Forever client does not offer).
--   * Ways to other zones: Blizzard has no such data. BoroUI asks the continent which zone lies
--     where and marks every zone that touches the shown one with a small sign where the two meet.
--     A click opens that zone on the map. This gives the direction of a neighbour, not the road.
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
    signStyle = "plate",     -- plate (quiet pitch plate) | text (name only, with an outline)
    pinScale = 1,            -- size of signs and entrance symbols (0.7 - 1.6)
    entranceNames = true,    -- the name under an entrance symbol
    textEdge = "all",        -- outline of the texts on the map: a key of Look.OUTLINE_LIST or "all"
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

-- Neighbour zones of `mapID`. First version used the zone rectangles, which are far too coarse
-- (tested 30.11.2026: Dun Morogh and Duskwood showed up beside the Riverglades). Now the real
-- zone shapes: a grid over the zone (and a margin around it) asks the continent which zone lies
-- at each point (C_Map.GetMapInfoAtPosition); where a cell of this zone touches a cell of another
-- zone, that is a shared border. Per neighbour the border point nearest the middle of its border
-- carries the sign; neighbours with only a touch (fewer than 3 border cells) are left out.
-- Computed once per zone (about 2000 lookups), kept for the session.
local GRID = 44
local cache = {}

local function zoneAt(parent, x, y)
    local info = C_Map.GetMapInfoAtPosition(parent, x, y)
    if info and info.mapType == zoneType() then return info.mapID, info.name end
end

function M.Neighbors(mapID)
    if cache[mapID] then return cache[mapID] end
    local info = C_Map.GetMapInfo(mapID)
    if not info or info.mapType ~= zoneType() or not info.parentMapID or not C_Map.GetMapInfoAtPosition then return {} end
    local parent = info.parentMapID
    local l, r, t, b = C_Map.GetMapRectOnMap(mapID, parent)
    if not l or r <= l or b <= t then return {} end
    local mx, my = (r - l) * 0.12, (b - t) * 0.12
    local L0, T0, W, H = l - mx, t - my, (r - l) + 2 * mx, (b - t) + 2 * my
    local grid, names = {}, {}
    for j = 0, GRID do
        local row = {}
        grid[j] = row
        for i = 0, GRID do
            local id, name = zoneAt(parent, L0 + W * i / GRID, T0 + H * j / GRID)
            row[i] = id or 0
            if id then names[id] = name end
        end
    end
    local borders = {}
    local function add(other, i, j)
        if other == 0 or other == mapID then return end
        local list = borders[other] or {}
        borders[other] = list
        list[#list + 1] = { L0 + W * i / GRID, T0 + H * j / GRID }
    end
    for j = 0, GRID do
        for i = 0, GRID do
            if grid[j][i] == mapID then
                if i > 0 then add(grid[j][i - 1], i - 0.5, j) end
                if i < GRID then add(grid[j][i + 1], i + 0.5, j) end
                if j > 0 then add(grid[j - 1][i], i, j - 0.5) end
                if j < GRID then add(grid[j + 1][i], i, j + 0.5) end
            end
        end
    end
    local out = {}
    for other, pts in pairs(borders) do
        if #pts >= 3 then
            local cx, cy = 0, 0
            for _, p in ipairs(pts) do cx, cy = cx + p[1], cy + p[2] end
            cx, cy = cx / #pts, cy / #pts
            local best, bd
            for _, p in ipairs(pts) do
                local d = (p[1] - cx) ^ 2 + (p[2] - cy) ^ 2
                if not bd or d < bd then best, bd = p, d end
            end
            out[#out + 1] = { mapID = other, name = names[other],
                x = math.max(0.04, math.min(0.96, (best[1] - l) / (r - l))),
                y = math.max(0.04, math.min(0.96, (best[2] - t) / (b - t))) }
        end
    end
    cache[mapID] = out
    return out
end

-- Dungeon and raid entrances from Blizzard's journal data, drawn by Borometer: Blizzard's own pins
-- depend on a map filter that the Forever client does not offer in its settings (30.11.2026).
-- The zone's own list, else the continent's list cut to this zone.
function M.Entrances(mapID)
    if not (C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap) then return {} end
    local out = {}
    for _, e in ipairs(C_EncounterJournal.GetDungeonEntrancesForMap(mapID) or {}) do
        local x, y = e.position and e.position.x, e.position and e.position.y
        if x then out[#out + 1] = { name = e.name, atlas = e.atlasName, x = x, y = y, id = e.journalInstanceID } end
    end
    if #out > 0 then return out end
    local info = C_Map.GetMapInfo(mapID)
    local parent = info and info.parentMapID
    if not parent then return out end
    local l, r, t, b = C_Map.GetMapRectOnMap(mapID, parent)
    if not l or r <= l or b <= t then return out end
    for _, e in ipairs(C_EncounterJournal.GetDungeonEntrancesForMap(parent) or {}) do
        local x, y = e.position and e.position.x, e.position and e.position.y
        if x and x >= l and x <= r and y >= t and y <= b then
            out[#out + 1] = { name = e.name, atlas = e.atlasName, x = (x - l) / (r - l), y = (y - t) / (b - t),
                id = e.journalInstanceID }
        end
    end
    return out
end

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
            GameTooltip:AddLine(L("Eingang"), C.dim[1], C.dim[2], C.dim[3])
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
-- hand-placed data (wish 30.11.2026). With one of them loaded Borometer draws neither, so nothing
-- shows twice; their data stays theirs.
local function leatrix()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    return loaded and (loaded("Leatrix_Maps") or loaded("Leatrix_Plus")) and true or false
end
M.Leatrix = leatrix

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

local function refreshSigns()
    hideSigns()
    if leatrix() or not cfg().neighbors then return end
    local map, canvas, mapID, w, h = shownMap()
    if not map then return end
    local o = layer(map, canvas)
    local level = canvas:GetFrameLevel() + 2000
    o.clip:SetFrameLevel(level)
    for i, n in ipairs(M.Neighbors(mapID)) do
        local s = sign(i, o.clip)
        s.mapID, s.name = n.mapID, n.name
        s.text:SetText("› " .. (n.name or ""))
        paintSign(s, false)
        s:SetSize((s.text:GetStringWidth() or 40) + 14, SIGN_H)
        place(s, o, i, n.x, n.y, w, h, level)
    end
end

local ENTRANCE_ANCHORS = 100   -- anchors of entrances start here, after those of the signs
local function refreshEntrances()
    for _, m in ipairs(marks) do m:Hide() end
    if leatrix() or not cfg().dungeons then return end
    local map, canvas, mapID, w, h = shownMap()
    if not map or blizzardEntrancesShown(map) then return end
    local o = layer(map, canvas)
    local level = canvas:GetFrameLevel() + 2001
    local names = cfg().entranceNames
    for i, e in ipairs(M.Entrances(mapID)) do
        local m = mark(i, o.clip)
        m.name = e.name
        if not (e.atlas and pcall(m.icon.SetAtlas, m.icon, e.atlas)) then
            m.icon:SetAtlas("Dungeon")
        end
        m.label:SetShown(names and true or false)
        if names then
            m.label:SetText(e.name or "")
            ink(m.label, Theme.body, Theme.fs.xs, true)
        end
        place(m, o, ENTRANCE_ANCHORS + i, e.x, e.y, w, h, level)
    end
end

local function refresh()
    refreshSigns()
    refreshEntrances()
end
M.Refresh = function() refresh() end
M.Signs = function() return signs, marks end   -- tests

function M:Report()
    local P = ns.Debug.Print
    local map = WorldMapFrame
    local id = map and map.GetMapID and map:GetMapID()
    if not id then P(L("Weltkarte: keine Karte offen.")) return end
    P(L("Weltkarte %d: %d Eingänge, %d angrenzende Gebiete, Blizzards Eingänge %s"):format(id, #M.Entrances(id),
        #M.Neighbors(id), blizzardEntrancesShown(map) and L("an") or L("aus")))
    if leatrix() then P(L("Leatrix ist geladen: BoroUI zeichnet keine eigenen Schilder und Eingänge.")) end
end

function M:Apply()
    if cfg().dungeons and C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, "showDungeonEntrancesOnMap", "1")
    end
    refresh()
end

local function soon() C_Timer.After(0, refresh) end

function M:OnEnable()
    if EventRegistry and EventRegistry.RegisterCallback then
        -- Canvas size and scale are set after these signals; one frame later they are final.
        for _, e in ipairs({ "MapCanvas.MapSet", "WorldMapOnShow", "WorldMapMinimized", "WorldMapMaximized" }) do
            EventRegistry:RegisterCallback(e, soon, M)
        end
    end
    if cfg().dungeons and C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, "showDungeonEntrancesOnMap", "1")
    end
end
