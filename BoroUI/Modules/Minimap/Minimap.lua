local _, ns = ...
local L = ns.L

-- Minimap in Borometer style: square or wide (wide shapes crop the square map with a mask,
-- nothing is stretched), a head band, and switches for Blizzard's small buttons (/boro minimap).
-- Without the own frame (Takeover.lua) position and size stay with Blizzard's Edit Mode
-- (MinimapCluster is an Edit Mode system; moving it from Lua taints Edit Mode). This file owns the
-- frames and the layout; Look.lua paints the card and its texts, Slots.lua the buttons.
-- Frame names follow Blizzard_Minimap Mainline + Camelot (Forever 1.60.1).
local M = ns:NewModule("Minimap")
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("minimap", {
    square = true, head = true, tray = true, button = true,
    -- Added 30.11.2026 (wish: more settings):
    headHeight = 24, zoneFont = "display", zoneSize = 15,
    zoneColor = "text",     -- text (light ink) | tint (quiet tint of the zone kind) | pvp | accent
    clockSize = 12.5, clockFont = "body",
    borderColor = "hair",   -- ring of the card: hair | accent | class
    cardAlpha = 1,
    wheelZoom = true, autoZoom = 0,   -- seconds until the map zooms out again; 0 = never
    coords = false,
    trayColumns = 5, traySize = 30,
    takeover = true, mapSize = 220, mapScale = 1,   -- Borometer's own minimap frame (Takeover.lua)
    shape = "square",  -- square | rounded | round | 43 | 169 | 21 | 219 (rounded, round: Paket 3)
    shapeMode = "mask", -- only mask; "size" was removed after the test (see sizeMode)
    show = { zone = true, clock = true, calendar = true, tracking = true, compartment = true, zoom = true,
        diel = true, landing = true, event = true },
    -- Added 30.11.2026 (wish: place the buttons, hide in combat):
    headPos = "top",        -- top | bottom (the head band above or below the map)
    headMirror = false,     -- tracking and zone right, clock, compartment, calendar left
    headItemScale = 1,      -- size of the button boxes (Look.SLOT)
    indicatorPos = "TOPLEFT", -- mail / crafting order indicator: a corner of the map
    combatMode = "none",    -- none | fade | hide (in combat)
    combatAlpha = 0.3,
    instanceMode = "none",  -- none | fade | hide (in dungeons and raids)
    -- Added 01.12.2026 (wish: zone name in the middle, map icons bigger or smaller):
    zoneAlign = "side",     -- side (beside the tracking button) | center (middle of the head band)
    iconScale = 1,          -- size of the icons on the map (own frame only; Takeover.lua)
    -- Added 01.12.2026 (redesign: header, accents, more settings):
    headStyle = "band",     -- the band's step in the card: band (pitch step) | dark | flat (none)
    headButtons = "plates", -- plates (boxes at rest) | plain (box only under the pointer)
    accentLine = "zone",    -- state edge at the zone name: none | gold | class | zone (kind of the zone)
    zoneFit = true,         -- the zone name shrinks to fit instead of ending in "..."
    mapZoom = 0,            -- the map's scale: Blizzard's zoom step 0 (widest) to 5, also after auto zoom-out
    -- Added 02.12.2026 (redesign of the card, Look.lua):
    surface = "card",       -- card | head (the band as its own plate) | glass | none
    rim = 3,                -- px between card edge and map; the corners follow it (Look.Radius)
    textEdge = "all",       -- outline of zone name, clock, coordinates: a key of Look.OUTLINE_LIST or "all"
    -- Added 02.12.2026 (code review, gaps against Blizzard's minimap, comfort):
    beside = false,         -- stay active although another minimap addon is loaded ("Trotzdem anzeigen")
    pvpMode = "none",       -- none | fade | hide in battlegrounds and arenas
    scenarioMode = "none",  -- none | fade | hide in scenarios and delves
    hover = "off",          -- off | all (the map shows under the pointer) | bars (only head and foot)
    middleClick = "ping",   -- ping (Blizzard) | tracking | calendar | map | none
    extraPos = "BOTTOMLEFT", -- corner of the expansion and event buttons
    zoneSub = "off",        -- sub zone: off | line (second, quiet line) | tip (in the tooltip)
    -- Info fields (Fields.lua): place per field (off | head | foot; the difficulty also "badge")
    -- and their order; a field without an entry has its own default.
    fieldPos = { difficulty = "badge" },
    fieldOrder = {},
    difficultyPos = "TOP",  -- place of the difficulty badge on the map (a corner or TOP)
    latencyKind = "world",  -- world | home | both
    resetKind = "daily",    -- daily | weekly
    -- Added 02.12.2026 (Paket 3): the addon tray's order and exclusions (TrayList.lua), opening
    -- under the pointer, Blizzard's addon compartment in the tray.
    trayOrder = {},         -- keys in the player's order; empty = alphabetical
    trayExclude = {},       -- key -> "map" (stays outside) | "hide"
    trayHover = false,      -- the tray opens when the pointer rests on the map
    trayCompartment = true, -- entries of Blizzard's addon compartment as buttons in the tray
    pingName = false,       -- who pinged: the name shows for a moment on the map (Ping.lua)
    pingOwn = true,         -- also for the player's own pings
    rotate = "edit",        -- the turning map (CVar rotateMinimap): edit (Edit Mode rules) | on | off (North.lua)
    north = true,           -- the "N" on the map's edge while it turns
    zoneDock = "off",       -- Blizzard's zone map at the card: off | below | beside (ZoneDock.lua)
})

-- Head band of the map card (tracking, zone, clock, calendar, compartment); height from settings.
local function HEAD() return ns.MinimapLook.HeadHeight() end

local border
-- Defined further down, used by M:Apply.
local styleHeader, styleClock, styleCard, applyCoords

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
        -- The rings the game draws around quest, task and dig-site areas are made for the round
        -- map and are not cut by the mask; on a square map they stood out over the card
        -- (tested 30.11.2026). Scalar 0 turns the ring off; the areas themselves stay.
        for _, method in ipairs({ "SetQuestBlobRingScalar", "SetTaskBlobRingScalar", "SetArchBlobRingScalar" }) do
            if type(Minimap[method]) == "function" then Minimap[method](Minimap, 0) end
        end
    end
    -- The compass ring and its underlay are re-atlased on every config update; alpha survives.
    Skin.Hide(MinimapCompassTexture)
    Skin.Hide(MinimapCompassTextureUnderlay)
end

-- One card (redesign 02.12.2026, Look.lua): the rim lives on the minimap and scales with it (Edit
-- Mode size). The head band is a separate frame on MinimapCluster or the holder: Blizzard does not
-- scale the header items with the map (scaleMinimapHeader = false), so band and items share one
-- scale. Tested 30.11.2026: a band on the minimap grew to twice its height at 200 % while the
-- items inside stayed small. The band lies inside the card, inset by the rim on its three outer
-- sides, one pixel above the map (the seam); the card's box spans both.
local head
local MLook = ns.MinimapLook

-- The head band above or below the map (setting headPos).
function M.AnchorHead()
    if not border then return end
    local rim = MLook.Rim()
    local below = ns.Config:Get("minimap").headPos == "bottom"
    -- Round map: the bands stand clear of the circle (Look.BandGap).
    local gap = MLook.BandGap()
    -- A band under the map (true) or above it; the foot bar takes the side the head leaves.
    local function put(f, under)
        f:ClearAllPoints()
        if under then
            f:SetPoint("TOPLEFT", border, "BOTTOMLEFT", rim, rim - 1 - gap)
            f:SetPoint("TOPRIGHT", border, "BOTTOMRIGHT", -rim, rim - 1 - gap)
        else
            f:SetPoint("BOTTOMLEFT", border, "TOPLEFT", rim, -rim + 1 + gap)
            f:SetPoint("BOTTOMRIGHT", border, "TOPRIGHT", -rim, -rim + 1 + gap)
        end
    end
    if head then put(head, below) end
    if M.foot then
        M.foot:SetHeight(HEAD())
        put(M.foot, not below)
    end
    MLook.Anchor(M)
end

local function buildBorder()
    border = CreateFrame("Frame", nil, Minimap)
    border:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -3, 3)
    border:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 3, -3)
    -- Below the map: only the map's edge shows, the map draws over its fill.
    border:SetFrameLevel(math.max(0, Minimap:GetFrameLevel() - 1))
    M.border = border

    if ns.Config:Get("minimap").head and MinimapCluster then
        local takeover = ns.MinimapTakeover and ns.MinimapTakeover:Holder()
        head = CreateFrame("Frame", nil, takeover or MinimapCluster)
        head:SetHeight(HEAD())
        -- At the cluster's own level: its regions (the card, the step, the button boxes) lie under
        -- the header items and under the map.
        head:SetFrameLevel((takeover or MinimapCluster):GetFrameLevel())
        M.head = head
    end
    MLook.Build(M)
    M.AnchorHead()
