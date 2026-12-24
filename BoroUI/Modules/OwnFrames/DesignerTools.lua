local _, ns = ...
local L = ns.L

-- What the unit frame designer is operated with: the pills that choose the frame, the state
-- buttons of the stage, the grips and the tool bar at the picked part, the mouse wheel.
local OF = ns.OwnFramesModule
local D, K = OF.Designer, ns.DesignKit
local Theme = ns.Theme
local C = Theme.color
local G, S = D.Get, D.Stage
local T = {}
D.Tools = T

-- One step larger (1) or smaller (-1) -------------------------------------------------------------
-- A bar changes its height, everything else its size. merge: steps with the same key are one undo step.
function T.Step(dir, merge)
    local key = D.Picked()
    if not key then return end
    local e, field, min, max, now = G.entry(key), "size", 8, 40, nil
    if G.isBar[key] then
        field, min, max, now = "h", 1, 60, select(2, G.barSize(key))
    else
        now = G.size(key)
    end
    local v = math.max(min, math.min(max, now + dir))
    if v == now then return end
    e = G.entry(key, true)
    -- A block on a side of the frame stays anchored there.
    if not e.x and not e.side then e.x, e.y = G.place(key) end
    if e.show == nil then e.show = G.shown(key) end
    if G.isBar[key] then e.w, e.h = G.barSize(key) end
    e[field] = v
    D.Apply(false, merge)
    D.redraw()
end

-- The wheel over the picked part.
function T.Wheel(dir)
    T.Step(dir > 0 and 1 or -1, ("wheel:%s:%s"):format(D.Current(), tostring(D.Picked())))
end

-- Grips and tool bar ----------------------------------------------------------------------------------
local bar, grips
local GAP = 8

local function tool(text, x, w, fn)
    local b = ns.UI.Button(bar, text, w, fn)
    b:SetPoint("LEFT", x, 0)
    b.searchText = nil
    return b
end

local function buildBar(canvas, preview)
    -- Four small golden squares on the corners of the picked part.
    grips = CreateFrame("Frame", nil, preview)
    grips.dots = {}
    for i, p in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local t = grips:CreateTexture(nil, "OVERLAY")
        t:SetTexture(Theme.bar)
        t:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        t:SetSize(6, 6)
        t:SetPoint("CENTER", grips, p, 0, 0)
        grips.dots[i] = t
    end
    bar = CreateFrame("Frame", nil, canvas)
    bar:SetHeight(32)
    bar:EnableMouse(true)
    Theme:Plate(bar, { radius = Theme.radius.pill, grad = Theme.grad.lift2, ring = C.hairStrong, keepRing = true, lit = true })
    bar.less = tool("A–", 6, 30, function() T.Step(-1) end)
    bar.more = tool("A+", 38, 30, function() T.Step(1) end)
    bar.align = {}
    for i, a in ipairs({ { "left", "Links" }, { "hcenter", "Mitte" }, { "right", "Rechts" } }) do
        local b = K.Pill(bar, a[2], function() D.Align(a[1]) end, 24)
        b.where = a[1]
        bar.align[i] = b
    end
    bar.hide = tool("Ausblenden", 0, 86, function() D.Remove(D.Picked()) end)
    T.bar, T.grips = bar, grips
end

-- Places grips and bar at the box of the picked part; without one both hide.
function T.Refresh(box, x, y)
    if not bar then return end
    local key = D.Picked()
    local on = key ~= nil and box ~= nil and box:IsShown()
    bar:SetShown(on)
    grips:SetShown(on)
    if not on then return end
    grips:SetFrameLevel(box:GetFrameLevel() + 20)
    grips:ClearAllPoints()
    grips:SetPoint("TOPLEFT", box, "TOPLEFT", -box.pad, box.pad)
    grips:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", box.pad, -box.pad)
    -- "A" stands for a text; symbols, bars and aura blocks show the plain signs.
    local text = G.isText[key] == true
    bar.less.label:SetText(text and "A–" or "–")
    bar.more.label:SetText(text and "A+" or "+")
    local w = 74
    for _, b in ipairs(bar.align) do
        b:SetShown(text)
        if text then
            b:SetPoint("LEFT", w, 0)
            b:SetActive(D.IsAligned(b.where))
            w = w + b.natural + 4
        end
    end
    bar.hide:SetPoint("LEFT", w, 0)
    w = w + 86 + 6
    bar:SetWidth(w)
    -- Above the part, below it where the stage ends; always inside the stage.
    local bw, bh = box:GetWidth() or 0, box:GetHeight() or 0
    local top = y + box.pad + GAP + 32
    if top > -D.StageTop() then top = y - bh - box.pad - GAP end
    top = math.max(-D._canvas:GetHeight() + 40, math.min(-D.StageTop(), top))
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", D._canvas, "TOPLEFT",
        math.max(8, math.min(D._canvas:GetWidth() - w - 8, x + (bw - w) / 2)), top)
end
-- While a part is dragged the bar is out of the way.
function T.HideBar() if bar then bar:Hide() end end

-- State buttons at the left edge of the stage --------------------------------------------------------------
local function buildStates(canvas)
    local head = Theme:Text(canvas, nil, C.dimmer, "hint")
    head:SetPoint("TOPLEFT", 14, -14)
    head:SetText(L("Zustand zeigen"))
    T.states = {}
    for _, st in ipairs(S.STATES) do
        local b = K.Pill(canvas, st[2], function() S.Set(st[1]) end)
        b:SetWidth(100)
        b.state = st[1]
        T.states[#T.states + 1] = b
    end
end
-- Only the states this frame knows, the shown one lit.
function T.RefreshStates()
    local y = -34
    for _, b in ipairs(T.states or {}) do
        local on = S.Knows(b.state)
        b:SetShown(on)
        if on then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 12, y)
            b:SetActive(b.state == S.state)
            y = y - 37
        end
    end
end

-- The frame's pills in the head: one per window, all raid tiers behind one ------------------------------------
local function isRaid(key) return OF.Raid ~= nil and OF.Raid.IsTier(key) end
function T.RefreshPills()
    for _, b in ipairs(T.pills or {}) do
        local raid = b.key == "raid"
        b:SetShown(not raid or OF.Raid.IsActive())
        b:SetActive(raid and isRaid(D.Current()) or b.key == D.Current())
    end
end
-- The raid pill opens the tier in use, else the first one; the others stand on the stage.
local function choose(key)
    if key == "raid" then
        if isRaid(D.Current()) then return end
        local use = OF.Raid.Active()
        key = isRaid(use) and use or OF.Raid.Tiers()[1].id
    end
    if key ~= D.Current() then D.SelectFrame(key) end
end

function T.Build(win, canvas, preview, x, y)
    T.pills = {}
    local list = { unpack(D.FRAMES) }
    if OF.Raid then list[#list + 1] = { "raid", "Raid" } end
    for i, fr in ipairs(list) do
        local b = K.Pill(win, fr[2], function() choose(fr[1]) end)
        b:SetPoint("TOPLEFT", x, y)
        b.key = fr[1]
        x = x + b.natural + 6
        T.pills[i] = b
    end
    buildStates(canvas)
    buildBar(canvas, preview)
    bar:SetFrameLevel(canvas:GetFrameLevel() + 90)
end
