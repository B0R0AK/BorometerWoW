local _, ns = ...

-- Paints the minimap card: plate, head band, map edge. Minimap.lua owns frames and layout.
local Look = {}
ns.MinimapLook = Look
local Theme = ns.Theme
local C = Theme.color
local Skin = ns.Skin

-- Box size of the band's buttons; headItemScale scales it.
Look.SLOT = 20
Look.PAD = 4      -- from the band's ends to the first button
Look.GAP = 3      -- between buttons

-- Colours of the zone kinds from the theme.
Look.PVP = {
    sanctuary = C.info, arena = C.neg, hostile = C.neg, combat = C.neg,
    friendly = C.pos, contested = C.amber,
}

local function cfg() return ns.Config:Get("minimap") end

-- Height of the head band; at least 34 px with a second zone line.
function Look.HeadHeight()
    local o = cfg()
    if Look.Slant() then return Look.ZoneRow() + Look.SlantRow() end
    return Look.ZoneRow() + (Look.RingRows() and Look.ROW2 or 0)
end
-- Height of the row with the zone name.
function Look.ZoneRow()
    local o = cfg()
    local h = math.max(18, math.min(40, o.headHeight or 24))
    if o.zoneSub == "line" then h = math.max(h, 34) end
    return h
end

-- Rim between card edge and map, 0 to 12 px; on the round map it is the ring's width.
-- A profile saved with the removed look "ring" (ringField "plate", rim 10) reads as "plain": rim 3.
function Look.Rim()
    local o = cfg()
    local rim = o.rim or 3
    if o.ringField == "plate" and Look.Ring() then rim = math.min(rim, 3) end
    return math.max(0, math.min(12, math.floor(rim + 0.5)))
end

-- Corner radius by the rim, so the square map stays inside the rounded corner.
function Look.Radius(rim)
    rim = rim or Look.Rim()
    if rim >= 3 then return Theme.radius.popover end
    if rim >= 2 then return Theme.radius.nest end
    return 0
end

-- card | head | glass | none.
function Look.Surface() return cfg().surface or "card" end
-- The head lies on the map instead of in a band of its own.
-- Only on the square map: a band along the upper edge does not fit into a circle; "Schräg" has free text.
function Look.OnMap() return cfg().headPos == "over" and not Look.Round() and not Look.Slant() end
-- "ring": round map with the zone name as free text under (or over) the circle and the buttons
-- on the ring. On another shape it is the band below the map.
-- "over" on the round map is the ring look too.
function Look.Ring()
    local pos = cfg().headPos
    return (pos == "ring" or pos == "over") and ns.MinimapShapeArt.Round()
end
-- Ring look: a second row in the field for clock and info fields.
Look.ROW2 = 20
function Look.RingRows()
    if not Look.Ring() or cfg().ringRow2 == false then return false end
    if cfg().show.clock ~= false then return true end
    local F = ns.MinimapFields
    for _, key in ipairs(F and F.KEYS or {}) do
        if F.Place(key) == "head" then return true end
    end
    return false
end
-- The boxed buttons stand in the foot bar instead of the head band.
function Look.ButtonsInFoot()
    local o = cfg()
    return o.buttonsPos == "foot" and o.head ~= false and not Look.Ring() and not Look.OnMap()
end
function Look.Below()
    if Look.Ring() then return not Look.RingTop() end
    return cfg().headPos == "bottom" or cfg().headPos == "ring"
end
-- Ring look: the field stands on the circle's upper edge instead of the lower one.
function Look.RingTop() return cfg().ringFieldPos == "top" end
-- Ring look: an angle (degrees, 0 = right, 90 = top) for the chosen side; the buttons keep clear of the field.
function Look.RingAngle(a)
    if Look.RingTop() then a = -a end
    if cfg().ringSide == "left" then a = 180 - a end
    return a
end
-- Ring look: the angle one button takes on the ring.
function Look.RingStep()
    local r = (Minimap:GetWidth() or 200) / 2 + Look.Rim() / 2
    return math.deg((Look.SlotSize() + (cfg().ringGap or 4)) / math.max(40, r))
end
-- Puts a frame's centre on the middle of the ring.
function Look.OnRing(f, angle)
    if not Skin.IsWidget(f) then return end
    local r = (Minimap:GetWidth() or 200) / 2 + Look.Rim() / 2
    local k = (Minimap:GetEffectiveScale() or 1) / math.max(0.01, f:GetEffectiveScale() or 1)
    angle = math.rad(Look.RingAngle(angle))
    f:ClearAllPoints()
    f:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r * k, math.sin(angle) * r * k)