end

-- The foot bar of the info fields (Fields.lua), on the side of the map the head band leaves
-- free. Built when a field first wants it; hidden while no field stands in it.
function M.EnsureFoot()
    if M.foot or not border then return M.foot end
    local takeover = ns.MinimapTakeover and ns.MinimapTakeover:Holder()
    local parent = takeover or MinimapCluster or UIParent
    local foot = CreateFrame("Frame", nil, parent)
    foot:SetHeight(HEAD())
    foot:SetFrameLevel(parent:GetFrameLevel())
    foot:Hide()
    M.foot = foot
    M.footStep = Theme:Plate(foot, { fill = C.pitch, alpha = 0.45, ring = false, base = 3 })
    return foot
end
-- Height the bands take above or below the map (with their one-pixel seam).
local function bandExtra(f) return f and f:IsShown() and HEAD() + 1 + MLook.BandGap() or 0 end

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
    -- Round map: on the circle, not in the square's corner (Look.CornerCenter).
    local d = MLook.CornerCenter(20, 12)
    diel:SetPoint("CENTER", border, "TOPRIGHT", -d, -d)
end

-- Zoom buttons: Blizzard anchors them to the square's bottom right; on wide shapes that is in the
-- cropped stripe (tested 30.11.2026). They go into the bottom right corner of our rim.
-- Zygor's minimap icon (it stays out of the tray: Zygor measures it, Tray.lua). Zygor puts it on
-- the round map's edge; on BoroUI's square or wide map that is outside or in the cropped stripe
-- (tested 01.12.2026: "ich weiss nicht wo der Minimap-Button hin ist"). It goes into the bottom
-- left corner of our rim and is held there when Zygor places it again (its drag around the map).
local zygorBusy = false
local function placeZygor()
    local icon = rawget(_G, "ZygorGuidesViewerMapIcon")
    if not Skin.IsWidget(icon) or not border then return end
    local function put()
        if zygorBusy then return end
        zygorBusy = true
        icon:ClearAllPoints()
        local d = MLook.Corner(6, 28)
        icon:SetPoint("BOTTOMLEFT", border, "BOTTOMLEFT", d, d)
        zygorBusy = false
    end
    if not M.zygorHooked then
        M.zygorHooked = true
        hooksecurefunc(icon, "SetPoint", put)
    end
    icon:SetFrameLevel(Minimap:GetFrameLevel() + 6)
    put()
