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
    -- Added 30.11.2026 (wish: more settings):
    headHeight = 24, zoneFont = "display", zoneSize = 15, zoneColor = "pvp",  -- pvp | text | accent
    clockSize = 12.5, clockFont = "body", borderColor = "hair", cardAlpha = 1,                     -- hair | accent | class
    wheelZoom = true, autoZoom = 0,   -- seconds until the map zooms out again; 0 = never
    coords = false,
    trayColumns = 5, traySize = 30,
    takeover = true, mapSize = 220, mapScale = 1,   -- Borometer's own minimap frame (Takeover.lua)
    shape = "square",  -- square | 43 | 169
    shapeMode = "mask", -- only mask; "size" was removed after the test (see sizeMode)
    show = { zone = true, clock = true, calendar = true, tracking = true, compartment = true, zoom = true,
        diel = true },
    -- Added 30.11.2026 (wish: place the buttons, hide in combat):
    headPos = "top",        -- top | bottom (the head band above or below the map)
    headMirror = false,     -- tracking and zone right, clock, compartment, calendar left
    headItemScale = 1,      -- size of the head band's buttons
    indicatorPos = "TOPLEFT", -- mail / crafting order indicator: a corner of the map
    combatMode = "none",    -- none | fade | hide (in combat)
    combatAlpha = 0.3,
    instanceMode = "none",  -- none | fade | hide (in dungeons and raids)
    -- Added 01.12.2026 (wish: zone name in the middle, map icons bigger or smaller):
    zoneAlign = "side",     -- side (beside the tracking button) | center (middle of the head band)
    iconScale = 1,          -- size of the icons on the map (own frame only; Takeover.lua)
    -- Added 01.12.2026 (redesign: header, accents, more settings):
    headStyle = "band",     -- band (metal band) | dark (pitch) | glass (see-through)
    headButtons = "plates", -- plates (BoroUI control plates behind tracking, calendar, compartment) | plain
    accentLine = "gold",    -- none | gold | class | zone (PvP colour of the zone): a line between band and map
    zoneFit = true,         -- the zone name shrinks to fit instead of ending in "..."
    mapZoom = 0,            -- the map's scale: Blizzard's zoom step 0 (widest) to 5, also after auto zoom-out
})

-- Head band of the map card (tracking, zone, clock, calendar, compartment); height from settings.
local function HEAD() return math.max(18, math.min(40, ns.Config:Get("minimap").headHeight or 24)) end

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

-- DESIGN.md: something that lies over the world is a card: cool hairline ring, gold light edge.
-- The minimap stays square (a map is content, not a control).
-- The rim lives on the minimap and scales with it (Edit Mode size). The head band is a separate
-- frame on MinimapCluster: Blizzard does not scale the header items with the map
-- (scaleMinimapHeader = false), so band and items share one scale. Tested 30.11.2026: a band on the
-- minimap grew to twice its height at 200 % while the items inside stayed small.
local head

-- The head band above or below the map (setting headPos).
function M.AnchorHead()
    if not head or not border then return end
    head:ClearAllPoints()
    if ns.Config:Get("minimap").headPos == "bottom" then
        head:SetPoint("TOPLEFT", border, "BOTTOMLEFT", 0, 1)
        head:SetPoint("TOPRIGHT", border, "BOTTOMRIGHT", 0, 1)
    else
        head:SetPoint("BOTTOMLEFT", border, "TOPLEFT", 0, -1)
        head:SetPoint("BOTTOMRIGHT", border, "TOPRIGHT", 0, -1)
    end
end

