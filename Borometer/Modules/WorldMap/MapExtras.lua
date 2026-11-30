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

-- Neighbour zones of `mapID`: zones on the same continent whose rectangle touches its own.
function M.Neighbors(mapID)
    local info = C_Map.GetMapInfo(mapID)
    if not info or info.mapType ~= zoneType() or not info.parentMapID then return {} end
    local parent = info.parentMapID
    local l, r, t, b = C_Map.GetMapRectOnMap(mapID, parent)
    if not l or r <= l or b <= t then return {} end
    local out = {}
    for _, z in ipairs(C_Map.GetMapChildrenInfo(parent, zoneType()) or {}) do
        if z.mapID ~= mapID then
            local zl, zr, zt, zb = C_Map.GetMapRectOnMap(z.mapID, parent)
            if zl and zr > zl then
                local il, ir = math.max(l, zl) - MARGIN, math.min(r, zr) + MARGIN
                local it, ib = math.max(t, zt) - MARGIN, math.min(b, zb) + MARGIN
                if il < ir and it < ib then
                    -- Where they meet, in the shown zone's own coordinates, kept on the map.
                    local x = ((il + ir) / 2 - l) / (r - l)
                    local y = ((it + ib) / 2 - t) / (b - t)
                    out[#out + 1] = { mapID = z.mapID, name = z.name,
                        x = math.max(0.04, math.min(0.96, x)), y = math.max(0.04, math.min(0.96, y)) }
                end
            end
        end
    end
    return out
end

local function refresh()
    hideSigns()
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
M.Refresh = refresh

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