end
M.PlaceZygor = placeZygor
-- Zygor builds its icon during its own (threaded) start, after ours: placed again once the world
-- is in and a few seconds later.
local zygorOwner = {}
ns.Events:Register("PLAYER_ENTERING_WORLD", zygorOwner, function()
    if not (C_AddOns and C_AddOns.IsAddOnLoaded and (C_AddOns.IsAddOnLoaded("ZygorGuidesViewerForever")
        or C_AddOns.IsAddOnLoaded("ZygorGuidesViewer"))) then return end
    for _, t in ipairs({ 1, 5, 15 }) do
        if C_Timer and C_Timer.After then
            C_Timer.After(t, function() ns.Combat:Defer(ns.Debug.Guard, "Minimap:Zygor", placeZygor) end)
        end
    end
end)

-- The zoom pair: the size of the button boxes, on one quiet plate (Look.Zoom).
local function placeZoom()
    if not border then return end
    local zin, zout = Minimap.ZoomIn, Minimap.ZoomOut
    local k = MLook.SlotSize() / 17   -- Blizzard's buttons are 17 wide
    local inset = (MLook.Rim() + 5) / math.max(0.1, Minimap:GetScale() or 1)
    inset = MLook.Corner(inset, MLook.SlotSize() * 1.5)  -- round map: inside the circle
    if Skin.IsWidget(zout) then
        if zout.SetScale then zout:SetScale(k) end
        zout:ClearAllPoints()
        zout:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -inset / k, inset / k)
    end
    if Skin.IsWidget(zin) then
        if zin.SetScale then zin:SetScale(k) end
        zin:ClearAllPoints()
        if Skin.IsWidget(zout) then
            zin:SetPoint("BOTTOM", zout, "TOP", 0, 1)
        else
            zin:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -inset / k, (inset + 20) / k)
        end
    end
    MLook.Zoom(M)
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
    if ns.MinimapTakeover and ns.MinimapTakeover:Active() then return end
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
    if ns.MinimapTakeover and ns.MinimapTakeover:Active() then return end
    local cluster = MinimapCluster
    local sel = cluster and cluster.Selection
    if not Skin.IsWidget(cluster) or not Skin.IsWidget(sel) or not border then return end
    -- The card's box: map, rim and head band, above or below.
    local card = M.card or border
    sel:ClearAllPoints()
    sel:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
    sel:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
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

