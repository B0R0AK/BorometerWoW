local _, ns = ...

-- Metal plates (DESIGN.md, Elevation & Depth): a filled shape with a vertical gradient, a 1px ring,
-- the gold light edge on top (--edge-lit) and, for things that lie over others, a soft cast
-- shadow. Built from textures on the owner (BACKGROUND layer), so they sit under its children and
-- need no Mixin on Blizzard frames. Rounded corners use nine-slice textures (Media/round*.tga).
local Theme = ns.Theme

local Plate = {}
Plate.__index = Plate

local SUB = { shadow = -8, fill = -7, ring = -6, lit = -5 }
local STRETCHED = Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0

local function sliced(tex, file, margin)
    tex:SetTexture(file)
    tex:SetTextureSliceMargins(margin, margin, margin, margin)
    tex:SetTextureSliceMode(STRETCHED)
end

local function gradient(tex, top, bottom, alpha)
    tex:SetGradient("VERTICAL",
        CreateColor(bottom[1], bottom[2], bottom[3], alpha or bottom[4] or 1),
        CreateColor(top[1], top[2], top[3], alpha or top[4] or 1))
end

-- Square corners: the ring as four 1px lines.
-- Pixel-exact lines (wish 01.12.2026, "Linien auch pixelgenau"): a 1 px line is one screen pixel
-- thick at every interface scale, not one interface unit (at 0.65 on 1600 lines that is 1.35
-- pixels and reads soft). Each line remembers its direction; Theme:RefreshPixelLines sets them all
-- again when the scale changes (UIScale, Blizzard's slider, a holder's own scale).
local pixelLines = setmetatable({}, { __mode = "k" })
local function pixelSize(region)
    local _, h = GetPhysicalScreenSize()
    -- A forbidden region (a plate on a frame Blizzard has locked away from addons, e.g. a tooltip
    -- or name plate in an instance) must not be asked anything (reported 02.12.2026: "Attempt to
    -- access forbidden object" from RefreshPixelLines when Edit Mode closed).
    if region.IsForbidden and region:IsForbidden() then return 1 end
    -- The region itself can answer "not forbidden" while its parent is (the error came back,
    -- 02.12.2026): the call is guarded, a failure means "leave this one alone" (second result).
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

local function lineRing(owner, anchor, layer, sublevel)
    local lines = {}
    local function line(p1, p2, horizontal)
        local t = owner:CreateTexture(nil, layer, nil, sublevel)
        t:SetTexture(Theme.bar)
        t:SetPoint(p1, anchor, p1)
        t:SetPoint(p2, anchor, p2)
        Theme:PixelLine(t, horizontal)
        lines[#lines + 1] = t
    end
    line("TOPLEFT", "TOPRIGHT", true)
    line("BOTTOMLEFT", "BOTTOMRIGHT", true)
    line("TOPLEFT", "BOTTOMLEFT", false)
    line("TOPRIGHT", "BOTTOMRIGHT", false)
    return lines
end

-- opts:
--   anchor   region to cover (default owner); inset (px, negative = outset)
--   radius   0 (square) or 5/6/9/11
--   fill     color table, or grad = { top, bottom }; alpha
--   ring     color table (false = none); lit = true for the gold light edge
--   shadow   true for the soft cast shadow. Not used in WoW: tested 30.11.2026 in Forever, over the
--            bright game world it reads as a dark halo around every window (DESIGN.md's --cast
--            is made for a dark app window, not for frames over a 3D scene).
--   layer    draw layer (default BACKGROUND); base sublevel offset (default 0)
function Theme:Plate(owner, opts)
    opts = opts or {}
    local anchor, inset = opts.anchor or owner, opts.inset or 0
    local layer, base = opts.layer or "BACKGROUND", opts.base or 0
    -- Global look (Media/Look.lua): corners round | soft (all 5) | square, rings on/off.
    local look = self.look
    local radius = opts.radius or 0
    -- Quiet rings (design revision 01.12.2026, DESIGN.md: "Tiefe durch gestufte Metallflächen und
    -- Haarfugen, nicht durch Rahmen"): small plates (fields, controls, slots, wells; radius under
    -- the popover's 9) draw no ring at rest. Their ring shows only when it says something: a
    -- colour other than the neutral hairlines (quality, debuff type, focus gold) or the hover edge.
    -- Windows, cards and popovers keep their edge; keepRing keeps any ring.
    local quiet = radius < (self.radius and self.radius.popover or 9) and not opts.keepRing
    if look and look.corners == "square" then radius = 0
    elseif look and look.corners == "soft" and radius > 5 then radius = 5 end
    local ringOpt = opts.ring
    if look and not look.rings and not opts.keepRing then ringOpt = false end
    local shape = self.shape[radius]
    local p = setmetatable({ owner = owner, quiet = quiet, ringOn = true }, Plate)

    if opts.shadow then
        local s = owner:CreateTexture(nil, layer, nil, SUB.shadow + base)
        sliced(s, self.shadow.file, self.shadow.margin)
        if opts.shadow == "soft" then
            -- A close, light shadow for small bars over the bright world (tested 01.12.2026: the
            -- full shadow read as a dark box around the breath bar).
            s:SetVertexColor(0, 0, 0, 0.4)
            s:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset - 5, -inset + 2)
            s:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset + 5, inset - 6)
        else
            s:SetVertexColor(0, 0, 0, 0.75)
            s:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset - 14, -inset + 6)
            s:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset + 14, inset - 18)
        end
        p.shadow = s
    end

    local fill = owner:CreateTexture(nil, layer, nil, SUB.fill + base)
    if shape then sliced(fill, shape.fill, shape.margin) else fill:SetTexture(self.bar) end
    fill:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset, -inset)
    fill:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset, inset)
    p.fill = fill
    p:SetFill(opts.grad or opts.fill or self.color.comb, opts.alpha)

    if ringOpt ~= false then
        if shape then
            local ring = owner:CreateTexture(nil, layer, nil, SUB.ring + base)
            sliced(ring, shape.ring, shape.margin)
            ring:SetAllPoints(fill)
            p.ring = { ring }
        else
            p.ring = lineRing(owner, fill, layer, SUB.ring + base)
        end
        p:SetRing(ringOpt or self.color.hairStrong)
    end

    if opts.lit then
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
    -- Global surface opacity (Media/Look.lua) scales every fill.
    local k = Theme.look and Theme.look.alpha or 1
    if k < 1 then
        local base = alpha or (type(fill[1]) == "table" and (fill[1][4] or 1)) or fill[4] or 1
        alpha = base * k
    end
    if type(fill[1]) == "table" then
        tex:SetVertexColor(1, 1, 1, 1)
        -- The plate keeps its two colour objects here too (performance review 03.12.2026).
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
        -- Flat colour: the plate keeps its own two colour objects (review 30.11.2026: two new
        -- CreateColor per hover on every button).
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

local NEUTRAL
function Plate:SetRing(color, alpha)
    if not self.ring then return end
    if self.quiet then
        local C = Theme.color
        NEUTRAL = NEUTRAL or { [C.hair] = true, [C.hairStrong] = true, [C.ctlEdge] = true }
        local on = not NEUTRAL[color]
        if on ~= self.ringOn then
            self.ringOn = on
            local shown = on and (self.fill == nil or self.fill:IsShown())
            for _, t in ipairs(self.ring) do t:SetShown(shown) end
        end
    end
    for _, t in ipairs(self.ring) do t:SetVertexColor(color[1], color[2], color[3], alpha or color[4] or 1) end
end

local PARTS = { "shadow", "fill", "lit" }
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
