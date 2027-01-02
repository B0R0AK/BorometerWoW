local _, ns = ...

-- Tooltip design "Plakat": a dark surface without a ring, at its left a narrow slanted edge in the colour
-- of the unit or item, the number large beside the first line, the health as a thin slanted strip under it.
-- Everything lies in room the tooltip has anyway. Nothing hangs on Blizzard's lines: that made a recipe's
-- tooltip flicker (24.12.2026).
local Theme = ns.Theme
local C, B = Theme.color, Theme.banner
local T = ns.TooltipSkin
local plain, usable, heads = ns.IsPlain, T.Usable, T._heads

T.POSTER_MORE = 2  -- how much larger the first line is than the text: capitals look larger by themselves
T.STRIP = 3        -- height of the health strip
T.STRIP_SLOPE = 4  -- so low a strip must lean more than a bar's ends to be seen
local PAD, BESIDE = 10, 8       -- Blizzard's room at the sides; between the name and the number
local EDGE, EDGE_MASK = 6, 11   -- the edge ends before the text; its mask is wider, so 2 px stay at the foot
local PERCENT = 28              -- room for "100 %" beside the number

local parts = setmetatable({}, { __mode = "k" })    -- tooltip -> its surface and edge
local bars = setmetatable({}, { __mode = "k" })     -- health bar -> its masks and coloured cover
local changed = setmetatable({}, { __mode = "k" })  -- tooltip -> lines whose font BoroUI has set
T._posters, T._posterBars, T._posterLines = parts, bars, changed  -- tests

-- Surface and edge; the preview of the settings page draws with them too.
function T.PosterParts(tooltip)
    local s = { back = tooltip:CreateTexture(nil, "BACKGROUND", nil, -5), edge = tooltip:CreateTexture(nil, "BACKGROUND", nil, -4) }
    s.back:SetTexture(Theme.bar)
    s.back:SetAllPoints(tooltip)
    s.edge:SetTexture(Theme.bar)
    s.edge:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 0, 0)
    s.edge:SetPoint("BOTTOMLEFT", tooltip, "BOTTOMLEFT", 0, 0)
    s.edge:SetWidth(EDGE)
    -- A mask is a picture whose clear parts cut another texture. Stretched over the height, it needs no measuring.
    s.mask = tooltip:CreateMaskTexture()
    s.mask:SetTexture(B.cut:format("br"), "CLAMP", "CLAMP")
    s.mask:SetPoint("TOPRIGHT", s.edge, "TOPRIGHT", 0, 0)
    s.mask:SetPoint("BOTTOMRIGHT", s.edge, "BOTTOMRIGHT", 0, 0)
    s.mask:SetWidth(EDGE_MASK)
    s.edge:AddMaskTexture(s.mask)
    return s
end

function T.PosterFill(s, alpha)
    s.back:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], alpha * (Theme.look and Theme.look.alpha or 1))
end

-- The edge in this colour (plain numbers), quiet without one.
function T.PosterEdge(s, r, g, b)
    local c = C.dimmer
    s.edge:SetVertexColor(r or c[1], g or c[2], b or c[3], 1)
end

-- How far the strip reaches up into the empty foot of the first line (capitals hang nowhere below).
function T.StripUp(gap) return math.floor((T.STRIP - gap) / 2 + 0.5) end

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

