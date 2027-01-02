local _, ns = ...

-- The look of the experience bar. Functions that take `W` (the widgets of a bar) also draw the picture on the
-- settings page, from widgets of its own.
local M = ns.XPBar
local Theme = ns.Theme
local C = Theme.color
local W = M.w
local cfg, vertical, mark = M.cfg, M.Vertical, M.Mark

local INSIDE_MIN = 14  -- below this height the text goes beside the bar

local function inside()
    local o = cfg()
    return not vertical() and o.textPos == "inside" and o.height >= INSIDE_MIN
end
M.Inside = inside

-- Colour of the fill: top and bottom of a vertical gradient.
local CLASSIC = { 0.30, 0.52, 0.95 }
local function fillColors()
    local mode = cfg().color
    local base
    if mode == "class" then
        local _, class = UnitClass("player")
        local c = class and not ns.IsSecret(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then base = { c.r, c.g, c.b } end
    elseif mode == "classic" then
        base = CLASSIC
    end
    if not base then return Theme.grad.hot[1], Theme.grad.hot[2] end
    local function mix(c, t, a) return { c[1] + (t - c[1]) * a, c[2] + (t - c[2]) * a, c[3] + (t - c[3]) * a } end
    return mix(base, 1, 0.25), mix(base, 0, 0.3)
end

local function paintFill(W)
    local top, bottom = fillColors()
    local o = cfg()
    local tex = W.bar:GetStatusBarTexture()
    local file = (o.texture == "metal" or o.texture == "flat" or o.texture == nil) and Theme.bar
        or (ns.Look and ns.Look:BarPath(o.texture)) or Theme.bar
    tex:SetTexture(file)
    if o.texture == "flat" then
        tex:SetVertexColor(top[1] * 0.85 + bottom[1] * 0.15, top[2] * 0.85 + bottom[2] * 0.15, top[3] * 0.85 + bottom[3] * 0.15, 1)
    else
        tex:SetVertexColor(1, 1, 1, 1)
        tex:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1))
    end
    W.sheen:SetShown(o.texture == "metal" or o.texture == nil)
    W.glow:SetShown(o.glow ~= false)
    W.spark:SetShown(o.glow ~= false)
    -- The glow: a soft ember at the fill's edge, wider on a taller bar, never a flare.
    W.glow:SetWidth(math.max(8, math.floor(o.height * 0.9)))
    W.glow:SetGradient("HORIZONTAL", CreateColor(top[1], top[2], top[3], 0), CreateColor(top[1], top[2], top[3], 0.42))
    -- Behind the fill: rested XP, quest XP ready to turn in, every quest fainter.
    for _, part in ipairs({ { W.rested, C.info, 0.30 }, { W.quest, C.deep, 0.95 }, { W.questAll, C.deep, 0.42 } }) do
        local t, col = part[1]:GetStatusBarTexture(), part[2]
        t:SetTexture(file)
        t:SetVertexColor(col[1], col[2], col[3], part[3])
    end
    W.restMark:SetVertexColor(C.info[1], C.info[2], C.info[3], 0.9)
    W.questMark:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 0.9)
end

-- Where the line of text goes. Above or below changes sides when the text would leave the screen.
function M.LineSide()
    local pos, holder = cfg().textPos, W.holder
    if pos == "left" or pos == "right" then return pos end
    if pos ~= "above" and pos ~= "below" then pos = M.Upper() and "below" or "above" end
    local top, bottom, screen = holder:GetTop(), holder:GetBottom(), UIParent:GetHeight()
    local scale, uiScale = holder:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not (top and bottom and screen and scale and uiScale and uiScale > 0) then return pos end
    -- The bar's edges in the screen's own units; the text needs its height and the gap.
    local k = scale / uiScale
    local need = ((W.line:GetStringHeight() or 0) + 6) * k
    if need < 12 then need = 12 end
    if pos == "above" and top * k + need > screen then return "below" end
    if pos == "below" and bottom * k - need < 0 then return "above" end
    return pos
end

local function placeLine()
    local line = W.line
    if not line then return end
    if M.IsLine() then return W.pct and M.PlaceLineText() end
    local side, holder = M.LineSide(), W.holder
    line:ClearAllPoints()
    if side == "above" then line:SetPoint("BOTTOM", holder, "TOP", 0, 4)
    elseif side == "below" then line:SetPoint("TOP", holder, "BOTTOM", 0, -4)
    elseif side == "left" then line:SetPoint("RIGHT", holder, "LEFT", -6, 0)
    else line:SetPoint("LEFT", holder, "RIGHT", 6, 0) end
    M.lineSide = side
end

-- Which text shows now: `hover` is true while the pointer is on the bar.
local function showText(hover)
    if M.IsLine() then return M.ShowLineText(hover) end
    local o = cfg()
    local on = o.text == "always" or (o.text == "hover" and hover)
    local inBar = inside()
    W.line:SetShown(on and not inBar)
    W.left:SetShown(on and inBar)
    W.mid:SetShown(on and inBar)
    W.right:SetShown(on and inBar)
    if on and not inBar then placeLine() end
