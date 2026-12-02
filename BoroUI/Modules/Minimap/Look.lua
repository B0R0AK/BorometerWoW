local _, ns = ...

-- The look of the minimap card (redesign 02.12.2026, wish "den Minimap Bereich redesignen", like the
-- quest tracker and the chat before): map and head band are one BoroUI card. The card is a metal
-- plate (lift-1, a quiet hairline ring, the gold light edge on top); the head band is a pitch step
-- inside it and the map lies in it beside the band, both inset by the same rim, parted by a one
-- pixel seam. Nothing is drawn as a frame around the map: a dark hairline marks its edge.
-- Minimap.lua owns the frames and the layout; this file paints them. The card's textures live on
-- the head band (or the rim without one), below the map: the head band sits at the holder's or the
-- cluster's own level, the map above it.
local Look = {}
ns.MinimapLook = Look
local Theme = ns.Theme
local C = Theme.color
local Skin = ns.Skin

-- One box for every button of the band (tracking, calendar, compartment), the zoom pair and
-- BoroUI's button on the map; the setting headItemScale scales it.
Look.SLOT = 20
Look.PAD = 4      -- from the band's ends to the first button
Look.GAP = 3      -- between buttons

-- Colours of the zone kinds (GetZonePVPInfo), the colours Blizzard gives the zone name.
Look.PVP = {
    sanctuary = { 0.41, 0.8, 0.94 }, arena = { 1, 0.1, 0.1 }, hostile = { 1, 0.1, 0.1 },
    friendly = { 0.1, 1, 0.1 }, contested = { 1, 0.7, 0 }, combat = { 1, 0.1, 0.1 },
}

local function cfg() return ns.Config:Get("minimap") end

-- Rim between card edge and map, 0 to 6 px.
function Look.Rim()
    return math.max(0, math.min(6, math.floor((cfg().rim or 3) + 0.5)))
end

-- Corners after the rim: a square map fits inside a rounded corner of radius r only when its
-- corner sits at least r * (1 - 1/sqrt 2) in from the card's edge (9 needs 2.64 px, 6 needs 1.76).
-- So the card rounds like the tracker (9) from a rim of 3, softer at 2 and square below.
function Look.Radius(rim)
    rim = rim or Look.Rim()
    if rim >= 3 then return Theme.radius.popover end
    if rim >= 2 then return Theme.radius.nest end
    return 0
end

-- card | head | glass | none. Over the world (glass, none) texts get a stronger edge.
function Look.Surface() return cfg().surface or "card" end
function Look.OverWorld()
    local s = Look.Surface()
    return s == "glass" or s == "none"
end

function Look.ItemScale() return math.max(0.6, math.min(1.6, cfg().headItemScale or 1)) end
function Look.SlotSize() return math.floor(Look.SLOT * Look.ItemScale() + 0.5) end

-- The zone's kind as a colour, or nil (no PvP info, e.g. in an instance).
function Look.ZoneColor()
    if type(GetZonePVPInfo) ~= "function" then return nil end
    local kind = GetZonePVPInfo()
    return kind and Look.PVP[kind] or nil
end

-- Saved profiles carry the old defaults (defaults are filled into the profile): once per profile
-- the zone name goes from the PvP colour to light ink and the gold line becomes the zone edge;
-- the old see-through head style ("glass") is now the glass surface.
function Look.Migrate(o)
    if (o.lookV or 0) >= 1 then return end
    if o.zoneColor == "pvp" then o.zoneColor = "text" end
    if o.accentLine == "gold" then o.accentLine = "zone" end
    if o.headStyle == "glass" then
        o.surface = "glass"
        o.headStyle = "band"
    end
    o.lookV = 1
end

-- Re-anchors a plate (its ring and light edge hang on the fill).
local function fit(plate, region, l, t, r, b)
    if not plate then return end
    plate.fill:ClearAllPoints()
    plate.fill:SetPoint("TOPLEFT", region, "TOPLEFT", l or 0, t or 0)
    plate.fill:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", r or 0, b or 0)
end

-- Plates bake their corners when built (Theme:Plate): one per radius, built when first wanted.
local cards, heads = {}, {}
local function cardPlate(M, radius)
    local owner = M.head or M.border
    if not cards[radius] then
        cards[radius] = Theme:Plate(owner, { anchor = M.card, radius = radius, grad = Theme.grad.lift1, ring = C.hair,
            keepRing = true, lit = true })
        fit(cards[radius], M.card)
    end
    return cards[radius]
