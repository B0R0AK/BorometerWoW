local _, ns = ...
local L = ns.L

-- Look of the move mode: a veil over the world, handles as glass cards, click-through and sizes.
-- The key help is in Core/MoverKeys.lua.
local Look = {}
ns.MoverLook = Look
local Mover = ns.Mover
local abs, floor, max, min = math.abs, math.floor, math.max, math.min

local TAG_H, BASE_LEVEL, SAME = 20, 10, 4
local counted, countAt, countOf  -- the handle picked by clicking through, its place in the stack
local lastX, lastY               -- where the last click was

-- Sizes of the name (keys of Theme.fs): the largest one that fits into the card.
local STEPS, CARD_PAD = { "lg", "base", "sm" }, 6

-- Sets the name to the size that fits into the card; false when even the smallest does not.
local function fitName(o)
    local w, h = o:GetWidth() or 0, o:GetHeight() or 0
    if o.fitW == w and o.fitH == h then return o.fits end
    local T, label, fits = ns.Theme, o.tagLabel, false
    local size, wide
    for _, step in ipairs(STEPS) do
        size = T.fs[step]
        T:SetRole(label, "value", o.ink, size)
        wide = label:GetStringWidth() or #(label:GetText() or "") * size * 0.5
        fits = wide + 2 * CARD_PAD <= w and size * 1.5 <= h
        if fits then break end
    end
    o.fitW, o.fitH, o.fits = w, h, fits
    o.look.plate:SetShown(not fits)
    if fits then o.tag:SetSize(wide, size * 1.5) else o.tag:SetSize(max(40, wide + 12), TAG_H) end
    return fits
end

-- Is this place for a sign on the screen and clear of the signs of all other handles?
local function free(o, l, b, r)
    for _, other in pairs(Mover.Overlays() or {}) do
        if other ~= o and other.signL and other:IsShown() and l < other.signR and r > other.signL
            and b < other.signB + TAG_H and b + TAG_H > other.signB then return false end
    end
    return true
end

-- Places of a sign, best first: own point, point of the card, distance from it.
local SPOTS = {
    { "BOTTOMLEFT", "TOPLEFT", 0, 2 },      -- above
    { "TOPLEFT", "BOTTOMLEFT", 0, -2 },     -- below
    { "TOPLEFT", "TOPLEFT", 3, -3 },        -- inside, at the top
    { "BOTTOMLEFT", "BOTTOMLEFT", 3, 3 },   -- inside, at the bottom
}

-- The name stands in the middle of its card. Where it does not fit, it is a small sign in the
-- first of SPOTS that is on the screen and free; when all are taken, in the first on the screen.
-- With the name in the middle, the count of the stacked handles takes the place of the sign.
function Look.PlaceTag(o)
    local tag, count = o.tag, o.count
    if not tag then return end
    local fits = fitName(o)
    local box = fits and count or tag
    local top, bottom, left = o:GetTop(), o:GetBottom(), o:GetLeft()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local width = box:GetWidth() or 0
    if not fits and count:IsShown() then width = width + 4 + (count:GetWidth() or 0) end
    -- The selected handle keeps its best place, the others make room for it.
    local first = not left or Mover.SelectedOverlay() == o
    local at, x, y
    for i, spot in ipairs(SPOTS) do
        local sx, sy = spot[3], nil
        if left and sw and left + sx + width > sw then sx = max(-left, sw - left - width) end
        if top and bottom then
            sy = (spot[2] == "TOPLEFT" and top or bottom) + spot[4] - (spot[1] == "TOPLEFT" and TAG_H or 0)
        end
        if i > 2 or not sy or (sy >= 0 and sy + TAG_H <= (sh or sy + TAG_H)) then
            local good = first or not sy or free(o, left + sx, sy, left + sx + width)
            if good or not at then at, x, y = i, sx, sy end
            if good then break end
        end
    end
    -- Where the sign is, for the others; a name in the middle blocks nobody.
    if left and y and (not fits or count:IsShown()) then
        o.signL, o.signB, o.signR = left + x, y, left + x + width
    else
        o.signL = nil
    end
    if at == o.tagAt and x == o.tagX and box == o.tagBox then return end
    o.tagAt, o.tagX, o.tagBox = at, x, box
    tag:ClearAllPoints()
    count:ClearAllPoints()
    if fits then tag:SetPoint("CENTER", o, "CENTER", 0, 0) else count:SetPoint("LEFT", tag, "RIGHT", 4, 0) end
    box:SetPoint(SPOTS[at][1], o, SPOTS[at][2], x, SPOTS[at][4])