end
-- always | hover (only while the pointer is on the card) for a boxed button.
function Look.ButtonMode(key)
    local o = cfg()
    if o.buttonHover == true then return "hover" end
    return type(o.buttonMode) == "table" and o.buttonMode[key] == "hover" and "hover" or "always"
end
function Look.OverWorld()
    local s = Look.Surface()
    return s == "glass" or s == "none" or Look.OnMap() or Look.Slant()
end

-- Round shape?
function Look.Round() return ns.MinimapShapeArt.Round() end

-- Extra gap of head band and foot bar: 2 px on the round map, a little air under the slanted one, else 0.
function Look.BandGap()
    if Look.Slant() then return Look.Rim() + 3 end
    if not Look.Round() then return 0 end
    return 2 * Look.Rim() + 1
end

-- Round map: how far from the square's corner an item must sit to stay inside the circle.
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

-- The zone's kind or nil; only a plain value counts.
function Look.ZoneKind()
    local get = (C_PvP and C_PvP.GetZonePVPInfo) or rawget(_G, "GetZonePVPInfo")
    if type(get) ~= "function" then return nil end
    local kind = get()
    if not ns.IsPlain(kind) or type(kind) ~= "string" then return nil end
    return kind
end

-- The zone's kind as a colour, or nil.
function Look.ZoneColor()
    local kind = Look.ZoneKind()
    return kind and Look.PVP[kind] or nil
end

-- Moves old profile defaults to the new ones, once per profile.
function Look.Migrate(o)
    if (o.lookV or 0) < 1 then
        if o.zoneColor == "pvp" then o.zoneColor = "text" end
        if o.accentLine == "gold" then o.accentLine = "zone" end
        if o.headStyle == "glass" then
            o.surface = "glass"
            o.headStyle = "band"
        end
    end
    -- A round map with the band above takes the ring look once.
    if (o.lookV or 0) < 2 and o.square and o.shape == "round" and (o.headPos or "top") == "top" then
        o.headPos = "ring"
    end
    -- A profile with a shape that is gone becomes square.
    if (o.lookV or 0) < 3 and o.shape ~= "round" and o.shape ~= "slant" then o.shape = "square" end
    o.lookV = 3
end

-- Re-anchors a plate (its ring and light edge hang on the fill).
local function fit(plate, region, l, t, r, b)
    if not plate then return end
    plate:Box(region, l, t, r, b)
end

-- One plate per radius, built when first wanted.
local cards, heads = {}, {}
local function cardPlate(M, radius)
    local owner = M.back or M.border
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

-- Builds the frames without a picture of their own: card box, map edge, band step.
function Look.Build(M)
    local owner = M.back or M.border
    M.card = CreateFrame("Frame", nil, owner)
    M.card:SetFrameLevel(owner:GetFrameLevel())
    -- Map edge: pitch fill under the map and a dark hairline.
    M.mapEdge = Theme:Plate(M.border, { fill = C.pitch, ring = C.wellDeep, keepRing = true, base = 3 })
    if M.head then
        M.step = Theme:Plate(M.head, { fill = C.pitch, alpha = 0.45, ring = false, base = 3 })
        M.accent = M.head:CreateTexture(nil, "ARTWORK")
        M.accent:SetTexture(Theme.bar)
    end
    -- Round map and rounded square have their own edge.
    ns.MinimapShapeArt.Build(M)
end

-- Anchors card box and map edge.
function Look.Anchor(M)
    if not M.card then return end
    local rim = Look.Rim()
    M.card:ClearAllPoints()
    -- The card spans the rim and the bands above and below; a slanted map's bands are narrower by the cut.
    local cut = Look.Cut()
    local below = Look.Below()
    local hd = M.head and M.head:IsShown() and not Look.OnMap() and not Look.Ring() and M.head or nil
    local ft = M.foot and M.foot:IsShown() and M.foot or nil
    local top, bottom = hd, ft
    if below then top, bottom = ft, hd end
    if top then
        M.card:SetPoint("TOPLEFT", top, "TOPLEFT", -rim - cut, rim)
    else
        M.card:SetPoint("TOPLEFT", M.border, "TOPLEFT", 0, 0)
    end
    if bottom then
        M.card:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", rim + cut, -rim)
    else
        M.card:SetPoint("BOTTOMRIGHT", M.border, "BOTTOMRIGHT", 0, 0)
    end
    -- Rim is in the parent's units, the edge in map units.
    local k = math.max(0.1, (Minimap and Minimap.GetScale and Minimap:GetScale()) or 1)
    local e = (rim - 1) / k
    fit(M.mapEdge, M.border, e, -e, -e, e)
    ns.MinimapShapeArt.Anchor(M, rim, k)
    for _, p in pairs(cards) do fit(p, M.card) end
    for _, p in pairs(heads) do fit(p, M.head, -rim, rim, rim, -rim) end
