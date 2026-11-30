local _, ns = ...
local L = ns.L

-- Minimap in Borometer style: square, 4:3 or 16:9 (wide shapes crop the square map with a mask,
-- nothing is stretched), a head band, and switches for Blizzard's small buttons (/bm minimap). Position and size stay with Blizzard's Edit Mode
-- (MinimapCluster is an Edit Mode system; moving it from Lua taints Edit Mode).
-- Frame names follow Blizzard_Minimap Mainline + Camelot (Forever 1.60.1).
local M = ns:NewModule("Minimap")
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("minimap", {
    square = true, head = true, tray = true, button = true,
    shape = "square",  -- square | 43 | 169
    shapeMode = "mask", -- only mask; "size" was removed after the test (see sizeMode)
    show = { zone = true, clock = true, calendar = true, tracking = true, compartment = true, zoom = true,
        diel = true },
})

local HEAD = 24  -- head band of the map card: tracking, zone, clock, calendar, compartment

local border

local function shape()
    return Theme.minimapShape[ns.Config:Get("minimap").shape] or Theme.minimapShape.square
end

-- The size method (a lower minimap instead of a mask) is gone: the game draws the map only in
-- part of a non-square minimap and leaves an empty stripe (tested 30.11.2026). Always the mask;
-- an old "size" setting falls back to it.
local function sizeMode()
    return false
end

local function mask()
    if ns.Config:Get("minimap").square then
        Minimap:SetMaskTexture(sizeMode() and Theme.bar or shape().mask)
    end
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

-- Crop for wide shapes: the rim, the head band (anchored to the rim) and the click area follow
-- the visible band; clicks in the cropped stripes do not ping.
local baseSize  -- the square size Blizzard gave the minimap (198 in Forever)

-- Blizzard's day/night sun (MinimapCluster.DielFrame, Forever only) sits at a fixed offset from
-- the square's centre and is re-anchored in SetEditModeScale; on wide shapes that is outside the
-- map (tested 30.11.2026). It goes into the top right corner of our rim instead.
local function placeDiel()
    local diel = MinimapCluster and MinimapCluster.DielFrame
    if not Skin.IsWidget(diel) or not border then return end
    diel:ClearAllPoints()
    diel:SetPoint("CENTER", border, "TOPRIGHT", -20, -20)
end

-- Zoom buttons: Blizzard anchors them to the square's bottom right; on wide shapes that is in the
-- cropped stripe (tested 30.11.2026). They go into the bottom right corner of our rim.
local function placeZoom()
    if not border then return end
    local zin, zout = Minimap.ZoomIn, Minimap.ZoomOut
    if Skin.IsWidget(zout) then
        zout:ClearAllPoints()
        zout:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -6, 6)
    end
    if Skin.IsWidget(zin) then
        zin:ClearAllPoints()
        if Skin.IsWidget(zout) then
            zin:SetPoint("BOTTOM", zout, "TOP", 0, 2)
        else
            zin:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -6, 26)
        end
    end
end

-- MinimapCluster (a ResizeLayoutFrame and Edit Mode system) is as big as Blizzard's square map
-- container plus header, far bigger than a wide or cropped map. Edit Mode draws its box from the
-- cluster's Selection frame and keeps that box on screen (EditModeSystemMixin:UpdateClampOffsets:
-- clamp insets = Selection edges minus frame edges), so the map could not reach the bottom edge
-- (tested 30.11.2026; shrinking the container did not shrink the frame). The Selection frame is
-- anchored to our card (head band plus rim) instead, and the clamp insets follow it the same way
-- Blizzard computes them. The cluster's own size and position stay Blizzard's.
-- Clamp: the Selection box (our card) and the whole square minimap stay on screen. The game keeps
-- the minimap's drawing on screen: a square partly below the edge was drawn shifted up, the
-- visible band moved and left an empty stripe in the card (tested 30.11.2026, /bm minimap debug:
-- minimap bottom at -40). So on wide shapes the card stops a little above the bottom edge.
-- Edit Mode recomputes its insets from Selection on drag (UpdateClampOffsets); a hook there
-- puts ours back.
local function clampInsets()
    local cluster = MinimapCluster
    local sel = cluster and cluster.Selection
    if not Skin.IsWidget(sel) or type(cluster.SetClampRectInsets) ~= "function" then return end
    local cl, cr, ct, cb = cluster:GetLeft(), cluster:GetRight(), cluster:GetTop(), cluster:GetBottom()
    local sl, sr, st, sb = sel:GetLeft(), sel:GetRight(), sel:GetTop(), sel:GetBottom()
    if not (cl and cr and ct and cb and sl and sr and st and sb) then return end
    local ml, mr, mt, mb = Minimap:GetLeft(), Minimap:GetRight(), Minimap:GetTop(), Minimap:GetBottom()
    if ml and mr and mt and mb then
        local k = Minimap:GetEffectiveScale() / cluster:GetEffectiveScale()
        sl, sr = math.min(sl, ml * k), math.max(sr, mr * k)
        st, sb = math.max(st, mt * k), math.min(sb, mb * k)
    end
    cluster:SetClampRectInsets(sl - cl, sr - cr, st - ct, sb - cb)