end
Mover.PlaceTag = Look.PlaceTag

function Look.SetName(o, text)
    o.tagLabel:SetText(ns.Theme.Upper(text))
    o.fitW = nil  -- measure again
end

-- Gives a handle its look. Returns paint(on): on = the mouse is over it.
function Look.Dress(o, text)
    local T, C = ns.Theme, ns.Theme.color
    local card = T:Plate(o, { radius = T.radius.nest, fill = C.inkHi, alpha = 0.1, ring = C.ctlEdge, keepRing = true })
    -- Shown while selected: a gold tint, and a second ring inside the first (2 px together).
    local gold = T:Plate(o, { radius = T.radius.control, inset = 1, fill = C.gold, alpha = 0.18, ring = C.gold,
        keepRing = true, base = 3 })
    local tag = CreateFrame("Frame", nil, o)
    local plate = T:Plate(tag, { radius = T.radius.control, fill = C.pitch, alpha = 0.8, ring = C.ctlEdge, keepRing = true })
    local label = tag:CreateFontString(nil, "OVERLAY")
    label:SetPoint("CENTER")
    -- "2 / 3": which of the handles under the click this one is.
    local count = CreateFrame("Frame", nil, tag)
    count:SetSize(42, TAG_H)
    T:Plate(count, { radius = T.radius.control, fill = C.pitch, alpha = 0.9, ring = C.gold, keepRing = true })
    count.text = count:CreateFontString(nil, "OVERLAY")
    T:SetRole(count.text, "headline", C.gold, T.fs.sm)
    count.text:SetPoint("CENTER")
    count:Hide()
    o.tag, o.tagLabel, o.count = tag, label, count
    o.look = { card = card, gold = gold, plate = plate }
    T:SetRole(label, "value", C.text)
    Look.SetName(o, text)

    -- Rest: quiet glass. Mouse over it: brighter. Selected: gold (Glut rule).
    local function paint(on)
        local sel = Mover.SelectedOverlay() == o
        o.look.state = sel and "selected" or (on and "hover" or "rest")
        card:SetFill(C.inkHi, on and 0.2 or 0.1)
        local edge = sel and C.gold or (on and C.inkHi or C.ctlEdge)
        card:SetRing(edge)
        gold:SetShown(sel)
        plate:SetRing(edge)
        o.ink = sel and C.gold or (on and C.inkHi or C.text)
        o.fitW = nil  -- the name takes the new ink (and the font sizes of now)
        local stacked = sel and counted == o and countOf > 1
        if stacked then count.text:SetText(countAt .. " / " .. countOf) end
        count:SetShown(stacked)
        Look.PlaceTag(o)
    end
    paint(false)
    return paint
end

-- Smaller handles first, then by id: the order of clicking through and of the frame levels.
local function smaller(a, b)
    local sa, sb = (a:GetWidth() or 0) * (a:GetHeight() or 0), (b:GetWidth() or 0) * (b:GetHeight() or 0)
    if sa ~= sb then return sa < sb end
    return a.entry.id < b.entry.id
end
local list = {}
local function collect(keep)
    local n = 0
    for _, o in pairs(Mover.Overlays() or {}) do
        if keep(o) then
            n = n + 1
            list[n] = o
        end
    end
    for i = #list, n + 1, -1 do list[i] = nil end
    table.sort(list, smaller)
    return n