end

-- Paints the surfaces by the settings.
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
    -- "Schräg" has no box: only a rim in its own shape (ShapeArt.lua).
    local wantCard = (surf == "card" or surf == "glass") and not Look.Slant()
    -- The round map has its own disc and band plates.
    local card = (wantCard and not Look.Round()) and cardPlate(M, radius) or nil
    for r, p in pairs(cards) do p:SetShown(p == card and r == radius) end
    if card then
        if surf == "glass" then card:SetFill(C.pitch, 0.4 * alpha) else card:SetFill(Theme.grad.lift1, alpha) end
        card:SetRing(ring)
        if card.lit then card.lit:SetShown(surf == "card") end
    end
    local hp = surf == "head" and not Look.OnMap() and not Look.Ring() and not Look.Slant() and headPlate(M, radius) or nil
    for _, p in pairs(heads) do p:SetShown(p == hp) end
    if hp then
        hp:SetFill(Theme.grad.lift1, alpha)
        hp:SetRing(ring)
    end
    M.cardPlate, M.headPlate = card, hp
    Look.Anchor(M)
    -- Step: a darker band inside the card.
    if M.step then
        local hs = o.headStyle or "band"
        local on = wantCard and hs ~= "flat" and not Look.OnMap() and not Look.Ring()
        M.step:SetShown(on)
        if on then M.step:SetFill(C.pitch, (hs == "dark" and 0.85 or 0.45) * alpha) end
    end
    -- Same step for the foot bar.
    if M.footStep then
        local hs = o.headStyle or "band"
        local on = wantCard and hs ~= "flat"
        M.footStep:SetShown(on)
        if on then M.footStep:SetFill(C.pitch, (hs == "dark" and 0.85 or 0.45) * alpha) end
    end
    -- Map edge: always the hairline; the fill only over a surface.
    local art = ns.MinimapShapeArt.Paint(M, surf, alpha, ring)
    if M.mapEdge then
        M.mapEdge:SetShown(not art)
        if not art then M.mapEdge.fill:SetAlpha(surf == "none" and 0 or 1) end
    end
    Look.PaintAccent(M)
    Look.PaintSlots(M)
end

-- Accent colour: zone kind, class, gold or none.
function Look.AccentColor()
    local o = cfg()
    if o.show.zone == false or Look.Slant() then return nil end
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
    if not show then
        ns.MinimapShapeArt.Arc(M, nil)
        return
    end
    a:ClearAllPoints()
    local h = M.head:GetHeight() or 24
    -- Ring look: an arc on the circle.
    local arc = Look.Ring()
    ns.MinimapShapeArt.Arc(M, arc and c or nil)
    if arc then
        a:Hide()
        return
    end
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

-- Ready looks. A click writes these settings; everything else stays.
Look.PRESETS = {
    { "plain", "Rund: Schlicht", "Dünner Rand, Name und Uhr frei darunter, Knöpfe erst unter der Maus" },
    { "plate", "Eckig: Platte", "Eine Platte mit Kopf und Fuß, Infofelder und Knöpfe im Fuß" },
    { "bare", "Eckig: Rahmenlos", "Nur die Karte; Name, Uhr und Knöpfe auf einem Schleier im Bild" },
    { "poster", "Schräg: Plakat", "Schräge Karte ohne Kasten, Name und Uhr groß darunter" },
}
local PRESET = {
    plain = { shape = "round", headPos = "ring", surface = "card", rim = 3, buttonHover = true,
        buttonsPos = "head", headButtons = "plates", veil = false, coords = false, accentLine = "zone",
        fields = { coords = "off", fps = "off", latency = "off" } },
    plate = { shape = "square", headPos = "top", surface = "card", rim = 4, headStyle = "band", buttonHover = false,
        indicatorPos = "head",
        buttonsPos = "foot", headButtons = "plates", veil = false, coords = false, zoneAlign = "side",
        fields = { coords = "foot", fps = "foot", latency = "foot" } },
    bare = { shape = "square", headPos = "over", surface = "none", rim = 1, buttonHover = false,
        indicatorPos = "head",
        buttonsPos = "head", headButtons = "plain", veil = true, coords = true, zoneAlign = "side",
        fields = { coords = "off", fps = "off", latency = "off" } },
    poster = { shape = "slant", headPos = "bottom", surface = "card", rim = 3, buttonHover = false,
        indicatorPos = "head", zoneSize = 18, clockSize = 16,
        buttonsPos = "head", headButtons = "plain", veil = false, coords = false,
        fields = { coords = "off", fps = "off", latency = "off" } },
}
-- The settings a preset writes, as one table (for a profile made from it).
function Look.PresetData(key)
    local p = PRESET[key]
    if not p then return nil end
    local out = { square = true, clockColor = "gold", clockFont = "display", fieldPos = {} }
    for k, v in pairs(p) do
        if k ~= "fields" then out[k] = v end
    end
    for k, v in pairs(p.fields) do out.fieldPos[k] = v end
    return out