end

local function layoutTicks(W)
    local o, ticks = cfg(), W.ticks
    local n = M.IsLine() and 0 or o.ticks or 0
    for i = 1, math.max(#ticks, n) do
        local t = ticks[i]
        if i < n then
            if not t then
                t = W.marks:CreateTexture(nil, "ARTWORK")
                t:SetTexture(Theme.bar)
                ticks[i] = t
            end
            mark(t, i, n, W)
            -- Quiet notches: dark on the fill, a hairline on the empty lane.
            t:SetVertexColor(0, 0, 0, 0.32)
            t:Show()
        elseif t then
            t:Hide()
        end
    end
end

local function statusBar(parent, level)
    local sb = CreateFrame("StatusBar", nil, parent)
    sb:SetStatusBarTexture(Theme.bar)
    sb:SetPoint("TOPLEFT", 2, -2)
    sb:SetPoint("BOTTOMRIGHT", -2, 2)
    sb:SetFrameLevel(parent:GetFrameLevel() + level)
    return sb
end

-- Builds the parts of a bar on `holder` into W.
function M.BuildParts(holder, W)
    W.holder, W.ticks = holder, {}
    -- DESIGN.md: the lane shows where 100 % lies.
    W.plate = Theme:Plate(holder, { radius = Theme.radius.control, grad = Theme.grad.bar, ring = C.hairStrong,
        keepRing = true })
    local lip = holder:CreateTexture(nil, "BORDER")
    W.lip = lip
    lip:SetTexture(Theme.bar)
    lip:SetVertexColor(0, 0, 0, 0.35)
    lip:SetPoint("TOPLEFT", 2, -2)
    lip:SetPoint("TOPRIGHT", -2, -2)
    lip:SetHeight(1)

    -- Layers from the back: rested, every quest, ready quests, the fill, marks, text.
    W.rested = statusBar(holder, 1)
    local segs = CreateFrame("Frame", nil, holder)
    segs:SetAllPoints()
    segs:SetFrameLevel(holder:GetFrameLevel() + 1)
    W.questAll = statusBar(segs, 1)
    W.quest = statusBar(segs, 2)
    W.bar = statusBar(holder, 4)
    local bar = W.bar
    local fill = bar:GetStatusBarTexture()

    -- Metal sheen of the fill: a light top edge.
    W.sheen = bar:CreateTexture(nil, "ARTWORK")
    W.sheen:SetTexture(Theme.bar)
    W.sheen:SetVertexColor(1, 1, 1, 0.35)
    W.sheen:SetHeight(1)
    W.sheen:SetPoint("TOPLEFT", fill, "TOPLEFT")
    W.sheen:SetPoint("TOPRIGHT", fill, "TOPRIGHT")

    -- The glow at the end of the fill (--bar-glow) and a fine bright edge.
    W.glow = bar:CreateTexture(nil, "OVERLAY")
    W.glow:SetTexture(Theme.bar)
    W.glow:SetBlendMode("ADD")
    W.glow:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    W.glow:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    W.spark = bar:CreateTexture(nil, "OVERLAY")
    local l = C.lite
    W.spark:SetTexture(Theme.bar)
    W.spark:SetVertexColor(l[1], l[2], l[3], 1)
    W.spark:SetWidth(1)
    W.spark:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    W.spark:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")

    -- Marks above the fill: ticks, where rested XP ends, where the quest XP ends.
    W.marks = CreateFrame("Frame", nil, holder)
    W.marks:SetAllPoints()
    W.marks:SetFrameLevel(holder:GetFrameLevel() + 5)
    W.restMark = W.marks:CreateTexture(nil, "OVERLAY")
    W.restMark:SetTexture(Theme.bar)
    W.questMark = W.marks:CreateTexture(nil, "OVERLAY")
    W.questMark:SetTexture(Theme.bar)

    -- Text: on a frame above the fill so the bar never covers it.
    local textLayer = CreateFrame("Frame", nil, holder)
    textLayer:SetAllPoints()
    textLayer:SetFrameLevel(holder:GetFrameLevel() + 6)
    W.textLayer = textLayer
    W.left = Theme:Text(textLayer, nil, C.text, "labelBold")
    W.left:SetPoint("LEFT", 8, 0)
    W.right = Theme:Text(textLayer, nil, C.lite, "labelBold")
    W.right:SetPoint("RIGHT", -8, 0)
    W.mid = Theme:Text(textLayer, nil, C.text, "label")
    W.mid:SetPoint("CENTER", 0, 0)
    W.line = Theme:Text(textLayer, nil, C.inkSoft, "hint")

    -- Thin second bar (reputation or honour).
    local sb = CreateFrame("StatusBar", nil, holder)
    sb:SetStatusBarTexture(Theme.bar)
    Theme:Plate(sb, { radius = 0, fill = C.comb, ring = C.hair, inset = -1 })
    sb:Hide()
    W.second = sb
end

function M.Build()
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetFrameStrata("LOW")
    M.BuildParts(holder, W)
    M.plate, M.second = W.plate, W.second
    holder:SetSize(cfg().width, M.Thick())
    M._text = W.line  -- for tests
    if M.BuildGain then M.BuildGain(W.textLayer) end

    holder:SetClampedToScreen(true)
    holder:EnableMouse(true)
    holder:SetScript("OnEnter", function(self)
        showText(true)
        if cfg().tooltip then M.Tooltip(self) end
    end)
    holder:SetScript("OnLeave", function()
        showText(false)
        GameTooltip:Hide()
    end)
    holder:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then M.Menu(self) end
    end)

    ns.Mover:Register(holder, "XPBar", { "BOTTOM", "BOTTOM", 0, 6 }, "Erfahrungsbalken")
    -- After a move (Mover re-applies the point) the side of the line may change.
    hooksecurefunc(holder, "SetPoint", placeLine)
    -- While the bar is dragged, the text changes sides as soon as it reaches the edge.
    ns.Mover:OnDrag("XPBar", function() if M.LineSide() ~= M.lineSide then placeLine() end end)
