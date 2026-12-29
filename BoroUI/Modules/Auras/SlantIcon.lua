local _, ns = ...

-- The slanted shape of a buff or debuff symbol (design "Plakat"): the pictures of the slanted action buttons.
-- Sizes come from the settings; the size of the real button is never read, it can be secret (hidden from addons).
local SI = {}
ns.SlantIcon = SI
local AS, Theme = ns.ActionButtonSkin, ns.Theme
local LEAN, CROP = AS.LEAN, 0.08

-- How far the shape reaches past each side of a symbol: half a lean, so it is as wide as the square one.
function SI.Out(size) return size * LEAN / 2 end
-- How far a text at this corner or edge moves sideways to stay on the shape.
function SI.Shift(place, size) return SI.Out(size) * (ns.ActionTextSkin.LEANS[place] or 0) end

-- Lays a texture over the shape, `more` larger on every side.
function SI.Cover(t, b, size, more)
    local side = SI.Out(size) + more * (1 + LEAN)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", b, "TOPLEFT", -side, more)
    t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", side, -more)
end

-- Gives the symbol b its shape: slanted (on) or square again.
-- p: its parts { icon, plate, cooldown, glow }, the last two may be missing; ring: colour of the slanted edge.
function SI.Apply(b, p, size, on, ring, crop)
    local icon, x = p.icon, crop and CROP or 0
    if p.mask then icon:RemoveMaskTexture(p.mask) end  -- the game crops no masked texture
    -- The slanted symbol is wider than high: less of its height shows, so nothing is stretched.
    local y = on and 0.5 - (0.5 - x) / (1 + LEAN) or x
    ns.TexCoord(icon, x, 1 - x, y, 1 - y)
    if not on and not p.slab then return end  -- never was slanted
    local file = on and AS.Picture(b, "slant", size) or Theme.bar
    if not p.slab then
        p.slab = b:CreateTexture(nil, "BACKGROUND", nil, -4)  -- the edge: a block behind the symbol
        p.mask = b:CreateMaskTexture()                        -- a picture that cuts the symbol
        p.mask:SetAllPoints(icon)
    end
    p.plate:SetShown(not on)
    p.slab:SetShown(on)
    if p.glow then p.glow:SetTexture(file) end
    if p.cooldown then
        -- The slanted picture of the sweep carries its strength itself.
        p.cooldown:SetSwipeTexture(on and AS.Picture(b, "swipe", size) or file, 0, 0, 0, on and 1 or 0.6)
    end
    if on then
        SI.Cover(icon, b, size, -1)
        SI.Cover(p.slab, b, size, 0)
        p.slab:SetTexture(file)
        p.slab:SetVertexColor(ring[1], ring[2], ring[3], 1)
        p.mask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        icon:AddMaskTexture(p.mask)
    else
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", -1, 1)
    end
end
