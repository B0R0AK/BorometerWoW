local _, ns = ...
local L = ns.L

-- Look of the move mode: handles as outlines, name tags, click-through, sizes and key hints.
local Look = {}
ns.MoverLook = Look
local Mover = ns.Mover
local abs, floor, max, min = math.abs, math.floor, math.max, math.min

local TAG_H, BASE_LEVEL, SAME = 18, 10, 4
local counted, countAt, countOf  -- the handle picked by clicking through, its place in the stack
local lastX, lastY               -- where the last click was

-- Four thin lines along the edges of a handle.
local function edges(o, layer)
    local t = {}
    for i = 1, 4 do
        t[i] = o:CreateTexture(nil, layer)
        t[i]:SetTexture(ns.Theme.bar)
    end
    return t
end
local function box(t, o, inset, thick, c, alpha)
    for i = 1, 4 do
        t[i]:ClearAllPoints()
        t[i]:SetVertexColor(c[1], c[2], c[3], alpha)
    end
    t[1]:SetPoint("TOPLEFT", o, "TOPLEFT", inset, -inset)
    t[1]:SetPoint("TOPRIGHT", o, "TOPRIGHT", -inset, -inset)
    t[2]:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", inset, inset)
    t[2]:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", -inset, inset)
    t[3]:SetPoint("TOPLEFT", o, "TOPLEFT", inset, -inset)
    t[3]:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", inset, inset)
    t[4]:SetPoint("TOPRIGHT", o, "TOPRIGHT", -inset, -inset)
    t[4]:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", -inset, inset)
    t[1]:SetHeight(thick)
    t[2]:SetHeight(thick)
    t[3]:SetWidth(thick)
    t[4]:SetWidth(thick)
end

-- The name tag stays on screen: above the handle; under it when the screen ends above;
-- inside only when there is no room under it either.
function Look.PlaceTag(o)
    local tag = o.tag
    if not tag then return end
    local top, bottom, left = o:GetTop(), o:GetBottom(), o:GetLeft()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local at = "above"
    if top and sh and top + TAG_H + 2 > sh then
        at = (bottom and bottom - TAG_H - 2 >= 0) and "below" or "inside"
    end
    local width = tag:GetWidth() or 0
    if o.count:IsShown() then width = width + 4 + (o.count:GetWidth() or 0) end
    local x = at == "inside" and 3 or 0
    if left and sw and left + x + width > sw then x = max(-left, sw - left - width) end
    if at == o.tagAt and x == o.tagX then return end
    o.tagAt, o.tagX = at, x
    tag:ClearAllPoints()
    if at == "inside" then tag:SetPoint("TOPLEFT", o, "TOPLEFT", x, -3)
    elseif at == "below" then tag:SetPoint("TOPLEFT", o, "BOTTOMLEFT", x, -2)
    else tag:SetPoint("BOTTOMLEFT", o, "TOPLEFT", x, 2) end
end
Mover.PlaceTag = Look.PlaceTag