end

local function layoutSecond(W, o, vert)
    local sb, holder = W.second, W.holder
    sb:ClearAllPoints()
    local h = math.max(2, o.secondHeight or 5)
    if vert then
        sb:SetOrientation("VERTICAL")
        sb:SetPoint("TOPLEFT", holder, "TOPRIGHT", 3, 0)
        sb:SetPoint("BOTTOMLEFT", holder, "BOTTOMRIGHT", 3, 0)
        sb:SetWidth(h)
    else
        sb:SetOrientation("HORIZONTAL")
        sb:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -3)
        sb:SetPoint("TOPRIGHT", holder, "BOTTOMRIGHT", 0, -3)
        sb:SetHeight(h)
    end
end

-- Size, colours, ticks and type of a bar. Returns what the note on a gain wears too.
function M.Dress(W)
    local holder, o = W.holder, cfg()
    local vert = vertical()
    local thick, length = M.Thick(), W.length or o.width
    if vert then holder:SetSize(thick, length) else holder:SetSize(length, thick) end
    local orient = vert and "VERTICAL" or "HORIZONTAL"
    for _, b in ipairs({ W.bar, W.rested, W.quest, W.questAll }) do b:SetOrientation(orient) end
    layoutSecond(W, o, vert)
    local font = (o.textSize and o.textSize > 0) and o.textSize or math.max(10, math.min(Theme.fs.base, o.height - 3))
    local face = ns.Look and ns.Look:FontPath(o.textFont) or Theme.bodyBold
    -- Numbers in Anton (DESIGN.md: Anton for numbers) while the text font is BoroUI's own.
    local numFace = (o.textFont == "body" or o.textFont == nil) and Theme.display or face
    local levelInk = o.levelColor == "accent" and C.lite or C.text
    local pctInk = o.percentColor == "text" and C.text or C.lite
    Theme:SetRole(W.left, "labelBold", levelInk, font)
    Theme:SetRole(W.mid, "label", C.text, font)
    Theme:SetRole(W.right, "labelBold", pctInk, font)
    -- Outline from the one list of the designers.
    local edge = o.textEdge or "shadow"
    Theme:ApplyOutline(W.left, face, font, edge)
    Theme:ApplyOutline(W.mid, face, font, edge)
    Theme:ApplyOutline(W.right, numFace, font, edge)
    Theme:ApplyOutline(W.line, face, math.max(9, font - 1), edge)
    local bare = o.borderColor == "none"
    W.plate:SetFill(Theme.grad.bar, bare and 0 or o.plateAlpha or 1)
    local ring = C.hairStrong
    if o.borderColor == "accent" then ring = C.gold
    elseif o.borderColor == "class" then
        local _, class = UnitClass("player")
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then ring = { c.r, c.g, c.b, 1 } end
    end
    W.plate:SetRing(ring, bare and 0 or nil)
    W.lip:SetShown(not bare)
    paintFill(W)
    if vert then
        W.sheen:Hide()
        W.glow:Hide()
        W.spark:Hide()
    end
    M.StyleLine(W, numFace, pctInk, edge)
    layoutTicks(W)
    return numFace, font, edge
end

-- Everything after a change in the options.
function M:Apply()
    local holder = W.holder
    if not holder then return end
    local face, size, edge = M.Dress(W)
    if M.StyleGain then M.StyleGain(face, size, edge) end
    showText(holder:IsMouseOver() and true or false)
    M.Update()
end