-- Addon pins outside the visible band of a wide map: Pins.lua (ns.MinimapPins).
local Pins = ns.MinimapPins
M.FilterPins = Pins.Filter
function M:ReportPins() Pins.Report() end

local function applyShape()
    if not border then return end
    ns.Combat:Defer(function()
        local T = ns.MinimapTakeover
        if T and T:Active() then
            -- The bands and their one-pixel seams above and below the map.
            T:Layout(bandExtra(head), bandExtra(M.foot))
            baseSize = Minimap:GetWidth()
        end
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
        -- The rim keeps its width also when the map is scaled for its icons (iconScale).
        local e = MLook.Rim() / math.max(0.1, Minimap:GetScale() or 1)
        border:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -e, e - crop)
        border:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", e, -e + crop)
        Minimap:SetHitRectInsets(0, 0, crop, crop)
        M.AnchorHead()
        mask()
        placeDiel()
        placeZoom()
        placeZygor()
        local X = ns.MinimapExtras
        X.IconScale()
        X.Hybrid()
        X.PlaceButtons()
        arrowInset()
        Pins.Apply()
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
        -- Expansion button (both clients) and event button (Forever): Extras.lua places them.
        landing = rawget(_G, "ExpansionLandingPageMinimapButton"),
        event = Skin.IsWidget(rawget(_G, "MinimapBackdrop")) and MinimapBackdrop.ExternalEventURLButton or nil,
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

