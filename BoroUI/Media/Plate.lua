local _, ns = ...

-- Metal plates: filled shape with a gradient, a 1px ring, a light edge and an optional shadow.
local Theme = ns.Theme

local Plate = {}
Plate.__index = Plate

local SUB = { shadow = -8, fill = -7, ring = -6, lit = -5 }
local STRETCHED = Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0
-- Tiling metal grain (tools/gen-bars.py) for the look's switch "grain".
Theme.grain = "Interface\\AddOns\\BoroUI\\Media\\plate-grain.tga"

-- Sharp corners (look.sharp, a test): the same shapes drawn SHARP times larger and the texture
-- scaled down by that factor, so one texel is about one screen pixel on a large monitor.
local SHARP = 4
local function sliced(tex, file, margin, k)
    k = k or 1
    if k > 1 then file = file:gsub("%.tga$", "x.tga") end
    tex:SetTexture(file)
    tex:SetTextureSliceMargins(margin * k, margin * k, margin * k, margin * k)
    tex:SetTextureSliceMode(STRETCHED)
    if k > 1 then tex:SetScale(1 / k) end
end

local function gradient(tex, top, bottom, alpha)
    tex:SetGradient("VERTICAL",
        CreateColor(bottom[1], bottom[2], bottom[3], alpha or bottom[4] or 1),
        CreateColor(top[1], top[2], top[3], alpha or top[4] or 1))
end

-- Square corners: the ring as four 1px lines.
local pixelLines = setmetatable({}, { __mode = "k" })
local function pixelSize(region)
    local _, h = GetPhysicalScreenSize()
    -- A forbidden region must not be asked anything.
    if region.IsForbidden and region:IsForbidden() then return 1 end
    -- The region itself can answer "not forbidden" while its parent is.
    local ok, scale = true, nil
    if region.GetEffectiveScale then ok, scale = pcall(region.GetEffectiveScale, region) end
    if not ok then return 1, true end
    if not h or h <= 0 or type(scale) ~= "number" or (issecretvalue and issecretvalue(scale)) or scale <= 0 then return 1 end
    return 768 / h / scale
end
Theme.PixelSize = pixelSize

function Theme:PixelLine(t, horizontal)
    if t.IsForbidden and t:IsForbidden() then return t end
    pixelLines[t] = horizontal and "h" or "v"
    local px, locked = pixelSize(t)
    if locked then pixelLines[t] = nil end
    if horizontal then t:SetHeight(px) else t:SetWidth(px) end
    return t
end

function Theme:RefreshPixelLines()
    for t, dir in pairs(pixelLines) do
        if t.IsForbidden and t:IsForbidden() then
            pixelLines[t] = nil  -- never again (clearing a field during pairs is allowed)
        else
            local px, locked = pixelSize(t)
            if locked then
                pixelLines[t] = nil
            elseif dir == "h" then
                pcall(t.SetHeight, t, px)
            else
                pcall(t.SetWidth, t, px)
            end
        end
    end
end

