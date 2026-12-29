local _, ns = ...
local L = ns.L

-- Minimap module: frames and layout of the card (square, wide or round map, head band, switches
-- for Blizzard's buttons). Without the own frame, place and size stay with Edit Mode
-- (moving MinimapCluster from Lua taints Edit Mode).
local M = ns:NewModule("Minimap")
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("minimap", {
    square = true, head = true, tray = true, button = true,
    headHeight = 24, zoneFont = "display", zoneSize = 15,
    zoneColor = "text",  -- text | tint | pvp | accent
    clockSize = 12.5, clockFont = "body",
    borderColor = "hair",   -- ring of the card: hair | accent | class
    cardAlpha = 1,
    wheelZoom = true, autoZoom = 0,   -- seconds until the map zooms out again; 0 = never
    coords = false,
    trayColumns = 5, traySize = 30,
    slantWide = false,  -- shape "slant": a little wider than high
    takeover = true, mapSize = 220, mapScale = 1,   -- Borometer's own minimap frame (Takeover.lua)
    shape = "square",  -- square | rounded | round | slant (Slant.lua)
    show = { zone = true, clock = true, calendar = true, tracking = true, compartment = true, zoom = true,
        diel = true, landing = true, event = true },
    ringFieldPos = "bottom",  -- ring look: the text under or over the circle (bottom | top)
    ringFieldWidth = 0.68,  -- its width as a share of the map
    ringRow2 = true,        -- a second row in the field for clock and info fields
    ringSide = "right",     -- the side of the ring the buttons stand on (right | left)
    ringStart = 52,         -- angle of the first button, degrees above the horizontal
    ringGap = 4,            -- px between two buttons on the ring
    northAlways = false,    -- the north mark shows also while the map does not turn
    buttonMode = {},        -- key (tracking, calendar, compartment, boro) -> "hover"
    rightClick = "tray",    -- tray | tracking | micro | calendar | map | none
    mailGlow = true,        -- a calm glow behind the round mail tile
    buttonsPos = "head",    -- head | foot: where the boxed buttons stand
    buttonHover = false,    -- the boxed buttons show only under the pointer
    clockColor = "soft",    -- soft | gold
    veil = false,           -- square map: a dark veil on the upper and lower edge
    headPos = "top",        -- top | bottom (the head band above or below the map) | over (on the map) | ring (Look.Ring)
    headMirror = false,  -- mirrors the band
    headItemScale = 1,      -- size of the button boxes (Look.SLOT)
    indicatorPos = "TOPLEFT", -- mail / crafting order indicator: a corner of the map
    combatMode = "none",    -- none | fade | hide (in combat)
    combatAlpha = 0.3,
    instanceMode = "none",  -- none | fade | hide (in dungeons and raids)
    zoneAlign = "side",  -- side | center
    iconScale = 1,  -- size of the icons on the map
    headStyle = "band",  -- band | dark | flat
    headButtons = "plates",  -- plates | plain
    accentLine = "zone",  -- none | gold | class | zone
    zoneFit = true,         -- the zone name shrinks to fit instead of ending in "..."
    mapZoom = 0,  -- Blizzard's zoom step 0 to 5
    surface = "card",       -- card | head (the band as its own plate) | glass | none
    rim = 3,  -- px between card edge and map
    textEdge = "all",  -- a key of Look.OUTLINE_LIST or "all"
    beside = false,  -- stay active beside another minimap addon
    pvpMode = "none",       -- none | fade | hide in battlegrounds and arenas
    scenarioMode = "none",  -- none | fade | hide in scenarios and delves
    hover = "off",  -- off | all | bars
    middleClick = "micro",  -- micro (menu) | ping (Blizzard) | tracking | calendar | map | none
    extraPos = "BOTTOMLEFT", -- corner of the expansion and event buttons
    zoneSub = "off",  -- off | line | tip
    -- Info fields: place per field (off | head | foot | badge) and their order.
    fieldPos = { difficulty = "badge" },
    fieldOrder = {},
    difficultyPos = "TOP",  -- a corner or TOP
    latencyKind = "world",  -- world | home | both
    resetKind = "daily",    -- daily | weekly
    -- Addon tray.
    trayOrder = {},         -- keys in the player's order; empty = alphabetical
    trayExclude = {},       -- key -> "map" (stays outside) | "hide"
    trayHover = false,      -- the tray opens when the pointer rests on the map
    trayCompartment = true,  -- Blizzard's addon compartment in the tray
    pingName = false,  -- show who pinged
    pingOwn = true,         -- also for the player's own pings
    rotate = "edit",  -- edit | on | off
    north = true,           -- the "N" on the map's edge while it turns
    zoneDock = "off",  -- off | below | beside
})

-- Height of the head band.
local function HEAD() return ns.MinimapLook.HeadHeight() end

local border
-- Defined further down.
local styleHeader, styleClock, styleCard, applyCoords

local function shape()
    return Theme:MapShape(ns.Config:Get("minimap").shape, ns.MinimapTakeover.ViewSize())
end

local function mask()
    if ns.Config:Get("minimap").square then
        Minimap:SetMaskTexture(shape().mask)
        -- Blob rings are made for the round map and not cut by the mask: off.
        for _, method in ipairs({ "SetQuestBlobRingScalar", "SetTaskBlobRingScalar", "SetArchBlobRingScalar" }) do
            if type(Minimap[method]) == "function" then Minimap[method](Minimap, 0) end
        end
        -- Quest areas are drawn over the whole map frame, the mask does not cut them: off on a slanted map.
        if shape().lean then
            for _, kind in ipairs({ "Quest", "Task", "Arch" }) do
                for _, part in ipairs({ "Inside", "Outside", "Ring" }) do
                    local set = Minimap["Set" .. kind .. "Blob" .. part .. "Alpha"]
                    if type(set) == "function" then set(Minimap, 0) end
                end
            end
        end
    end
    -- Hidden by alpha: the atlas is set again on every config update.
    Skin.Hide(MinimapCompassTexture)
    Skin.Hide(MinimapCompassTextureUnderlay)
end

-- The rim lives on the minimap and scales with it; the head band is a separate frame on
-- the cluster or holder, because Blizzard does not scale the header items with the map.
local head
local MLook = ns.MinimapLook

-- Anchors the head band above or below the map.
function M.AnchorHead()
    if not border then return end
    local rim = MLook.Rim()
    local below = MLook.Below()
    -- Round map: the bands stand clear of the circle.
    local gap, cut = MLook.BandGap(), MLook.Cut()
    -- Puts a band under or above the map, on a slanted map only as wide as that edge.
    local function put(f, under)
        f:ClearAllPoints()
        if under then
            f:SetPoint("TOPLEFT", border, "BOTTOMLEFT", rim, rim - 1 - gap)
            f:SetPoint("TOPRIGHT", border, "BOTTOMRIGHT", -rim - cut, rim - 1 - gap)
        else
            f:SetPoint("BOTTOMLEFT", border, "TOPLEFT", rim + cut, -rim + 1 + gap)
            f:SetPoint("BOTTOMRIGHT", border, "TOPRIGHT", -rim, -rim + 1 + gap)
        end
    end
    local onMap = MLook.OnMap()
    if head then
        local ring = MLook.Ring()
        if onMap then
            -- On the map: along its upper edge, above the map and its pins.
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", border, "TOPLEFT", rim, -rim)
            head:SetPoint("TOPRIGHT", border, "TOPRIGHT", -rim, -rim)
        elseif ring then
            -- Free text under or over the circle.
            head:ClearAllPoints()
            if MLook.RingTop() then
                head:SetPoint("BOTTOM", border, "TOP", 0, 4)
            else
                head:SetPoint("TOP", border, "BOTTOM", 0, -4)
            end
            local share = math.max(0.5, math.min(0.9, ns.Config:Get("minimap").ringFieldWidth or 0.68))
            head:SetWidth((ns.MinimapTakeover.ViewSize() or 200) * (Minimap:GetScale() or 1) * share)
        else
            put(head, below)
        end
        -- Buttons in the foot bar: their boxes are drawn by the head band, so it lies above the foot.
        head:SetFrameLevel((onMap or ring) and Minimap:GetFrameLevel() + 4
            or M.headLevel + (MLook.ButtonsInFoot() and 1 or 0))
        if ns.MinimapTakeover then ns.MinimapTakeover:AdoptHeader(head) end
    end
    if M.foot then
        M.foot:SetHeight(MLook.ZoneRow())
        put(M.foot, not below)
    end
    MLook.Anchor(M)
end

local function buildBorder()
    border = CreateFrame("Frame", nil, Minimap)
    border:SetPoint("TOPLEFT", ns.MinimapTakeover.View(), "TOPLEFT", -3, 3)
    border:SetPoint("BOTTOMRIGHT", ns.MinimapTakeover.View(), "BOTTOMRIGHT", 3, -3)
    -- Below the map: only the map's edge shows.
    border:SetFrameLevel(math.max(0, Minimap:GetFrameLevel() - 1))
    M.border = border

    if ns.Config:Get("minimap").head and MinimapCluster then
        local takeover = ns.MinimapTakeover and ns.MinimapTakeover:Holder()
        head = CreateFrame("Frame", nil, takeover or MinimapCluster)
        head:SetHeight(HEAD())
        -- At the cluster's level: under the header items and the map.
        M.headLevel = (takeover or MinimapCluster):GetFrameLevel()
        -- The card's surfaces hang on a frame of their own that stays under the map, also when the
        -- head lies on the map.
        M.back = CreateFrame("Frame", nil, takeover or MinimapCluster)
        M.back:SetAllPoints(takeover or MinimapCluster)
        M.back:SetFrameLevel(M.headLevel)
        head:SetFrameLevel(M.headLevel)
        M.head = head
    end
    MLook.Build(M)
    M.AnchorHead()
end

-- Foot bar of the info fields, built when first wanted.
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
-- Height a band takes, with its seam.
local function bandExtra(f)
    if f == head and MLook.OnMap() then return 0 end
    -- Ring look: the text and its gap to the circle.
    if f == head and MLook.Ring() then return head:IsShown() and HEAD() + 4 or 0 end
    return f and f:IsShown() and (f == head and HEAD() or MLook.ZoneRow()) + 1 + MLook.BandGap() or 0
end

-- Head band: [tracking] zone ... clock [compartment] [calendar]. Blizzard re-anchors these in
-- SetHeaderUnderneath, so this runs again after it.
-- The player's own offset per element (settings, "Versatz"): key -> { x, y }.
M.OFFSET_KEYS = { "zone", "clock", "coords", "north", "tracking", "calendar", "compartment", "zoom", "mail" }
function M.Offset(key)
    local all = ns.Config:Get("minimap").offsets
    local t = all and all[key]
    return t and t.x or 0, t and t.y or 0
end
-- Which element a placed frame is. An offset moves this frame only: a frame anchored to it
-- takes the offset out again.
local nudge = setmetatable({}, { __mode = "k" })
local function nudgeOf(frame)
    local key = frame and nudge[frame]
    if key then return M.Offset(key) end
    return 0, 0
end
local function place(frame, point, rel, relPoint, x, y)
    if not Skin.IsWidget(frame) then return end
    local dx, dy = nudgeOf(frame)
    local rx, ry = nudgeOf(rel)
    frame:ClearAllPoints()
    frame:SetPoint(point, rel, relPoint, (x or 0) + dx - rx, (y or 0) + dy - ry)
end

local baseSize  -- the square size Blizzard gave the minimap

-- Day/night sun (Forever): into the top right corner of the rim.
local function placeDiel()
    local diel = MinimapCluster and MinimapCluster.DielFrame
    if not Skin.IsWidget(diel) or not border then return end
    diel:ClearAllPoints()
    -- Round map: on the circle.
    local d = MLook.CornerCenter(20, 12)
    diel:SetPoint("CENTER", border, "TOPRIGHT", -d, -d)
end

-- Zoom buttons and Zygor's icon go into the bottom corners of the rim; Zygor's is held there
-- when Zygor places it again.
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
-- Zygor builds its icon after us: placed again later.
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

-- The zoom pair on one plate.
local function placeZoom()
    if not border then return end
    local zin, zout = Minimap.ZoomIn, Minimap.ZoomOut
    local k = MLook.SlotSize() / 17   -- Blizzard's buttons are 17 wide
    local inset = (MLook.Rim() + 5) / math.max(0.1, Minimap:GetScale() or 1)
    inset = MLook.Corner(inset, MLook.SlotSize() * 1.5)  -- round map: inside the circle
    -- Head on the map: the corner belongs to the boxed buttons, the zoom pair stands above them.
    local lift = MLook.OnMap() and head and MLook.SlotSize() + 4 or 0
    local zx, zy = M.Offset("zoom")
    zx = zx + MLook.CornerCut("BOTTOMRIGHT")
    if Skin.IsWidget(zout) then
        if zout.SetScale then zout:SetScale(k) end
        zout:ClearAllPoints()
        zout:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", (zx - inset) / k, (zy + inset + lift) / k)
    end
    if Skin.IsWidget(zin) then
        if zin.SetScale then zin:SetScale(k) end
        zin:ClearAllPoints()
        if Skin.IsWidget(zout) then
            zin:SetPoint("BOTTOM", zout, "TOP", 0, 1)
        else
            zin:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", (zx - inset) / k, (zy + inset + lift + 20) / k)
        end
    end
    MLook.Zoom(M)
end

-- Edit Mode's box: the cluster's Selection frame is anchored to our card and the clamp insets
-- follow it. The square minimap stays on screen (the game shifts its drawing otherwise).
-- Edit Mode recomputes the insets on drag; a hook puts ours back.
local function clampInsets()
    if ns.MinimapTakeover and ns.MinimapTakeover:Active() then return end
    local cluster = MinimapCluster
    local sel = cluster and cluster.Selection
    if not Skin.IsWidget(sel) or type(cluster.SetClampRectInsets) ~= "function" then return end
    local cl, cr, ct, cb = cluster:GetLeft(), cluster:GetRight(), cluster:GetTop(), cluster:GetBottom()
    local sl, sr, st, sb = sel:GetLeft(), sel:GetRight(), sel:GetTop(), sel:GetBottom()
    if not (cl and cr and ct and cb and sl and sr and st and sb) then return end
    local mv = ns.MinimapTakeover.View()
    local ml, mr, mt, mb = mv:GetLeft(), mv:GetRight(), mv:GetTop(), mv:GetBottom()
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
    -- The card's box.
    local card = M.card or border
    sel:ClearAllPoints()
    sel:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
    sel:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
    clampInsets()
end
M.FitClamp = fitClamp

-- Addon pins outside the circle: Pins.lua.
local Pins = ns.MinimapPins
M.FilterPins = Pins.Filter
function M:ReportPins() Pins.Report() end

local function applyShape()
    if not border then return end
    ns.Combat:Defer(function()
        local T = ns.MinimapTakeover
        if T and T:Active() then
            -- Bands and seams above and below the map.
            T:Layout(bandExtra(head), bandExtra(M.foot))
        else
            -- In Blizzard's own frame the map stays the square Blizzard made it.
            baseSize = baseSize or Minimap:GetWidth()
            if baseSize then Minimap:SetSize(baseSize, baseSize) end
        end
        border:ClearAllPoints()
        -- The rim keeps its width when the map is scaled.
        local e = MLook.Rim() / math.max(0.1, Minimap:GetScale() or 1)
        local view = ns.MinimapTakeover.View()
        border:SetPoint("TOPLEFT", view, "TOPLEFT", -e, e)
        border:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", e, -e)
        M.AnchorHead()
        mask()
        placeDiel()
        placeZoom()
        placeZygor()
        local X = ns.MinimapExtras
        X.IconScale()
        X.Hybrid()
        X.PlaceButtons()
        Pins.Apply()
        fitClamp()
        if C_Timer then C_Timer.After(0, function() ns.Combat:Defer(fitClamp) end) end
    end)
end

-- Switches for Blizzard's small buttons: hidden again whenever Blizzard shows them; switched
-- on, only frames hidden by us are shown.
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
        -- Expansion and event button.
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

-- Items of the band after the zone name, from the far end inwards.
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

-- The mail sign in its corner of the map.
function M.MailCorner(ind)
    local c = ns.Config:Get("minimap").indicatorPos or "TOPLEFT"
    local inset = MLook.Corner(MLook.Rim() + 6, MLook.SlotSize())
    local mx, my = M.Offset("mail")
    ind:ClearAllPoints()
    -- Corner of the visible card, not of the square map.
    ind:SetPoint(c, border or Minimap, c, (c:find("LEFT") and inset or -inset) + mx + MLook.CornerCut(c),
        (c:find("TOP") and -inset or inset) + my)
end

local function layoutHead()
    if not head then return end
    ns.Combat:Defer(function()
        local o = ns.Config:Get("minimap")
        head:SetHeight(HEAD())
        M.AnchorHead()
        if MLook.Slant() then
            MLook.LayoutSlant(M)
            MLook.PaintAccent(M)
            return
        end
        MLook.ClockEdge(nil)
        local cluster = MinimapCluster
        local tracking = cluster and cluster.Tracking
        local sc = MLook.ItemScale()
        -- Mirrored: tracking and zone right, the rest left.
        local mirror = o.headMirror
        local A, B = mirror and "RIGHT" or "LEFT", mirror and "LEFT" or "RIGHT"
        local sign = mirror and 1 or -1
        local pad, gap = MLook.PAD, MLook.GAP
        -- Leading: the tracking button.
        local lead = Skin.IsWidget(tracking) and tracking:IsShown() and MLook.FitSlot(M, tracking) or nil
        if lead then nudge[lead] = "tracking" end
        -- On the map the boxed buttons stand in a row in the bottom right corner; the zoom pair,
        -- which only shows under the pointer, stands above them.
        local onMap, corner = MLook.OnMap(), nil
        -- Ring look: boxed buttons sit on the ring, from the top right downwards; the rest hangs
        -- under the zone's field.
        local ring, onRing, under = MLook.Ring(), 0, nil
        local ringStep = MLook.RingStep()
        local function onCircle(f, angle)
            MLook.OnRing(f, angle)
            f:SetFrameLevel(Minimap:GetFrameLevel() + 5)
        end
        local function toRing(box)
            onCircle(box, (o.ringStart or 52) - ringStep * onRing)
            onRing = onRing + 1
        end
        -- Second row of the field: the first item left of the middle, the next ones right of it.
        -- Without a second row they hang under the field.
        local rowY = MLook.RingRows() and MLook.ROW2 / 2 + 1 or -(MLook.ROW2 / 2 + 2)
        local function toUnder(frame, count)
            local k = frame.GetScale and frame:GetScale() or 1
            if under then
                place(frame, "LEFT", head, "BOTTOM", 5 / k, rowY / k)
            elseif count > 1 then
                place(frame, "RIGHT", head, "BOTTOM", -5 / k, rowY / k)
            else
                place(frame, "CENTER", head, "BOTTOM", 0, rowY / k)
            end
            under = frame
        end
        local inFoot, footLast = MLook.ButtonsInFoot() and M.foot or nil, nil
        local function toFoot(box)
            if footLast then
                place(box, "RIGHT", footLast, "LEFT", -gap, 0)
            else
                place(box, "RIGHT", inFoot, "RIGHT", -pad, 0)
            end
            footLast = box
        end
        local function toCorner(box)
            if corner then
                place(box, "RIGHT", corner, "LEFT", -gap, 0)
            else
                local inset = MLook.Rim() + 3
                place(box, "BOTTOMRIGHT", border, "BOTTOMRIGHT", -inset, inset)
            end
            corner = box
        end
        if lead and ring then
            toRing(lead)
            lead = nil
        elseif lead and inFoot then
            toFoot(lead)
            lead = nil
        elseif lead and onMap then
            toCorner(lead)
            lead = nil
        elseif lead then
            place(lead, A, head, A, -sign * pad, 0)
        end
        -- Trailing: from the far end inwards.
        local right
        -- Ring look: how many items share the second row.
        local plain = 0
        for _, key in ipairs(M.HEAD_ORDER) do
            local item = M.HEAD_ITEMS[key]
            local frame = item and item.frame()
            if item and not item.boxed and Skin.IsWidget(frame) and frame:IsShown() then plain = plain + 1 end
        end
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
                nudge[anchor] = key
                if ring then
                    if anchor ~= frame then toRing(anchor) else toUnder(frame, plain) end
                elseif inFoot and anchor ~= frame then
                    toFoot(anchor)
                elseif onMap and anchor ~= frame then
                    toCorner(anchor)
                else
                    local k = anchor == frame and (frame.GetScale and frame:GetScale() or 1) or 1
                    place(anchor, B, right or head, right and A or B, sign * (right and gap or pad) / k, 0)
                    right = anchor
                end
            end
        end
        -- The mail symbol in the head band stands before the clock and the buttons; the zone name ends at it.
        local mail, mailAt = cluster and cluster.IndicatorFrame, right
        if Skin.IsWidget(mail) then nudge[mail] = "mail" end
        if Skin.IsWidget(mail) and o.indicatorPos == "head" and not ring and not onMap then
            -- Placed now: with Blizzard's old anchors the zone name and the sign would hang on each other.
            place(mail, B, mailAt or head, mailAt and A or B, sign * (mailAt and gap + 2 or pad), 0)
            right = mail
        end
        local zone = cluster and cluster.ZoneTextButton
        if Skin.IsWidget(zone) then
            zone:ClearAllPoints()
            if ring then
                -- The upper row of the field.
                zone:SetPoint("TOPLEFT", head, "TOPLEFT", 4, -1)
                zone:SetPoint("TOPRIGHT", head, "TOPRIGHT", -4, -1)
            else
                -- The zone's room does not follow the offsets of its neighbours.
                local lx, ly = nudgeOf(lead)
                local rx, ry = nudgeOf(right)
                zone:SetPoint(A, lead or head, lead and B or A, -sign * (lead and 5 or pad + 2) - lx, -ly)
                zone:SetPoint(B, right or head, right and A or B, sign * 5 - rx, -ry)
            end
            zone:SetHeight(MLook.ZoneRow() - 2)
        end
        -- Mail indicator in a corner of the map.
        local ind = cluster and cluster.IndicatorFrame
        if Skin.IsWidget(ind) then
            local c = o.indicatorPos or "TOPLEFT"
            local inset = MLook.Corner(MLook.Rim() + 6, MLook.SlotSize())
            ind:ClearAllPoints()
            if ring then
                -- On the ring, opposite the buttons.
                onCircle(ind, 128)
            elseif c == "head" and not onMap then
                -- In the head band: placed above, before the zone name took its room.
                place(ind, B, mailAt or head, mailAt and A or B, sign * (mailAt and gap + 2 or pad), 0)
            elseif c == "head" then
                place(ind, "TOPLEFT", border, "TOPLEFT", inset, -(inset + HEAD()))
            else
                M.MailCorner(ind)
            end
            ind:SetFrameLevel(Minimap:GetFrameLevel() + 5)
            -- In the head band the sign stands without its tile.
            MLook.Indicator(M, ind, c == "head" and not ring and not onMap)
        end
        -- Zone text spans the button, so it truncates instead of running under the clock.
        if Skin.IsWidget(MinimapZoneText) and Skin.IsWidget(zone) then
            MinimapZoneText:ClearAllPoints()
            -- A second line moves the name up.
            local Zone = ns.MinimapZone
            local dy = Zone.Offset()
            local zx, zy = M.Offset("zone")
            MinimapZoneText:SetHeight(dy > 0 and (o.zoneSize or 15) + 2 or MLook.ZoneRow() - 4)
            MinimapZoneText:SetWordWrap(false)
            if ring then
                -- The upper row is the zone's alone.
                MinimapZoneText:SetPoint("CENTER", head, "TOP", zx, dy + zy - MLook.ZoneRow() / 2)
                MinimapZoneText:SetWidth(math.max(60, (head:GetWidth() or 0) - 28))
                MinimapZoneText:SetJustifyH("CENTER")
                Zone.Layout("CENTER")
            elseif o.zoneAlign == "center" then
                -- Centred: as wide as the band leaves free on both sides.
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
                MinimapZoneText:SetPoint("CENTER", head, "CENTER", zx, dy + zy)
                MinimapZoneText:SetWidth(math.max(60, w - 2 * (reserve + 4)))
                MinimapZoneText:SetJustifyH("CENTER")
                Zone.Layout("CENTER")
            else
                -- Room for the state edge.
                local edge = MLook.AccentColor() and 8 or 2
                MinimapZoneText:SetPoint("LEFT", zone, "LEFT", (mirror and 2 or edge) + zx, dy + zy)
                MinimapZoneText:SetPoint("RIGHT", zone, "RIGHT", (mirror and -edge or -2) + zx, dy + zy)
                MinimapZoneText:SetJustifyH(mirror and "RIGHT" or "LEFT")
                Zone.Layout(mirror and "RIGHT" or "LEFT")
            end
            M.FitZone()
        end
        MLook.PaintAccent(M)
    end)
end
M.LayoutHead = layoutHead

-- Combat, instances, pointer: Visibility.lua.
function M.SituationAlpha() ns.MinimapVisibility.Apply() end

-- Re-applies shape and switches.
function M:Apply()
    -- Not started: off or standing back.
    if not M.started then return end
    MLook.Migrate(ns.Config:Get("minimap"))
    local X, F, V = ns.MinimapExtras, ns.MinimapFields, ns.MinimapVisibility
    -- Fields first: they decide whether the foot bar shows.
    if F then F.Apply() end
    applyShape()
    applyVisibility()
    layoutHead()
    styleCard()
    styleHeader()
    styleClock()
    applyCoords()
    MLook.Veil(M)
    ns.MinimapPing.Apply()
    ns.MinimapNorth.Apply()  -- also the outline of the mark
    X.CoordsCVar()
    X.BlizzardHeader()
    X.HookClicks()
    if not V.hidden then Minimap:EnableMouseWheel(ns.Config:Get("minimap").wheelZoom ~= false) end
    V.Apply()
    if ns.MinimapTray and ns.MinimapTray.Relayout then ns.MinimapTray:Relayout() end
    if ns.MinimapButton and ns.MinimapButton.Resize then ns.MinimapButton:Resize() end
    ns.MinimapZoneDock.Apply()
end

-- Zone name: font, outline, ink. Blizzard recolors it by PvP status; a post-hook puts ours back.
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
    -- Zone or instance name and sub zone.
    ns.MinimapZone.Hook()
    ns.MinimapZone.Apply()
    M.FitZone()
end

styleClock = function() MLook.StyleClock() end

-- Surfaces, rings, step, state edge, button boxes.
styleCard = function()
    if head then head:SetHeight(HEAD()) end
    MLook.Paint(M)
end

function M.PaintAccent() MLook.PaintAccent(M) end
function M.PaintButtons() MLook.PaintSlots(M) end

-- The zone name shrinks down to 9 pt to fit.
local fit = {}
function M.FitZone()
    local o = ns.Config:Get("minimap")
    local t = MinimapZoneText
    if not (o.zoneFit ~= false and Skin.IsWidget(t)) then return end
    local face, size, anton = MLook.ZoneFace()
    local w = t:GetWidth() or 0
    if w <= 0 then return end
    local function width()
        if t.GetUnboundedStringWidth then return t:GetUnboundedStringWidth() or 0 end
        return t:GetStringWidth() or 0
    end
    -- Same name, space and face: the size found last time.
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

-- Wheel zoom is Blizzard's; the switch only turns it off. Auto zoom-out after the last change.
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

-- Coordinates under the map, four times a second while it shows. In instances the position
-- is missing or secret: the line stays empty.
local coordsText, coordsTicker
local coordsX, coordsY  -- the tenths last written (false: empty line)
local function updateCoords()
    if not coordsText then return end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and not ns.IsSecret(map) and C_Map.GetPlayerMapPosition(map, "player")
    local x, y = nil, nil
    if pos and pos.GetXY then x, y = pos:GetXY() end
    if x and y and not ns.IsSecret(x) and not ns.IsSecret(y) and (x > 0 or y > 0) then
        -- Written only when a tenth changes.
        local kx, ky = math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5)
        if kx == coordsX and ky == coordsY then return end
        coordsX, coordsY = kx, ky
        coordsText:SetFormattedText("%.1f  %.1f", kx / 10, ky / 10)
    elseif coordsX ~= false then
        coordsX, coordsY = false, false
        coordsText:SetText("")
    end
