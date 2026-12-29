local _, ns = ...

-- Tooltip design "Plakat": the first line stands on a dark flag cut at a slant, a large number beside it,
-- the health as a slanted strip under it, the other lines on a card without a ring. The tooltip keeps its
-- size. Nothing hangs on Blizzard's lines: that made a recipe's tooltip flicker (24.12.2026).
local Theme = ns.Theme
local C, B = Theme.color, Theme.banner
local T = ns.TooltipSkin
local plain, usable, heads = ns.IsPlain, T.Usable, T._heads

T.POSTER_MORE = 5  -- how much larger the first line is than the text
T.STRIP_SLOPE = 4  -- the health is 4 px high: its ends must lean more than a bar's to be seen
local PAD = 10     -- left of the name (Blizzard's place) and right of it
local BESIDE = 56  -- room for the number beside the flag

local parts = setmetatable({}, { __mode = "k" })  -- tooltip -> its card and flag
local bars = setmetatable({}, { __mode = "k" })   -- health bar -> its masks and coloured cover
T._posters, T._posterBars = parts, bars  -- tests

-- A mask is a picture whose clear parts cut another texture; CLAMP lets its solid edge run on.
local function mask(owner, corner, on, point)
    local m = owner:CreateMaskTexture()
    m:SetTexture(B.cut:format(corner), "CLAMP", "CLAMP")
    m:SetPoint(point, on, point, 0, 0)
    on:AddMaskTexture(m)
    return m
end

-- Card and flag; the preview of the settings page draws with them too.
function T.PosterParts(tooltip)
    local s = { card = Theme:Plate(tooltip, { radius = 0, grad = Theme.grad.surfTip, ring = false }) }
    s.flag = tooltip:CreateTexture(nil, "BACKGROUND", nil, -4)
    s.flag:SetTexture(Theme.bar)
    s.flag:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 0, 0)
    -- The thin edge: a block just wider than the slant, cut on both sides.
    s.edge = tooltip:CreateTexture(nil, "BACKGROUND", nil, -3)
    s.edge:SetTexture(Theme.bar)
    s.edge:SetPoint("TOPRIGHT", s.flag, "TOPRIGHT", B.edge, 0)
    s.masks = { mask(tooltip, "br", s.flag, "TOPRIGHT"), mask(tooltip, "tl", s.edge, "TOPLEFT"),
        mask(tooltip, "br", s.edge, "TOPRIGHT") }
    return s
end
function T.PosterHeight(s, tall)
    s.flag:SetHeight(tall)
    s.edge:SetSize(tall * B.lean + B.edge, tall)
    for _, m in ipairs(s.masks) do m:SetSize(tall, tall) end
end

function T.PosterFill(s, alpha)
    s.card:SetFill(Theme.grad.surfTip, alpha)
    s.flag:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], alpha * (Theme.look and Theme.look.alpha or 1))
end

local function make(tooltip)
    local s = T.PosterParts(tooltip)
    parts[tooltip] = s
    -- BoroUI's own empty frame hears when the tooltip shows or changes its size: its lines are complete then.
    local function look() if T.Poster() then T.Safe(T.PosterLook, tooltip) end end
    s.watch = CreateFrame("Frame", nil, tooltip)
    s.watch:SetAllPoints(tooltip)
    s.watch:SetScript("OnShow", look)
    s.watch:SetScript("OnSizeChanged", look)
    return s
end

-- What the flag needs besides the name; number: and the number beside it.
function T.PosterRoom(h, number)
    return PAD * 2 + math.ceil(h.tall * B.lean) + B.edge + (number and BESIDE or 0)
end

-- Something else stands at the right of the first line (a spell's rank, the "×" of a clicked link).
local function crowded(tooltip)
    if usable(tooltip.CloseButton) then return true end
    local right = tooltip.TextRight1
    if not usable(right) then return false end
    local on = right:IsShown()
    return not plain(on) or on == true
end

-- The flag ends right of the name. Where the name's width is secret (hidden from addons in combat), the
-- name is long or the line is crowded, it spans the tooltip.
local function place(tooltip, h)
    local s, tall = parts[tooltip], h.tall
    s.card:Box(tooltip, 0, h.shown and -tall or 0, 0, 0)
    if not h.shown then return end
    local text = T.Reserve(tooltip, T.PosterRoom(h))
    s.flag:ClearAllPoints()
    s.flag:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 0, 0)
    T.PosterHeight(s, tall)
    if text and tall < PAD + h.line * 1.5 and not crowded(tooltip) then
        s.flag:SetWidth(text + T.PosterRoom(h) - B.edge)
    else
        s.flag:SetPoint("TOPRIGHT", tooltip, "TOPRIGHT", -B.edge, 0)
    end