end

function Look.ApplyPreset(key)
    local p = PRESET[key]
    if not p then return end
    local o = cfg()
    for k, v in pairs(p) do
        if k ~= "fields" then o[k] = v end
    end
    o.square, o.clockColor, o.clockFont = true, "gold", "display"
    if type(o.fieldPos) ~= "table" then o.fieldPos = {} end
    for k, v in pairs(p.fields) do o.fieldPos[k] = v end
    local m = ns:GetModule("Minimap")
    if m and m.Apply then m:Apply() end
end

-- A dark veil on the map's upper and lower edge, so text on the map stays readable.
function Look.Veil(M)
    local on = cfg().veil == true and not Look.Round() and not Look.Slant()
    if not on and not M.veil then return end
    if not M.veil then
        local v = CreateFrame("Frame", nil, Minimap)
        v:SetFrameLevel(Minimap:GetFrameLevel() + 1)
        v:SetAllPoints(ns.MinimapTakeover.View())
        if ns.MinimapPins then ns.MinimapPins.own[v] = true end  -- no addon pin
        local clear = CreateColor(C.pitch[1], C.pitch[2], C.pitch[3], 0)
        local dark = CreateColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.85)
        v.top, v.bottom = v:CreateTexture(nil, "ARTWORK"), v:CreateTexture(nil, "ARTWORK")
        for _, t in ipairs({ v.top, v.bottom }) do
            t:SetTexture(Theme.bar)
            t:SetHeight(46)
        end
        v.top:SetPoint("TOPLEFT", v, "TOPLEFT", 0, 0)
        v.top:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, 0)
        v.top:SetGradient("VERTICAL", clear, dark)
        v.bottom:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 0, 0)
        v.bottom:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, 0)
        v.bottom:SetGradient("VERTICAL", dark, clear)
        -- A fine gold line on the upper edge.
        v.line = v:CreateTexture(nil, "OVERLAY")
        v.line:SetTexture(Theme.bar)
        v.line:SetHeight(1)
        v.line:SetPoint("TOPLEFT", v, "TOPLEFT", 0, 0)
        v.line:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, 0)
        v.line:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.65)
        M.veil = v
    end
    M.veil:SetShown(on)
end

-- Font and outline of zone name, clock and coordinates.
function Look.TextEdge(fs, face, size, anton)
    local key = cfg().textEdge
    if key == "all" then key = nil end
    local over = Look.OverWorld()
    Theme:ApplyOutline(fs, face, size, key, (over and anton) and "OUTLINE" or "", over and 2 or 1)
end

-- Font and size of the zone name, and whether it is the display font. The font of "Schräg" has capitals
-- only, so the text itself is never changed.
function Look.ZoneFace()
    local o = cfg()
    if Look.Slant() then return Theme.caps, o.zoneSize or Theme.fs.md, true end
    return ns.Look and ns.Look:FontPath(o.zoneFont) or Theme.display, o.zoneSize or Theme.fs.md, o.zoneFont == "display"
end
-- Font of the clock, and whether it is gold (gold is for numbers: the clock may take it).
function Look.ClockFace()
    local o = cfg()
    if Look.Slant() then return Theme.display, true end
    return ns.Look and ns.Look:FontPath(o.clockFont or "body") or Theme.body, o.clockColor == "gold"
end

function Look.StyleZone()
    local t = MinimapZoneText
    if not Skin.IsWidget(t) then return end
    Look.TextEdge(t, Look.ZoneFace())
end

-- Zone name colour; nil = Blizzard's own.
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
