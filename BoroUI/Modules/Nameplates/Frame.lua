local _, ns = ...
local L = ns.L

-- One nameplate (the small frame over a unit) of BoroUI: its widgets and what paints them. The places
-- of the four designs are in Designs.lua. Nothing here asks the game about a unit; Unit.lua does and
-- hands the answers in. So the picture in the settings draws the same plate with invented values.
-- The frame itself is the health bar's rectangle; everything else hangs on it.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local Sign = Theme.plateSign
local Slant = ns.OwnFramesModule.Slant
local plain = ns.IsPlain
local SLANT_PX = 5    -- how far the end of a slanted bar leans
M.SLANT_PX = SLANT_PX

-- A strong unit: its word, and the colour of the level box's edge in the design "Leiste".
M.KINDS = { elite = { "Elite", Sign.elite }, rare = { "Selten", Sign.rare }, rareelite = { "Selten, Elite", Sign.rare },
    worldboss = { "Boss", Sign.boss } }
M.SLANTED = { blade = true, slant = true }  -- BoroStyle: no box, slanted lines
M.WORD = { blade = true, slant = true, bar = true }  -- designs without a sign of its own for "Elite"

local function ink(fs, c) fs:SetTextColor(c[1], c[2], c[3], 1) end
-- Texts stand over the game world: the setting `textEdge` gives them a shadow, an outline or both.
local function font(fs, file, size, c, edge)
    Theme:ApplyOutline(fs, file, math.max(6, size), edge or M.Config().textEdge)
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
local function block(f, layer, sub)
    local t = f:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(Theme.bar)
    return t
end
local function tint(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a or 1) end
-- A texture `out` px larger than the frame on every side.
local function around(t, f, out)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out)
    t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, -out)
end
-- A long soft bar (tools/gen-plate-arrows.py): a shadow in black, a light in a colour. It reaches
-- SOFT pixels past the ends of the bar and SOFT_UP over and under it: a thin rim of light, no cloud.
local SOFT, SOFT_UP = 10, 4
M.SOFT = SOFT
local function soft(f, sub)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:SetTexture("Interface\\AddOns\\BoroUI\\Media\\plate-glow.tga")
    return t
end
-- Light and shadow lean like the bar of the slanted designs; w: width of the bar.
function M.SoftLean(f, w)
    local k = f.slant and SLANT_PX / (w + 2 * SOFT) or 0
    for _, t in ipairs({ f.halo, f.shade }) do t:SetTexCoord(-k, 0, k, 1, 1 - k, 0, 1 + k, 1) end
end
M.Place, M.Font, M.Block, M.Tint, M.Around, M.Ink, M.Soft = place, font, block, tint, around, ink, soft