end

-- Small handles lie above large ones, the selected one above all: the mouse reaches it.
-- Then the signs are placed anew: first the selected handle, then the one under the mouse, then
-- the others from small to large. The signs of the first two lie above everything; the handle
-- under the mouse itself is not raised, it would cover smaller ones.
local function shown(o) return o:IsShown() end
local function setLevel(f, level)
    if f:GetFrameLevel() ~= level then f:SetFrameLevel(level) end
end
local function arrange()
    local n = collect(shown)
    local sel, over = Mover.SelectedOverlay(), Mover.Hovered()
    for i = 1, n do
        local o = list[i]
        local level = BASE_LEVEL + 2 * (o == sel and n + 1 or n - i)
        setLevel(o, level)
        setLevel(o.tag, (o == sel or o == over) and BASE_LEVEL + 2 * n + 4 or level + 1)
        o.signL = nil
    end
    if sel and sel:IsShown() then Look.PlaceTag(sel) end
    if over and over ~= sel and over:IsShown() then Look.PlaceTag(over) end
    for i = 1, n do
        if list[i] ~= sel and list[i] ~= over then Look.PlaceTag(list[i]) end
    end
end

-- A click on handle o: the handle it selects. A second click on the same spot takes the next one
-- under the mouse, round and round.
local clickX, clickY, clicked
local function underClick(o)
    if o == clicked then return true end
    if not o:IsShown() then return false end
    local l, b, w, h = o:GetLeft(), o:GetBottom(), o:GetWidth(), o:GetHeight()
    return (l and b and w and h and clickX >= l and clickX <= l + w and clickY >= b and clickY <= b + h) and true or false
end
function Look.Pick(o)
    local scale = UIParent:GetEffectiveScale() or 1
    local x, y = GetCursorPosition()
    clickX, clickY, clicked = (x or 0) / scale, (y or 0) / scale, o
    local n = collect(underClick)
    local at = 1
    for i = 1, n do if list[i] == o then at = i end end
    if lastX and Mover.SelectedOverlay() == o and abs(clickX - lastX) <= SAME and abs(clickY - lastY) <= SAME then
        at = at % n + 1
    end
    lastX, lastY = clickX, clickY
    counted, countAt, countOf = list[at], at, n
    return counted
end
-- The wheel over handle o: the next (wheel down) or the one before of the handles under the
-- mouse, in the order of clicking through. nil when only one lies there.
function Look.Wheel(o, delta)
    local scale = UIParent:GetEffectiveScale() or 1
    local x, y = GetCursorPosition()
    clickX, clickY, clicked = (x or 0) / scale, (y or 0) / scale, o
    local n = collect(underClick)
    if n < 2 then return nil end
    local sel, at = Mover.SelectedOverlay(), nil
    for i = 1, n do if list[i] == sel then at = i end end
    if not at then at = 1
    elseif delta and delta > 0 then at = (at - 2) % n + 1
    else at = at % n + 1 end
    -- A click on the same spot goes on from here.
    lastX, lastY = clickX, clickY
    counted, countAt, countOf = list[at], at, n
    return counted
end

-- While the mouse is over a handle the others step back; the selected one stays full.
local DIM = 0.4
local function dim()
    local over, sel = Mover.Hovered(), Mover.SelectedOverlay()
    for _, o in pairs(Mover.Overlays() or {}) do
        local alpha = (over and o ~= over and o ~= sel) and DIM or 1
        if o.dimmed ~= alpha then
            o.dimmed = alpha
            o:SetAlpha(alpha)
        end
    end
end

-- After every change of the handles, the selection or the handle under the mouse.
function Look.Arrange()
    arrange()
    dim()
end

-- A drag is no click: the next click starts anew.
function Look.Forget() lastX, lastY, counted = nil, nil, nil end