end
-- The position as text for the info field, or nil.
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
        -- On a frame above the map (the rim lies under it).
        local over = CreateFrame("Frame", nil, Minimap)
        over:SetFrameLevel(Minimap:GetFrameLevel() + 3)
        over:SetAllPoints(border)
        Pins.own[over] = true
        coordsText = Theme:Text(over, nil, C.inkSoft, "labelBold")
        coordsText:SetDrawLayer("OVERLAY", 7)
    end
    if coordsText then
        -- With the veil the corner is free: the boxed buttons stand on the right.
        coordsText:ClearAllPoints()
        local cx, cy = M.Offset("coords")
        if ns.Config:Get("minimap").veil and not MLook.Round() then
            coordsText:SetPoint("BOTTOMLEFT", border, "BOTTOMLEFT", 8 + cx, 8 + cy)
        else
            coordsText:SetPoint("BOTTOM", border, "BOTTOM", cx, 8 + cy)
        end
    end
    -- Over the map: strong shadow.
    if coordsText then
        local key = ns.Config:Get("minimap").textEdge
        Theme:ApplyOutline(coordsText, Theme.bodyBold, Theme.fs.sm, key ~= "all" and key or nil, "", 2)
    end
    if coordsText then coordsText:SetShown(on) end
    if on and not coordsTicker then
        coordsTicker = ns.Scheduler:Every(0.25, function()
            -- Hidden for the situation: nothing to read.
            if Minimap:IsVisible() and not (ns.MinimapVisibility and ns.MinimapVisibility.hidden) then
                updateCoords()
            end
        end, M)
    elseif not on and coordsTicker then
        ns.Scheduler:Cancel(coordsTicker)
        coordsTicker = nil
    end