function M.New(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:Hide()
    f.shade = soft(f, -4)  -- a soft dark shadow under the bar: it lifts the plate off the world
    f.shade:SetVertexColor(0, 0, 0, 0.3)
    f.shade:SetPoint("TOPLEFT", f, "TOPLEFT", -6, 2)
    f.shade:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 6, -4)
    f.halo = soft(f, -3)   -- a soft light behind the bar of a marked plate
    f.halo:SetBlendMode("ADD")
    f.halo:SetPoint("TOPLEFT", f, "TOPLEFT", -SOFT, SOFT_UP)
    f.halo:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", SOFT, -SOFT_UP)
    -- BoroStyle: a dark slanted case around the bar as at the unit frames, around it a line in the
    -- colour of a marked plate.
    f.case, f.edge = block(f, "BACKGROUND", -5), block(f, "BACKGROUND", -6)
    tint(f.case, { 0, 0, 0 })
    f.glow = block(f, "BACKGROUND", -2)  -- threat as an edge
    f.rim = block(f, "BACKGROUND", -1)   -- the fine edge; gold on the target
    f.health = CreateFrame("StatusBar", nil, f)
    f.health:SetStatusBarTexture(Theme.bar)
    f.health:SetAllPoints(f)
    f.track = block(f.health, "BACKGROUND", 0)
    f.track:SetAllPoints(f.health)
    -- The absorb shield begins where the health ends; what runs past the bar's end is cut off.
    f.clip = CreateFrame("Frame", nil, f)
    f.clip:SetAllPoints(f)
    f.clip:SetClipsChildren(true)
    f.clip:SetFrameLevel(f.health:GetFrameLevel() + 1)
    f.absorb = CreateFrame("StatusBar", nil, f.clip)
    f.absorb:SetStatusBarTexture(Theme.bar)
    f.absorb:SetStatusBarColor(Sign.shield[1], Sign.shield[2], Sign.shield[3], 0.6)
    local fill = f.health:GetStatusBarTexture()
    f.absorb:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
    f.absorb:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT", 0, 0)
    f.over = CreateFrame("Frame", nil, f)  -- texts and signs lie over the bars
    f.over:SetAllPoints(f)
    f.over:SetFrameLevel(f.health:GetFrameLevel() + 3)
    f.band = block(f.over, "ARTWORK", 0)     -- a lighter upper band on the health bar
    tint(f.band, C.inkHi, 0.14)
    f.gloss = block(f.over, "ARTWORK", 0)    -- BoroStyle: a fine light along the top of the fill
    tint(f.gloss, C.inkHi, 0.22)
    f.gloss:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    f.gloss:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
    f.hover = block(f.over, "ARTWORK", 1)    -- the light under the pointer
    tint(f.hover, Sign.hover, 0.22)
    f.hover:SetAllPoints(f)
    f.hover:Hide()
    f.execute = block(f.over, "ARTWORK", 2)  -- a line at "execute from here"
    tint(f.execute, Sign.execute, 0.9)
    f.box = block(f.over, "BACKGROUND", 1)   -- the level's box (design "Leiste") and its edge
    tint(f.box, C.pitch, 0.9)
    f.boxRim = block(f.over, "BACKGROUND", 0)
    for _, key in ipairs({ "name", "level", "percent", "kind", "quest", "sub", "threatValue", "threatPercent", "questText" }) do
        local fs = f.over:CreateFontString(nil, "OVERLAY")
        fs:SetFont(Theme.body, 11, "")
        fs:SetWordWrap(false)
        f[key] = fs
    end
    -- The quest sign is the game's own yellow "!" (an atlas: a named picture of the game).
    f.questIcon = f.over:CreateTexture(nil, "OVERLAY")
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("QuestNormal")
    if info then f.questIcon:SetAtlas("QuestNormal") end
    f.questArt = info and true or false
    f.mark = f.over:CreateTexture(nil, "OVERLAY")
    f.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    f.focus = block(f.over, "OVERLAY", 1)    -- the focus sign: a small light diamond
    f.focus:SetRotation(math.rad(45))
    tint(f.focus, Sign.focus)
    f.arrows = { f.over:CreateTexture(nil, "OVERLAY", nil, 1), f.over:CreateTexture(nil, "OVERLAY", nil, 1) }
    f.loot = f.over:CreateTexture(nil, "OVERLAY")
    -- A new plate fades in: an animation of the game, no script runs per frame.
    f.fade = f:CreateAnimationGroup()
    f.fadeStep = f.fade:CreateAnimation("Alpha")
    f.fadeStep:SetFromAlpha(0)
    f.fadeStep:SetDuration(0.15)
    f.kit = Slant.Kit(f)
    f.kindW = 0
    M.CastNew(f)
    return f
end

-- Lays a slanted texture `out` px around a bar h high whose ends lean k px per px of height; returns
-- its masks (pictures whose alpha cuts a texture). A slanted end needs more sideways to look as thick.
M.CASE = 2  -- as thick as the case of the unit frames' design "Plakat" (Slant.Rim)
local function rim(kit, name, t, bar, h, out, k)
    local side = out * (k + math.sqrt(1 + k * k))
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", bar, "TOPLEFT", -side, out)
    t:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", side, -out)
    return { Slant.Ends(kit, name, t, h + out * 2, false) }