-- `only` ("TOP" | "BOTTOM"): just that line.
local function lineRing(owner, anchor, layer, sublevel, only)
    local lines = {}
    local function line(p1, p2, horizontal)
        local t = owner:CreateTexture(nil, layer, nil, sublevel)
        t:SetTexture(Theme.bar)
        t:SetPoint(p1, anchor, p1)
        t:SetPoint(p2, anchor, p2)
        Theme:PixelLine(t, horizontal)
        lines[#lines + 1] = t
    end
    if only then
        line(only .. "LEFT", only .. "RIGHT", true)
        return lines
    end
    line("TOPLEFT", "TOPRIGHT", true)
    line("BOTTOMLEFT", "BOTTOMRIGHT", true)
    line("TOPLEFT", "BOTTOMLEFT", false)
    line("TOPRIGHT", "BOTTOMRIGHT", false)
    return lines
end

-- opts: fill, ring, radius, shadow and the region to cover. These tell what the plate is; they only count
-- in the window style "Plakat":
--   section = true: a box inside a window; only a hairline above it is left.
--   control = true: a button, a dropdown or an edit box; only a line under it is left, unless it is hot (gold).
--   window = true: a dialog; it looks like every other window (they are known by their corners and colour).
--   quiet = true: no neutral ring, only a gold one (every well has that); false: a well that keeps its ring.
function Theme:Plate(owner, opts)
    opts = opts or {}
    local poster = self:Poster()
    local anchor, inset = opts.anchor or owner, opts.inset or 0
    local layer, base = opts.layer or "BACKGROUND", opts.base or 0
    -- Global look (Media/Look.lua): corners round | soft (all 5) | square, rings on/off.
    local look = self.look
    local radius = opts.radius or 0
    -- Quiet rings: small plates draw no ring at rest.
    local quiet = radius < (self.radius and self.radius.popover or 9) and not opts.keepRing
    local section, bare = poster and opts.section, poster and opts.control
    -- "Plakat": a window is one dark surface; it and its wells show a ring only in a colour that means something.
    local card = poster and (opts.window or (radius == self.radius.surface and opts.grad == self.grad.lift1
        and not opts.round and not opts.keepRing))
    if card or (poster and opts.quiet ~= false and (opts.quiet or opts.fill == self.color.well)) then quiet = true end
    if section or bare then quiet = false end
    if look and look.corners == "square" then radius = 0
    elseif look and look.corners == "soft" and radius > 5 then radius = 5 end
    local ringOpt = opts.ring
    if look and not look.rings and not opts.keepRing and not (bare and ringOpt) then ringOpt = false end
    local shape = self.shape[radius]
    -- round = true: a circle instead of a rounded box (not in the square look).
    if opts.round and radius > 0 then shape = self.shape.round end
    -- Offsets of a scaled texture count in its own, smaller units: k makes up for that.
    local k = (shape and shape.margin and not shape.oneSize and look and look.sharp) and SHARP or 1
    local p = setmetatable({ owner = owner, quiet = quiet, ringOn = true, k = k, radius = radius,
        card = card, bare = bare }, Plate)

    -- A dialog stands out from the window behind it: a close, light shadow is enough.
    local shadow = opts.shadow or (poster and opts.window and "soft")
    if shadow then
        local s = owner:CreateTexture(nil, layer, nil, SUB.shadow + base)
        sliced(s, self.shadow.file, self.shadow.margin)
        if shadow == "soft" then
            -- A close, light shadow for small bars over the bright world.
            s:SetVertexColor(0, 0, 0, 0.4)
            s:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset - 5, -inset + 2)
            s:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset + 5, inset - 6)
        elseif shadow == "frame" then
            -- Unit frames: denser and all around, so the block stands off the ground.
            s:SetVertexColor(0, 0, 0, 0.7)
            s:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset - 6, -inset + 4)
            s:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset + 6, inset - 8)
        else
            s:SetVertexColor(0, 0, 0, 0.75)
            s:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset - 14, -inset + 6)
            s:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset + 14, inset - 18)
        end
        p.shadow = s
    end

    local fill = owner:CreateTexture(nil, layer, nil, SUB.fill + base)
    if not shape then fill:SetTexture(self.bar)
    elseif shape.margin then sliced(fill, shape.fill, shape.margin, k)
    else fill:SetTexture(shape.fill) end
    fill:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset * k, -inset * k)
    fill:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset * k, inset * k)
    p.fill = fill
    -- Grain (Media/Look.lua, off by default): on windows and cards only. It shares the ring's
    -- sublevel and stays inside the rounded corners, so the two never overlap.
    if look and look.grain and opts.grain ~= false and not section and not bare and (opts.radius or 0) >= self.radius.popover then
        local g = owner:CreateTexture(nil, layer, nil, SUB.ring + base)
        g:SetTexture(self.grain, "REPEAT", "REPEAT")
        g:SetHorizTile(true)
        g:SetVertTile(true)
        local d = math.ceil(radius * 0.3) + 1
        g:SetPoint("TOPLEFT", fill, "TOPLEFT", d, -d)
        g:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", -d, d)
        p.grain = g
    end
    p:SetFill(opts.grad or opts.fill or self.color.comb, section and 0 or opts.alpha)

    if section then
        p.ring = lineRing(owner, fill, layer, SUB.ring + base, "TOP")
        p:SetRing(self.color.hairStrong)
    elseif ringOpt ~= false then
        if bare then
            p.ring = lineRing(owner, fill, layer, SUB.ring + base, "BOTTOM")
        elseif shape then
            local ring = owner:CreateTexture(nil, layer, nil, SUB.ring + base)
            if shape.margin then sliced(ring, shape.ring, shape.margin, k) else ring:SetTexture(shape.ring) end
            ring:SetAllPoints(fill)
            p.ring = { ring }
        else
            p.ring = lineRing(owner, fill, layer, SUB.ring + base)
        end
        p:SetRing(ringOpt or self.color.hairStrong)
    end

    if opts.lit and not card and not bare then
        local lit = owner:CreateTexture(nil, layer, nil, SUB.lit + base)
        lit:SetTexture(self.bar)
        local c = self.color.litEdge
        lit:SetVertexColor(c[1], c[2], c[3], c[4])
        local r = shape and (radius - 1) or 0
        lit:SetPoint("TOPLEFT", fill, "TOPLEFT", r + 1, -1)
        lit:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -r - 1, -1)
        self:PixelLine(lit, true)
        p.lit = lit
    end
    return p
