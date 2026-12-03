local _, ns = ...

-- The map addon's symbols in BoroUI's look (wish 03.12.2026: "Kannst du die Icons trotzdem passend
-- schön für BoroUI skinnen?"). Leatrix Maps stays the source: it decides which points are shown
-- and it keeps the tooltip and the click (it finds its points by their place, not by the mouse on
-- a frame, so both go on working under BoroUI's symbol).
--
-- Its points are plain frames on the map's canvas with a mark and a row (see Learn.lua). For each
-- shown one BoroUI puts its own symbol at the same place on its overlay, without mouse:
--   entrances, flight points, portals: a quiet round plate with the game's own map atlas in
--     BoroUI's ink (no colour); the addon's frame is made invisible (SetAlpha(0), nothing else)
--   zone crossings: the plate with BoroUI's drawn chevron, turned like the addon's arrow
--   every other kind (boats, spirit healers): the plate goes under the addon's picture, which stays
-- Nothing is read into saved variables here and nothing of the addon is kept: places and kinds are
-- read from the frames each time the map is drawn. The only thing BoroUI does to the addon's frames
-- is SetAlpha; frames it made invisible are remembered weakly and shown again when the switch goes
-- off or the frame gets another kind.
local M = ns:GetModule("MapExtras")
local Theme = ns.Theme
local C = Theme.color

local P = M.AddPart({})
ns.MapLeatrixLook = P

local ANCHORS = 1200   -- after the learned points (800+)
local AGAIN = 0.4
local MARK_FIELD = "isLeaMapsPin"

-- kind -> { atlas | "chevron", size }; kinds not named get the plate under the addon's picture.
P.OWN = {
    Dungeon = { "Dungeon", 22 }, Raid = { "Raid", 22 }, Dunraid = { "Raid", 22 },
    Arrow = { "chevron", 20 },
    FlightA = { "TaxiNode_Neutral", 18 }, FlightH = { "TaxiNode_Neutral", 18 }, FlightN = { "TaxiNode_Neutral", 18 },
    PortalA = { "MagePortalAlliance", 18 }, PortalH = { "MagePortalAlliance", 18 }, PortalN = { "MagePortalAlliance", 18 },
}
local UNDER = 26       -- the plate under a picture that stays
local NAMED = { Dungeon = true, Raid = true, Dunraid = true }

local function cfg() return ns.Config:Get("worldmap") end

function P.Active()
    return cfg().leatrixLook ~= false and ns.MapLeatrix.Which() == "maps"
end

local function stroke(b, size)
    local t = b:CreateTexture(nil, "OVERLAY")
    t:SetTexture(Theme.bar)
    t:SetSize(size * 0.36, 1.6)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end

local pool = ns.Pool:New(function()
    local b = CreateFrame("Frame")
    if b.EnableMouse then b:EnableMouse(false) end
    b.plate = Theme:Plate(b, { radius = Theme.radius.surface, fill = C.pitch, alpha = 0.82, ring = C.hairStrong,
        keepRing = true })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("CENTER")
    if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
    b.icon:SetVertexColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3], 1)
    b.armA, b.armB = stroke(b, 20), stroke(b, 20)
    b.armA:SetVertexColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3], 1)
    b.armB:SetVertexColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3], 1)
    b.label = Theme:Text(b, nil, C.inkSoft, "hint")
    b.label:SetPoint("TOP", b, "BOTTOM", 0, -1)
    return b
end, function(b)
    b:Hide()
    b.kind = nil
end)

local function aim(b, dir, size)
    local q, d = math.rad(45), size * 0.12
    local s, c = math.sin(dir), math.cos(dir)
    b.armA:ClearAllPoints()
    b.armB:ClearAllPoints()
    b.armA:SetPoint("CENTER", b, "CENTER", -d * s, d * c)
    b.armB:SetPoint("CENTER", b, "CENTER", d * s, -d * c)
    b.armA:SetRotation(dir - q)
    b.armB:SetRotation(dir + q)
end

-- The addon's frames BoroUI made invisible.
local hidden = setmetatable({}, { __mode = "k" })
local function restore()
    for f in pairs(hidden) do
        if type(f.SetAlpha) == "function" then pcall(f.SetAlpha, f, 1) end
        hidden[f] = nil
    end
end
P.Restore = restore

local kids = {}
local function gather(...)
    wipe(kids)
    for i = 1, select("#", ...) do kids[i] = (select(i, ...)) end
    return kids
end

local drawn = {}   -- tests: the marks of the last draw, in order
function P.Marks() return drawn end

local function draw()
    pool:ReleaseAll()
    wipe(drawn)
    restore()
    if not P.Active() then return end
    local map, canvas, _, w, h = M.ShownMap()
    if not map or type(canvas.GetChildren) ~= "function" then return end
    local o
    local level = canvas:GetFrameLevel() + 2001
    local names = cfg().entranceNames
    local i = 0
    for _, f in ipairs(gather(canvas:GetChildren())) do
        if type(f) == "table" and rawget(f, MARK_FIELD) == true and type(f.IsShown) == "function" and f:IsShown() then
            local row = rawget(f, "data")
            local kind = type(row) == "table" and rawget(row, 1)
            local x, y = kind and rawget(row, 2), kind and rawget(row, 3)
            if type(kind) == "string" and type(x) == "number" and type(y) == "number"
                and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
                o = o or M.LayerFor(map, canvas)
                i = i + 1
                local b = pool:Acquire()
                b:SetParent(o.clip)
                b.kind = kind
                local own = P.OWN[kind]
                local size = own and own[2] or UNDER
                b:SetSize(size, size)
                local chevron = own and own[1] == "chevron"
                b.icon:SetShown(own and not chevron and true or false)
                b.armA:SetShown(chevron and true or false)
                b.armB:SetShown(chevron and true or false)
                b.label:Hide()
                if chevron then
                    local turn = rawget(row, 12)
                    aim(b, (type(turn) == "number" and turn or 0) + math.pi / 2, size)
                elseif own then
                    b.icon:SetSize(size - 6, size - 6)
                    b.icon:SetAtlas(own[1])
                    local name = rawget(row, 4)
                    if names and NAMED[kind] and type(name) == "string" and name ~= "" then
                        b.label:SetText(name)
                        M.Ink(b.label, Theme.body, Theme.fs.xs, true)
                        b.label:Show()
                    end
                end
                M.Place(b, o, ANCHORS + i, x / 100, y / 100, w, h, level)
                if own then
                    if type(f.SetAlpha) == "function" and pcall(f.SetAlpha, f, 0) then hidden[f] = true end
                else
                    -- Under the addon's picture: its frames stand in the strata HIGH at level 100.
                    b:SetFrameStrata("HIGH")
                    b:SetFrameLevel(99)
                end
                drawn[i] = b
            end
        end
    end
    wipe(kids)
end
P.Draw = draw

local token = 0
function P.Refresh()
    draw()
    -- Once more a moment later: the addon may set its points after BoroUI's frame.
    token = token + 1
    local mine = token
    if P.Active() and M.ShownMap() then
        C_Timer.After(AGAIN, function()
            if mine == token then ns.Debug.Guard("LeatrixLook", draw) end
        end)
    end
end
function P.Apply() P.Refresh() end
