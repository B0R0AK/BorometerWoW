local _, ns = ...
local L = ns.L

-- Post-fight view: a glowing ember ring split by share, a source list underneath.
-- Works on plain snapshots from ns.Data only, so it never sees a secret value.
-- The ring is built from STEPS small rotated segments, coloured by share (plain textures, drawn
-- once per fight, no per-frame Lua). Tested 30.11.2026: frozen Cooldown swipes, the first
-- approach, drew nothing in Forever, even after inverting the fraction.
-- Opens on demand (menu, /bm ring); "autoShow" opens it after every fight, off by default.
local M = ns:NewModule("Ring")
ns.Ring = M
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("ring", { autoShow = false, type = "damage" })

local MAX_SOURCES = 6
local STEPS = 240                -- segments around the ring (1.5 degrees each)
local RING = 184
local ROW_H = 28  -- name, the 3px track under it (DESIGN.md: Regel von der Spur)
local NUMBERS_W = 108  -- value and share column right of the lane
local WIDTH = 300
-- Ring geometry, matching ring.tga (inner 0.70, outer 0.90 of the radius).
local R_IN, R_OUT = RING / 2 * 0.70, RING / 2 * 0.90
local R_MID, THICK = (R_IN + R_OUT) / 2, R_OUT - R_IN
local SEG_W = 2 * math.pi * R_OUT / STEPS + 0.8  -- slight overlap, no seams between steps

local LABEL = { damage = { "Schaden", "DPS", "Schaden pro Sekunde" },
    healing = { "Heilung", "HPS", "Heilung pro Sekunde" } }

local frame, segs, rows, tabs, center, centerSub, centerTotal, title, meta, halo

local function className(class)
    return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class or "?"
end

local function classColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return { c.r, c.g, c.b } end
    return C.gold
end

local function same(a, b)
    return a and b and math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.02
end

