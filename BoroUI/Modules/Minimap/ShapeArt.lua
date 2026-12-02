local _, ns = ...

-- The round map and the rounded square (Paket 3, 02.12.2026). Both cut the square map with their
-- own mask (Theme.minimapShape, tools/gen-masks.py). The map's edge cannot be a nine-slice plate
-- here: its corners grow with the map. So the pitch under the map and the dark hairline around it
-- are the shape's own textures (`fill`, `ring`), one pixel outside the map like the plate of the
-- square shapes (Look.Anchor).
-- The round map also gets its own card: a round disc (the map plus the rim, lift-1 or glass, the
-- ring of the setting) instead of the rectangle, and the head band and the foot bar each as their
-- own plate, standing a little apart over and under the circle (Look.BandGap). The rounded square
-- keeps the rectangular card; its corners are rounder than the card's, the rim shows there.
local A = {}
ns.MinimapShapeArt = A
local Theme = ns.Theme
local C = Theme.color

local function cfg() return ns.Config:Get("minimap") end
local function shape()
    local o = cfg()
    return o.square and Theme.minimapShape[o.shape] or nil
end

-- The shape's art (fill and ring) or nil for the plain rectangle.
function A.Of()
    local s = shape()
    if s and s.fill and s.ring then return s end
    return nil
end
function A.Round()
    local s = shape()
    return s ~= nil and s.round == true
end

local function tex(owner, sub)
    local t = owner:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:Hide()
    return t
end

-- Textures under the map (on the rim, like the edge plate: sublevels of base 3) and the disc of
-- the round card (on the card's owner, the head band or the rim: under the map like the card).
function A.Build(M)
    if M.art then return end
    local owner = M.head or M.border
    M.art = {
        edgeFill = tex(M.border, -4), edgeRing = tex(M.border, -3),
        discFill = tex(owner, -7), discRing = tex(owner, -6),
    }
end

-- The plates of head band and foot bar on the round card (lift-1 with the light edge, like the
-- card); made when first wanted.
local function bandPlate(M, key, frame)
    if not frame then return nil end
    if not M.art[key] then
        M.art[key] = Theme:Plate(frame, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hair,
            keepRing = true, lit = true })
    end
    return M.art[key]
end

function A.Anchor(M, rim, k)
    local art = M.art
    if not art then return end
    -- One pixel outside the map, in the map's units (the rim is in its parent's).
    local d = (rim - 1) / k
    for _, t in ipairs({ art.edgeFill, art.edgeRing }) do
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", M.border, "TOPLEFT", d, -d)
        t:SetPoint("BOTTOMRIGHT", M.border, "BOTTOMRIGHT", -d, d)
    end
    for _, t in ipairs({ art.discFill, art.discRing }) do
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", M.border, "TOPLEFT", 0, 0)
        t:SetPoint("BOTTOMRIGHT", M.border, "BOTTOMRIGHT", 0, 0)
    end
    -- The band plates span the band and the rim around it.
    for key, frame in pairs({ headCard = M.head, footCard = M.foot }) do
        local p = art[key]
        if p and frame then
            p.fill:ClearAllPoints()
            p.fill:SetPoint("TOPLEFT", frame, "TOPLEFT", -rim, rim)
            p.fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", rim, -rim)
        end
    end
end

local flat
local function tint(t, c, a)
    flat = flat or CreateColor(0, 0, 0, 0)
    flat.r, flat.g, flat.b, flat.a = c[1], c[2], c[3], a
    t:SetVertexColor(1, 1, 1, 1)
    t:SetGradient("VERTICAL", flat, flat)
end
local function gradient(t, g, a)
    local top, bottom = g[1], g[2]
    t:SetVertexColor(1, 1, 1, 1)
    t:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], a), CreateColor(top[1], top[2], top[3], a))
end

-- Paints the shape's art for the surface `surf` with opacity `alpha` and ring colour `ring`.
-- Returns true when the art stands in for the edge plate (and, round, for the card).
function A.Paint(M, surf, alpha, ring)
    local art = M.art
    if not art then return false end
    local s = A.Of()
    local round = A.Round()
    -- The map's edge: pitch under the map (not with "none") and the dark hairline.
    art.edgeFill:SetShown(s ~= nil and surf ~= "none")
    art.edgeRing:SetShown(s ~= nil)
    if s then
        art.edgeFill:SetTexture(s.fill)
        art.edgeRing:SetTexture(s.ring)
        tint(art.edgeFill, C.pitch, 1)
        local w = C.wellDeep
        art.edgeRing:SetVertexColor(w[1], w[2], w[3], w[4] or 1)
    end
    -- The round card: disc and band plates.
    local disc = round and (surf == "card" or surf == "glass")
    art.discFill:SetShown(disc)
    art.discRing:SetShown(disc)
    if disc then
        art.discFill:SetTexture(s.fill)
        art.discRing:SetTexture(s.ring)
        if surf == "glass" then tint(art.discFill, C.pitch, 0.4 * alpha) else gradient(art.discFill, Theme.grad.lift1, alpha) end
        art.discRing:SetVertexColor(ring[1], ring[2], ring[3], ring[4] or 1)
    end
    for key, frame in pairs({ headCard = M.head, footCard = M.foot }) do
        local p = disc and bandPlate(M, key, frame) or art[key]
        if p then
            local on = disc and frame ~= nil
            p:SetShown(on)
            if on then
                if surf == "glass" then p:SetFill(C.pitch, 0.4 * alpha) else p:SetFill(Theme.grad.lift1, alpha) end
                p:SetRing(ring)
                if p.lit then p.lit:SetShown(surf == "card") end
            end
        end
    end
    return s ~= nil
end