local function buildBorder()
    border = CreateFrame("Frame", nil, Minimap)
    border:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -3, 3)
    border:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 3, -3)
    -- Below the map: only the rim shows, the map draws over the fill.
    border:SetFrameLevel(math.max(0, Minimap:GetFrameLevel() - 1))
    M.borderPlate = Theme:Plate(border, { grad = Theme.grad.lift1, ring = C.hairStrong })
    M.border = border

    if not ns.Config:Get("minimap").head or not MinimapCluster then return end
    local takeover = ns.MinimapTakeover and ns.MinimapTakeover:Holder()
    head = CreateFrame("Frame", nil, takeover or MinimapCluster)
    head:SetHeight(HEAD())
    -- Flush on the rim: same width as the card, one pixel overlap so the rings meet.
    M.AnchorHead()
    -- At the cluster's own level: its regions lie under the header items (children, one higher).
    head:SetFrameLevel((takeover or MinimapCluster):GetFrameLevel())
    M.headPlate = Theme:Plate(head, { grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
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
        icon:SetPoint("BOTTOMLEFT", border, "BOTTOMLEFT", 6, 6)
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

-- Addon pins (HereBeDragons: Foreverwisp, quest and gathering addons) are placed within the whole
-- square of the Minimap; the mask does not cut frames, so on 4:3 and 16:9 they stood out over the
-- card in the cropped stripes (tested 30.11.2026, Foreverwisp). A light poll (0.2 s, only while
-- the map is shown and the shape is wide) sets alpha 0 on pins whose centre lies outside the
-- visible band and gives it back once they are inside. Pins are: HereBeDragons' own list, small
-- foreign children of the Minimap, and small children of foreign containers on the Minimap (the
-- first version only looked at direct children and set alpha once; the pin still showed,
-- 30.11.2026). A hook keeps alpha 0 when the owner sets it again. Only alpha is touched, and only
-- on frames this hid; Blizzard's and Borometer's frames are skipped.
local PIN_MAX = 64
local pinHidden = setmetatable({}, { __mode = "k" })
local pinHooked = setmetatable({}, { __mode = "k" })
local pinPoll
local pinBusy = false

local OWN = { "^Minimap", "^Borometer", "^LibDBIcon", "^GameTime", "^TimeManager", "^QueueStatus",
    "^ExpansionLandingPage", "^AddonCompartment" }

local function foreignFrame(child)
    if child == border or child == Minimap.ZoomIn or child == Minimap.ZoomOut or child == Minimap.ZoomHitArea then
        return false
    end
    local name = child.GetName and child:GetName()
    if type(name) == "string" then
        for _, pat in ipairs(OWN) do
            if name:find(pat) then return false end
        end
    end
    return true
end

-- Pins are small against the map (a fixed 64 missed pins on a large, scaled map); compared in
-- screen units, so a pin with its own scale counts right.
local function small(f)
    local ratio = (f:GetEffectiveScale() or 1) / (Minimap:GetEffectiveScale() or 1)
    local limit = math.max(PIN_MAX, (Minimap:GetWidth() or 0) * 0.3)
    return (f:GetWidth() or 0) * ratio <= limit and (f:GetHeight() or 0) * ratio <= limit
end

local function addCandidate(child, out)
    if not foreignFrame(child) then return end
    -- Zygor's waypoint markers count whatever their size (their arrow can make them larger than
    -- a pin; they are clamped into the band, not hidden; checkPin).
    local okN, cname = pcall(child.GetName, child)
    if okN and type(cname) == "string" and cname:find("^ZGVMarker") then
        out[child] = true
        return
    end
    if small(child) then
        out[child] = true
    else
        for _, sub in ipairs({ child:GetChildren() }) do
            if small(sub) then out[sub] = true end
        end
    end
end

local function pinCandidates(out)
    for _, child in ipairs({ Minimap:GetChildren() }) do
        pcall(addCandidate, child, out)
    end
    local hbd = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    if hbd and type(hbd.minimapPins) == "table" then
        for pin in pairs(hbd.minimapPins) do
            if type(pin) == "table" and pin.GetCenter then out[pin] = true end
        end
    end
    for pin in pairs(pinHidden) do out[pin] = true end
    return out
end

-- A pin and its own textures go to alpha 0: an alpha animation on the pin (Foreverwisp's edge
-- marker pulses) overrides the frame's alpha without SetAlpha, so the hook alone did not hold it
-- (30.11.2026); textures at 0 stay invisible under such an animation, and an animation on a
-- texture stays invisible under the frame at 0. Old texture alphas come back with the pin.
local regionAlpha = setmetatable({}, { __mode = "k" })
local ignoredAlpha = setmetatable({}, { __mode = "k" })  -- textures that ignored their pin's alpha

local function keepHidden(self)
    if pinBusy or not (pinHidden[self] or regionAlpha[self]) then return end
    pinBusy = true
    self:SetAlpha(0)
    pinBusy = false
end

-- Pins that BoroUI hid with Hide() (not only alpha): Questie draws some icons in a way alpha does
-- not reach (tested 01.12.2026: QuestieFrame922 at alpha 0 with its texture at 0 still showed an
-- envelope over the head band). While hidden, a Show from the owner is undone; a Hide from the
-- owner means the owner wants it gone, so it is not shown again by BoroUI.
local pinOff = setmetatable({}, { __mode = "k" })
local visHooked = setmetatable({}, { __mode = "k" })
local function keepOff(self)
    if pinBusy or not pinHidden[self] then return end
    pinBusy = true
    self:Hide()
    pinBusy = false
end
local function ownerHid(self)
    if pinBusy then return end
    pinOff[self] = nil
end

local function hidePin(pin)
    if not pinHooked[pin] and type(pin.SetAlpha) == "function" then
        pinHooked[pin] = true
        hooksecurefunc(pin, "SetAlpha", keepHidden)
    end
    if not visHooked[pin] and type(pin.Show) == "function" and type(pin.Hide) == "function" then
        visHooked[pin] = true
        hooksecurefunc(pin, "Show", keepOff)
        hooksecurefunc(pin, "Hide", ownerHid)
    end
    pinHidden[pin] = true
    pinBusy = true
    -- Hide() only for pins whose place is known from their anchor (CENTER on the minimap): their
    -- position stays readable while hidden. Others are measured on screen and only go to alpha 0,
    -- or they could never come back.
    local okP, p, rel = pcall(pin.GetPoint, pin, 1)
    if pin:IsShown() and okP and p == "CENTER" and rel == Minimap then
        pinOff[pin] = true
        pin:Hide()
    end
    pin:SetAlpha(0)
    for _, r in ipairs({ pin:GetRegions() }) do
        if type(r.SetAlpha) == "function" and type(r.GetAlpha) == "function" then
            if regionAlpha[r] == nil then
                regionAlpha[r] = r:GetAlpha() or 1
                if not pinHooked[r] then
                    pinHooked[r] = true
                    hooksecurefunc(r, "SetAlpha", keepHidden)
                end
            end
            r:SetAlpha(0)
            -- A texture that ignores its frame's alpha stays visible under a frame at 0 (Questie's
            -- pins; tested 01.12.2026: QuestieFrame922 was "hidden" at alpha 0 and still drawn).
            if type(r.SetIgnoreParentAlpha) == "function" and type(r.IsIgnoringParentAlpha) == "function"
                and r:IsIgnoringParentAlpha() then
                ignoredAlpha[r] = true
                r:SetIgnoreParentAlpha(false)
            end
        end
    end
    pinBusy = false