-- Colours one segment: full colour outside, 55 % inside (DESIGN.md: "von innen nach außen
-- kräftiger"). The texture's vertical axis points outward after rotation, so VERTICAL is radial.
local function paintStep(t, c)
    t:SetGradient("VERTICAL", CreateColor(c[1] * 0.55, c[2] * 0.55, c[3] * 0.55, 1), CreateColor(c[1], c[2], c[3], 1))
    t:Show()
end

local function createRing(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(RING, RING)

    -- The glow of the big number (--hero-glow): a warm halo, still. DESIGN.md allows four
    -- colored glows; this is one of them. No looping animation.
    halo = holder:CreateTexture(nil, "BACKGROUND")
    halo:SetTexture(Theme.glow)
    halo:SetBlendMode("ADD")
    halo:SetPoint("CENTER")
    halo:SetSize(RING, RING)  -- same geometry as the ring texture, so the halo sits on it

    local track = holder:CreateTexture(nil, "BORDER")
    track:SetTexture(Theme.ring)
    track:SetAllPoints()
    track:SetVertexColor(C.ridgeSoft[1], C.ridgeSoft[2], C.ridgeSoft[3], 1)

    segs = {}
    for k = 1, STEPS do
        local angle = (k - 0.5) / STEPS * 2 * math.pi  -- clockwise from 12 o'clock
        local t = holder:CreateTexture(nil, "ARTWORK")
        t:SetTexture(Theme.bar)
        t:SetSize(SEG_W, THICK)
        t:SetPoint("CENTER", holder, "CENTER", R_MID * math.sin(angle), R_MID * math.cos(angle))
        t:SetRotation(-angle)
        -- Rotated textures snapped to the pixel grid looked stepped (tested 30.11.2026).
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
        if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
        t:Hide()
        segs[k] = t
    end

    local textLayer = CreateFrame("Frame", nil, holder)
    textLayer:SetAllPoints()
    textLayer:SetFrameLevel(holder:GetFrameLevel() + 2)
    -- The big number is the rate (DESIGN.md, Glutring: "466.8k / damage per second"), in Anton
    -- with its contour; the total below it in soft ink.
    center = Theme:Display(textLayer, "number", C.lite)
    center:SetPoint("CENTER", 0, 10)
    centerSub = Theme:Text(textLayer, nil, C.dim, "hint")
    centerSub:SetPoint("TOP", center, "BOTTOM", 0, -2)
    centerTotal = Theme:Text(textLayer, nil, C.inkSoft, "labelBold")
    centerTotal:SetPoint("TOP", centerSub, "BOTTOM", 0, -3)
    return holder
end

-- A source row (DESIGN.md, Schadenstabelle): name, value in Anton, share in hint; under the name the
-- 3px track in the source's color on a lane that shows where 100 % lies. A bar never lies under text.
local function createRow(parent, i)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(WIDTH - 32, ROW_H)
    row:SetPoint("TOPLEFT", 16, -(i - 1) * ROW_H)
    row.name = Theme:Text(row, nil, C.text, "label")
    row.name:SetPoint("TOPLEFT", 0, -3)
    row.name:SetWidth(WIDTH - 32 - NUMBERS_W)
    row.name:SetJustifyH("LEFT")
    row.pct = Theme:Text(row, nil, C.dim, "hint")
    row.pct:SetPoint("TOPRIGHT", 0, -4)
    row.pct:SetWidth(42)
    row.pct:SetJustifyH("RIGHT")
    row.value = Theme:Display(row, "headline", C.inkHi)
    row.value:SetPoint("TOPRIGHT", row.pct, "TOPLEFT", -8, 2)
    local lane = row:CreateTexture(nil, "ARTWORK")
    lane:SetTexture(Theme.bar)
    local t = C.tintSoft
    lane:SetVertexColor(t[1], t[2], t[3], t[4])
    lane:SetHeight(3)
    -- The lane ends with the name column (DESIGN.md: "bis zum Ende der Namensspalte"), so the
    -- value and share never stand on a bar.
    lane:SetPoint("BOTTOMLEFT", 0, 5)
    lane:SetPoint("BOTTOMRIGHT", -NUMBERS_W, 5)
    row.track = row:CreateTexture(nil, "OVERLAY")
    row.track:SetTexture(Theme.bar)
    row.track:SetHeight(3)
    row.track:SetPoint("BOTTOMLEFT", lane, "BOTTOMLEFT")
    row.laneWidth = WIDTH - 32 - NUMBERS_W
    return row
end

local function setTab(key)
    ns.Config:Get("ring").type = key
    M:Refresh()
end

-- Toggle (DESIGN.md, Umschalter): bare smoke text; the active one is the surf-on plate with a
-- cool ring and lite ink.
local function createTab(parent, key, x)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(76, 24)
    b:SetPoint("TOPLEFT", x, -54)
    b.plate = Theme:Plate(b, { radius = Theme.radius.nest, grad = Theme.grad.surfOn, ring = C.ctlEdge })
    b.label = Theme:Text(b, nil, C.dim, "label")
    b.label:SetPoint("CENTER")
    b.label:SetText(L(LABEL[key][1]))
    b:SetScript("OnClick", function() setTab(key) end)
    b.key = key
    return b
end

local function build()
    frame = CreateFrame("Frame", "BorometerRingFrame", UIParent)
    frame:SetScale(ns.ElementScale and ns.ElementScale("ring") or 1)
    frame:SetSize(WIDTH, 92 + RING + 16 + MAX_SOURCES * ROW_H + 12)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    Theme:Plate(frame, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong,
        lit = true })
    ns.Mover:Register(frame, "Ring", { "RIGHT", "RIGHT", -60, 0 }, "Glutring")

    -- Head: the boss in Anton (Heldenschrift of names), the facts line under it.
    title = Theme:Display(frame, "section", C.text)
    title:SetPoint("TOPLEFT", 16, -12)
    title:SetPoint("RIGHT", -110, 0)
    title:SetJustifyH("LEFT")
    meta = Theme:Text(frame, nil, C.dim, "hint")
    meta:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -8, -8)
    local x = Theme:Text(close, Theme.fs.lg, C.dim, "label")
    x:SetPoint("CENTER")
    x:SetText("×")
    close:SetScript("OnClick", function() frame:Hide() end)
    close:SetScript("OnEnter", function() Theme:SetRole(x, "label", C.inkHi, Theme.fs.lg) end)
    close:SetScript("OnLeave", function() Theme:SetRole(x, "label", C.dim, Theme.fs.lg) end)
    ns.UI.AddBack(frame):SetPoint("RIGHT", close, "LEFT", -4, 0)

    local well = CreateFrame("Frame", nil, frame)
    well:SetPoint("TOPLEFT", 14, -52)
    well:SetSize(160, 28)
    Theme:Plate(well, { radius = Theme.radius.nest, fill = C.well, ring = C.hair })
    tabs = { createTab(frame, "damage", 16), createTab(frame, "healing", 96) }

    local ring = createRing(frame)
    ring:SetPoint("TOP", 0, -90)

    local list = CreateFrame("Frame", nil, frame)
    list:SetPoint("TOPLEFT", 0, -(90 + RING + 16))
    list:SetSize(WIDTH, MAX_SOURCES * ROW_H)
    rows = {}
    for i = 1, MAX_SOURCES do rows[i] = createRow(list, i) end
