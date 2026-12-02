local _, ns = ...
local L = ns.L

-- The learned points on the map (Learn.lua keeps them): BoroUI's own symbols, a quiet round plate
-- with the kind's sign in it. Dungeon and raid: Blizzard's map atlases "Dungeon" / "Raid", without
-- colour, in BoroUI's ink. Crossing: a drawn chevron (two strokes like UI.Chevron) turned towards
-- the zone it leads to; a left click opens that zone (C_Map.OpenWorldMap through MapExtras.OpenZone,
-- not in combat). Hover: the ring and the sign light up, the tooltip names the point and its kind.
-- Switches: the page's switches per kind (dungeons, raids, neighbours). While the map addon is
-- loaded and shows a kind itself, BoroUI leaves that kind out (LeatrixRead.lua, the page's switch
-- "Auch zeigen, wenn …" still draws). A map with learned crossings gets no border signs from
-- MapExtras.lua (the exact points replace them).
-- On the map like Points.lua: buttons from a pool on BoroUI's overlay, each on its 1 px anchor in
-- BoroUI's mirror frame inside the canvas. No pin, no data provider, no hook.
-- Learning runs here too, on the same signals as every part (map shown, changed, resized) and once
-- more a moment later (the map addon may set its points after BoroUI's frame), only while the map
-- is open.
local M = ns:GetModule("MapExtras")
local Theme = ns.Theme
local C = Theme.color
local Learn = ns.MapLearn

local P = M.AddPart({})
ns.MapLearned = P

local ANCHORS = 800   -- after signs (1+), entrances (100+), notes (300+) and own points (600+)
local MARK = 20
local AGAIN = 0.4     -- seconds: the second look at a freshly opened map
local KIND_TEXT = { dungeon = "Dungeoneingang", raid = "Raideingang", crossing = "Gebietsübergang" }
P.KIND_TEXT = KIND_TEXT

local function cfg() return ns.Config:Get("worldmap") end

-- Whether a kind of learned point is drawn now.
local function wanted(kind)
    local o = cfg()
    local on
    if kind == "raid" then on = o.raids
    elseif kind == "crossing" then on = o.neighbors
    else on = o.dungeons end
    return on and not ns.MapLeatrix.Shows(kind)
end
P.Wanted = wanted

-- MapExtras.lua asks: a map with learned crossings needs no border signs.
function P.ReplacesSigns(mapID) return Learn.Has(mapID, "crossing") end

local function paint(b, hover)
    b.plate:SetRing(hover and C.ctlEdgeHi or C.hairStrong)
    local c = hover and C.inkHi or C.inkSoft
    b.icon:SetVertexColor(c[1], c[2], c[3], 1)
    b.armA:SetVertexColor(c[1], c[2], c[3], 1)
    b.armB:SetVertexColor(c[1], c[2], c[3], 1)
end

local function tooltip(self)
    paint(self, true)
    local p = self.point
    if not p then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local title = p.name or (p.target and ns.Waypoint and ns.Waypoint.MapName(p.target)) or L(KIND_TEXT[p.kind])
    GameTooltip:SetText(title, C.text[1], C.text[2], C.text[3], 1, true)
    GameTooltip:AddLine(L(KIND_TEXT[p.kind] or "Gebietsübergang"), C.dim[1], C.dim[2], C.dim[3])
    if p.kind == "crossing" and p.target then
        GameTooltip:AddLine(L("Klick öffnet %s"):format(ns.Waypoint.MapName(p.target)), C.dim[1], C.dim[2], C.dim[3], true)
    end
    GameTooltip:Show()
end

local function stroke(b)
    local t = b:CreateTexture(nil, "OVERLAY")
    t:SetTexture(Theme.bar)
    t:SetSize(MARK * 0.36, 1.6)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end

local pool = ns.Pool:New(function()
    local b = CreateFrame("Button")
    b:SetSize(MARK, MARK)
    b.plate = Theme:Plate(b, { radius = Theme.radius.surface, fill = C.pitch, alpha = 0.82, ring = C.hairStrong,
        keepRing = true })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("CENTER")
    b.icon:SetSize(MARK - 6, MARK - 6)
    if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
    b.armA, b.armB = stroke(b), stroke(b)
    b.label = Theme:Text(b, nil, C.inkSoft, "hint")
    b.label:SetPoint("TOP", b, "BOTTOM", 0, -1)
    b:SetScript("OnEnter", tooltip)
    b:SetScript("OnLeave", function(self)
        paint(self, false)
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function(self)
        local p = self.point
        if p and p.kind == "crossing" and p.target then M.OpenZone(p.target) end
    end)
    return b
end, function(b)
    b:Hide()
    b.point = nil
end)

-- The chevron ">" turned to `dir` (radians on the screen): two strokes, each 45 degrees off the
-- direction, their middles beside the axis.
local function aim(b, dir)
    local q, d = math.rad(45), MARK * 0.12
    local s, c = math.sin(dir), math.cos(dir)
    b.armA:ClearAllPoints()
    b.armB:ClearAllPoints()
    b.armA:SetPoint("CENTER", b, "CENTER", -d * s, d * c)
    b.armB:SetPoint("CENTER", b, "CENTER", d * s, -d * c)
    b.armA:SetRotation(dir - q)
    b.armB:SetRotation(dir + q)
end

local function dress(b, p, mapID)
    local crossing = p.kind == "crossing"
    b.icon:SetShown(not crossing)
    b.armA:SetShown(crossing)
    b.armB:SetShown(crossing)
    if crossing then
        aim(b, type(p.dir) == "number" and p.dir or Learn.Direction(mapID, p.x, p.y, p.target))
        b.label:Hide()
    else
        b.icon:SetAtlas(p.kind == "raid" and "Raid" or "Dungeon")
        local names = cfg().entranceNames and p.name
        b.label:SetShown(names and true or false)
        if names then
            b.label:SetText(p.name)
            M.Ink(b.label, Theme.body, Theme.fs.xs, true)
        end
    end
    paint(b, false)
end

-- A journal entrance of the game at the same place is drawn by MapExtras.lua already.
local function inJournal(mapID, p)
    if p.kind == "crossing" then return false end
    for _, e in ipairs(M.Entrances(mapID)) do
        if math.abs((e.x or -1) - p.x) < 0.02 and math.abs((e.y or -1) - p.y) < 0.02 then return true end
    end
    return false
end

local shown = {}   -- point -> its button, while drawn
function P.Button(point) return shown[point] end

local function draw()
    pool:ReleaseAll()
    wipe(shown)
    local map, canvas, mapID, w, h = M.ShownMap()
    if not map then return end
    local o
    local level = canvas:GetFrameLevel() + 2001
    local i = 0
    for _, p in ipairs(Learn.List(mapID)) do
        if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" and wanted(p.kind)
            and not inJournal(mapID, p) then
            o = o or M.LayerFor(map, canvas)
            i = i + 1
            local b = pool:Acquire()
            b:SetParent(o.clip)
            b.point = p
            dress(b, p, mapID)
            M.Place(b, o, ANCHORS + i, p.x, p.y, w, h, level)
            shown[p] = b
        end
    end
end
P.Draw = draw

-- Learning: now, and once more a moment later for the same map while it stays open.
local token = 0
local function learn(again)
    local map, _, mapID = M.ShownMap()
    if not map or not Learn.Active() then return end
    if Learn.FromMap(map, mapID) then
        -- New points: the whole map draws again (signs give way to learned crossings).
        M.Refresh()
        return
    end
    if again then
        token = token + 1
        local mine = token
        C_Timer.After(AGAIN, function()
            if mine ~= token then return end
            local m2, _, id2 = M.ShownMap()
            if m2 and id2 == mapID then learn(false) end
        end)
    end
end

function P.Refresh()
    draw()
    learn(true)
end