end

local function showPin(pin)
    pinHidden[pin] = nil
    pin:SetAlpha(1)
    if pinOff[pin] then
        pinOff[pin] = nil
        pinBusy = true
        pin:Show()
        pinBusy = false
    end
    for _, r in ipairs({ pin:GetRegions() }) do
        local a = regionAlpha[r]
        if a ~= nil then
            regionAlpha[r] = nil
            r:SetAlpha(a)
        end
        if ignoredAlpha[r] then
            ignoredAlpha[r] = nil
            r:SetIgnoreParentAlpha(true)
        end
    end
end

-- A pin's own scale against the minimap's (offsets in SetPoint count in the pin's units).
local function pinScale(pin)
    local ok, a = pcall(pin.GetEffectiveScale, pin)
    local b = Minimap:GetEffectiveScale()
    if not ok or type(a) ~= "number" or not b or b == 0 then return 1 end
    return a / b
end

-- Half a pin's height in minimap units: a pin counts as outside as soon as its edge leaves the
-- band (tested 01.12.2026: a 40 px edge marker with its centre just inside drew its envelope in
-- the head band).
local function halfHeight(pin)
    local ok, h = pcall(pin.GetHeight, pin)
    if not ok or type(h) ~= "number" then return 0 end
    return h / 2 * pinScale(pin)
end

local function outside(pin, my, ms, band)
    if not pin:IsShown() and not pinOff[pin] then return false end
    -- Pins placed by HereBeDragons (Questie, Zygor, TomTom) hang CENTER on the minimap with an
    -- offset in its units: the offset says where they are, also when GetCenter gives nothing
    -- (tested 01.12.2026: /boro minimap pins showed "dy -" for every Questie pin, none was hidden,
    -- one stood over the head band).
    local okP, p, rel, rp, _, oy = pcall(pin.GetPoint, pin, 1)
    if okP and p == "CENTER" and rel == Minimap and rp == "CENTER" and type(oy) == "number" then
        -- The offset counts in the pin's own scale (Questie scales its icons; tested 01.12.2026:
        -- an envelope at 123 of a band of 115 stood above the head band).
        return math.abs(oy * pinScale(pin)) + halfHeight(pin) > band
    end
    -- A pin BoroUI hid has no screen position: without one it stays out (tested 01.12.2026: it
    -- came back each tick and went out again, the envelope flickered). It comes back when its
    -- anchor says inside, or after its owner moves it (the position is measured again then).
    if not my then return pinOff[pin] and true or false end
    local _, cy = pin:GetCenter()
    if not cy then return pinOff[pin] and true or false end
    return math.abs(cy * pin:GetEffectiveScale() / ms - my) + halfHeight(pin) > band
end

local pinErrors, lastPinError = 0, nil

