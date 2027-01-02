local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Minimap": shape, size, ground, head and foot bar, buttons
-- and fields after the same settings as the real card (Modules/Minimap/Look.lua). A drawing: the
-- game has one map only, and that one stays untouched.
local V = {}
ns.MinimapPreview = V
local Theme = ns.Theme
local C = Theme.color
local HIGH = 194  -- the card is tall: its texts would be too small in the usual height
local BUTTONS = { "tracking", "calendar", "compartment" }

local function cfg() return ns.Config:Get("minimap") end

local function box(v)
    local b = CreateFrame("Frame", nil, v.over)
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, ring = C.hairStrong, keepRing = true })
    b.text = Theme:Text(b, nil, C.inkSoft, "labelBold")
    b.text:SetPoint("CENTER")
    return b
end

local function build(v)
    local stage = v.stage
    -- The ground: a card with round or with square corners, or the disc of the round map.
    v.cards = {}
    for i, r in ipairs({ Theme.radius.popover, 0 }) do
        v.cards[i] = Theme:Plate(stage, { radius = r, grad = Theme.grad.lift1, ring = C.hair, keepRing = true, lit = true })
    end
    v.disc = stage:CreateTexture(nil, "BACKGROUND")
    v.map = stage:CreateTexture(nil, "ARTWORK")
    v.ring = stage:CreateTexture(nil, "ARTWORK", nil, 1)
    v.over = CreateFrame("Frame", nil, stage)  -- everything that lies on the map
    v.over:SetAllPoints(v.map)
    v.head, v.foot = CreateFrame("Frame", nil, v.over), CreateFrame("Frame", nil, v.over)
    for _, band in ipairs({ v.head, v.foot }) do
        band.step = Theme:Plate(band, { fill = C.pitch, ring = false })
    end
    v.headCard = Theme:Plate(v.head, { radius = Theme.radius.nest, grad = Theme.grad.lift1, ring = C.hair, keepRing = true })
    v.line = v.head:CreateTexture(nil, "ARTWORK")
    v.line:SetTexture(Theme.bar)
    v.zone, v.sub = Theme:Text(v.head, nil, C.text, "label"), Theme:Text(v.head, nil, C.dim, "hint")
    v.clock, v.headField = Theme:Text(v.head, nil, C.text, "label"), Theme:Text(v.head, nil, C.inkSoft, "hint")
    v.fields = Theme:Text(v.foot, nil, C.inkSoft, "hint")
    v.coords, v.north = Theme:Text(v.over, nil, C.text, "hint"), Theme:Text(v.over, nil, C.lite, "labelBold")
    v.coords:SetPoint("BOTTOM", 0, 6)
    v.coords:SetText("42.1  63.8")
    v.north:SetPoint("TOP", 0, -4)
    v.north:SetText("N")
    v.player = v.over:CreateTexture(nil, "ARTWORK")
    v.player:SetTexture("Interface\\Minimap\\MinimapArrow")
    v.player:SetSize(28, 28)
    v.player:SetPoint("CENTER")
    v.boxes = {}
    for i, text in ipairs({ "", "28", "7" }) do
        v.boxes[i] = box(v)
        v.boxes[i].text:SetText(text)
    end
    local lens = v.boxes[1]:CreateTexture(nil, "ARTWORK")
    lens:SetTexture("Interface\\Minimap\\Tracking\\None")
    lens:SetAllPoints()
    v.zoom = box(v)
    v.zoom:SetSize(18, 34)
    v.zoom:SetPoint("BOTTOMRIGHT", -6, 6)
    v.zoom.text:SetText("+\n–")
end

-- The colour of the rim; nil: no rim.
local function rimInk(o)
    if o.rim == 0 then return nil end
    if o.borderColor == "accent" then return C.gold end
    if o.borderColor == "class" then
        local _, class = UnitClass("player")
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then return { c.r, c.g, c.b, 1 } end
    end
    return C.hairStrong
end