end

-- The slanted ends of health bar, shield and cast bar (BoroStyle), all at the same angle, and the
-- cases around them; h: height of the health bar. f.edgeOut: how thick a marked plate's edge is.
function M.Cut(f, h)
    local kit, c = f.kit, f.cast
    -- The case is CASE units thick, not pixels of the screen: a plate's scale is not settled while it appears.
    local k, px, e = SLANT_PX / h, M.CASE, f.edgeOut or 0
    kit.slope = k / Slant.LEAN
    local left, right = Slant.Ends(kit, "health", f.health, h, false)
    local fill = { left, Slant.Tip(kit, "tip", f.health, h, false) }
    local plan = { [f.track] = { left, right }, [f.health:GetStatusBarTexture()] = fill, [f.gloss] = fill,
        [f.absorb:GetStatusBarTexture()] = { right } }
    plan[f.case] = rim(kit, "case", f.case, f, h, px, k)
    plan[f.edge] = rim(kit, "edge", f.edge, f, h, px + math.max(e, 1), k)
    f.gloss:SetHeight(math.max(1, math.floor(h * 0.3)))
    local cl, cr = Slant.Ends(kit, "cast", c.bar, c.h, false)
    local castFill = { cl, Slant.Tip(kit, "castTip", c.bar, c.h, false) }
    plan[c.track] = { cl, cr }
    plan[c.cut] = { cl, cr }
    plan[c.bar:GetStatusBarTexture()] = castFill
    plan[c.gloss] = castFill
    -- Thinner than the health bar's case: the coloured line of a marked plate lies between the two.
    plan[c.case] = rim(kit, "castCase", c.case, c.bar, c.h, 1, k)
    c.gloss:SetHeight(math.max(1, math.floor(c.h * 0.3)))
    kit.slope = SLANT_PX / (Slant.LEAN * c.side)
    plan[c.icon] = { Slant.Ends(kit, "icon", c.icon, c.side, false) }
    Slant.Cut(kit, plan)
    f.cutH = h
end

-- Lays the frame out after the settings: sizes, fonts and places of the chosen design.
function M.Layout(f)
    local d, o = M.Design(), M.Config()
    if not d then return end
    local p = d.parts
    f.design = o.design
    f.slant = M.SLANTED[o.design] or false
    M.SoftLean(f, d.width)
    f.boxed = not f.slant
    f.fitted, f.kindW = nil, 0
    f:SetSize(d.width, d.height)
    f.isHover = false
    for _, t in ipairs({ f.halo, f.glow, f.rim, f.band, f.box, f.boxRim, f.edge, f.arrows[1], f.arrows[2] }) do t:Hide() end
    tint(f.track, C.pitch, f.slant and 0.9 or 0.62)  -- in a box the empty part lets the world shine through
    f.edgeOut = 0
    -- The bars' picture; a thin bar takes the quiet copy of BoroUI's own (Look:BarFile).
    local file = ns.Look:BarFile(f, o.texture, d.height)
    if file ~= f.barFile then
        f.barFile = file
        f.health:SetStatusBarTexture(file)
    end
    f.sheen = not ns.Look.HasDepth(o.texture)  -- a flat bar gets its light from the band on top
    if not f.slant then
        Slant.Undo(f.kit)
        f.cutH = nil
    end
    f.at = M.DESIGN_LAYOUT[o.design](f, d, o)
    f.mark:SetSize(p.mark.size, p.mark.size)
    f.focus:SetSize(p.focus.size, p.focus.size)
    M.MarksLayout(f, d)
    M.SignsLayout(f, d)
    f.execute:SetWidth(1)
    M.Fit(f, nil)
    if f.slant then M.Cut(f, d.height) end
    f.tone = f.tone or Theme.reaction.hostile
    M.SetMode(f, f.nameOnly or false)
    M.PaintTarget(f, false, false, false)
    M.PaintThreat(f, nil)