-- Zygor's waypoint arrow at the map's edge (ZGVMarker…Mini, anchored CENTER on Minimap with an
-- offset on the round map's radius; tested 01.12.2026: on the wide map it stood above the band).
-- It points somewhere, so it is not hidden but pulled towards the centre along its direction
-- until it sits inside the visible band, each time Zygor places it.
local zgvBusy, zgvHooked = false, setmetatable({}, { __mode = "k" })
local function clampZygorMarker(self, point, rel, relPoint, x, y)
    if zgvBusy or point ~= "CENTER" or rel ~= Minimap or type(x) ~= "number" or type(y) ~= "number" then return end
    local o = ns.Config:Get("minimap")
    local keep = shape().keep
    if not o.square or keep >= 1 then return end
    local band = (Minimap:GetHeight() or 0) * keep / 2 - 8
    local ys = math.abs(y * pinScale(self))
    if band <= 0 or ys <= band then return end
    local k = band / ys
    zgvBusy = true
    self:ClearAllPoints()
    self:SetPoint("CENTER", Minimap, "CENTER", x * k, y * k)
    zgvBusy = false
end
local function isZygorMarker(pin)
    local ok, name = pcall(pin.GetName, pin)
    return ok and type(name) == "string" and name:find("^ZGVMarker") ~= nil
end

local function checkPin(pin, wide, my, ms, band)
    if isZygorMarker(pin) then
        if not zgvHooked[pin] then
            zgvHooked[pin] = true
            hooksecurefunc(pin, "SetPoint", clampZygorMarker)
            local p, rel, rp, x, y = pin:GetPoint(1)
            clampZygorMarker(pin, p, rel, rp, x, y)
        end
        if pinHidden[pin] then showPin(pin) end
        return
    end
    local out = wide and outside(pin, my, ms, band) or false
    if out then
        hidePin(pin)
    elseif pinHidden[pin] then
        showPin(pin)
    end
end

-- Each pin on its own: one odd frame of another addon must not stop the rest (Questie's icons
-- stood out again while Foreverwisp's were hidden, 30.11.2026; cause unclear, so the loop no
-- longer stops at an error, and /bm minimap pins shows the last one).
local scratch = {}  -- reused candidate set (no table per tick)
-- Zygor's markers by name (ZGVMarker<n>Mini, ZGVMarker<n>MiniFar): the near ones do not hang on
-- the minimap itself (tested 01.12.2026, /boro minimap pins listed only the …MiniFar ones), so
-- they are looked up directly; each is hooked once (clamped into the band when placed).
local function hookZygorMarkers()
    if not rawget(_G, "ZGVMarker1MiniFar") and not rawget(_G, "ZGVMarker1Mini") then return end
    for i = 1, 30 do
        for _, suffix in ipairs({ "Mini", "MiniFar" }) do
            local m = rawget(_G, "ZGVMarker" .. i .. suffix)
            if m and not zgvHooked[m] and type(m.SetPoint) == "function" then
                zgvHooked[m] = true
                hooksecurefunc(m, "SetPoint", clampZygorMarker)
                local ok, p, rel, rp, x, y = pcall(m.GetPoint, m, 1)
                if ok then clampZygorMarker(m, p, rel, rp, x, y) end
            end
        end
    end
end

local function filterPins()
    if not Minimap:IsVisible() then return end
    pcall(hookZygorMarkers)
    local keep = shape().keep
    local wide = ns.Config:Get("minimap").square and keep < 1
    local _, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    local band = (Minimap:GetHeight() or 0) * keep / 2
    wipe(scratch)
    for pin in pairs(pinCandidates(scratch)) do
        local ok, err = pcall(checkPin, pin, wide, my, ms, band)
        if not ok then
            pinErrors = pinErrors + 1
            lastPinError = err
        end
    end
end
M.FilterPins = filterPins

-- /bm minimap pins: what the filter sees, for diagnosis in the game.
function M:ReportPins()
    local P = ns.Debug.Print
    local _, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    local band = (Minimap:GetHeight() or 0) * shape().keep / 2
    local hbd = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    P(L("Minimap-Pins: Band %.0f, HereBeDragons %s, Filter %s"):format(band, hbd and "ja" or "nein",
        pinPoll and "an" or "aus"))
    -- Only pins that show, the farthest from the centre first, with what they hang on (tested
    -- 01.12.2026: the first 15 of hundreds were unused pool frames and said nothing).
    local n, shown = 0, {}
    local function nameOf(f)
        if f == nil then return "nil" end
        local ok, nm = pcall(f.GetName, f)
        return (ok and nm) or "?"
    end
    for pin in pairs(pinCandidates({})) do
        n = n + 1
        if pin:IsVisible() or pinOff[pin] then
            local _, cy = pin:GetCenter()
            local okP, pp, prel, prp, ox, oy = pcall(pin.GetPoint, pin, 1)
            local d = (okP and pp == "CENTER" and prel == Minimap and type(oy) == "number") and oy * pinScale(pin)
                or (cy and my and (cy * pin:GetEffectiveScale() / ms - my)) or nil
            shown[#shown + 1] = { pin = pin, d = d, anchor = okP and ("%s>%s:%s %s,%s"):format(tostring(pp),
                nameOf(prel), tostring(prp), type(ox) == "number" and ("%.0f"):format(ox) or "?",
                type(oy) == "number" and ("%.0f"):format(oy) or "?") or "-" }
        end
    end
    table.sort(shown, function(x, y) return math.abs(x.d or 0) > math.abs(y.d or 0) end)
    for i = 1, math.min(12, #shown) do
        local e = shown[i]
        P(("  %s dy %s [%s] a%.2f %s"):format(nameOf(e.pin), e.d and ("%.0f"):format(e.d) or "-", e.anchor,
            e.pin:GetAlpha() or 0, (pinHidden[e.pin] and "versteckt" or "") .. (zgvHooked[e.pin] and " zygor" or "")))
    end
    P(L("  %d sichtbar"):format(#shown))
    P(L("  %d Kandidaten"):format(n))
    if pinErrors > 0 then P(L("  %d Fehler, zuletzt: %s"):format(pinErrors, tostring(lastPinError))) end
    local m = 0
    for _, child in ipairs({ Minimap:GetChildren() }) do
        m = m + 1
        if m <= 25 then
            P(("  Kind %s %.0fx%.0f"):format(tostring(child:GetName() or "?"), child:GetWidth() or 0,
                child:GetHeight() or 0))
        end
    end
end

local function pinFilter()
    local wide = ns.Config:Get("minimap").square and shape().keep < 1
    if wide and not pinPoll then
        -- Twice a second is enough for pins moving out of the visible band (was 0.2 s; review 01.12.2026).
        pinPoll = ns.Scheduler:Every(0.5, filterPins, M)
    elseif not wide and pinPoll then
        ns.Scheduler:Cancel(pinPoll)
        pinPoll = nil
        filterPins()
    end
end

local function applyShape()
    if not border then return end
    ns.Combat:Defer(function()
        local T = ns.MinimapTakeover
        if T and T:Active() then
            T:Layout(head and head:IsShown() and HEAD() or 0)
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
        -- The rim stays 3 px also when the map is scaled for its icons (iconScale).
        local e = 3 / math.max(0.1, Minimap:GetScale() or 1)
        border:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -e, e - crop)
        border:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", e, -e + crop)
        Minimap:SetHitRectInsets(0, 0, crop, crop)
        mask()
        placeDiel()
        placeZoom()
        placeZygor()
        arrowInset()
        pinFilter()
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
        local o = ns.Config:Get("minimap")
        M.AnchorHead()
        local cluster = MinimapCluster
        local tracking = cluster and cluster.Tracking
        -- Size of the head band's buttons.
        local sc = math.max(0.6, math.min(1.6, o.headItemScale or 1))
        for _, f in ipairs({ tracking, GameTimeFrame, AddonCompartmentFrame, TimeManagerClockButton }) do
            if Skin.IsWidget(f) and f.SetScale then f:SetScale(sc) end
        end
        -- Mirrored: tracking and zone on the right, the other buttons on the left.
        local mirror = o.headMirror
        local A, B = mirror and "RIGHT" or "LEFT", mirror and "LEFT" or "RIGHT"
        local sign = mirror and 1 or -1
        place(tracking, A, head, A, -sign * 6, 0)
        -- Switched-off items take no place in the row.
        local right
        local function after(frame)
            if not Skin.IsWidget(frame) or not frame:IsShown() then return end
            place(frame, B, right or head, right and A or B, sign * 4, 0)
            right = frame
        end
        after(GameTimeFrame)
        after(AddonCompartmentFrame)
        after(TimeManagerClockButton)
        local zone = cluster and cluster.ZoneTextButton
        if Skin.IsWidget(zone) then
            zone:ClearAllPoints()
            local left = Skin.IsWidget(tracking) and tracking:IsShown() and tracking or nil
            zone:SetPoint(A, left or head, left and B or A, -sign * 4, 0)
            zone:SetPoint(B, right or head, right and A or B, sign * 4, 0)
            zone:SetHeight(HEAD() - 2)
        end
        -- Mail / crafting order indicator in a corner of the map.
        local ind = cluster and cluster.IndicatorFrame
        if Skin.IsWidget(ind) then
            local c = o.indicatorPos or "TOPLEFT"
            ind:ClearAllPoints()
            -- The corner of the visible card (border), not of the square map: on the wide map the
            -- square's top corner lies in the head band (tested 01.12.2026: the mail icon sat next
            -- to the zone name).
            ind:SetPoint(c, border or Minimap, c, c:find("LEFT") and 6 or -6, c:find("TOP") and -6 or 6)
            ind:SetFrameLevel(Minimap:GetFrameLevel() + 5)
        end
        -- Blizzard gives the zone text a fixed 110 px; spanned over the button it truncates with
        -- an ellipsis instead of running under the clock (tested 30.11.2026).
        if Skin.IsWidget(MinimapZoneText) and Skin.IsWidget(zone) then
            MinimapZoneText:ClearAllPoints()
            MinimapZoneText:SetHeight(HEAD() - 4)
            MinimapZoneText:SetWordWrap(false)
            if ns.Config:Get("minimap").zoneAlign == "center" and head then
                -- In the middle of the whole band (wish 01.12.2026), as wide as the band leaves
                -- free between the buttons on both sides, so it never runs under the clock.
                local w = head:GetWidth() or 0
                local reserve = 0
                for _, f in ipairs({ tracking, right }) do
                    if Skin.IsWidget(f) and f:IsShown() then
                        local fl, fr, hl, hr = f:GetLeft(), f:GetRight(), head:GetLeft(), head:GetRight()
                        if fl and fr and hl and hr then
                            -- The buttons have their own scale (headItemScale).
                            local k = f:GetEffectiveScale() / head:GetEffectiveScale()
                            fl, fr = fl * k, fr * k
                            reserve = math.max(reserve, fr - hl, hr - fl)
                        end
                    end
                end
                if reserve <= 0 or reserve > w / 2 then reserve = 80 end
                MinimapZoneText:SetPoint("CENTER", head, "CENTER", 0, 0)
                MinimapZoneText:SetWidth(math.max(60, w - 2 * (reserve + 4)))
                MinimapZoneText:SetJustifyH("CENTER")
            else
                MinimapZoneText:SetPoint("LEFT", zone, "LEFT", 2, 0)
                MinimapZoneText:SetPoint("RIGHT", zone, "RIGHT", -2, 0)
                MinimapZoneText:SetJustifyH(ns.Config:Get("minimap").headMirror and "RIGHT" or "LEFT")
            end
            M.FitZone()
        end
    end)
end
M.LayoutHead = layoutHead

-- Combat and instances (wish 30.11.2026): the map fades or hides. Alpha on the holder (or the
-- cluster), which is not protected; clicks stay possible.
local function situationAlpha()
    local o = ns.Config:Get("minimap")
    local alpha = 1
    local function mode(m)
        if m == "hide" then alpha = 0 elseif m == "fade" then alpha = math.min(alpha, o.combatAlpha or 0.3) end
    end
    if InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player")) then mode(o.combatMode) end
    local inInstance, kind = false, nil
    if IsInInstance then inInstance, kind = IsInInstance() end
    if inInstance and (kind == "party" or kind == "raid") then mode(o.instanceMode) end
    local box = (ns.MinimapTakeover and ns.MinimapTakeover:Holder()) or MinimapCluster
    if box and box.SetAlpha then box:SetAlpha(alpha) end
end
M.SituationAlpha = situationAlpha

-- Re-applies shape and switches (options panel).
function M:Apply()
    applyShape()
    applyVisibility()
    layoutHead()
    styleCard()
    styleHeader()
    styleClock()
    applyCoords()
    Minimap:EnableMouseWheel(ns.Config:Get("minimap").wheelZoom ~= false)
    if ns.MinimapTray and ns.MinimapTray.Relayout then ns.MinimapTray:Relayout() end
end

styleHeader = function()
    local cluster = MinimapCluster
    local zone = cluster and cluster.ZoneTextButton
    if Skin.IsWidget(zone) then
        Skin.Hide(zone.StateTexture)
        Skin.Hide(zone.AddTexture)
    end
    -- Blizzard recolors the zone text by PvP status (Minimap_Update); with zoneColor text/accent a
    -- post-hook puts our ink back. Font and size from the settings (default Anton 15, DESIGN.md).
    if Skin.IsWidget(MinimapZoneText) then
        local o = ns.Config:Get("minimap")
        local face = ns.Look and ns.Look:FontPath(o.zoneFont) or Theme.display
        MinimapZoneText:SetFont(face, o.zoneSize or Theme.fs.md, Theme:Flags("OUTLINE"))
        MinimapZoneText:SetShadowColor(0, 0, 0, 0.9)
        MinimapZoneText:SetShadowOffset(1, -1)
        if not M.zoneHooked then
            M.zoneHooked = true
            local busy = false
            hooksecurefunc(MinimapZoneText, "SetTextColor", function(self)
                local mode = ns.Config:Get("minimap").zoneColor
                if busy or mode == "pvp" or mode == nil then return end
                local c = mode == "accent" and C.lite or C.text
                busy = true
                self:SetTextColor(c[1], c[2], c[3], 1)
                busy = false
            end)
        end
        local mode = o.zoneColor
        if mode == "accent" or mode == "text" then
            local c = mode == "accent" and C.lite or C.text
            MinimapZoneText:SetTextColor(c[1], c[2], c[3], 1)
        elseif type(Minimap_Update) == "function" then
            Minimap_Update()  -- Blizzard's PvP colour again
        end
    end
    if cluster and Skin.IsWidget(cluster.Tracking) then Skin.Hide(cluster.Tracking.Background) end
    M.FitZone()
end

styleClock = function()
    local clock = TimeManagerClockButton
    if not clock then return end
    if Skin.Once(clock) then Skin.StripTextures(clock) end
    if Skin.IsWidget(TimeManagerClockTicker) then
        Skin.Font(TimeManagerClockTicker, "label", C.inkSoft)
        -- Font of the clock (wish 01.12.2026), like the zone name: Anton, the text face or any other.
        local cf = ns.Config:Get("minimap").clockFont or "body"
        local face = ns.Look and ns.Look:FontPath(cf) or Theme.body
        TimeManagerClockTicker:SetFont(face, ns.Config:Get("minimap").clockSize or Theme.fs.sm, Theme:Flags(""))
    end
end

-- Card colours: ring of rim and head band (fine, accent, class), opacity of the card.
styleCard = function()
    local o = ns.Config:Get("minimap")
    local ring = C.hairStrong
    if o.borderColor == "accent" then ring = C.gold
    elseif o.borderColor == "class" then
        local _, class = UnitClass("player")
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then ring = { c.r, c.g, c.b, 1 } end
    end
    for _, plate in ipairs({ M.borderPlate, M.headPlate }) do
        if plate then
            plate:SetFill(Theme.grad.lift1, o.cardAlpha or 1)
            plate:SetRing(ring)
        end
    end
    -- Head band style (redesign 01.12.2026): metal band, dark, or see-through glass.
    if M.headPlate then
        local hs = o.headStyle or "band"
        if hs == "dark" then M.headPlate:SetFill(C.pitch, o.cardAlpha or 1)
        elseif hs == "glass" then M.headPlate:SetFill(C.pitch, 0.35 * (o.cardAlpha or 1)) end
        if M.headPlate.lit then M.headPlate.lit:SetShown(hs == "band") end
    end
    if head then head:SetHeight(HEAD()) end
    M.PaintAccent()
    M.PaintButtons()
end

-- Accent line between head band and map (redesign 01.12.2026): gold, class colour or the zone's
-- PvP colour (the colour Blizzard gives the zone name: friendly, contested, hostile, sanctuary).
local accent
function M.PaintAccent()
    if not head then return end
    local o = ns.Config:Get("minimap")
    if not accent then
        accent = head:CreateTexture(nil, "OVERLAY")
        accent:SetTexture(Theme.bar)
        accent:SetHeight(2)
    end
    accent:ClearAllPoints()
    local edge = o.headPos == "bottom" and "TOP" or "BOTTOM"
    accent:SetPoint(edge .. "LEFT", head, edge .. "LEFT", 1, 0)
    accent:SetPoint(edge .. "RIGHT", head, edge .. "RIGHT", -1, 0)
    local mode = o.accentLine or "gold"
    local c
    if mode == "gold" then c = C.gold
    elseif mode == "class" then
        local _, class = UnitClass("player")
        local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if cc then c = { cc.r, cc.g, cc.b } end
    elseif mode == "zone" and type(GetZonePVPInfo) == "function" then
        local kind = GetZonePVPInfo()
        local map = { sanctuary = { 0.41, 0.8, 0.94 }, arena = { 1, 0.1, 0.1 }, hostile = { 1, 0.1, 0.1 },
            friendly = { 0.1, 1, 0.1 }, contested = { 1, 0.7, 0 }, combat = { 1, 0.1, 0.1 } }
        c = map[kind or ""] or C.lite
    end
    accent:SetShown(c ~= nil)
    if c then accent:SetVertexColor(c[1], c[2], c[3], 0.9) end
end

-- Head band buttons on BoroUI's control plates (tracking, calendar, compartment).
local buttonPlates = {}
function M.PaintButtons()
    local on = ns.Config:Get("minimap").headButtons ~= "plain"
    local cluster = MinimapCluster
    for _, b in ipairs({ cluster and cluster.Tracking, GameTimeFrame, AddonCompartmentFrame }) do
        if Skin.IsWidget(b) then
            local p = buttonPlates[b]
            if not p and on then
                local w = b:GetWidth() or 20
                p = Theme:Plate(b, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge,
                    inset = w > 24 and math.floor((w - 22) / 2) or -1, layer = "BACKGROUND" })
                b:HookScript("OnEnter", function() if p.on then p:SetFill(Theme.grad.lift3) p:SetRing(C.ctlEdgeHi) end end)
                b:HookScript("OnLeave", function() if p.on then p:SetFill(Theme.grad.lift2) p:SetRing(C.ctlEdge) end end)
                buttonPlates[b] = p
            end
            if p then
                p.on = on
                p:SetShown(on)
            end
        end
    end