-- Items of the band after the zone name, from the far end inwards (keys of HEAD_ITEMS). Boxed
-- items sit in a box of Look.SLOT; text items (the clock) stand as they are. More fields come in
-- here (M.AddHeadItem), the layout chains whatever is shown.
M.HEAD_ORDER = { "calendar", "compartment", "clock" }
M.HEAD_ITEMS = {
    calendar = { frame = function() return GameTimeFrame end, boxed = true },
    compartment = { frame = function() return AddonCompartmentFrame end, boxed = true },
    clock = { frame = function() return TimeManagerClockButton end },
}
function M.AddHeadItem(key, getFrame, boxed, index)
    M.HEAD_ITEMS[key] = { frame = getFrame, boxed = boxed }
    table.insert(M.HEAD_ORDER, index or (#M.HEAD_ORDER + 1), key)
end

local function layoutHead()
    if not head then return end
    ns.Combat:Defer(function()
        local o = ns.Config:Get("minimap")
        head:SetHeight(HEAD())
        M.AnchorHead()
        local cluster = MinimapCluster
        local tracking = cluster and cluster.Tracking
        local sc = MLook.ItemScale()
        -- Mirrored: tracking and zone on the right, the other items on the left.
        local mirror = o.headMirror
        local A, B = mirror and "RIGHT" or "LEFT", mirror and "LEFT" or "RIGHT"
        local sign = mirror and 1 or -1
        local pad, gap = MLook.PAD, MLook.GAP
        -- Leading: the tracking button in its box.
        local lead = Skin.IsWidget(tracking) and tracking:IsShown() and MLook.FitSlot(M, tracking) or nil
        if lead then place(lead, A, head, A, -sign * pad, 0) end
        -- Trailing: from the far end inwards; switched-off items take no place.
        local right
        for _, key in ipairs(M.HEAD_ORDER) do
            local item = M.HEAD_ITEMS[key]
            local frame = item and item.frame()
            if Skin.IsWidget(frame) and frame:IsShown() then
                local anchor = frame
                if item.boxed then
                    anchor = MLook.FitSlot(M, frame) or frame
                elseif frame.SetScale then
                    frame:SetScale(sc)
                end
                local k = anchor == frame and (frame.GetScale and frame:GetScale() or 1) or 1
                place(anchor, B, right or head, right and A or B, sign * (right and gap or pad) / k, 0)
                right = anchor
            end
        end
        local zone = cluster and cluster.ZoneTextButton
        if Skin.IsWidget(zone) then
            zone:ClearAllPoints()
            zone:SetPoint(A, lead or head, lead and B or A, -sign * (lead and 5 or pad + 2), 0)
            zone:SetPoint(B, right or head, right and A or B, sign * 5, 0)
            zone:SetHeight(HEAD() - 2)
        end
        -- Mail / crafting order indicator in a corner of the map, on a quiet badge.
        local ind = cluster and cluster.IndicatorFrame
        if Skin.IsWidget(ind) then
            local c = o.indicatorPos or "TOPLEFT"
            local inset = MLook.Corner(MLook.Rim() + 6, MLook.SlotSize())
            ind:ClearAllPoints()
            -- The corner of the visible card (border), not of the square map: on the wide map the
            -- square's top corner lies in the head band (tested 01.12.2026: the mail icon sat next
            -- to the zone name).
            ind:SetPoint(c, border or Minimap, c, c:find("LEFT") and inset or -inset, c:find("TOP") and -inset or inset)
            ind:SetFrameLevel(Minimap:GetFrameLevel() + 5)
            MLook.Indicator(M, ind)
        end
        -- Blizzard gives the zone text a fixed 110 px; spanned over the button it truncates with
        -- an ellipsis instead of running under the clock (tested 30.11.2026).
        if Skin.IsWidget(MinimapZoneText) and Skin.IsWidget(zone) then
            MinimapZoneText:ClearAllPoints()
            -- With the sub zone as a second line (Zone.lua) the name moves up and makes room.
            local Zone = ns.MinimapZone
            local dy = Zone.Offset()
            MinimapZoneText:SetHeight(dy > 0 and (o.zoneSize or 15) + 2 or HEAD() - 4)
            MinimapZoneText:SetWordWrap(false)
            if o.zoneAlign == "center" then
                -- In the middle of the whole band (wish 01.12.2026), as wide as the band leaves
                -- free between the items on both sides, so it never runs under the clock.
                local w = head:GetWidth() or 0
                local reserve = 0
                for _, f in ipairs({ lead, right }) do
                    if Skin.IsWidget(f) and f:IsShown() then
                        local fl, fr, hl, hr = f:GetLeft(), f:GetRight(), head:GetLeft(), head:GetRight()
                        if fl and fr and hl and hr then
                            local k = f:GetEffectiveScale() / head:GetEffectiveScale()
                            fl, fr = fl * k, fr * k
                            reserve = math.max(reserve, fr - hl, hr - fl)
                        end
                    end
                end
                if reserve <= 0 or reserve > w / 2 then reserve = 80 end
                MinimapZoneText:SetPoint("CENTER", head, "CENTER", 0, dy)
                MinimapZoneText:SetWidth(math.max(60, w - 2 * (reserve + 4)))
                MinimapZoneText:SetJustifyH("CENTER")
                Zone.Layout("CENTER")
            else
                -- Room for the state edge (Look.PaintAccent) at the name's leading side.
                local edge = MLook.AccentColor() and 8 or 2
                MinimapZoneText:SetPoint("LEFT", zone, "LEFT", mirror and 2 or edge, dy)
                MinimapZoneText:SetPoint("RIGHT", zone, "RIGHT", mirror and -edge or -2, dy)
                MinimapZoneText:SetJustifyH(mirror and "RIGHT" or "LEFT")
                Zone.Layout(mirror and "RIGHT" or "LEFT")
            end
            M.FitZone()
        end
        MLook.PaintAccent(M)
    end)
end
M.LayoutHead = layoutHead

-- Combat, instances and the pointer (fade, hide, show under the pointer): Visibility.lua.
function M.SituationAlpha() ns.MinimapVisibility.Apply() end

-- Re-applies shape and switches (options panel).
function M:Apply()
    -- Not started: the module is off or stands back for another minimap addon (OnEnable).
    if not M.started then return end
    MLook.Migrate(ns.Config:Get("minimap"))
    local X, F, V = ns.MinimapExtras, ns.MinimapFields, ns.MinimapVisibility
    -- The fields first: they decide whether the foot bar shows, and the shape's layout needs that.
    if F then F.Apply() end
    applyShape()
    applyVisibility()
    layoutHead()
    styleCard()
    styleHeader()
    styleClock()
    applyCoords()
    ns.MinimapPing.Apply()
    ns.MinimapNorth.Watch()
    X.CoordsCVar()
    X.BlizzardHeader()
    X.HookClicks()
    if not V.hidden then Minimap:EnableMouseWheel(ns.Config:Get("minimap").wheelZoom ~= false) end
    V.Apply()
    if ns.MinimapTray and ns.MinimapTray.Relayout then ns.MinimapTray:Relayout() end
    if ns.MinimapButton and ns.MinimapButton.Resize then ns.MinimapButton:Resize() end
    ns.MinimapZoneDock.Apply()
end

-- The zone name: font and outline (Look.TextEdge), Blizzard's art of the button hidden, the ink of
-- the setting. Blizzard recolors the zone text by PvP status (Minimap_Update); for every mode but
-- "pvp" a post-hook puts our ink back.
styleHeader = function()
    local cluster = MinimapCluster
    local zone = cluster and cluster.ZoneTextButton
    if Skin.IsWidget(zone) then
        Skin.Hide(zone.StateTexture)
        Skin.Hide(zone.AddTexture)
    end
    if Skin.IsWidget(MinimapZoneText) then
        MLook.StyleZone()
        if not M.zoneHooked then
            M.zoneHooked = true
            local busy = false
            hooksecurefunc(MinimapZoneText, "SetTextColor", function(self)
                local c = MLook.ZoneInk()
                if busy or not c then return end
                busy = true
                self:SetTextColor(c[1], c[2], c[3], 1)
                busy = false
            end)
        end
        local c = MLook.ZoneInk()
        if c then
            MinimapZoneText:SetTextColor(c[1], c[2], c[3], 1)
        elseif type(Minimap_Update) == "function" then
            Minimap_Update()  -- Blizzard's PvP colour again
        end
    end
    if cluster and Skin.IsWidget(cluster.Tracking) then Skin.Hide(cluster.Tracking.Background) end
    -- Zone or instance name and the sub zone (Zone.lua); its hook also keeps the fit and the
    -- state edge after each text Blizzard writes.
    ns.MinimapZone.Hook()
    ns.MinimapZone.Apply()
    M.FitZone()
end

styleClock = function() MLook.StyleClock() end

-- Surfaces, rings, step, state edge and button boxes (Look.Paint).
styleCard = function()
    if head then head:SetHeight(HEAD()) end
    MLook.Paint(M)
end

function M.PaintAccent() MLook.PaintAccent(M) end
function M.PaintButtons() MLook.PaintSlots(M) end

-- The zone name fits the space (redesign 01.12.2026: "Valley of Ho..."): it shrinks down to 9 pt
-- before Blizzard would end it with "...".
local fit = {}
function M.FitZone()
    local o = ns.Config:Get("minimap")
    local t = MinimapZoneText
    if not (o.zoneFit ~= false and Skin.IsWidget(t)) then return end
    local face, size = MLook.ZoneFace()
    local w = t:GetWidth() or 0
    if w <= 0 then return end
    local function width()
        if t.GetUnboundedStringWidth then return t:GetUnboundedStringWidth() or 0 end
        return t:GetStringWidth() or 0
    end
    local anton = o.zoneFont == "display"
    -- The same name in the same space with the same face: the size found last time, set once
    -- (the search set the font up to 20 times, each with a text measure).
    local name = t:GetText()
    local f = fit
    if ns.IsPlain(name) and f.name == name and f.w == w and f.face == face and f.size == size
        and f.anton == anton and f.edge == o.textEdge and f.outline == Theme.outline
        and f.shadow == Theme.outlineShadow then
        MLook.TextEdge(t, face, f.found, anton)
        return
    end
    local from = size
    MLook.TextEdge(t, face, size, anton)
    local sw = width()
    while sw > w and size > 9 do
        size = size - 0.5
        MLook.TextEdge(t, face, size, anton)
        sw = width()
    end
    if ns.IsPlain(name) then
        f.name, f.w, f.face, f.size, f.anton, f.found = name, w, face, from, anton, size
        f.edge, f.outline, f.shadow = o.textEdge, Theme.outline, Theme.outlineShadow
    else
        f.name = nil
    end
end

-- Mouse wheel zoom is Blizzard's (MinimapMixin:OnMouseWheel); the switch only turns the wheel off.
-- Zooming out by itself: after the last zoom change (MINIMAP_UPDATE_ZOOM) the map goes back to zoom 0.
local zoomGen = 0  -- only the last zoom change's timer acts
local function onZoom()
    local sec = ns.Config:Get("minimap").autoZoom or 0
    zoomGen = zoomGen + 1
    local base = ns.Config:Get("minimap").mapZoom or 0
    if sec <= 0 or (Minimap:GetZoom() or 0) == base then return end
    local gen = zoomGen
    ns.Scheduler:After(sec, function()
        if gen == zoomGen and (Minimap:GetZoom() or 0) ~= base then Minimap:SetZoom(base) end
    end)
end

-- Coordinates under the map, updated four times a second while the map shows. Outside the open
-- world (instances) the position is not given or may be secret: then the line stays empty.
local coordsText, coordsTicker
local coordsX, coordsY  -- the tenths last written (false: empty line)
local function updateCoords()
    if not coordsText then return end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and not ns.IsSecret(map) and C_Map.GetPlayerMapPosition(map, "player")
    local x, y = nil, nil
    if pos and pos.GetXY then x, y = pos:GetXY() end
    if x and y and not ns.IsSecret(x) and not ns.IsSecret(y) and (x > 0 or y > 0) then
        -- Standing still gives the same text four times a second: written only when a tenth changes.
        local kx, ky = math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5)
        if kx == coordsX and ky == coordsY then return end
        coordsX, coordsY = kx, ky
        coordsText:SetFormattedText("%.1f  %.1f", kx / 10, ky / 10)
    elseif coordsX ~= false then
        coordsX, coordsY = false, false
        coordsText:SetText("")
    end