end
local function headPlate(M, radius)
    if not M.head then return nil end
    if not heads[radius] then
        heads[radius] = Theme:Plate(M.head, { radius = radius, grad = Theme.grad.lift1, ring = C.hair, keepRing = true,
            lit = true })
    end
    return heads[radius]
end

-- The frames that carry no picture of their own: the card's box (map, rim and head band; the
-- Edit Mode box, the tray and the takeover's size follow it), the map's edge on the rim and the
-- step of the head band.
function Look.Build(M)
    local owner = M.head or M.border
    M.card = CreateFrame("Frame", nil, owner)
    M.card:SetFrameLevel(owner:GetFrameLevel())
    -- The map's edge: a pitch fill under the map (no world through the mask's soft edge) and a
    -- dark hairline one pixel outside it. On the rim, above the card, below the map.
    M.mapEdge = Theme:Plate(M.border, { fill = C.pitch, ring = C.wellDeep, keepRing = true, base = 3 })
    if M.head then
        M.step = Theme:Plate(M.head, { fill = C.pitch, alpha = 0.45, ring = false, base = 3 })
        M.accent = M.head:CreateTexture(nil, "ARTWORK")
        M.accent:SetTexture(Theme.bar)
    end
end

-- Anchors of the card box and the map's edge; Minimap.lua calls it after placing rim and band.
function Look.Anchor(M)
    if not M.card then return end
    local rim = Look.Rim()
    M.card:ClearAllPoints()
    if M.head and M.head:IsShown() then
        if cfg().headPos == "bottom" then
            M.card:SetPoint("TOPLEFT", M.border, "TOPLEFT", 0, 0)
            M.card:SetPoint("BOTTOMRIGHT", M.head, "BOTTOMRIGHT", rim, -rim)
        else
            M.card:SetPoint("TOPLEFT", M.head, "TOPLEFT", -rim, rim)
            M.card:SetPoint("BOTTOMRIGHT", M.border, "BOTTOMRIGHT", 0, 0)
        end
    else
        M.card:SetAllPoints(M.border)
    end
    -- The rim is in the map's parent's units; the edge hangs on the rim (map units).
    local k = math.max(0.1, (Minimap and Minimap.GetScale and Minimap:GetScale()) or 1)
    local e = (rim - 1) / k
    fit(M.mapEdge, M.border, e, -e, -e, e)
    for _, p in pairs(cards) do fit(p, M.card) end
    for _, p in pairs(heads) do fit(p, M.head, -rim, rim, rim, -rim) end
end

-- Surfaces by the settings: the card (card | glass), the head band on its own (head) or nothing
-- (none); the band's step (band | dark | flat), opacity, ring colour.
function Look.Paint(M)
    local o = cfg()
    local surf, alpha = Look.Surface(), o.cardAlpha or 1
    local radius = Look.Radius()
    local ring = C.hair
    if o.borderColor == "accent" then ring = C.gold
    elseif o.borderColor == "class" then
        local _, class = UnitClass("player")
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then ring = { c.r, c.g, c.b, 1 } end
    end
    local wantCard = surf == "card" or surf == "glass"
    local card = wantCard and cardPlate(M, radius) or nil
    for r, p in pairs(cards) do p:SetShown(p == card and r == radius) end
    if card then
        if surf == "glass" then card:SetFill(C.pitch, 0.4 * alpha) else card:SetFill(Theme.grad.lift1, alpha) end
        card:SetRing(ring)
        if card.lit then card.lit:SetShown(surf == "card") end
    end
    local hp = surf == "head" and headPlate(M, radius) or nil
    for _, p in pairs(heads) do p:SetShown(p == hp) end
    if hp then
        hp:SetFill(Theme.grad.lift1, alpha)
        hp:SetRing(ring)
    end
    M.cardPlate, M.headPlate = card, hp
    Look.Anchor(M)
    -- The step: a darker band inside the card, like the tracker's head band.
    if M.step then
        local hs = o.headStyle or "band"
        local on = wantCard and hs ~= "flat"
        M.step:SetShown(on)
        if on then M.step:SetFill(C.pitch, (hs == "dark" and 0.85 or 0.45) * alpha) end
    end
    -- The map's edge: always the dark hairline; the fill only where a surface lies under it.
    if M.mapEdge then M.mapEdge.fill:SetAlpha(surf == "none" and 0 or 1) end
    Look.PaintAccent(M)
    Look.PaintSlots(M)
end