-- Size of the selected handle and its distance to the nearest screen edges, in screen pixels.
local m
local function buildMeasure()
    local T, C = ns.Theme, ns.Theme.color
    m = CreateFrame("Frame", nil, UIParent)
    m:SetFrameStrata("DIALOG")
    m:SetFrameLevel(200)
    m.size = m:CreateFontString(nil, "OVERLAY")
    T:SetRole(m.size, "labelBold", C.inkSoft)
    for _, key in ipairs({ "x", "y" }) do
        local part = { line = m:CreateTexture(nil, "ARTWORK"), num = m:CreateFontString(nil, "OVERLAY") }
        part.line:SetTexture(T.bar)
        part.line:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.6)
        T:SetRole(part.num, "value", C.gold)
        m[key] = part
    end
    m.x.num:SetPoint("BOTTOM", m.x.line, "TOP", 0, 2)
    m.y.num:SetPoint("LEFT", m.y.line, "RIGHT", 4, 0)
end
local AWAY = { LEFT = "RIGHT", RIGHT = "LEFT", TOP = "BOTTOM", BOTTOM = "TOP" }
local function gap(part, o, side, d, p, horizontal)
    local n = floor(d / p + 0.5)
    local on = n > 0
    part.line:SetShown(on)
    part.num:SetShown(on)
    if not on then return end
    if part.side ~= side or part.o ~= o then
        part.side, part.o = side, o
        part.line:ClearAllPoints()
        part.line:SetPoint(AWAY[side], o, side)
    end
    if horizontal then part.line:SetSize(d, p) else part.line:SetSize(p, d) end
    if part.n ~= n then
        part.n = n
        part.num:SetText(n)
    end
end
function Look.Follow()
    local o = Mover.SelectedOverlay()
    local l, b, w, h, sw, sh
    if o and o:IsShown() then
        l, b, w, h, sw, sh = o:GetLeft(), o:GetBottom(), o:GetWidth(), o:GetHeight(), UIParent:GetWidth(), UIParent:GetHeight()
    end
    if not (l and b and w and h and sw and sh) then
        if m then m:Hide() end
        return
    end
    if not m then buildMeasure() end
    local p = Mover.Pixel()
    local pw, ph = floor(w / p + 0.5), floor(h / p + 0.5)
    if m.w ~= pw or m.h ~= ph then
        m.w, m.h = pw, ph
        m.size:SetText(pw .. " \195\151 " .. ph)
    end
    -- Under the right corner; inside when the screen ends below.
    local inside = b < 16
    if m.o ~= o or m.inside ~= inside then
        m.o, m.inside = o, inside
        m.size:ClearAllPoints()
        if inside then m.size:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", -4, 4)
        else m.size:SetPoint("TOPRIGHT", o, "BOTTOMRIGHT", 0, -3) end
    end
    local right, top = sw - l - w, sh - b - h
    gap(m.x, o, l <= right and "LEFT" or "RIGHT", min(l, right), p, true)
    gap(m.y, o, b <= top and "BOTTOM" or "TOP", min(b, top), p, false)
    m:Show()
end

-- A dark veil over everything below the handles. It takes no mouse and rests while the mode pauses.
local veil
local function placeVeil()
    local on = Mover:IsUnlocked() and not Mover:IsPaused()
    if on and not veil then
        local c = ns.Theme.color.pitch
        veil = CreateFrame("Frame", nil, UIParent)
        veil:SetAllPoints(UIParent)
        veil:SetFrameStrata("DIALOG")
        veil:SetFrameLevel(0)
        veil.fill = veil:CreateTexture(nil, "BACKGROUND")
        veil.fill:SetAllPoints(veil)
        veil.fill:SetTexture(ns.Theme.bar)
        veil.fill:SetVertexColor(c[1], c[2], c[3], 0.45)
    end
    if veil then veil:SetShown(on) end
end

Mover.Watch(function()
    Look.Arrange()
    placeVeil()
    Look.Follow()
end)

function Look.Veil() return veil end        -- tests
function Look.Measure() return m end        -- tests
