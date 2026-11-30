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
-- The minimap stays square (a map is content, not a control).
-- The rim lives on the minimap and scales with it (Edit Mode size). The head band is a separate
-- frame on MinimapCluster: Blizzard does not scale the header items with the map
-- (scaleMinimapHeader = false), so band and items share one scale. Tested 30.11.2026: a band on the
-- minimap grew to twice its height at 200 % while the items inside stayed small.
local head

local function buildBorder()
    border = CreateFrame("Frame", nil, Minimap)
    border:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -3, 3)
    border:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 3, -3)
    -- Below the map: only the rim shows, the map draws over the fill.
    border:SetFrameLevel(math.max(0, Minimap:GetFrameLevel() - 1))
    Theme:Plate(border, { grad = Theme.grad.lift1, ring = C.hairStrong })
    M.border = border

    if not ns.Config:Get("minimap").head or not MinimapCluster then return end
    head = CreateFrame("Frame", nil, MinimapCluster)
    head:SetHeight(HEAD)
    -- Flush on the rim: same width as the card, one pixel overlap so the rings meet.
    head:SetPoint("BOTTOMLEFT", border, "TOPLEFT", 0, -1)
    head:SetPoint("BOTTOMRIGHT", border, "TOPRIGHT", 0, -1)
    -- At the cluster's own level: its regions lie under the header items (children, one higher).
    head:SetFrameLevel(MinimapCluster:GetFrameLevel())
    Theme:Plate(head, { grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    M.head = head
end

-- Head band: [tracking] Zone name ........ clock [compartment] [calendar]. These frames are
-- children of MinimapCluster (an Edit Mode system) but not the system itself; Blizzard re-anchors
-- them in SetHeaderUnderneath, so this runs again after it. The band always sits on top of the
-- map, also when Edit Mode puts Blizzard's header underneath.
local function place(frame, ...)
    if not Skin.IsWidget(frame) then return end
    frame:ClearAllPoints()
    frame:SetPoint(...)
end

local function layoutHead()
    if not head then return end
    ns.Combat:Defer(function()
        local cluster = MinimapCluster
        local tracking = cluster and cluster.Tracking
        place(tracking, "LEFT", head, "LEFT", 6, 0)
        place(GameTimeFrame, "RIGHT", head, "RIGHT", -6, 0)
        local right = Skin.IsWidget(GameTimeFrame) and GameTimeFrame or nil
        local function after(frame)
            if not Skin.IsWidget(frame) then return end
            place(frame, "RIGHT", right or head, right and "LEFT" or "RIGHT", -4, 0)
            right = frame
        end
        after(AddonCompartmentFrame)
        after(TimeManagerClockButton)
        local zone = cluster and cluster.ZoneTextButton
        if Skin.IsWidget(zone) then
            zone:ClearAllPoints()
            local left = Skin.IsWidget(tracking) and tracking:IsShown() and tracking or nil
            zone:SetPoint("LEFT", left or head, left and "RIGHT" or "LEFT", 4, 0)
            zone:SetPoint("RIGHT", right or head, right and "LEFT" or "RIGHT", -4, 0)
            zone:SetHeight(HEAD - 2)
        end
        -- Blizzard gives the zone text a fixed 110 px; spanned over the button it truncates with
        -- an ellipsis instead of running under the clock (tested 30.11.2026).
        if Skin.IsWidget(MinimapZoneText) and Skin.IsWidget(zone) then
            MinimapZoneText:ClearAllPoints()
            MinimapZoneText:SetPoint("LEFT", zone, "LEFT", 2, 0)
            MinimapZoneText:SetPoint("RIGHT", zone, "RIGHT", -2, 0)
            MinimapZoneText:SetHeight(HEAD - 4)
            MinimapZoneText:SetWordWrap(false)
            MinimapZoneText:SetJustifyH("LEFT")
        end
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
