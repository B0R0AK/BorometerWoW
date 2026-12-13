local _, ns = ...

-- Round map and rounded square: their own mask, edge textures (fill, ring) and, round, a disc
-- as the card with head band and foot bar as plates of their own.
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

-- Builds the textures under the map and the disc.
function A.Build(M)
    if M.art then return end
    local owner = M.back or M.border
    M.art = {
        edgeFill = tex(M.border, -4), edgeRing = tex(M.border, -3),
        discFill = tex(owner, -7), discRing = tex(owner, -6),
    }
end

-- Plates of head band and foot bar on the round card, made when first wanted.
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
    -- One pixel outside the map, in the map's units.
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
    -- Band plates span the band and the rim around it.
    for key, frame in pairs({ headCard = M.head, footCard = M.foot }) do
        local p = art[key]
        if p and frame then
            p:Box(frame, -rim, rim, rim, -rim)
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

-- Paints the shape's art; true when it stands in for the edge plate (round: the card too).
function A.Paint(M, surf, alpha, ring)
    local art = M.art
    if not art then return false end
    local s = A.Of()
    local round = A.Round()
    -- Map edge: pitch and hairline.
    art.edgeFill:SetShown(s ~= nil and surf ~= "none")
    art.edgeRing:SetShown(s ~= nil)
    if s then
        art.edgeFill:SetTexture(s.fill)
        art.edgeRing:SetTexture(s.ring)
        tint(art.edgeFill, C.pitch, 1)
        -- Ring look: a fine gold line around the map.
        local w = ns.MinimapLook.Ring() and C.gold or C.wellDeep
        art.edgeRing:SetVertexColor(w[1], w[2], w[3], ns.MinimapLook.Ring() and 0.6 or (w[4] or 1))
    end
    -- Round card: disc and band plates.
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
        -- Ring look: the zone's field always has its plate.
        local field = key == "headCard" and ns.MinimapLook.Ring()
        local p = (disc or field) and bandPlate(M, key, frame) or art[key]
        if p then
            local on = (disc or field) and frame ~= nil and not (key == "headCard" and ns.MinimapLook.OnMap())
            p:SetShown(on)
            if on then
                if surf == "glass" and not field then p:SetFill(C.pitch, 0.4 * alpha) else p:SetFill(Theme.grad.lift1, alpha) end
                p:SetRing(ring)
                if p.lit then p.lit:SetShown(surf == "card") end
            end
        end
    end
    return s ~= nil
end