end

-- The zone name fits the space (redesign 01.12.2026: "Valley of Ho..."): it shrinks down to 9 pt
-- before Blizzard would end it with "...".
function M.FitZone()
    local o = ns.Config:Get("minimap")
    local t = MinimapZoneText
    if not (o.zoneFit ~= false and Skin.IsWidget(t)) then return end
    local face = ns.Look and ns.Look:FontPath(o.zoneFont) or Theme.display
    local size = o.zoneSize or Theme.fs.md
    local w = t:GetWidth() or 0
    if w <= 0 then return end
    local function width()
        if t.GetUnboundedStringWidth then return t:GetUnboundedStringWidth() or 0 end
        return t:GetStringWidth() or 0
    end
    t:SetFont(face, size, Theme:Flags("OUTLINE"))
    local sw = width()
    while sw > w and size > 9 do
        size = size - 0.5
        t:SetFont(face, size, Theme:Flags("OUTLINE"))
        sw = width()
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
local function updateCoords()
    if not coordsText then return end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and not ns.IsSecret(map) and C_Map.GetPlayerMapPosition(map, "player")
    local x, y = nil, nil
    if pos and pos.GetXY then x, y = pos:GetXY() end
    if x and y and not ns.IsSecret(x) and not ns.IsSecret(y) and (x > 0 or y > 0) then
        coordsText:SetFormattedText("%.1f  %.1f", x * 100, y * 100)
    else
        coordsText:SetText("")
    end