local function paintGround(v, o, W, H, rim)
    local Look = ns.MinimapLook
    local surf, alpha, ink, round = Look.Surface(), o.cardAlpha or 1, rimInk(o), Look.Round()
    local slant = Look.Slant()
    local whole = surf == "card" or surf == "glass"
    local pick = whole and not round and not slant and (Look.Radius() > 0 and 1 or 2)
    for i, card in ipairs(v.cards) do
        card:SetShown(i == pick)
        if surf == "glass" then card:SetFill(C.pitch, 0.4 * alpha) else card:SetFill(Theme.grad.lift1, alpha) end
        card:SetRing(ink or C.hair, ink and nil or 0)
    end
    -- The map, cut to its shape; the round and the slanted one have their rim below it.
    local shape = Theme:MapShape(o.square and o.shape or "square", v.w, v.h)
    v.map:SetTexture(shape.fill or Theme.bar)
    v.map:SetVertexColor(C.raise[1], C.raise[2], C.raise[3], 1)
    v.disc:SetShown((round or slant) and whole)
    v.disc:SetTexture(shape.fill or Theme.bar)
    local disc = slant and C.pitch or C.comb2
    v.disc:SetVertexColor(disc[1], disc[2], disc[3], (surf == "glass" and 0.4 or 1) * alpha)
    v.disc:ClearAllPoints()
    v.disc:SetPoint("TOPLEFT", v.map, "TOPLEFT", -rim, rim)
    v.disc:SetPoint("BOTTOMRIGHT", v.map, "BOTTOMRIGHT", rim, -rim)
    v.ring:SetShown(shape.ring ~= nil and ink ~= nil)
    if shape.ring and ink then
        v.ring:SetTexture(shape.ring)
        v.ring:SetVertexColor(ink[1], ink[2], ink[3], ink[4] or 1)
        v.ring:SetAllPoints((round or slant) and whole and v.disc or v.map)
    end
    -- The bands: a darker step in the card, or the head as a card of its own.
    local free = Look.Ring() or Look.OnMap() or slant
    local style = o.headStyle or "band"
    for _, band in ipairs({ v.head, v.foot }) do
        band.step:SetShown(whole and style ~= "flat" and not (free and band == v.head))
        band.step:SetFill(C.pitch, (style == "dark" and 0.85 or 0.45) * alpha)
    end
    v.headCard:SetShown(surf == "head" and not free)
    v.headCard:SetFill(Theme.grad.lift1, alpha)
end

-- The three boxed buttons: on the ring, in the foot bar or in the head. Returns the room they take
-- at the left and at the right end of the head.
local function paintButtons(v, o)
    local Look = ns.MinimapLook
    local slot, ring, foot = Look.SlotSize(), Look.Ring(), Look.ButtonsInFoot()
    local band, room, n = foot and v.foot or v.head, { LEFT = 6, RIGHT = 6 }, 0
    local on = o.head or foot
    for i, key in ipairs(BUTTONS) do
        local b = v.boxes[i]
        local shows = on and o.show[key] ~= false
        b:SetShown(shows)
        if shows then
            b:SetSize(slot, slot)
            b:SetAlpha(Look.ButtonMode(key) == "hover" and 0.4 or 1)  -- only under the pointer
            b:ClearAllPoints()
            if ring then
                local r = v.w / 2 + Look.Rim() / 2
                local a = math.rad(Look.RingAngle((o.ringStart or 52) - n * math.deg((slot + (o.ringGap or 4)) / r)))
                b:SetPoint("CENTER", v.map, "CENTER", math.cos(a) * r, math.sin(a) * r)
            elseif Look.Slant() then
                -- In a row: at the far end of the second row, in the foot bar at the right.
                local side = (foot or o.headMirror) and "RIGHT" or "LEFT"
                b:SetPoint(side, band, side, (side == "LEFT" and 1 or -1) * n * (slot + Look.GAP), foot and 0 or -Look.ZoneRow() / 2)
            else
                -- The lens before the zone, the others at the far end; mirrored the other way round.
                local side = (key == "tracking") ~= (o.headMirror == true) and "LEFT" or "RIGHT"
                b:SetPoint(side, band, side, side == "LEFT" and room.LEFT or -room.RIGHT, 0)
                room[side] = room[side] + slot + Look.GAP
            end
            n = n + 1
        end
    end
    if ring or foot then return 6, 6 end
    return room.LEFT, room.RIGHT
end