end

-- `fill`: a color table, or a gradient { top, bottom } of color tables.
function Plate:SetFill(fill, alpha)
    local tex = self.fill
    if self.card then fill = Theme.color.pitch end
    if self.bare and fill ~= Theme.grad.hot then alpha = 0 end
    -- Global surface opacity (Media/Look.lua) scales every fill.
    local k = Theme.look and Theme.look.alpha or 1
    if k < 1 then
        local base = alpha or (type(fill[1]) == "table" and (fill[1][4] or 1)) or fill[4] or 1
        alpha = base * k
    end
    -- The grain is as opaque as the fill under it.
    if self.grain then
        self.grain:SetAlpha(alpha or (type(fill[1]) == "table" and (fill[1][4] or 1)) or fill[4] or 1)
    end
    if type(fill[1]) == "table" then
        tex:SetVertexColor(1, 1, 1, 1)
        -- The plate keeps its two colour objects here too.
        local lo, hi = self.gradLo, self.gradHi
        if not lo then
            lo, hi = CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0)
            self.gradLo, self.gradHi = lo, hi
        end
        local top, bottom = fill[1], fill[2]
        lo.r, lo.g, lo.b, lo.a = bottom[1], bottom[2], bottom[3], alpha or bottom[4] or 1
        hi.r, hi.g, hi.b, hi.a = top[1], top[2], top[3], alpha or top[4] or 1
        tex:SetGradient("VERTICAL", lo, hi)
    else
        -- Flat colour: the plate keeps its own two colour objects.
        local a = alpha or fill[4] or 1
        local c = self.flat
        if not c then
            c = CreateColor(0, 0, 0, 0)
            self.flat = c
        end
        c.r, c.g, c.b, c.a = fill[1], fill[2], fill[3], a
        tex:SetGradient("VERTICAL", c, c)
    end
end

-- Puts the fill between two corners (ring and light edge follow it). Offsets in normal units.
function Plate:Box(region, l, t, r, b, region2)
    local k, fill = self.k or 1, self.fill
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", region, "TOPLEFT", (l or 0) * k, (t or 0) * k)
    fill:SetPoint("BOTTOMRIGHT", region2 or region, "BOTTOMRIGHT", (r or 0) * k, (b or 0) * k)