end

applyCoords = function()
    local on = ns.Config:Get("minimap").coords
    if on and not coordsText and border then
        coordsText = Theme:Text(border, nil, C.inkSoft, "labelBold")
        coordsText:SetDrawLayer("OVERLAY", 7)
        coordsText:SetPoint("BOTTOM", border, "BOTTOM", 0, 8)
        coordsText:SetShadowColor(0, 0, 0, 1)
        coordsText:SetShadowOffset(1, -1)
    end
    if coordsText then coordsText:SetShown(on) end
    if on and not coordsTicker then
        coordsTicker = ns.Scheduler:Every(0.25, function()
            if Minimap:IsVisible() then updateCoords() end
        end, M)
    elseif not on and coordsTicker then
        ns.Scheduler:Cancel(coordsTicker)
        coordsTicker = nil
    end
end

-- Clock: Blizzard's own settings (CVars of the time manager), so its tooltip and calendar agree.
function M:SetClock(key, value)
    local cvar = key == "military" and "timeMgrUseMilitaryTime" or "timeMgrUseLocalTime"
    SetCVar(cvar, value and "1" or "0")
    if TimeManagerClockButton_Update then TimeManagerClockButton_Update() end
end

function M:GetClock(key)
    local cvar = key == "military" and "timeMgrUseMilitaryTime" or "timeMgrUseLocalTime"
    return GetCVar(cvar) == "1"
end

local started = false

function M:OnEnable()
    if started or not Minimap then return end
    started = true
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
    -- The zone name fits again and the zone accent follows whenever Blizzard writes the name.
    if Skin.IsWidget(MinimapZoneText) then
        hooksecurefunc(MinimapZoneText, "SetText", function()
            ns.Debug.Guard("Minimap", M.FitZone)
            ns.Debug.Guard("Minimap", M.PaintAccent)
        end)
    end
    -- The map's scale (zoom step) once the world is in.
    local zoomOwner = {}
    ns.Events:Register("PLAYER_ENTERING_WORLD", zoomOwner, function()
        local z = ns.Config:Get("minimap").mapZoom or 0
        if z > 0 and Minimap.SetZoom then Minimap:SetZoom(math.min(z, (Minimap.GetZoomLevels and Minimap:GetZoomLevels() or 6) - 1)) end
    end)
    for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
        ns.Events:Register(e, M, function() C_Timer.After(0, situationAlpha) end)
    end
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