end

-- Clock settings through the time manager's toggles.
function M:SetClock(key, value) ns.MinimapExtras.SetClock(key, value) end
function M:GetClock(key) return ns.MinimapExtras.GetClock(key) end

-- Other minimap addons: the module does not start while one is loaded, unless "beside" is set.
-- ElvUI's setting is read, never written.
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
-- "Trotzdem anzeigen": remembered, the module starts now.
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
    -- The map's zoom step once the world is in.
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
    -- GetMinimapShape for button libraries: the one global we set, never over another addon's.
    if ns.Config:Get("minimap").square and not GetMinimapShape then
        GetMinimapShape = function() return MLook.Round() and "ROUND" or "SQUARE" end
    end
end

-- /boro minimap debug: sizes and anchors.
function M:Report()
    local P = ns.Debug.Print
    local o = ns.Config:Get("minimap")
    local function rect(f)
        if not Skin.IsWidget(f) or not f:GetLeft() then return "-" end
        return ("%.0f,%.0f %.0fx%.0f s%.2f"):format(f:GetLeft(), f:GetBottom(), f:GetWidth(), f:GetHeight(),
            f:GetEffectiveScale())
    end
    P(L("Minimap: Form %s, quadratisch %s, Basis %s"):format(tostring(o.shape), tostring(o.square), tostring(baseSize)))
    P("  Minimap " .. rect(Minimap) .. ", Rand " .. rect(border) .. ", Kopf " .. rect(head))
    local box = MinimapCluster and MinimapCluster.MinimapContainer
    P("  Behälter " .. rect(box) .. ", Cluster " .. rect(MinimapCluster) .. ", Auswahl "
        .. rect(MinimapCluster and MinimapCluster.Selection))
    local _, rel, _, x, y = border and border:GetPoint(1)
    P(L("  Rand-Anker oben %s %.1f, Form %s"):format(rel == Minimap and "Minimap" or tostring(rel), y or 0,
        GetMinimapShape and GetMinimapShape() or "-"))
end

function M:OnDisable()
    ns.Debug.Print("Minimap: Ausschalten wirkt nach /reload.")
end
