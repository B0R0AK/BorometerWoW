local _, ns = ...
local L = ns.L

-- World map extras (wish 30.11.2026: dungeon entrances and ways to other zones).
--   * Dungeon entrances: Blizzard's own pins (DungeonEntranceDataProvider) show when the CVar
--     showDungeonEntrancesOnMap is on; Borometer switches it on. Whether the client has entrance
--     data for a zone is the client's matter.
--   * Ways to other zones: Blizzard has no such data. Borometer takes the zone rectangles on the
--     continent (C_Map.GetMapRectOnMap) and marks every zone that touches the shown one with a
--     small sign where the two meet, pointing the way. A click opens that zone on the map. This
--     gives the direction of a neighbour, not the exact road or pass.
-- Signs are frames on the map canvas (they scroll and zoom with it), rebuilt when the map changes.
local M = ns:NewModule("MapExtras")
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("worldmap", { dungeons = true, neighbors = true })
local function cfg() return ns.Config:Get("worldmap") end

local signs = {}
local MARGIN = 0.004

local function zoneType()
    return Enum.UIMapType and Enum.UIMapType.Zone or 3
end

local function hideSigns()
    for _, s in ipairs(signs) do s:Hide() end
end

local function sign(i, canvas)
    local s = signs[i]
    if not s then
        s = CreateFrame("Button", nil, canvas)
        s:SetSize(10, 18)
        s.plate = Theme:Plate(s, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.82, ring = C.hairStrong })
        s.text = Theme:Text(s, nil, C.text, "labelBold")
        s.text:SetPoint("CENTER", 0, 0)
        s:SetScript("OnEnter", function(self)
            self.plate:SetRing(C.ctlEdgeHi)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.name or "")
            GameTooltip:AddLine(L("Angrenzendes Gebiet; Klick öffnet es auf der Karte"), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        s:SetScript("OnLeave", function(self)
            self.plate:SetRing(C.hairStrong)
            GameTooltip:Hide()
        end)
        s:SetScript("OnClick", function(self)
            if self.mapID and not InCombatLockdown() and WorldMapFrame then WorldMapFrame:SetMapID(self.mapID) end
        end)
        signs[i] = s
    end
    if s:GetParent() ~= canvas then s:SetParent(canvas) end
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
local function mark(i, canvas)
    local m = marks[i]
    if not m then
        m = CreateFrame("Button", nil, canvas)
        m:SetSize(22, 22)
        m.icon = m:CreateTexture(nil, "ARTWORK")
        m.icon:SetAllPoints()
        m:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.name or "")
            GameTooltip:AddLine(L("Eingang"), 1, 1, 1)
            GameTooltip:Show()
        end)
        m:SetScript("OnLeave", function() GameTooltip:Hide() end)
        marks[i] = m
    end
    if m:GetParent() ~= canvas then m:SetParent(canvas) end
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

local function refresh()
    hideSigns()
    if leatrix() then
        for _, m in ipairs(marks) do m:Hide() end
        return
    end
    for _, m in ipairs(marks) do m:Hide() end
    local map = WorldMapFrame
    if not cfg().neighbors or not map or not map:IsShown() then return end
    local canvas = map.GetCanvas and map:GetCanvas()
    local mapID = map.GetMapID and map:GetMapID()
    if not canvas or not mapID then return end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if not w or w == 0 then return end
    local scale = (map.GetCanvasScale and map:GetCanvasScale()) or 1
    for i, n in ipairs(M.Neighbors(mapID)) do
        local s = sign(i, canvas)
        s.mapID, s.name = n.mapID, n.name
        s.text:SetText("› " .. (n.name or ""))
        s:SetSize((s.text:GetStringWidth() or 40) + 14, 18)
        s:SetScale(1 / math.max(0.1, scale))
        s:SetFrameLevel(canvas:GetFrameLevel() + 2000)
        s:ClearAllPoints()
        s:SetPoint("CENTER", canvas, "TOPLEFT", n.x * w * scale, -n.y * h * scale)
        s:Show()
    end
end

local function refreshEntrances()
    local map = WorldMapFrame
    if not cfg().dungeons or not map or not map:IsShown() or blizzardEntrancesShown(map) then return end
    local canvas = map.GetCanvas and map:GetCanvas()
    local mapID = map.GetMapID and map:GetMapID()
    if not canvas or not mapID then return end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if not w or w == 0 then return end
    local scale = (map.GetCanvasScale and map:GetCanvasScale()) or 1
    for i, e in ipairs(M.Entrances(mapID)) do
        local m = mark(i, canvas)
        m.name = e.name
        if not (e.atlas and pcall(m.icon.SetAtlas, m.icon, e.atlas)) then
            m.icon:SetAtlas("Dungeon")
        end
        m:SetScale(1 / math.max(0.1, scale))
        m:SetFrameLevel(canvas:GetFrameLevel() + 2001)
        m:ClearAllPoints()
        m:SetPoint("CENTER", canvas, "TOPLEFT", e.x * w * scale, -e.y * h * scale)
        m:Show()
    end
end

local refreshSigns = refresh
refresh = function()
    refreshSigns()
    refreshEntrances()
end
M.Refresh = function() refresh() end

function M:Report()
    local P = ns.Debug.Print
    local map = WorldMapFrame
    local id = map and map.GetMapID and map:GetMapID()
    if not id then P(L("Weltkarte: keine Karte offen.")) return end
    P(L("Weltkarte %d: %d Eingänge, %d angrenzende Gebiete, Blizzards Eingänge %s"):format(id, #M.Entrances(id),
        #M.Neighbors(id), blizzardEntrancesShown(map) and L("an") or L("aus")))
    if leatrix() then P(L("Leatrix ist geladen: Borometer zeichnet keine eigenen Schilder und Eingänge.")) end
end

function M:Apply()
    if cfg().dungeons and C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, "showDungeonEntrancesOnMap", "1")
    end
    refresh()
end

function M:OnEnable()
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("MapCanvas.MapSet", function() C_Timer.After(0, refresh) end, M)
        EventRegistry:RegisterCallback("WorldMapOnShow", function() C_Timer.After(0, refresh) end, M)
    end
    if cfg().dungeons and C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, "showDungeonEntrancesOnMap", "1")
    end
    -- Zooming changes the canvas scale: the signs keep their size and place.
    if WorldMapFrame and type(WorldMapFrame.OnCanvasScaleChanged) == "function" then
        hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() refresh() end)
    end
end