end

local function fill(data)
    local total = data.total
    local sources = data.sources
    local n = math.min(#sources, MAX_SOURCES)
    local cum, prev = 0, nil
    for k = 1, STEPS do segs[k]:Hide() end

    for i = 1, MAX_SOURCES do
        local row, s = rows[i], sources[i]
        if s then
            local col = classColor(s.class)
            if same(col, prev) then col = { col[1] * 0.7, col[2] * 0.7, col[3] * 0.7 } end
            prev = col
            local first = math.floor(cum * STEPS + 0.5) + 1
            cum = cum + s.amount / total
            local last = math.floor(cum * STEPS + 0.5)
            -- A hairline gap (one step) after each arc, when the ring holds more than one arc.
            if n > 1 and last - first >= 2 then last = last - 1 end
            for k = first, math.min(last, STEPS) do paintStep(segs[k], col) end

            row.track:SetVertexColor(col[1], col[2], col[3], 1)
            local top = sources[1].amount
            row.track:SetWidth(math.max(1, row.laneWidth * (top > 0 and s.amount / top or 0)))
            row.name:SetText(s.name or className(s.class))
            -- Your own row: semibold (DESIGN.md marks "du" by weight, not by gold).
            Theme:SetRole(row.name, s.isPlayer and "labelBold" or "label", C.text)
            row.value:SetText(Theme.Short(s.amount))
            row.pct:SetFormattedText("%.1f %%", s.amount / total * 100)
            row:Show()
        else
            row:Hide()
        end
    end

    if #sources > n and cum < 0.995 then  -- everyone below the list, as one dim arc
        for k = math.floor(cum * STEPS + 0.5) + 1, STEPS do paintStep(segs[k], C.deep) end
    end

    local a = C.amber
    halo:SetVertexColor(a[1], a[2], a[3], 1)
    halo:SetAlpha(0.42)  -- --hero-glow: rgba(200,121,30,.42)
end

function M:Refresh()
    if not frame then return end
    local key = ns.Config:Get("ring").type
    local snap = ns.Data:Latest()
    local data = snap and snap.types[key]
    for _, b in ipairs(tabs) do
        local on = b.key == key
        b.plate:SetShown(on)
        Theme:SetRole(b.label, on and "labelBold" or "label", on and C.lite or C.dim)
    end
    title:SetText(snap and (snap.name or "Borometer") or "Borometer")
    if not data then
        for k = 1, STEPS do segs[k]:Hide() end
        for i = 1, MAX_SOURCES do rows[i]:Hide() end
        center:SetText("–")
        centerSub:SetText(L("noch kein Kampf"))
        centerTotal:SetText("")
        meta:SetText("")
        halo:SetAlpha(0.12)
        return
    end
    local perSecond = data.duration > 0 and data.total / data.duration or 0
    center:SetText(Theme.Short(perSecond))
    centerSub:SetText(L(LABEL[key][3]))
    centerTotal:SetText(("%s %s"):format(Theme.Short(data.total), L(LABEL[key][1])))
    local n = #data.sources
    meta:SetText(("%d:%02d  ·  %d %s"):format(math.floor(data.duration / 60), math.floor(data.duration % 60),
        n, n == 1 and L("Quelle") or L("Quellen")))
    fill(data)
end

M._segs = function() return segs end  -- for tests

-- Builds the (hidden) window, so it can be placed in Edit Mode before the first fight.
function M:Prepare()
    if frame then return end
    build()
    frame:Hide()
end

function M:Show()
    if not frame then build() end
    frame:Show()
    self:Refresh()
end

function M:Toggle(demo)
    if demo then ns.Data:Demo() end
    if frame and frame:IsShown() and not demo then frame:Hide() else self:Show() end
end

local subscribed = false

function M:OnEnable()
    if subscribed then return end
    subscribed = true
    ns.Data:OnCapture(function()
        if not M:IsEnabled() then return end
        if ns.Config:Get("ring").autoShow then M:Show() elseif frame and frame:IsShown() then M:Refresh() end
    end)
end
