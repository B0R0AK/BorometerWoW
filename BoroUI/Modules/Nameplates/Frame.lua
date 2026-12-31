local _, ns = ...
local L = ns.L

-- One nameplate (the small frame over a unit) of BoroUI: its widgets, the two designs and what paints
-- them. Nothing here asks the game about a unit; Unit.lua does and hands the answers in. So the picture
-- in the settings draws the same plate with invented values.
-- The frame itself is the health bar's rectangle; everything else hangs on it.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local Slant = ns.OwnFramesModule.Slant
local CAP = 0.86      -- height of a capital, as a share of the font size
local SLANT_PX = 5    -- how far the end of a slanted line leans

-- Signs of a strong unit: the short one stands beside the bar, the word in the line over the name.
M.KINDS = { elite = { "+", "Elite" }, rare = { "R", "Selten" }, rareelite = { "R+", "Selten, Elite" }, worldboss = { "B", "Boss" } }

local function ink(fs, c) fs:SetTextColor(c[1], c[2], c[3], 1) end
-- Texts stand over the game world: numbers and capitals get an outline, plain text a dark shadow.
local function font(fs, file, size, c)
    local outlined = file ~= Theme.bodyBold
    fs:SetFont(file, math.max(6, size), Theme:Flags(outlined and "OUTLINE" or ""))
    Theme:ApplyShadow(fs, outlined and 1 or 2, 0.9)
    ink(fs, c)
end
-- Puts a part at its place in the design, moved by its own x and y; a part with a `point` stands there.
local function place(f, region, p, point, relPoint, x, y)
    region:ClearAllPoints()
    if p.point then
        region:SetPoint(p.point, f, p.point, p.x or 0, p.y or 0)
    else
        region:SetPoint(point, f, relPoint, x + (p.x or 0), y + (p.y or 0))
    end
end
M.Place, M.Font = place, font
local function block(f, layer, sub)
    local t = f:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(Theme.bar)
    return t
end
M.Block = block
local function tint(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a or 1) end

function M.New(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:Hide()
    f.glow = block(f, "BACKGROUND", -2)  -- threat as an edge
    f.rim = block(f, "BACKGROUND", -1)   -- the fine edge; gold on the target
    f.health = CreateFrame("StatusBar", nil, f)
    f.health:SetStatusBarTexture(Theme.bar)
    f.health:SetAllPoints(f)
    f.track = block(f.health, "BACKGROUND", 0)
    f.track:SetAllPoints(f.health)
    tint(f.track, C.pitch, 0.85)
    f.over = CreateFrame("Frame", nil, f)  -- texts lie over the bars
    f.over:SetAllPoints(f)
    f.over:SetFrameLevel(f.health:GetFrameLevel() + 3)
    for _, key in ipairs({ "name", "level", "percent", "kind" }) do
        local fs = f.over:CreateFontString(nil, "OVERLAY")
        fs:SetFont(Theme.body, 11, "")
        fs:SetWordWrap(false)
        f[key] = fs
    end
    f.mark = f.over:CreateTexture(nil, "OVERLAY")
    f.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    f.arrows = {}
    for i = 1, 2 do
        local a = block(f.over, "OVERLAY", 1)
        a:SetRotation(math.rad(45))
        tint(a, C.gold)
        f.arrows[i] = a
    end
    f.under = Theme:SlantLine(f, 2, C.gold, "ARTWORK")
    f.kit = Slant.Kit(f)
    M.CastNew(f)
    return f
end

-- The slanted ends of health and cast bar (design "slant"); h: height of the health bar right now.
local function cut(f, h)
    local kit, c = f.kit, f.cast
    kit.slope = SLANT_PX / (Slant.LEAN * h)
    local left, right = Slant.Ends(kit, "health", f.health, h, false)
    local plan = { [f.track] = { left, right }, [f.health:GetStatusBarTexture()] = { left, Slant.Tip(kit, "tip", f.health, h, false) } }
    kit.slope = SLANT_PX / (Slant.LEAN * c.h)
    local cl, cr = Slant.Ends(kit, "cast", c.bar, c.h, false)
    plan[c.track] = { cl, cr }
    plan[c.bar:GetStatusBarTexture()] = { cl, Slant.Tip(kit, "castTip", c.bar, c.h, false) }
    Slant.Cut(kit, plan)
end

-- Design "BoroUI": a square bar with a fine edge, level and name over it at the left, percent at the right.
local function layoutBoro(f, d)
    local p, w = d.parts, d.width
    Slant.Undo(f.kit)
    f.cutH = nil
    f.under:Hide()
    f.rim:ClearAllPoints()
    f.rim:SetPoint("TOPLEFT", f, "TOPLEFT", -1, 1)
    f.rim:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
    f.glow:ClearAllPoints()
    f.glow:SetPoint("TOPLEFT", f, "TOPLEFT", -3, 3)
    f.glow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -3)
    font(f.level, Theme.bodyBold, p.level.size, C.dim)
    font(f.name, Theme.bodyBold, p.name.size, C.text)
    font(f.percent, Theme.display, p.percent.size, C.gold)
    font(f.kind, Theme.bodyBold, p.kind.size, C.text)
    local levelRoom = p.level.show and math.ceil(p.level.size * 1.7) or 0
    local percentRoom = p.percent.show and math.ceil(p.percent.size * 1.9) or 0
    place(f, f.level, p.level, "BOTTOMLEFT", "TOPLEFT", 0, 3)
    place(f, f.percent, p.percent, "BOTTOMRIGHT", "TOPRIGHT", 0, 2)
    place(f, f.kind, p.kind, "LEFT", "RIGHT", 5, 0)
    place(f, f.mark, p.mark, "BOTTOM", "TOP", 0, math.max(p.name.size, p.percent.size) + 6)
    f.at = { nameX = levelRoom, nameY = 3, nameW = math.max(20, w - levelRoom - percentRoom), wide = w * 1.6 }
    for i, a in ipairs(f.arrows) do
        a:SetSize(5, 5)
        a:ClearAllPoints()
        a:SetPoint("CENTER", f, i == 1 and "LEFT" or "RIGHT", i == 1 and -7 or 7, 0)
    end
    f.kind:SetShown(p.kind.show)
    M.CastLayout(f, d, { x = 0, y = -3, w = w, textY = -2 })