end

local function fitClamp()
    local cluster = MinimapCluster
    local sel = cluster and cluster.Selection
    if not Skin.IsWidget(cluster) or not Skin.IsWidget(sel) or not border then return end
    local top = head and head:IsShown() and head or border
    sel:ClearAllPoints()
    sel:SetPoint("TOPLEFT", top, "TOPLEFT", 0, 0)
    sel:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", 0, 0)
    clampInsets()
end
M.FitClamp = fitClamp

-- Quest arrows at the edge (the game draws them for targets beyond the map) sit on a circle as
-- big as the square map, so on wide shapes they land in the cropped stripes (tested 30.11.2026).
-- C_Minimap.SetMinimapInsetInfo(minAngle, maxAngle, scalar) pulls the arrows in that angle range
-- closer to the centre; Blizzard uses it for the landing page button (Blizzard_ExpansionLandingPage:
-- 2.10 to 2.54, 0.8). Over the whole circle with the kept share of the height, every arrow stays
-- inside the visible band (a circle of that radius fits it). Square: Blizzard's state (cleared).
-- Blizzard sets or clears its own range when the landing page overlay changes; hooks put ours back.
local ARROW_MARGIN = 0.06  -- the arrow's own size, as share of the radius
local insetBusy = false
local function arrowInset()
    if not (C_Minimap and C_Minimap.SetMinimapInsetInfo) or insetBusy then return end
    insetBusy = true
    local keep = shape().keep
    if ns.Config:Get("minimap").square and keep < 1 then
        C_Minimap.SetMinimapInsetInfo(0, 2 * math.pi, keep - ARROW_MARGIN)
    elseif C_Minimap.ClearMinimapInsetInfo then
        C_Minimap.ClearMinimapInsetInfo()
    end
    insetBusy = false
end
M.ArrowInset = arrowInset

local function applyShape()
    if not border then return end
    ns.Combat:Defer(function()
        baseSize = baseSize or Minimap:GetWidth()
        local keep = shape().keep
        local crop = 0
        if sizeMode() and baseSize then
            -- Test method: the minimap itself is lower; addon pins follow its real height.
            Minimap:SetSize(baseSize, baseSize * keep)
        else
            if baseSize then Minimap:SetSize(baseSize, baseSize) end
            crop = (Minimap:GetHeight() or 0) * (1 - keep) / 2
        end
        border:ClearAllPoints()
        border:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -3, 3 - crop)
        border:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 3, -3 + crop)
        Minimap:SetHitRectInsets(0, 0, crop, crop)
        mask()
        placeDiel()
        placeZoom()
        arrowInset()
        fitClamp()
        if C_Timer then C_Timer.After(0, function() ns.Combat:Defer(fitClamp) end) end
    end)
end

-- Switches for Blizzard's small minimap buttons. A switched-off frame is hidden and hidden again
-- whenever Blizzard shows it; switched on again, only frames hidden by us are shown (Blizzard
-- hides some on purpose, e.g. tracking without filters).
local hiddenByUs = setmetatable({}, { __mode = "k" })
local hooked = setmetatable({}, { __mode = "k" })

local function elements()
    local cluster = MinimapCluster
    return {
        zone = cluster and cluster.ZoneTextButton,
        clock = TimeManagerClockButton,
        calendar = GameTimeFrame,
        tracking = cluster and cluster.Tracking,
        compartment = AddonCompartmentFrame,
        zoomIn = Minimap.ZoomIn, zoomOut = Minimap.ZoomOut,
        diel = cluster and cluster.DielFrame,
    }
end