end
-- The same position as a text for the info field "coords" (Fields.lua), or nil.
function M.CoordText()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and not ns.IsSecret(map) and C_Map.GetPlayerMapPosition(map, "player")
    if not (pos and pos.GetXY) then return nil end
    local x, y = pos:GetXY()
    if not (ns.IsPlain(x) and ns.IsPlain(y)) or not (x > 0 or y > 0) then return nil end
    return ("%.1f  %.1f"):format(x * 100, y * 100)
end

applyCoords = function()
    local on = ns.Config:Get("minimap").coords
    if on and not coordsText and border then
        -- On a frame above the map: the rim itself lies one level under it, a text on the rim
        -- would be covered by the map (found in the code review 02.12.2026).
        local over = CreateFrame("Frame", nil, Minimap)
        over:SetFrameLevel(Minimap:GetFrameLevel() + 3)
        over:SetAllPoints(border)
        Pins.own[over] = true
        coordsText = Theme:Text(over, nil, C.inkSoft, "labelBold")
        coordsText:SetDrawLayer("OVERLAY", 7)
        coordsText:SetPoint("BOTTOM", border, "BOTTOM", 0, 8)
    end
    -- Over the map: always the strong shadow, the outline of the setting.
    if coordsText then
        local key = ns.Config:Get("minimap").textEdge
        Theme:ApplyOutline(coordsText, Theme.bodyBold, Theme.fs.sm, key ~= "all" and key or nil, "", 2)
    end
    if coordsText then coordsText:SetShown(on) end
    if on and not coordsTicker then
        coordsTicker = ns.Scheduler:Every(0.25, function()
            -- Hidden for the situation (alpha 0, Visibility.lua): nothing to read.
            if Minimap:IsVisible() and not (ns.MinimapVisibility and ns.MinimapVisibility.hidden) then
                updateCoords()
            end
        end, M)
    elseif not on and coordsTicker then
        ns.Scheduler:Cancel(coordsTicker)
        coordsTicker = nil
    end