-- The accent is a state edge (like the gold edge of the chosen quest in the tracker): a short
-- bar at the zone name's leading side, or a short line under a centred name. Colour: the zone's
-- kind (default), the class, gold, or none.
function Look.AccentColor()
    local o = cfg()
    if o.show.zone == false then return nil end
    local mode = o.accentLine or "zone"
    if mode == "gold" then return C.gold end
    if mode == "class" then
        local _, class = UnitClass("player")
        local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        return cc and { cc.r, cc.g, cc.b } or nil
    end
    if mode == "zone" then return Look.ZoneColor() or C.dim end
    return nil
end

function Look.PaintAccent(M)
    local a = M.accent
    if not a then return end
    local o = cfg()
    local c = Look.AccentColor()
    local zone = MinimapCluster and MinimapCluster.ZoneTextButton
    local show = c ~= nil and Skin.IsWidget(zone) and zone:IsShown() ~= false
    a:SetShown(show)
    M.accentOn = show
    if not show then return end
    a:ClearAllPoints()
    local h = M.head:GetHeight() or 24
    if o.zoneAlign == "center" then
        a:SetSize(18, 2)
        a:SetPoint("BOTTOM", M.head, "BOTTOM", 0, 3)
    else
        local side = o.headMirror and "RIGHT" or "LEFT"
        a:SetSize(2, math.max(8, h - 10))
        a:SetPoint(side, zone, side, 0, 0)
    end
    a:SetVertexColor(c[1], c[2], c[3], 0.9)
end

-- Texts: zone name, clock and coordinates with the font of their setting and the shared outline
-- list (textEdge; "all" = the look's setting). Over the world (glass, none) the default gets the
-- thin contour on Anton and the thick shadow.
function Look.TextEdge(fs, face, size, anton)
    local key = cfg().textEdge
    if key == "all" then key = nil end
    local over = Look.OverWorld()
    Theme:ApplyOutline(fs, face, size, key, (over and anton) and "OUTLINE" or "", over and 2 or 1)
end

function Look.ZoneFace()
    local o = cfg()
    return ns.Look and ns.Look:FontPath(o.zoneFont) or Theme.display, o.zoneSize or Theme.fs.md
end

function Look.StyleZone()
    local t = MinimapZoneText
    if not Skin.IsWidget(t) then return end
    local face, size = Look.ZoneFace()
    Look.TextEdge(t, face, size, cfg().zoneFont == "display")
end

-- Zone colour: light ink (default), a quiet tint of the zone's kind, Blizzard's PvP colour, or
-- the accent. Returns nil for Blizzard's own colour.
function Look.ZoneInk()
    local mode = cfg().zoneColor or "text"
    if mode == "pvp" then return nil end
    if mode == "accent" then return C.lite end
    if mode == "tint" then
        local z = Look.ZoneColor()
        if z then
            local k = 0.3
            return { C.text[1] + (z[1] - C.text[1]) * k, C.text[2] + (z[2] - C.text[2]) * k,
                C.text[3] + (z[3] - C.text[3]) * k }
        end
    end
    return C.text
end

-- Buttons in boxes: our own anchor frame per button (fixed size, the layout chains these), the
-- plate drawn on the head band under all items. Blizzard's button is centred on its box and
-- scaled so its longer side fills the box less a small margin. Nothing is written into
-- Blizzard's frames; the box map is ours (weak keys).
local slots = setmetatable({}, { __mode = "k" })
Look.slots = slots

local function hoverOn(self)
    local s = slots[self]
    if not s then return end
    s.hover = true
    Look.PaintSlot(s)
end
local function hoverOff(self)
    local s = slots[self]
    if not s then return end
    s.hover = false
    Look.PaintSlot(s)
end

function Look.PaintSlot(s)
    local plates = cfg().headButtons ~= "plain"
    local p = s.plate
    if s.hover then
        p:SetShown(true)
        p:SetFill(Theme.grad.lift3)
        p:SetRing(C.ctlEdgeHi)
    else
        p:SetShown(plates)
        p:SetFill(Theme.grad.lift2, 0.75)
        p:SetRing(C.ctlEdge)
    end
end

-- The box of a button (built once), or nil without a head band.
function Look.Slot(M, b)
    if not M.head or not Skin.IsWidget(b) then return nil end
    local s = slots[b]
    if s then return s end
    local box = CreateFrame("Frame", nil, M.head)
    box:SetFrameLevel(M.head:GetFrameLevel())
    s = { box = box, button = b }
    -- On the head band (base 5: above the step, below every item).
    s.plate = Theme:Plate(M.head, { anchor = box, radius = Theme.radius.control, grad = Theme.grad.lift2,
        ring = C.ctlEdge, base = 5 })
    slots[b] = s
    -- The tracking frame of Retail holds its dropdown button; the pointer enters that one.
    for _, f in ipairs({ b, b.Button }) do
        if Skin.IsWidget(f) and f.HookScript then
            slots[f] = slots[f] or s
            f:HookScript("OnEnter", hoverOn)
            f:HookScript("OnLeave", hoverOff)
        end
    end
    return s
end

-- Size and place of a button in its box; returns the box.
function Look.FitSlot(M, b)
    local s = Look.Slot(M, b)
    if not s then return nil end
    local size = Look.SlotSize()
    s.box:SetSize(size, size)
    local w, h = b:GetWidth() or 0, b:GetHeight() or 0
    local long = math.max(w, h)
    if long > 0 and b.SetScale then b:SetScale((size - 4) / long) end
    b:ClearAllPoints()
    b:SetPoint("CENTER", s.box, "CENTER", 0, 0)
    s.box:SetShown(b:IsShown() ~= false)
    Look.PaintSlot(s)
    return s.box
end

function Look.PaintSlots(M)
    for b, s in pairs(slots) do
        if s.button == b then
            s.box:SetShown(b:IsShown() ~= false)
            Look.PaintSlot(s)
        end
    end
end

-- The clock is text: no box, its ink lights up under the pointer.
local clockHooked = false
function Look.StyleClock()
    local clock = TimeManagerClockButton
    if not clock then return end
    if Skin.Once(clock) then Skin.StripTextures(clock) end
    local t = TimeManagerClockTicker
    if not Skin.IsWidget(t) then return end
    local o = cfg()
    local face = ns.Look and ns.Look:FontPath(o.clockFont or "body") or Theme.body
    Look.TextEdge(t, face, o.clockSize or Theme.fs.sm, o.clockFont == "display")
    t:SetTextColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3])
    if not clockHooked and clock.HookScript then
        clockHooked = true
        clock:HookScript("OnEnter", function() t:SetTextColor(C.text[1], C.text[2], C.text[3]) end)
        clock:HookScript("OnLeave", function() t:SetTextColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3]) end)
    end