local function visible(key)
    local show = ns.Config:Get("minimap").show
    if key == "zoomIn" or key == "zoomOut" then key = "zoom" end
    return show[key] ~= false
end

local function applyVisibility()
    ns.Combat:Defer(function()
        for key, frame in pairs(elements()) do
            if Skin.IsWidget(frame) then
                if not hooked[frame] then
                    hooked[frame] = true
                    frame:HookScript("OnShow", function(self)
                        if not visible(key) then
                            hiddenByUs[self] = true
                            self:Hide()
                        end
                    end)
                end
                if not visible(key) then
                    if frame:IsShown() then hiddenByUs[frame] = true end
                    frame:Hide()
                elseif hiddenByUs[frame] then
                    hiddenByUs[frame] = nil
                    frame:Show()
                end
            end
        end
    end)
end

local function layoutHead()
    if not head then return end
    ns.Combat:Defer(function()
        local cluster = MinimapCluster
        local tracking = cluster and cluster.Tracking
        place(tracking, "LEFT", head, "LEFT", 6, 0)
        -- Switched-off items take no place in the row.
        local right
        local function after(frame)
            if not Skin.IsWidget(frame) or not frame:IsShown() then return end
            place(frame, "RIGHT", right or head, right and "LEFT" or "RIGHT", -4, 0)
            right = frame
        end
        after(GameTimeFrame)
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

-- Re-applies shape and switches (options panel).
function M:Apply()
    applyShape()
    applyVisibility()
    layoutHead()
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
        hooksecurefunc(MinimapCluster, "UpdateMinimapConfig", function() applyShape() end)
    end
    if MinimapCluster and type(MinimapCluster.SetEditModeScale) == "function" then
        hooksecurefunc(MinimapCluster, "SetEditModeScale", function() ns.Combat:Defer(placeDiel) end)
    end
    if MinimapCluster and type(MinimapCluster.SetHeaderUnderneath) == "function" then
        hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", layoutHead)
    end
    M:Apply()
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Enter", function() ns.Combat:Defer(fitClamp) end, M)
    end
    if C_Minimap and C_Minimap.SetMinimapInsetInfo then
        hooksecurefunc(C_Minimap, "SetMinimapInsetInfo", arrowInset)
        if C_Minimap.ClearMinimapInsetInfo then hooksecurefunc(C_Minimap, "ClearMinimapInsetInfo", arrowInset) end
    end
    if type(MinimapCluster.UpdateClampOffsets) == "function" then
        hooksecurefunc(MinimapCluster, "UpdateClampOffsets", clampInsets)
    end
    if MinimapCluster.HookScript then
        MinimapCluster:HookScript("OnSizeChanged", function() ns.Combat:Defer(fitClamp) end)
    end
    ns.Events:Register("ADDON_LOADED", self, function(_, _, addon)
        if addon == "Blizzard_TimeManager" then
            styleClock()
            M:Apply()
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

-- /bm minimap debug: sizes and anchors, for diagnosis in the game.
function M:Report()
    local P = ns.Debug.Print
    local o = ns.Config:Get("minimap")
    local function rect(f)
        if not Skin.IsWidget(f) or not f:GetLeft() then return "-" end
        return ("%.0f,%.0f %.0fx%.0f s%.2f"):format(f:GetLeft(), f:GetBottom(), f:GetWidth(), f:GetHeight(),
            f:GetEffectiveScale())
    end
    P(L("Minimap: Form %s, Methode %s, quadratisch %s, Basis %s"):format(tostring(o.shape),
        tostring(o.shapeMode), tostring(o.square), tostring(baseSize)))
    P("  Minimap " .. rect(Minimap) .. ", Rand " .. rect(border) .. ", Kopf " .. rect(head))
    local box = MinimapCluster and MinimapCluster.MinimapContainer
    P("  Behälter " .. rect(box) .. ", Cluster " .. rect(MinimapCluster) .. ", Auswahl "
        .. rect(MinimapCluster and MinimapCluster.Selection))
    local _, rel, _, x, y = border and border:GetPoint(1)
    P(L("  Rand-Anker oben %s %.1f, Form %s"):format(rel == Minimap and "Minimap" or tostring(rel), y or 0,
        GetMinimapShape and GetMinimapShape() or "-"))
end

function M:OnDisable()
    ns.Debug.Print("Minimap: Deaktivieren wirkt nach /reload.")
end