end

-- Clock: Blizzard's own settings through the time manager's toggles (Extras.lua), so its check
-- boxes, tooltip and calendar agree.
function M:SetClock(key, value) ns.MinimapExtras.SetClock(key, value) end
function M:GetClock(key) return ns.MinimapExtras.GetClock(key) end

-- Other minimap addons (code review 02.12.2026): the settings page was hidden behind a gate, but
-- the module ran on: it masked the map, took it out of the cluster and replaced OnMouseUp under
-- the other addon. Now the module does not start at all while such an addon is loaded, unless the
-- player chose "Trotzdem anzeigen" (setting "beside"). ElvUI counts only while its own minimap is
-- on (its private setting; read, never written).
M.OTHERS = { "SexyMap", "BasicMinimap", "ElvUI" }
local function elvMinimap()
    local E = rawget(_G, "ElvUI")
    local ok, on = pcall(function() return E[1].private.general.minimap.enable end)
    return not ok or on ~= false
end
function M.OtherAddon(ignoreChoice)
    if not ignoreChoice and ns.Config:Get("minimap").beside then return nil end
    if not (C_AddOns and C_AddOns.IsAddOnLoaded) then return nil end
    for _, a in ipairs(M.OTHERS) do
        if C_AddOns.IsAddOnLoaded(a) and (a ~= "ElvUI" or elvMinimap()) then return a end
    end
    return nil
