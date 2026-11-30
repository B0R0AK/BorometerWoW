local _, ns = ...

-- Square minimap in Ember style. Position and size stay with Blizzard's Edit Mode
-- (MinimapCluster is an Edit Mode system; moving it from Lua taints Edit Mode).
-- Frame names follow Blizzard_Minimap Mainline + Camelot (Forever 1.60.1).
local M = ns:NewModule("Minimap")
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("minimap", { square = true, head = true, tray = true })

local HEAD = 24  -- head band of the map card: tracking, zone, clock, calendar, compartment

local border

local function mask()
    if ns.Config:Get("minimap").square then Minimap:SetMaskTexture(Theme.bar) end
    -- The compass ring and its underlay are re-atlased on every config update; alpha survives.
    Skin.Hide(MinimapCompassTexture)
    Skin.Hide(MinimapCompassTextureUnderlay)
end

-- DESIGN.md: something that lies over the world is a card: cool hairline ring, gold light edge.
-- The minimap stays square (a map is content, not a control). With `head`, the card grows a head
-- band above the map that carries the zone name and Blizzard's small buttons (see layoutHead).
local function buildBorder()
    local head = ns.Config:Get("minimap").head and HEAD or 0
    border = CreateFrame("Frame", nil, Minimap)
    border:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -3, 3 + head)
    border:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 3, -3)
    -- Below the map: only the rim (and the head band) shows, the map draws over the fill.
    border:SetFrameLevel(math.max(0, Minimap:GetFrameLevel() - 1))
    Theme:Plate(border, { grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    if head > 0 then
        local rule = border:CreateTexture(nil, "BORDER")
        rule:SetTexture(Theme.bar)
        local h = C.hair
        rule:SetVertexColor(h[1], h[2], h[3], h[4])
        rule:SetHeight(1)
        rule:SetPoint("BOTTOMLEFT", Minimap, "TOPLEFT", 0, 1)
        rule:SetPoint("BOTTOMRIGHT", Minimap, "TOPRIGHT", 0, 1)
    end
    M.border = border
end

-- Head band: [tracking] Zone name ........ clock [compartment] [calendar]. These frames are
-- children of MinimapCluster (an Edit Mode system) but not the system itself; Blizzard re-anchors
-- them in SetHeaderUnderneath, so this runs again after it. Tested 30.11.2026: without it the zone
-- name floated off-centre above the square map.
local function place(frame, ...)
    if not Skin.IsWidget(frame) then return end
    frame:ClearAllPoints()
    frame:SetPoint(...)
end

local function layoutHead()
    if not border or not ns.Config:Get("minimap").head then return end
    ns.Combat:Defer(function()
        local cluster = MinimapCluster
        local y = -(3 + HEAD / 2)
        local tracking = cluster and cluster.Tracking
        place(tracking, "LEFT", border, "TOPLEFT", 6, y)
        place(GameTimeFrame, "RIGHT", border, "TOPRIGHT", -6, y)
        local right = Skin.IsWidget(GameTimeFrame) and GameTimeFrame or nil
        if Skin.IsWidget(AddonCompartmentFrame) then
            place(AddonCompartmentFrame, "RIGHT", right or border, right and "LEFT" or "TOPRIGHT", -4, right and 0 or y)
            right = AddonCompartmentFrame
        end
        if Skin.IsWidget(TimeManagerClockButton) then
            place(TimeManagerClockButton, "RIGHT", right or border, right and "LEFT" or "TOPRIGHT", -4, right and 0 or y)
            right = TimeManagerClockButton
        end
        local zone = cluster and cluster.ZoneTextButton
        if Skin.IsWidget(zone) then
            zone:ClearAllPoints()
            local left = Skin.IsWidget(tracking) and tracking:IsShown() and tracking or nil
            zone:SetPoint("LEFT", left or border, left and "RIGHT" or "TOPLEFT", left and 4 or 8, left and 0 or y)
            zone:SetPoint("RIGHT", right or border, right and "LEFT" or "TOPRIGHT", -4, right and 0 or y)
        end
        if Skin.IsWidget(MinimapZoneText) then MinimapZoneText:SetJustifyH("LEFT") end
    end)
end
M.LayoutHead = layoutHead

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
    if MinimapCluster and type(MinimapCluster.SetHeaderUnderneath) == "function" then
        hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", layoutHead)
    end
    layoutHead()
    ns.Events:Register("ADDON_LOADED", self, function(_, _, addon)
        if addon == "Blizzard_TimeManager" then
            styleClock()
            layoutHead()
        end
        if ns.MinimapTray then ns.MinimapTray:Scan() end
    end)
    if ns.Config:Get("minimap").tray and ns.MinimapTray then ns.MinimapTray:Start(border) end
    -- Minimap button libraries (LibDBIcon and others) ask this global for the shape.
    -- It is the one documented exception to "no globals", and we never overwrite another addon's.
    if ns.Config:Get("minimap").square and not GetMinimapShape then
        GetMinimapShape = function() return "SQUARE" end
    end
end

function M:OnDisable()
    ns.Debug.Print("Minimap: Deaktivieren wirkt nach /reload.")
end