local function paintHead(v, o, left, right)
    local Look, F = ns.MinimapLook, ns.MinimapFields
    local ring, twoRows = Look.Ring(), o.zoneSub == "line"
    local edge = o.textEdge ~= "all" and o.textEdge or nil
    local file, size = Look.ZoneFace()
    local clockFile, clockGold = Look.ClockFace()
    local function text(fs, on, path, pts, ink, s)
        Theme:ApplyOutline(fs, path, pts, edge, "OUTLINE", 1)
        fs:SetTextColor(ink[1], ink[2], ink[3])
        fs:SetText(on and s or "")
        fs:ClearAllPoints()
    end
    local zoneOn, clockOn = o.show.zone ~= false, o.show.clock ~= false
    text(v.zone, zoneOn, file, size, Look.ZoneInk() or Look.ZoneColor() or C.text, "Nebelforst")
    text(v.sub, zoneOn and twoRows, Theme.body, 11, C.dim, L("Alte Mühle"))
    text(v.clock, clockOn, clockFile, o.clockSize, clockGold and C.gold or C.inkSoft, "21:47")
    -- The first field in the head stands beside the clock.
    local field
    for _, key in ipairs(F.Order()) do
        if not field and F.Place(key) == "head" then field = key end
    end
    local value, unit = "", ""
    if field then value, unit = ns.InfoBarPreview.Sample(field) end
    text(v.headField, field ~= nil, Theme.body, math.max(9, o.clockSize - 1), C.inkSoft, value .. " " .. unit)
    local rise = twoRows and 6 or 0
    if Look.Slant() then
        -- Free text flush with the end of the map's edge: the zone, below it clock and field.
        local near, sign = o.headMirror and "LEFT" or "RIGHT", o.headMirror and 1 or -1
        v.zone:SetPoint(near, v.head, "TOP" .. near, 0, rise - Look.ZoneRow() / 2)
        v.sub:SetPoint("TOP" .. near, v.zone, "BOTTOM" .. near, 0, 0)
        v.clock:SetPoint(near, 0, -Look.ZoneRow() / 2)
        v.headField:SetPoint(near, v.clock, o.headMirror and "RIGHT" or "LEFT", sign * 8, 0)
    elseif Look.RingRows() then
        -- Free text at the circle: the zone, below it clock and field.
        v.zone:SetPoint("TOP", 0, -3)
        v.sub:SetPoint("TOP", v.zone, "BOTTOM", 0, 0)
        v.clock:SetPoint("BOTTOM", field and -24 or 0, 3)
        v.headField:SetPoint("LEFT", v.clock, "RIGHT", 8, 0)
    else
        local near, far, sign = "LEFT", "RIGHT", 1
        if o.headMirror then near, far, sign, left, right = far, near, -1, right, left end
        if o.zoneAlign == "center" then v.zone:SetPoint("CENTER", 0, rise)
        else v.zone:SetPoint(near, sign * (left + 6), rise) end
        v.sub:SetPoint("TOP" .. near, v.zone, "BOTTOM" .. near, 0, 0)
        v.clock:SetPoint(far, -sign * (right + 2), 0)
        v.headField:SetPoint(far, v.clock, near, -sign * 8, 0)
    end
    -- The coloured line beside the zone's name.
    local ink = Look.AccentColor()
    v.line:SetShown(ink ~= nil)
    if ink then
        v.line:SetVertexColor(ink[1], ink[2], ink[3], 0.9)
        v.line:ClearAllPoints()
        if ring or o.zoneAlign == "center" then
            v.line:SetSize(18, 2)
            v.line:SetPoint("BOTTOM", 0, ring and -1 or 3)
        else
            v.line:SetSize(2, math.max(8, v.head:GetHeight() - 10))
            v.line:SetPoint("RIGHT", v.zone, "LEFT", -3, 0)
        end
    end
end