end

-- The room beside the name inside the plate's width: what the design keeps free, and the word "Elite".
local function beside(f) return f.at.reserve + (f.at.inline and f.kindW or 0) end

-- The plate's width: the design's, or as much as the name needs (textW, nil: not known) up to the
-- largest width. The name's own field is always as wide as the largest plate has room for, so a name
-- whose width Lua may not read is still not cut off early.
function M.Fit(f, textW)
    local d, at = M.Design(), f.at
    if not (d and at) then return end
    local most = math.max(d.width, M.Config().maxWidth)
    local w = d.width
    if textW then w = math.min(most, math.max(w, math.ceil(textW) + beside(f))) end
    f.textW = textW
    if not f.nameOnly then f.name:SetWidth(math.max(20, most - beside(f))) end
    if w == f.fitted then return end
    f.fitted = w
    f:SetWidth(w)
    f.absorb:SetWidth(w)
    f.cast:SetWidth(math.max(10, w - at.cast.inset))
    local e = d.parts.execute
    f.execute:ClearAllPoints()
    f.execute:SetPoint("TOP", f, "TOPLEFT", w * math.max(1, math.min(99, e.at or 20)) / 100, 0)
    f.execute:SetPoint("BOTTOM", f, "BOTTOMLEFT", w * math.max(1, math.min(99, e.at or 20)) / 100, 0)
end

-- The name. It may be a secret value (hidden from addons): then it is shown unread and its width
-- stays unknown. fresh: a new unit, a width measured for the unit before does not count.
function M.PaintName(f, text, fresh)
    f.name:SetText(text)
    local w = plain(text) and f.name:GetUnboundedStringWidth() or nil
    if plain(w) and w then M.Fit(f, w) elseif fresh then M.Fit(f, nil) end
end

local function nameAt(f)
    local d, at = M.Design(), f.at
    local p = d.parts
    f.name:ClearAllPoints()
    if f.nameOnly then
        M.FriendLook(f, d)
    else
        font(f.name, at.nameFile, p.name.size, C.text)
        place(f, f.name, p.name, at.namePoint, at.nameTo, at.nameX + (at.inline and f.kindW or 0), at.nameY)
        -- With a place of its own the letters stand on the side of that place.
        local point = p.name.point or at.namePoint
        f.name:SetJustifyH(point:match("LEFT$") or point:match("RIGHT$") or "CENTER")
    end
end

-- nameOnly: a friendly or neutral unit shows its name alone, in the middle (its look: Friendly.lua).
function M.SetMode(f, nameOnly)
    local d, at = M.Design(), f.at
    if not (d and at) then return end
    local p = d.parts
    f.nameOnly = nameOnly
    local bars = not nameOnly and p.health.show
    f.health:SetShown(bars)
    f.shade:SetShown(bars and f.boxed)
    f.case:SetShown(bars and f.slant)
    f.gloss:SetShown(bars and f.slant)
    f.rim:SetShown(bars and f.boxed)
    f.band:SetShown(bars and f.boxed and f.sheen)
    f.clip:SetShown(bars and p.absorb.show)
    f.execute:SetShown(bars and p.execute.show)
    f.percent:SetShown(not nameOnly and p.percent.show)
    f.level:SetShown(not nameOnly and p.level.show)
    f.box:SetShown(not nameOnly and p.level.show and f.design == "bar")
    f.boxRim:SetShown(not nameOnly and p.level.show and f.design == "bar")
    f.kind:SetShown(not nameOnly and p.kind.show and f.design == "boro")
    f.name:SetShown(p.name.show)
    if nameOnly then
        for _, t in ipairs({ f.glow, f.halo, f.edge, f.arrows[1], f.arrows[2], f.focus, f.quest, f.questIcon, f.hover,
            f.threatValue, f.threatPercent, f.questText }) do t:Hide() end
        M.CastHide(f)
    else
        f.sub:Hide()
    end
    nameAt(f)
    M.Fit(f, f.textW)
    M.AurasMode(f)
    M.PaintTone(f, f.tone)