end

local function ink(tooltip, r, g, b, unit)
    local s, kit = parts[tooltip], bars[tooltip.StatusBar or 0]
    local c, life = C.gold, C.pos
    if r and not unit then s.edge:SetVertexColor(r, g, b, 1) else s.edge:SetVertexColor(c[1], c[2], c[3], 1) end
    if not kit then return end
    if r and unit then kit.cover:SetVertexColor(r, g, b, 1) else kit.cover:SetVertexColor(life[1], life[2], life[3], 1) end
end

-- After the head's state changed (TooltipHead.lua): flag and card, or the card alone.
function T.PosterFlag(tooltip, h)
    local s = parts[tooltip]
    if not s then return end
    s.flag:SetShown(h.shown)
    s.edge:SetShown(h.shown)
    ink(tooltip, h.r, h.g, h.b, h.strong)
    place(tooltip, h)
end

-- The lines are there: one alone stays a plain card, more get the flag. Only their number is asked.
function T.PosterLook(tooltip)
    local h = heads[tooltip]
    if not h or not parts[tooltip] or not usable(tooltip) then return end
    local n = type(tooltip.NumLines) == "function" and tooltip:NumLines() or 0
    local shown = not plain(n) or n > 1
    if shown ~= (h.shown == true) then T.SetHead(tooltip, shown, h.r, h.g, h.b, h.strong) end
    T.Fit(tooltip)
    place(tooltip, h)
end

-- Blizzard empties a tooltip: the colour and the number go, the flag waits for the new lines.
function T.PosterClear(tooltip, h)
    h.r, h.g, h.b, h.strong = nil, nil, nil, nil
    h.num:Hide()
    if parts[tooltip] then ink(tooltip) end
end

-- What the health strip hangs on: the invisible strip over the first line.
function T.PosterStrip(tooltip) return heads[tooltip] and heads[tooltip].box end

-- The health bar: both ends are cut at a slant. Blizzard's fill gets an empty picture and no mask; a cover
-- in the unit's colour reaches as far as it does (the moving end stays straight). Its value is never read.
function T.PosterBar(bar, track, thick)
    local kit, Slant = bars[bar], ns.OwnFramesModule.Slant
    if not T.Poster() then
        if kit then
            Slant.Undo(kit)
            kit.cover:Hide()
        end
        return
    end
    local fill = bar:GetStatusBarTexture()
    if not usable(fill) then return end
    if not kit then
        kit = Slant.Kit(bar)
        kit.slope = T.STRIP_SLOPE
        kit.cover = bar:CreateTexture(nil, "ARTWORK", nil, 7)
        kit.cover:SetTexture(Theme.bar)
        kit.cover:SetVertexColor(C.pos[1], C.pos[2], C.pos[3], 1)
        kit.cover:SetPoint("TOPLEFT", bar, "TOPLEFT")
        kit.cover:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
        bars[bar] = kit
    end
    bar:SetStatusBarTexture(Theme.clear)
    kit.cover:Show()
    local ends = { Slant.Ends(kit, "strip", bar, thick) }
    Slant.Cut(kit, { [track] = ends, [kit.cover] = ends })
end

local function apply(tooltip)
    local on, s = T.Poster(), parts[tooltip]
    if not s then
        if not on then return end
        s = make(tooltip)
    end
    T._plates[tooltip]:SetShown(not on)
    s.card:SetShown(on)
    T.SetHead(tooltip, false)
    s.flag:Hide()
    s.edge:Hide()
    if not on then return end
    T.MakeHead(tooltip)
    T.PosterFill(s, T.Config().alpha)
    T.PosterLook(tooltip)
end
-- Puts the design of the settings on a styled tooltip, or takes it off again.
function T.PosterApply(tooltip) return T.Safe(apply, tooltip) end