end

-- Design "BoroStyle": no box. The percent as a large number, the name in capitals beside it, a small
-- line with the level over the name, the health as a thin slanted line under all of it.
local function layoutSlant(f, d)
    local p, w, h = d.parts, d.width, d.height
    f.rim:Hide()
    f.glow:Hide()
    for _, a in ipairs(f.arrows) do a:Hide() end
    f.kind:Hide()  -- the sign stands as a word in the level's line
    local big = M.Config().target and 1.25 or 1  -- room for the larger number of the target
    font(f.percent, Theme.display, p.percent.size, C.text)
    font(f.name, Theme.caps, p.name.size, C.text)
    font(f.level, Theme.caps, p.level.size, C.dim)
    local room = p.percent.show and math.ceil(p.percent.size * big * 1.35) + 5 or 0
    local nameHigh = p.name.show and math.ceil(p.name.size * CAP) + 3 or 0
    place(f, f.percent, p.percent, "BOTTOMLEFT", "TOPLEFT", 0, 4)
    place(f, f.level, p.level, "BOTTOMLEFT", "TOPLEFT", room, 5 + nameHigh)
    place(f, f.mark, p.mark, "BOTTOMRIGHT", "TOPRIGHT", 0, 5)
    f.at = { nameX = room, nameY = 5, nameW = math.max(20, w - room), wide = w * 1.6 }
    f.under:ClearAllPoints()
    f.under:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -3, -1)
    f.under:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", -1, -1)
    M.CastLayout(f, d, { x = -2, y = -5, w = w, textY = -3, caps = true })
    cut(f, h)
    f.cutH = h
end

-- Lays the frame out after the settings: sizes, fonts and places of the chosen design.
function M.Layout(f)
    local d = M.Design()
    if not d then return end
    local p = d.parts
    f.slant = M.Config().design == "slant"
    f:SetSize(d.width, d.height)
    f.mark:SetSize(p.mark.size, p.mark.size)
    if f.slant then layoutSlant(f, d) else layoutBoro(f, d) end
    f.tone = f.tone or Theme.reaction.hostile
    M.SetMode(f, f.nameOnly or false)
    M.PaintTarget(f, false, false, false)
    M.PaintThreat(f, nil)