end

-- Zoom pair on one quiet plate (a pill behind both), shown with the buttons (Blizzard shows them
-- under the pointer on Retail).
local pill
function Look.Zoom(M)
    local zin, zout = Minimap.ZoomIn, Minimap.ZoomOut
    if not (Skin.IsWidget(zin) and Skin.IsWidget(zout)) then return end
    if not pill then
        pill = CreateFrame("Frame", nil, Minimap)
        pill:SetFrameLevel(Minimap:GetFrameLevel() + 1)
        M.zoomPlate = Theme:Plate(pill, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.7, ring = C.hair })
        local function sync() pill:SetShown(zin:IsShown() ~= false or zout:IsShown() ~= false) end
        for _, b in ipairs({ zin, zout }) do
            b:HookScript("OnShow", sync)
            b:HookScript("OnHide", sync)
            b:SetFrameLevel(Minimap:GetFrameLevel() + 2)
        end
        M.zoomPill = pill
    end
    pill:ClearAllPoints()
    pill:SetPoint("TOPLEFT", zin, "TOPLEFT", -2, 2)
    pill:SetPoint("BOTTOMRIGHT", zout, "BOTTOMRIGHT", 2, -2)
    pill:SetShown(zin:IsShown() ~= false or zout:IsShown() ~= false)
end

-- Mail and crafting orders: a quiet dark badge behind Blizzard's symbol while one shows.
local badge
function Look.Indicator(M, ind)
    if not Skin.IsWidget(ind) then return end
    if not badge then
        badge = CreateFrame("Frame", nil, Minimap)
        badge:SetFrameLevel(Minimap:GetFrameLevel() + 4)
        M.badgePlate = Theme:Plate(badge, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.75, ring = C.hair })
        M.badge = badge
        local kids = { ind.MailFrame, ind.CraftingOrderFrame }
        local function sync()
            local any = false
            for _, k in ipairs(kids) do if Skin.IsWidget(k) and k:IsShown() then any = true end end
            badge:SetShown(any)
        end
        for _, k in ipairs(kids) do
            if Skin.IsWidget(k) and k.HookScript then
                k:HookScript("OnShow", sync)
                k:HookScript("OnHide", sync)
            end
        end
        Look.SyncBadge = sync
    end
    badge:ClearAllPoints()
    badge:SetPoint("TOPLEFT", ind, "TOPLEFT", -3, 3)
    badge:SetPoint("BOTTOMRIGHT", ind, "BOTTOMRIGHT", 3, -3)
    Look.SyncBadge()
end