end

-- The colour of the unit (hostile, neutral ...): the bar's, and the name's when it stands alone
-- (soloInk: another colour for that name, set by Unit.lua). A marked plate can have a lighter name.
function M.PaintTone(f, c)
    f.tone = c
    local bar = f.threatBar or c
    f.health:SetStatusBarColor(bar[1], bar[2], bar[3], 1)
    ink(f.name, f.nameOnly and (f.soloInk or c) or f.lift and C.inkHi or C.text)
end

-- The width of the word "Elite" beside the name (design "Block"), with the gap after it.
local function wordWidth(fs, word, size)
    local w = fs:GetStringWidth()
    return math.ceil(plain(w) and w and w > 0 and w or #word * size * 0.55) + 4
end

-- level: a number or "??"; it may be a secret value, so it is only formatted.
-- tone: its colour (nil: quiet). kind: a key of M.KINDS or nil.
function M.PaintLevel(f, level, tone, kind)
    local d = M.Design()
    local k = d and d.parts.kind.show and M.KINDS[kind] or nil
    local word = k and Theme.Upper(L(k[1]))
    local design, kindW = f.design, 0
    ink(f.level, tone or C.dim)
    if design == "slant" then
        local stufe = Theme.Upper(L("Stufe"))
        if k then f.level:SetFormattedText("%s %s · %s", stufe, level, word)
        else f.level:SetFormattedText("%s %s", stufe, level) end
    elseif design == "blade" and k then
        f.level:SetFormattedText("%s %s", level, word)
    else
        f.level:SetFormattedText("%s", level)
    end
    if design == "bar" then
        tint(f.boxRim, k and k[2] or C.ctlEdge, 1)
    elseif design == "boro" then
        f.kind:SetText(word or "")
        ink(f.kind, tone or C.dim)
        kindW = word and wordWidth(f.kind, word, d.parts.kind.size) or 0
    end
    if kindW ~= f.kindW then
        f.kindW = kindW
        if not f.nameOnly then nameAt(f) end
        f.fitted = nil
        M.Fit(f, f.textW)
    end
end

-- The plate's size: all plates, the target, and bosses or small units (kindScale, set by Unit.lua).
local function zoom(f, target)
    local o = M.Config()
    f.zoom = o.scale * (target and o.targetScale or 1) * (f.kindScale or 1)
    f:SetScale(f.zoom)
end
M.Zoom = zoom

-- Bosses larger, small units smaller: kind is "boss", "minor" or nil. Only from an answer Lua may read.
function M.PaintSize(f, kind)
    local o = M.Config()
    local k = kind == "boss" and o.scaleBoss or kind == "minor" and o.scaleMinor or 1
    if k == f.kindScale then return end
    f.kindScale = k
    zoom(f, f.isTarget)
end

-- c: the threat colour, nil for none. As an edge around the bar, or as the bar's own colour.
function M.PaintThreat(f, c)
    local o = M.Config()
    local edge = f.boxed and o.threatStyle == "edge"
    f.threatBar = not edge and c or nil
    f.glow:SetShown(edge and c ~= nil and not f.nameOnly)
    if edge and c then tint(f.glow, c) end
    M.PaintTone(f, f.tone)
end

-- A plate that just got its unit fades in, up to the alpha it has (a dimmed one stays dimmed).
function M.FadeIn(f)
    local o = M.Config()
    if not o.animate then return end
    f.fadeStep:SetToAlpha(f.isDim and o.dim or 1)
    f.fade:Play()
end
