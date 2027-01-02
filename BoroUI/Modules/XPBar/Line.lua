local _, ns = ...

-- The look "Linie" of the experience bar: a thin line with slanted ends, no box and no ticks. The percentage
-- stands at its left end, the other text comes with the mouse.
local M = ns.XPBar
local Theme, W = ns.Theme, M.w
local C = Theme.color
local SLOPE = 2  -- a thin line leans more than a unit frame's bar, else the slant would not show

-- The real status bars lie `gap` inside the holder.
local function fit(W, gap)
    for _, b in ipairs({ W.bar, W.rested, W.quest, W.questAll }) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", gap, -gap)
        b:SetPoint("BOTTOMRIGHT", -gap, gap)
    end
end

-- After the bar's own layout (M.Dress): dress it as a line, or give everything back.
-- W.kit: the masks (pictures that cut a texture), W.lane: the dark ground, both made with the first line.
function M.StyleLine(W, face, ink, edge)
    local on, Slant = M.IsLine(), ns.OwnFramesModule.Slant
    if not on and not W.kit then return end
    local holder, kit, lane = W.holder, W.kit, W.lane
    if not kit then
        kit = Slant.Kit(holder)
        kit.slope = SLOPE
        lane = holder:CreateTexture(nil, "BACKGROUND")
        lane:SetTexture(Theme.bar)
        lane:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.7)
        lane:SetAllPoints()
        W.kit, W.lane, W.pct = kit, lane, Theme:Text(W.textLayer, nil, C.lite, "labelBold")
    end
    fit(W, on and 0 or 2)
    lane:SetShown(on)
    W.pct:SetShown(on)
    W.plate:SetShown(not on)
    -- A few pixels are hard to hit: the mouse area is larger than the line.
    local slack = on and -6 or 0
    holder:SetHitRectInsets(0, 0, slack, slack)
    if not on then return Slant.Undo(kit) end
    for _, t in ipairs({ W.lip, W.sheen, W.glow, W.spark }) do t:Hide() end
    local rested, size = C.info, M.cfg().textSize
    W.rested:GetStatusBarTexture():SetVertexColor(rested[1], rested[2], rested[3], 0.65)  -- faint would not show here
    Theme:SetRole(W.pct, "labelBold", ink)
    Theme:ApplyOutline(W.pct, face, size and size > 0 and size or Theme.fs.base, edge)
    -- Every part has the two ends of the line; a vertical line stays straight.
    local plan, ends = {}, nil
    if not M.Vertical() then
        ends = { Slant.Ends(kit, "line", holder, M.Thick()) }
        for _, t in ipairs({ lane, W.restMark, W.questMark, W.bar:GetStatusBarTexture(), W.rested:GetStatusBarTexture(),
            W.quest:GetStatusBarTexture(), W.questAll:GetStatusBarTexture() }) do plan[t] = ends end
    end
    Slant.Cut(kit, plan)
end

-- The number at the end, whole per cent. Without values: empty.
function M.Percent(cur, max, w)
    local W = w or W
    if not W.pct then return end
    W.pct:SetText(cur and max > 0 and ("%d\194\160%%"):format(math.floor(cur / max * 100)) or "")
end

-- The number above (at the top of the screen: below) the left end, the hovered text beside it.
-- side: for the picture on the settings page, which has no place on the screen.
function M.PlaceLineText(w, side)
    local W = w or W
    local below = (side or M.LineSide()) == "below"
    W.pct:ClearAllPoints()
    W.pct:SetPoint(below and "TOPLEFT" or "BOTTOMLEFT", W.holder, below and "BOTTOMLEFT" or "TOPLEFT", 0, below and -3 or 3)
    W.line:ClearAllPoints()
    W.line:SetPoint("LEFT", W.pct, "RIGHT", 10, 0)
    if not w then M.lineSide = below and "below" or "above" end
end

function M.ShowLineText(hover)
    local on = M.cfg().text ~= "off"
    for _, t in ipairs({ W.left, W.mid, W.right }) do t:Hide() end
    W.pct:SetShown(on)
    W.line:SetShown(on and hover and true or false)
    M.PlaceLineText()
end