end

local BARE_ALPHA = 0.3  -- the line under a control at rest
local NEUTRAL
function Plate:SetRing(color, alpha)
    if not self.ring then return end
    local C = Theme.color
    NEUTRAL = NEUTRAL or { [C.hair] = true, [C.hairStrong] = true, [C.ctlEdge] = true }
    if self.bare and NEUTRAL[color] then alpha = alpha or BARE_ALPHA end
    if self.quiet then
        local on = not NEUTRAL[color]
        if on ~= self.ringOn then
            self.ringOn = on
            local shown = on and (self.fill == nil or self.fill:IsShown())
            for _, t in ipairs(self.ring) do t:SetShown(shown) end
        end
    end
    for _, t in ipairs(self.ring) do t:SetVertexColor(color[1], color[2], color[3], alpha or color[4] or 1) end
end

local PARTS = { "shadow", "fill", "grain", "lit" }
function Plate:SetShown(shown)
    for i = 1, #PARTS do
        local t = self[PARTS[i]]
        if t then t:SetShown(shown) end
    end
    local ring = self.ring
    if ring then
        local on = shown and self.ringOn
        for i = 1, #ring do ring[i]:SetShown(on) end
    end
end

-- The head band of every window: a dark strip across the top of `anchor`, a hairline under it. In the window
-- style "Plakat" it is only a line with slanted ends (Media/PosterHead.lua).
-- Its pieces lie side by side (two round corners cut from the plate's shape, plain blocks between and
-- under them), so the see-through dark is even and no clipping frame is needed.
-- `lineOwner` (optional): the frame that carries the hairline, when the band can be hidden without it.
local BAND_ALPHA, SHAPE_PX = 0.62, 32  -- SHAPE_PX: side of the shape pictures (tools/gen-media.py)
function Theme:Band(owner, anchor, height, lineOwner)
    if self:Poster() then return self:PosterHead(owner, anchor, height, lineOwner) end
    local look = self.look
    local radius = self.radius.surface
    if look and look.corners == "square" then radius = 0
    elseif look and look.corners == "soft" then radius = 5 end
    local shape = self.shape[radius]
    local m = shape and shape.margin or 0
    local c, a = self.color.pitch, BAND_ALPHA * (look and look.alpha or 1)
    local band = { parts = {}, height = height }
    local function piece(file)
        local t = owner:CreateTexture(nil, "BACKGROUND", nil, -4)  -- above the plate's fill, ring and light edge
        t:SetTexture(file or self.bar)
        t:SetVertexColor(c[1], c[2], c[3], a)
        band.parts[#band.parts + 1] = t
        return t
    end
    local body = piece()
    body:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, -m)
    body:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, -m)
    body:SetHeight(height - m)
    if shape then
        local u = m / SHAPE_PX  -- the corner's share of the picture
        local left, right, mid = piece(shape.fill), piece(shape.fill), piece()
        left:SetSize(m, m)
        left:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
        left:SetTexCoord(0, u, 0, u)
        right:SetSize(m, m)
        right:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, 0)
        right:SetTexCoord(1 - u, 1, 0, u)
        mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
        mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
    end
    band.line = self:Hairline(lineOwner or owner, body, "bottom", self.color.hairStrong)
    return band
end

-- A hairline (DESIGN.md: "Haarfuge"), horizontal under `anchor` or vertical beside it.
function Theme:Hairline(owner, anchor, where, color)
    local t = owner:CreateTexture(nil, "BORDER")
    t:SetTexture(self.bar)
    local c = color or self.color.hair
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    if where == "right" then
        self:PixelLine(t, false)
        t:SetPoint("TOPLEFT", anchor, "TOPRIGHT")
        t:SetPoint("BOTTOMLEFT", anchor, "BOTTOMRIGHT")
    else
        self:PixelLine(t, true)
        t:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT")
        t:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT")
    end
    return t
end