local function draw(v)
    local Look, F, o = ns.MinimapLook, ns.MinimapFields, cfg()
    local Over, parts = ns.HeadPreview.Over, v.parts
    v.w, v.h = ns.MinimapTakeover.Size()
    local rim, below, onMap = Look.Rim(), Look.Below(), Look.OnMap()
    local names = {}
    for _, key in ipairs(F.Order()) do
        if F.Place(key) == "foot" then
            local value, unit = ns.InfoBarPreview.Sample(key)
            names[#names + 1] = value .. (unit ~= "" and " " .. unit or "")
        end
    end
    local footOn = #names > 0 or Look.ButtonsInFoot()
    local headH = o.head and not onMap and Look.HeadHeight() + 1 or 0
    local footH = footOn and Look.ZoneRow() + 1 or 0
    local top, bottom = below and footH or headH, below and headH or footH
    local W, H = v.w + rim * 2, v.h + rim * 2 + top + bottom
    v.map:ClearAllPoints()
    v.map:SetPoint("TOPLEFT", rim, -rim - top)
    v.map:SetSize(v.w, v.h)
    -- The bands: the head at its place, the foot on the other side of the map.
    local function band(f, on, high, atTop, inside)
        f:SetShown(on)
        f:SetSize(v.w - v.w * Look.Lean(), high)  -- on a slanted map as wide as its edge
        f:ClearAllPoints()
        if inside then f:SetPoint("TOPLEFT", v.map, "TOPLEFT")
        elseif atTop then f:SetPoint("BOTTOMRIGHT", v.map, "TOPRIGHT", 0, 1)
        else f:SetPoint("TOPLEFT", v.map, "BOTTOMLEFT", 0, -1) end
    end
    band(v.head, o.head == true, Look.HeadHeight(), not below, onMap)
    band(v.foot, footOn, Look.ZoneRow(), below)
    paintGround(v, o, W, H, rim)
    paintHead(v, o, paintButtons(v, o))
    Theme:ApplyOutline(v.fields, Theme.body, math.max(9, o.clockSize - 1), nil, "", 1)
    v.fields:SetText(table.concat(names, "   "))
    v.fields:ClearAllPoints()
    v.fields:SetPoint("CENTER")
    v.coords:SetShown(o.coords == true)
    v.north:SetShown(o.north ~= false and (o.northAlways == true or o.rotate == "on"))
    v.zoom:SetShown(o.show.zoom ~= false)
    v.zoom:SetPoint("BOTTOMRIGHT", -6 - v.w * Look.Lean(), 6)
    -- The parts to click.
    Over(parts.map, v.map)
    -- The rim: a strip at the left edge, wide enough to hit.
    parts.rim:SetShown(rimInk(o) ~= nil)
    parts.rim:ClearAllPoints()
    parts.rim:SetPoint("TOPRIGHT", v.map, "TOPLEFT", 6, 0)
    parts.rim:SetPoint("BOTTOMRIGHT", v.map, "BOTTOMLEFT", 6, 0)
    parts.rim:SetWidth(rim + 6)
    Over(parts.head, o.head and v.head or nil)
    Over(parts.zone, o.head and o.show.zone ~= false and v.zone or nil)
    Over(parts.clock, o.head and o.show.clock ~= false and v.clock or nil)
    Over(parts.fields, #names > 0 and v.fields or nil)
    for i in ipairs(BUTTONS) do Over(parts["button" .. i], v.boxes[i]:IsShown() and v.boxes[i] or nil) end
    Over(parts.zoom, v.zoom:IsShown() and v.zoom or nil)
    Over(parts.coords, v.coords:IsShown() and v.coords or nil)
    Over(parts.north, v.north:IsShown() and v.north or nil)
    return W, H, o.mapScale, not ns.Config:IsModuleEnabled("Minimap") and "BoroUIs Minimap ist aus. Der Schalter steht oben neben dem Titel." or nil
end

function V.Build(head, page)
    local v = ns.HeadPreview.New(head, page, draw, HIGH)
    build(v)
    v.Part("ground", "Hintergrund und Rand"):SetAllPoints(v.stage)
    v.Part("map", "Größe und Platz")
    v.Part("rim", "Hintergrund und Rand", "Rand", { "Rand" })
    v.Part("head", "Kopfleiste", nil, { "Kopfleiste zeigen", "Platz", "Hintergrund", "Farbige Linie", "Textfeld am Ring" })
    v.Part("zone", "Kopfleiste", "Zonenname", { "Zonenname" })
    v.Part("clock", "Kopfleiste", "Uhr", { "Uhr" })
    v.Part("fields", "Infofelder")
    for i, name in ipairs({ "Lupe", "Kalender", "Addon-Fach" }) do v.Part("button" .. i, "Knöpfe", name) end
    v.Part("zoom", "Knöpfe", "Zoom-Knöpfe")
    v.Part("coords", "Zoom und Drehung", "Koordinaten", { "Koordinaten unten auf der Karte" })
    v.Part("north", "Zoom und Drehung", "Nordmarke", { "Nordmarke", "Karte drehen" })
    return v
end
