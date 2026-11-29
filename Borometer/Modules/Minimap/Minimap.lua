local _, ns = ...

-- Square minimap in Ember style. Position and size stay with Blizzard's Edit Mode
-- (MinimapCluster is an Edit Mode system; moving it from Lua taints Edit Mode).
-- Frame names follow Blizzard_Minimap Mainline + Camelot (Forever 1.60.1).
local M = ns:NewModule("Minimap")
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("minimap", { square = true })

local border

local function mask()
    if ns.Config:Get("minimap").square then Minimap:SetMaskTexture(Theme.bar) end
    -- The compass ring and its underlay are re-atlased on every config update; alpha survives.
    Skin.Hide(MinimapCompassTexture)
    Skin.Hide(MinimapCompassTextureUnderlay)
end

-- DESIGN.md: something that lies over the world is a card: cool hairline ring, gold light edge,
-- cast shadow. The minimap stays square (a map is content, not a control).
local function buildBorder()
    border = CreateFrame("Frame", nil, Minimap)
    border:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -3, 3)
    border:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 3, -3)
    -- Below the map: only the 3px rim shows, the map draws over the fill.
    border:SetFrameLevel(math.max(0, Minimap:GetFrameLevel() - 1))
    Theme:Plate(border, { grad = Theme.grad.lift1, ring = C.hairStrong, lit = true, shadow = true })
end

local function styleHeader()
    local cluster = MinimapCluster
    local zone = cluster and cluster.ZoneTextButton
    if Skin.IsWidget(zone) then
        Skin.Hide(zone.StateTexture)
        Skin.Hide(zone.AddTexture)
    end
    -- Blizzard recolors the zone text by PvP status, so only the font changes here.
    if Skin.IsWidget(MinimapZoneText) then
        -- Anton like every name in a head (DESIGN.md: headline); the PvP color stays Blizzard's.
        MinimapZoneText:SetFont(Theme.display, Theme.fs.md, "OUTLINE")
        MinimapZoneText:SetShadowColor(0, 0, 0, 0.9)
        MinimapZoneText:SetShadowOffset(1, -1)
    end
    if cluster and Skin.IsWidget(cluster.Tracking) then Skin.Hide(cluster.Tracking.Background) end
end

local function styleClock()
    local clock = TimeManagerClockButton
    if not clock or not Skin.Once(clock) then return end
    Skin.StripTextures(clock)
    Skin.Font(TimeManagerClockTicker, "label", C.inkSoft)
end

local started = false

function M:OnEnable()
    if started or not Minimap then return end
    started = true
    buildBorder()
    mask()
    styleHeader()
    styleClock()
    if MinimapCluster and MinimapCluster.UpdateMinimapConfig then
        hooksecurefunc(MinimapCluster, "UpdateMinimapConfig", mask)
    end
    ns.Events:Register("ADDON_LOADED", self, function(_, _, addon)
        if addon == "Blizzard_TimeManager" then styleClock() end
    end)
    -- Minimap button libraries (LibDBIcon and others) ask this global for the shape.
    -- It is the one documented exception to "no globals", and we never overwrite another addon's.
    if ns.Config:Get("minimap").square and not GetMinimapShape then
        GetMinimapShape = function() return "SQUARE" end
    end
end

function M:OnDisable()
    ns.Debug.Print("Minimap: Deaktivieren wirkt nach /reload.")
end
