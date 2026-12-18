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
    return o.square and Theme:MapShape(o.shape, Minimap:GetWidth(), Minimap:GetHeight()) or nil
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
        edgeFill = tex(M.border, -4), edgeRing = tex(M.border, -3), arc = tex(M.border, -2),
        tickL = tex(M.border, -2), tickR = tex(M.border, -2),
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

-- Ring look without a plate: an arc on the circle's lower edge in colour c, or none.
A.ARC = 0.14
function A.Arc(M, c)
    local arc = M.art and M.art.arc
    if not arc then return end
    local s = A.Of()
    arc:SetShown(c ~= nil and s ~= nil)
    if c and s then
        arc:SetTexture(s.ring)
        arc:SetVertexColor(c[1], c[2], c[3], 1)
    end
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
    -- The arc is the lowest seventh of the ring.
    local high = ((M.border:GetHeight() or 0) - 2 * d) * A.ARC
    art.arc:ClearAllPoints()
    art.arc:SetPoint("TOPLEFT", M.border, "BOTTOMLEFT", d, d + math.max(1, high))
    art.arc:SetPoint("BOTTOMRIGHT", M.border, "BOTTOMRIGHT", -d, d)
    art.arc:SetTexCoord(0, 1, 1 - A.ARC, 1)
    -- Two short marks on the ring, west and east.
    local long = math.max(1, (rim - 5) / k)
    for t, side in pairs({ [art.tickL] = "LEFT", [art.tickR] = "RIGHT" }) do
        t:ClearAllPoints()
        t:SetSize(long, 1)
        t:SetPoint(side, M.border, side, side == "LEFT" and 2.5 / k or -2.5 / k, 0)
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
        local line = ns.MinimapLook.RingPlate() and (cfg().ringLine or "gold") or "fine"
        local g = C.gold
        if line == "class" then
            local _, class = UnitClass("player")
            local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            if cc then g = { cc.r, cc.g, cc.b } end
        end
        if line == "gold" or line == "class" then
            -- A light edge around the map, bright on top and faint below.
            art.edgeRing:SetVertexColor(1, 1, 1, 1)
            art.edgeRing:SetGradient("VERTICAL", CreateColor(g[1], g[2], g[3], 0.2), CreateColor(g[1], g[2], g[3], 0.9))
        else
            tint(art.edgeRing, C.wellDeep, line == "off" and 0 or (C.wellDeep[4] or 1))
        end
    end
    local ticks = ns.MinimapLook.RingPlate() and cfg().ringTicks ~= false and ns.MinimapLook.Rim() >= 7
    for _, t in ipairs({ art.tickL, art.tickR }) do
        t:SetShown(ticks)
        t:SetTexture(Theme.bar)
        t:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 0.6)
    end
    -- Round card: disc and band plates.
    local disc = round and (surf == "card" or surf == "glass")
    art.discFill:SetShown(disc)
    art.discRing:SetShown(disc)
    if disc then
        art.discFill:SetTexture(s.fill)
        art.discRing:SetTexture(s.ring)
        if surf == "glass" then
            tint(art.discFill, C.pitch, 0.4 * alpha)
        else
            -- The wide ring is a shade lighter, like a button.
            gradient(art.discFill, ns.MinimapLook.RingPlate() and Theme.grad.lift2 or Theme.grad.lift1, alpha)
        end
        art.discRing:SetVertexColor(ring[1], ring[2], ring[3], ring[4] or 1)
    end
    for key, frame in pairs({ headCard = M.head, footCard = M.foot }) do
        -- Ring look: the zone's field always has its plate.
        local ringHead = key == "headCard" and ns.MinimapLook.Ring()
        local field = ringHead and ns.MinimapLook.RingPlate()
        local p = (disc or field) and bandPlate(M, key, frame) or art[key]
        if p then
            local on = (disc or field) and frame ~= nil and not (key == "headCard" and ns.MinimapLook.OnMap())
                and not (ringHead and not field)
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