-- Size of the number, its place from the right (left of a clicked link's "×"), and the room the first line
-- needs besides the name for this text. A digit is less than half as wide as the font's size.
function T.PosterNumber(tooltip, h)
    return math.floor(h.tall * 0.8), usable(tooltip.CloseButton) and PAD + 18 or PAD
end
function T.PosterRoom(tooltip, h, text)
    local size, right = T.PosterNumber(tooltip, h)
    return PAD + BESIDE + math.ceil(#text * size / 2) + right + (h.strong and T.WantsPercent() and PERCENT or 0)
end

-- The health in per cent: small, left of the number.
function T.PosterPercent(h, tooltip)
    if not h.percent then
        h.percent = Theme:Text(tooltip, 11, C.inkSoft, "headline")
        h.percent:SetPoint("RIGHT", h.num, "LEFT", -6, 0)
    end
    h.percent:Show()
    return h.percent
end

-- After the head's state changed (TooltipHead.lua): the edge, and the health in the unit's colour.
function T.PosterInk(tooltip, h)
    local s, kit = parts[tooltip], bars[tooltip.StatusBar or 0]
    if not s then return end
    s.edge:SetShown(h.shown == true)
    T.PosterEdge(s, h.r, h.g, h.b)
    if not kit then return end
    local life = C.pos
    if h.r and h.strong then kit.cover:SetVertexColor(h.r, h.g, h.b, 1) else kit.cover:SetVertexColor(life[1], life[2], life[3], 1) end
end

-- The lines are there: one alone stays a plain surface, more get the edge. Only their number is asked.
function T.PosterLook(tooltip)
    local h = heads[tooltip]
    if not h or not parts[tooltip] or not usable(tooltip) then return end
    local n = type(tooltip.NumLines) == "function" and tooltip:NumLines() or 0
    local shown = not plain(n) or n > 1
    if shown ~= (h.shown == true) then T.SetHead(tooltip, shown, h.r, h.g, h.b, h.strong) end
    T.Fit(tooltip)
end

-- Blizzard empties a tooltip: the colour and the number go, the edge waits for the new lines.
function T.PosterClear(tooltip, h)
    h.r, h.g, h.b, h.strong = nil, nil, nil, nil
    T.HideNumber(h)
    T.PosterInk(tooltip, h)
end

-- Another font for one line BoroUI knows; the line is remembered, so it gets Blizzard's font back (below).
local function lineFont(tooltip, fs, face, size)
    local o = T.Config()
    changed[tooltip] = changed[tooltip] or {}
    changed[tooltip][fs] = true
    Theme:ApplyOutline(fs, face, size, o.outline ~= "all" and o.outline or nil, "", 1)
end
-- May BoroUI set a line's font here? Only with its own tooltip fonts on a tooltip it has styled.
function T.CanFont(tooltip) return T.Styled(tooltip) and T.Config().font == true end
-- One line's text in capitals, `less` smaller than the text: only for lines BoroUI knows (the kind of a unit
-- or item, values it adds itself). Never higher than the line was.
function T.PosterLine(tooltip, fs, less)
    local o = T.Config()
    if not (fs and parts[tooltip] and o.font and T.Poster()) then return end
    lineFont(tooltip, fs, Theme.caps, math.max(9, (tonumber(o.size) or 12) - less))
end
-- A line BoroUI added itself, `more` points larger (or smaller) than the text; number: in the number font.
function T.LineFont(tooltip, fs, more, number)
    local o = T.Config()
    if not (fs and o.font and T.Styled(tooltip)) then return end
    local face = number and Theme.display or T.Poster() and Theme.caps or Theme.body
    lineFont(tooltip, fs, face, math.max(3, (tonumber(o.size) or 12) + more))
end
-- The tooltip is emptied: those lines get Blizzard's font object back before new ones are written.
function T.PosterUnline(tooltip)
    local font, other = rawget(_G, "GameTooltipText"), rawget(_G, "GameFontNormal")
    local face, size, flags = nil, nil, nil
    if font and font.GetFont then face, size, flags = font:GetFont() end
    for fs in pairs(changed[tooltip] or {}) do
        if face then fs:SetFont(face, size, flags) end  -- the look at once, whatever the next two calls do
        -- Setting the font object a text already has does nothing in the game: another one first.
        if font and other then fs:SetFontObject(other) end
        if font then fs:SetFontObject(font) end
    end
    changed[tooltip] = nil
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
    s.back:SetShown(on)
    T.SetHead(tooltip, false)
    s.edge:Hide()
    if not on then return end
    T.MakeHead(tooltip)
    T.PosterFill(s, T.Config().alpha)
    T.PosterLook(tooltip)
end
-- Puts the design of the settings on a styled tooltip, or takes it off again.
function T.PosterApply(tooltip) return T.Safe(apply, tooltip) end