end
-- "Trotzdem anzeigen" on the settings page: remembered, and the module starts now.
function M.ShowBeside()
    ns.Config:Get("minimap").beside = true
    if M:IsEnabled() and not M.started then ns.Combat:Defer(M.OnEnable, M) end
end

function M:OnEnable()
    if M.started or not Minimap then return end
    M.yielded = M.OtherAddon()
    if M.yielded then return end
    M.started = true
    MLook.Migrate(ns.Config:Get("minimap"))
    if ns.MinimapTakeover then ns.MinimapTakeover:Start() end
    buildBorder()
    if ns.MinimapTakeover then ns.MinimapTakeover:AdoptHeader(head) end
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
    ns.Events:Register("MINIMAP_UPDATE_ZOOM", M, onZoom)
    -- The map's scale (zoom step) once the world is in.
    local zoomOwner = {}
    ns.Events:Register("PLAYER_ENTERING_WORLD", zoomOwner, function()
        local z = ns.Config:Get("minimap").mapZoom or 0
        if z > 0 and Minimap.SetZoom then Minimap:SetZoom(math.min(z, (Minimap.GetZoomLevels and Minimap:GetZoomLevels() or 6) - 1)) end
    end)
    ns.MinimapVisibility.Start()
    ns.MinimapExtras.Start()
    ns.MinimapPing.Start()
    ns.MinimapNorth.Start()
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
            if ns.MinimapTakeover then ns.MinimapTakeover:AdoptLate(head) end
            styleClock()
            M:Apply()
        elseif addon == "Blizzard_HybridMinimap" then
            ns.MinimapExtras.Hybrid()
        end
        if ns.MinimapTray then ns.MinimapTray:Scan() end
    end)
    if ns.Config:Get("minimap").tray and ns.MinimapTray then ns.MinimapTray:Start(M.card or border) end
    ns.MinimapZoneDock.Start()
    -- Minimap button libraries (LibDBIcon and others) ask this global for the shape.
    -- It is the one documented exception to "no globals", and we never overwrite another addon's.
    -- The round shape answers "ROUND" (Paket 3), every other "SQUARE".
    if ns.Config:Get("minimap").square and not GetMinimapShape then
        GetMinimapShape = function() return MLook.Round() and "ROUND" or "SQUARE" end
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
