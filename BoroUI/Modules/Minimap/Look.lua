local _, ns = ...

-- The look of the minimap card (redesign 02.12.2026, wish "den Minimap Bereich redesignen", like the
-- quest tracker and the chat before): map and head band are one BoroUI card. The card is a metal
-- plate (lift-1, a quiet hairline ring, the gold light edge on top); the head band is a pitch step
-- inside it and the map lies in it beside the band, both inset by the same rim, parted by a one
-- pixel seam. Nothing is drawn as a frame around the map: a dark hairline marks its edge.
-- Minimap.lua owns the frames and the layout; this file paints them, Slots.lua the buttons. The card's textures live on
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

-- Colours of the zone kinds (C_PvP.GetZonePVPInfo) from the theme's tokens, where Blizzard uses
-- fixed light blue, red, green and orange for the zone name (Minimap_Update).
Look.PVP = {
    sanctuary = C.info, arena = C.neg, hostile = C.neg, combat = C.neg,
    friendly = C.pos, contested = C.amber,
}

local function cfg() return ns.Config:Get("minimap") end

-- Height of the head band (and of the foot bar and the tray's band). A second line under the
-- zone name (zoneSub "line") needs room: at least 34 px then.
function Look.HeadHeight()
    local o = cfg()
    local h = math.max(18, math.min(40, o.headHeight or 24))
    if o.zoneSub == "line" then h = math.max(h, 34) end
    return h
end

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

-- The round shape (Paket 3; ShapeArt.lua).
function Look.Round() return ns.MinimapShapeArt.Round() end

-- Extra distance of the head band and the foot bar from the map: on the round map each band is a
-- plate of its own and stands two pixels clear of the circle (its plate reaches the rim beyond
-- the band); on every other shape 0 (the band lies in the card, one pixel above the map).
function Look.BandGap()
    if not Look.Round() then return 0 end
    return 2 * Look.Rim() + 1
end

-- Corners of the round map: a button set into a corner of the rim's square would stand outside
-- the circle. CornerCenter(d, half) gives the distance from the square's corner (on both axes) of
-- an item's centre that sits at least `d` in and inside the circle with two pixels to spare;
-- Corner(inset, size) the same for an item placed by its own corner. Other shapes: unchanged.
function Look.CornerCenter(d, half)
    if not Look.Round() or not Minimap then return d end
    local rm = (Minimap:GetWidth() or 0) / 2
    local rb = rm + Look.Rim() / math.max(0.1, Minimap:GetScale() or 1)
    if rm <= 0 then return d end
    return math.max(d, rb - (rm - half - 2) / math.sqrt(2))
end
function Look.Corner(inset, size)
    return Look.CornerCenter(inset + size / 2, size / 2) - size / 2
end

function Look.ItemScale() return math.max(0.6, math.min(1.6, cfg().headItemScale or 1)) end
function Look.SlotSize() return math.floor(Look.SLOT * Look.ItemScale() + 0.5) end

-- The zone's kind ("sanctuary", "friendly", "contested", "hostile", "arena", "combat") or nil.
-- 12.x has only C_PvP.GetZonePVPInfo (Blizzard_Minimap, Minimap_Update); the global of older
-- clients is the fallback. The value is compared and used as a key, so only a plain one counts.
function Look.ZoneKind()
    local get = (C_PvP and C_PvP.GetZonePVPInfo) or rawget(_G, "GetZonePVPInfo")
    if type(get) ~= "function" then return nil end
    local kind = get()
    if not ns.IsPlain(kind) or type(kind) ~= "string" then return nil end
    return kind
end

-- The zone's kind as a colour, or nil (no PvP info, e.g. in an instance).
function Look.ZoneColor()
    local kind = Look.ZoneKind()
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
    -- Round map and rounded square: their own edge and, round, their own card (ShapeArt.lua).
    ns.MinimapShapeArt.Build(M)
end

-- Anchors of the card box and the map's edge; Minimap.lua calls it after placing rim and band.
function Look.Anchor(M)
    if not M.card then return end
    local rim = Look.Rim()
    M.card:ClearAllPoints()
    -- The card spans the rim and whatever band lies above and below it: the head band and, on
    -- the other side, the foot bar of the info fields (Fields.lua) while it shows.
    local below = cfg().headPos == "bottom"
    local hd = M.head and M.head:IsShown() and M.head or nil
    local ft = M.foot and M.foot:IsShown() and M.foot or nil
    local top, bottom = hd, ft
    if below then top, bottom = ft, hd end
    if top then
        M.card:SetPoint("TOPLEFT", top, "TOPLEFT", -rim, rim)
    else
        M.card:SetPoint("TOPLEFT", M.border, "TOPLEFT", 0, 0)
    end
    if bottom then
        M.card:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", rim, -rim)
    else
        M.card:SetPoint("BOTTOMRIGHT", M.border, "BOTTOMRIGHT", 0, 0)
    end
    -- The rim is in the map's parent's units; the edge hangs on the rim (map units).
    local k = math.max(0.1, (Minimap and Minimap.GetScale and Minimap:GetScale()) or 1)
    local e = (rim - 1) / k
    fit(M.mapEdge, M.border, e, -e, -e, e)
    ns.MinimapShapeArt.Anchor(M, rim, k)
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
    -- The round map has a disc and band plates instead of the rectangle (ShapeArt.lua).
    local card = (wantCard and not Look.Round()) and cardPlate(M, radius) or nil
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
    -- The foot bar gets the same step as the head band.
    if M.footStep then
        local hs = o.headStyle or "band"
        local on = wantCard and hs ~= "flat"
        M.footStep:SetShown(on)
        if on then M.footStep:SetFill(C.pitch, (hs == "dark" and 0.85 or 0.45) * alpha) end
    end
    -- The map's edge: always the dark hairline; the fill only where a surface lies under it. The
    -- round map and the rounded square draw it with their own outline.
    local art = ns.MinimapShapeArt.Paint(M, surf, alpha, ring)
    if M.mapEdge then
        M.mapEdge:SetShown(not art)
        if not art then M.mapEdge.fill:SetAlpha(surf == "none" and 0 or 1) end
    end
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