-- Gives a handle its look. Returns paint(on): on = the mouse is over it.
function Look.Dress(o, text)
    local T, C = ns.Theme, ns.Theme.color
    -- No fill: a light line with a dark line under it, so it shows on bright and dark ground.
    local dark, light = edges(o, "BORDER"), edges(o, "ARTWORK")
    local tag = CreateFrame("Frame", nil, o)
    local plate = T:Plate(tag, { radius = T.radius.control, fill = C.pitch, alpha = 0.9, ring = C.ctlEdgeHi, keepRing = true })
    local label = tag:CreateFontString(nil, "OVERLAY")
    T:SetRole(label, "labelBold", C.inkSoft)
    label:SetPoint("LEFT", 6, 0)
    label:SetText(text)
    tag:SetSize(max(40, (label:GetStringWidth() or 40) + 12), TAG_H)
    -- "2 / 3": which of the handles under the click this one is.
    local count = CreateFrame("Frame", nil, tag)
    count:SetPoint("LEFT", tag, "RIGHT", 4, 0)
    count:SetSize(38, TAG_H)
    T:Plate(count, { radius = T.radius.control, fill = C.pitch, alpha = 0.9, ring = C.gold, keepRing = true })
    count.text = count:CreateFontString(nil, "OVERLAY")
    T:SetRole(count.text, "headline", C.gold, T.fs.xs)
    count.text:SetPoint("CENTER")
    count:Hide()
    o.tag, o.tagLabel, o.count = tag, label, count
    o.look = { dark = dark, light = light, plate = plate }

    -- Rest: quiet but readable. Mouse over it: bright, name on a tag. Selected: gold (Glut rule).
    local REST_ALPHA = 0.75
    local function paint(on)
        local sel = Mover.SelectedOverlay() == o
        local px = T.PixelSize(o)
        local thick = (sel and 2 or 1) * px
        local c = sel and C.gold or (on and C.inkHi or C.inkSoft)
        box(dark, o, 0, thick + 2 * px, C.pitch, (sel or on) and 0.8 or 0.6)
        box(light, o, px, thick, c, (sel or on) and 1 or REST_ALPHA)
        local shield = sel or on or false
        o.look.state = sel and "selected" or (on and "hover" or "rest")
        plate:SetShown(shield)
        plate:SetRing(sel and C.gold or C.ctlEdgeHi)
        local ink = sel and C.lite or (on and C.inkHi or C.text)
        label:SetFont(T.bodyBold, T.fs.sm, shield and "" or "OUTLINE")
        label:SetTextColor(ink[1], ink[2], ink[3], 1)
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
local function shown(o) return o:IsShown() end
local function order()
    local n = collect(shown)
    local sel = Mover.SelectedOverlay()
    for i = 1, n do
        local o = list[i]
        local level = BASE_LEVEL + 2 * (o == sel and n + 1 or n - i)
        if o:GetFrameLevel() ~= level then o:SetFrameLevel(level) end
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
function Look.Dim()
    local over, sel = Mover.Hovered(), Mover.SelectedOverlay()
    for _, o in pairs(Mover.Overlays() or {}) do
        local alpha = (over and o ~= over and o ~= sel) and DIM or 1
        if o.dimmed ~= alpha then
            o.dimmed = alpha
            o:SetAlpha(alpha)
        end
    end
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
    T:SetRole(m.size, "label", C.text, T.fs.xs)
    m.size:SetFont(T.bodyBold, T.fs.xs, "OUTLINE")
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

-- The keys of the edit mode, said once in a corner of the screen.
local HINTS = {
    "Ziehen: verschieben (Umschalt: ohne Einrasten)",
    "Klick: auswählen, Einstellungen daneben",
    "Pfeiltasten: 1 Pixel (Umschalt: 10), Esc: Auswahl aufheben, dann beenden",
    "Mausrad: durch übereinanderliegende Griffe blättern",
    "H: diesen Griff ausblenden, Umschalt+H: alle wieder zeigen",
}
local hints, hintsAt
local function placeHints()
    local on = Mover:IsUnlocked() and not Mover:IsPaused() and not Mover.picking
    local at = on and "bottom" or "off"
    if at == hintsAt then return end
    hintsAt = at
    if at == "off" then
        if hints then hints:Hide() end
        return
    end
    if not hints then
        local T, C = ns.Theme, ns.Theme.color
        hints = CreateFrame("Frame", nil, UIParent)
        hints:SetFrameStrata("DIALOG")
        T:Plate(hints, { radius = T.radius.control, fill = C.pitch, alpha = 0.8, ring = C.hair })
        hints.lines = {}
        local wide = 0
        for i, text in ipairs(HINTS) do
            local fs = T:Text(hints, nil, C.dim, "hint")
            fs:SetPoint("TOPLEFT", 12, 8 - i * 16)
            fs:SetText(L(text))
            wide = max(wide, fs:GetStringWidth() or 340)
            hints.lines[i] = fs
        end
        hints:SetSize(wide + 24, #HINTS * 16 + 16)
    end
    hints:ClearAllPoints()
    -- A screen corner: the middle belongs to the elements that are being placed.
    hints:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 16, 16)
    hints:Show()
end

Mover.Watch(function()
    order()
    Look.Dim()
    placeHints()
    Look.Follow()
end)

function Look.Hints() return hints end      -- tests
function Look.Measure() return m end        -- tests