end

-- nameOnly: a friendly or neutral unit shows its name alone, in the middle.
function M.SetMode(f, nameOnly)
    local d, at = M.Design(), f.at
    if not (d and at) then return end
    local p = d.parts
    f.nameOnly = nameOnly
    local bars = not nameOnly
    f.health:SetShown(bars and p.health.show)
    f.rim:SetShown(bars and p.health.show and not f.slant)
    f.percent:SetShown(bars and p.percent.show)
    f.level:SetShown(bars and p.level.show)
    f.kind:SetShown(bars and p.kind.show and not f.slant)
    f.name:SetShown(p.name.show)
    if nameOnly then
        f.glow:Hide()
        f.under:Hide()
        for _, a in ipairs(f.arrows) do a:Hide() end
        M.CastHide(f)
        f.name:ClearAllPoints()
        local free = p.name.point ~= nil  -- its x and y count from a corner of the bar, which is not there
        f.name:SetPoint("BOTTOM", f, "BOTTOM", free and 0 or p.name.x or 0, free and 0 or p.name.y or 0)
        f.name:SetWidth(at.wide)
        f.name:SetJustifyH("CENTER")
    else
        place(f, f.name, p.name, "BOTTOMLEFT", "TOPLEFT", at.nameX, at.nameY)
        f.name:SetWidth(at.nameW)
        -- With a place of its own the letters stand on the side of that place.
        local point = p.name.point or "LEFT"
        f.name:SetJustifyH(point:match("LEFT$") or point:match("RIGHT$") or "CENTER")
    end
    M.PaintTone(f, f.tone)
end

-- The colour of the unit (hostile, neutral ...): the bar's, and the name's when it stands alone.
function M.PaintTone(f, c)
    f.tone = c
    local bar = f.threatBar or c
    f.health:SetStatusBarColor(bar[1], bar[2], bar[3], 1)
    ink(f.name, f.nameOnly and c or C.text)
end

-- level: a number or "??"; it may be a secret value (hidden from addons), so it is only formatted.
-- tone: its colour (nil: quiet). kind: a key of M.KINDS or nil.
function M.PaintLevel(f, level, tone, kind)
    local k = M.KINDS[kind]
    ink(f.level, tone or C.dim)
    if f.slant then
        local word = Theme.Upper(L("Stufe"))
        local d = M.Design()
        if k and d and d.parts.kind.show then f.level:SetFormattedText("%s %s · %s", word, level, Theme.Upper(L(k[2])))
        else f.level:SetFormattedText("%s %s", word, level) end
    else
        f.level:SetFormattedText("%s", level)
        f.kind:SetText(k and k[1] or "")
    end
end

-- Marks the player's target (gold: it is the selection) and focus, and dims the plates that are neither.
function M.PaintTarget(f, target, focus, dimmed)
    local o, d = M.Config(), M.Design()
    if not d then return end
    f.isTarget, f.isFocus, f.isDim = target, focus, dimmed
    local lit = (target and o.target) or (focus and o.focus)
    local c = target and o.target and C.gold or C.ctlEdgeHi
    local bars = not f.nameOnly and d.parts.health.show
    if f.slant then
        local h = d.height + (target and o.target and 2 or 0)
        if h ~= f.cutH then
            f:SetHeight(h)
            cut(f, h)
            f.cutH = h
        end
        f.under:SetShown(bars and lit)
        tint(f.under, c)
        font(f.percent, Theme.display, d.parts.percent.size * (target and o.target and 1.25 or 1), target and o.target and C.gold or C.text)
    else
        tint(f.rim, lit and c or C.pitch)
        for _, a in ipairs(f.arrows) do a:SetShown(bars and target and o.target) end
    end
    f.zoom = o.scale * (target and o.targetScale or 1)
    f:SetScale(f.zoom)
    f:SetAlpha(dimmed and o.dim or 1)
end

-- c: the threat colour, nil for none. As an edge around the bar, or as the bar's own colour.
function M.PaintThreat(f, c)
    local o = M.Config()
    local edge = not f.slant and o.threatStyle == "edge"
    f.threatBar = not edge and c or nil
    f.glow:SetShown(edge and c ~= nil and not f.nameOnly)
    if edge and c then tint(f.glow, c) end
    M.PaintTone(f, f.tone)
end
