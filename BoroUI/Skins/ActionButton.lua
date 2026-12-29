local _, ns = ...

-- The look of one action button: edge, well and state washes on Blizzard's own state textures.
-- Protected buttons: no field, hook or script on them; only own textures and widget calls on regions.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local AS = {}
ns.ActionButtonSkin = AS
AS.RING = "Interface\\AddOns\\BoroUI\\Media\\slotring.tga"
-- The shape: square, or cut at a slant (design "Plakat").
AS.SHAPES = { { "square", "Eckig" }, { "slant", "Schräg" } }
AS.LEAN = 0.15  -- how far a slanted side leans, in widths of the button (also in tools/gen-media.py)
local SLOT = "Interface\\AddOns\\BoroUI\\Media\\slot-"
AS.FRAMES = { { "metal", "Metall" }, { "hair", "Fein" }, { "sharp", "Scharf" }, { "none", "Ohne" } }
-- "ooc": empty slots show in combat only.
AS.EMPTY = { { "well", "Dunkles Feld" }, { "hidden", "Ausblenden" }, { "ooc", "Nur im Kampf" } }
-- Edge width in interface pixels, per frame style. "sharp": one black pixel, nothing else.
local EDGE = { metal = 2, hair = 1, sharp = 1, none = 0 }
local BLACK = { 0, 0, 0, 1 }
local CROP = 0.08

local parts = setmetatable({}, { __mode = "k" })  -- button -> its BoroUI regions
local list = {}                                   -- styled buttons, in order
local grid = false                                -- a spell hangs on the pointer: every slot shows
local fight = false                               -- in combat

local function cfg() return ns.Config:Get("actionbars") end
local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
AS.Usable = usable
local function isRegion(r) return usable(r) and type(r.SetAlpha) == "function" end

local function get(b, getter)
    local t = type(b[getter]) == "function" and b[getter](b)
    return isRegion(t) and t or nil
end

function AS.Slanted() return cfg().shape == "slant" end
-- One of the slanted pictures, in the size nearest to the button on the screen. size: nil = the button's width.
function AS.Picture(b, name, size)
    return ns.OwnFramesModule.RingArt.CapFile(b, SLOT .. name .. ".tga", size or b:GetWidth())
end
local picture = AS.Picture
-- How far the slanted picture reaches past each side of a button. So the shape is as wide as the button at
-- every height, and the gap between two buttons is the one of square buttons.
function AS.Out(b) return AS.Slanted() and b:GetWidth() * AS.LEAN / 2 or 0 end
-- Lays a texture over the whole shape, `more` larger on every side.
function AS.Cover(t, b, more)
    local out = AS.Out(b)
    more = more or 0
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", b, "TOPLEFT", -out - more, more)
    t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", out + more, -more)
end
-- What fills a button: a plain square or the slanted picture.
function AS.Fill(b) return AS.Slanted() and picture(b, "slant") or Theme.bar end
-- Puts the ring of the shape on a texture. Slices keep the square ring's corners at any size.
function AS.Ring(t, b)
    local slant = AS.Slanted()
    t:SetTexture(slant and picture(b, "slant-ring") or AS.RING)
    if type(t.SetTextureSliceMargins) ~= "function" then return end
    local m = slant and 0 or 10
    t:SetTextureSliceMargins(m, m, m, m)
    t:SetTextureSliceMode(Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0)
end

-- One of the client's state textures as BoroUI's flat wash over the symbol.
local function wash(b, setter, getter, color, alpha, anchor)
    if type(b[setter]) ~= "function" then return end
    b[setter](b, AS.Fill(b))
    local t = get(b, getter)
    if not t then return end
    ns.TexCoord(t, 0, 1, 0, 1)  -- Blizzard showed a cut-out of a large picture here
    t:SetDesaturated(false)
    t:SetVertexColor(color[1], color[2], color[3], 1)
    t:SetAlpha(alpha)
    t:SetBlendMode("ADD")
    t:ClearAllPoints()
    t:SetAllPoints(anchor)
    return t
end

-- Button units for `px` interface pixels (the buttons are scaled).
local function units(b, px)
    local own = type(b.GetEffectiveScale) == "function" and b:GetEffectiveScale()
    local ui = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
    if type(own) ~= "number" or type(ui) ~= "number" or own <= 0 then return px end
    return px * ui / own
end

local function build(b)
    local icon = isRegion(b.icon) and b.icon or (isRegion(b.Icon) and b.Icon) or nil
    local p = { icon = icon }
    -- The metal edge: a plate over the whole button, the symbol lies inside it.
    p.rim = Theme:Plate(b, { grad = Theme.grad.lift2, ring = C.hairStrong, keepRing = true, lit = true })
    -- The well: what an empty slot shows, and the dark ground under the symbol.
    p.well = b:CreateTexture(nil, "BACKGROUND", nil, -4)
    p.well:SetTexture(Theme.bar)
    p.well:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 1)
    -- A slight depth: shade falling in from the top edge, over the symbol.
    p.shade = b:CreateTexture(nil, "BORDER")
    p.shade:SetTexture(Theme.bar)
    p.shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.5))
    local anchor = icon or b
    p.well:SetAllPoints(anchor)
    p.shade:SetPoint("TOPLEFT", anchor, "TOPLEFT")
    p.shade:SetPoint("TOPRIGHT", anchor, "TOPRIGHT")
    parts[b] = p
    list[#list + 1] = b
    return p
end

-- Blizzard's frame art, quiet; alpha survives UpdateButtonArt.
local function quiet(b)
    Skin.Hide(b.SlotArt)
    Skin.Hide(b.SlotBackground)
    Skin.Hide(get(b, "GetNormalTexture"))
    -- Extra action button and zone ability carry the frame as NormalTexture only.
end

-- The dark sweep of a cooldown takes the shape of the button. Until the slant is chosen it stays the game's.
local function swipes(b, p, slant)
    if not slant and not p.swiped then return end
    p.swiped = slant
    local file = slant and picture(b, "swipe") or SLOT .. "swipe-flat.tga"
    for key, red in pairs({ cooldown = 0, Cooldown = 0, lossOfControlCooldown = 0.17 }) do
        local cd = b[key]
        if usable(cd) and type(cd.SetSwipeTexture) == "function" then cd:SetSwipeTexture(file, red, 0, 0, 1) end
    end
end

-- The parts of the slanted shape: a block behind the symbol as its edge, a mask (a picture that cuts
-- another texture) on the symbol.
local function slantParts(b, p)
    if not p.slab then
        p.slab = b:CreateTexture(nil, "BACKGROUND", nil, -5)
        p.mask = p.icon and b:CreateMaskTexture()
    end
    local ink = p.style == "sharp" and BLACK or C.ridge
    AS.Cover(p.slab, b)
    p.slab:SetTexture(AS.Fill(b))
    p.slab:SetVertexColor(ink[1], ink[2], ink[3], 1)
    if p.mask then
        p.mask:SetTexture(AS.Fill(b), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        p.mask:SetAllPoints(p.icon)
        p.icon:AddMaskTexture(p.mask)
    end
end

-- Geometry and state textures of one button. Repeatable; out of combat.
local function apply(b, p)
    local o = cfg()
    -- "free" was a look that is gone; who had it gets the plain one.
    if o.frame == "free" then o.frame = "sharp" end
    local style = EDGE[o.frame] and o.frame or "metal"
    local icon, slant = p.icon, AS.Slanted()
    quiet(b)
    if icon then
        -- Square symbol: the rounded mask off, the edges cropped.
        if isRegion(b.IconMask) and type(icon.RemoveMaskTexture) == "function" then icon:RemoveMaskTexture(b.IconMask) end
        if p.mask then icon:RemoveMaskTexture(p.mask) end  -- the game crops no masked texture
        local x = o.crop ~= false and CROP or 0
        -- The slanted symbol is wider than high: less of its height shows, so nothing is stretched.
        local y = slant and 0.5 - (0.5 - x) / (1 + AS.LEAN) or x
        ns.TexCoord(icon, x, 1 - x, y, 1 - y)
        local e = units(b, EDGE[style])
        icon:ClearAllPoints()
        local side = slant and e * (1 + AS.LEAN) - AS.Out(b) or e  -- the slanted edge stays e thick
        icon:SetPoint("TOPLEFT", b, "TOPLEFT", side, -e)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -side, e)
        -- The swipe covers the square symbol (Blizzard insets it for the rounded frame).
        local cd = usable(b.cooldown) and b.cooldown or (usable(b.Cooldown) and b.Cooldown) or nil
        if cd and type(cd.SetAllPoints) == "function" then
            cd:ClearAllPoints()
            cd:SetAllPoints(icon)
        end
    end
    p.shade:SetHeight(units(b, 3))
    if style == "metal" then
        p.rim:SetFill(Theme.grad.lift2)
        p.rim:SetRing(C.hairStrong)
    elseif style == "sharp" then
        p.rim:SetFill(BLACK)
        p.rim:SetRing(BLACK)
    else
        p.rim:SetFill(C.pitch)
        p.rim:SetRing(C.hairStrong)
    end
    if p.rim.lit then p.rim.lit:SetAlpha(style == "metal" and 1 or 0) end
    p.style = style
    if slant then slantParts(b, p) end
    p.well:SetTexture(AS.Fill(b))
    swipes(b, p, slant)
    -- One of the two edges is in use, the other hidden; showSlot looks at the new one again.
    local other = slant and p.rim or p.slab
    p.edge, p.rimOn = slant and p.slab or p.rim, nil
    if other then other:SetShown(false) end
    local over = icon or b
    -- Pointer: a light wash, shown by the client. Off: no highlight at all.
    local h = wash(b, "SetHighlightTexture", "GetHighlightTexture", C.inkHi, o.hover ~= false and 0.14 or 0, over)
    p.highlight = h
    -- Pressed: gold wash; Blizzard puts its atlas back, the next pass sets the wash again.
    p.pushed = wash(b, "SetPushedTexture", "GetPushedTexture", C.gold, 0.38, over)
    -- Active: the gold ring over the edge.
    if type(b.SetCheckedTexture) == "function" then
        b:SetCheckedTexture(AS.RING)
        local t = get(b, "GetCheckedTexture")
        if t then
            ns.TexCoord(t, 0, 1, 0, 1)
            AS.Ring(t, b)
            t:SetDesaturated(false)
            t:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
            t:SetAlpha(1)
            t:SetBlendMode("BLEND")
            AS.Cover(t, b)
            p.checked = t
        end
    end
end

-- Whether a slot shows its plate. Own regions only, so this also runs in combat.
local function showSlot(p)
    local o = cfg()
    local filled = p.icon == nil or p.icon:IsShown()
    -- A bar can have its own choice for empty slots.
    local mode = p.bar and p.bar.empty or o.empty
    local on = filled or grid or (mode ~= "hidden" and (mode ~= "ooc" or fight))
    local rim = on and p.style ~= "none"
    if p.rimOn ~= rim then
        p.rimOn = rim
        p.edge:SetShown(rim)
    end
    if p.wellOn ~= on then
        p.wellOn = on
        p.well:SetShown(on)
    end
    local shade = filled and p.edge ~= p.slab and p.style ~= "none" and p.style ~= "sharp"
    if p.shadeOn ~= shade then
        p.shadeOn = shade
        p.shade:SetShown(shade)
    end
end

-- Styles a button. Out of combat only: callers go through ns.Combat:Defer.
function AS.Style(b)
    if not usable(b) then return end
    local p = parts[b] or build(b)
    local AB = ns.ActionBarsModule
    p.bar = AB and AB.BarOf(b) or nil
    apply(b, p)
    showSlot(p)
    return p
end

function AS.Parts(b) return parts[b] end
function AS.Buttons() return list end

-- Every styled button once more (settings or layout changed).
function AS.Apply()
    ns.Combat:Defer(function()
        for i = 1, #list do
            local b = list[i]
            if usable(b) then ns.Debug.Guard("Skin:ActionButton", AS.Style, b) end
        end
    end)
end

-- Slots filled or emptied: only BoroUI's own regions are shown or hidden.
function AS.Slots()
    for i = 1, #list do
        local p = parts[list[i]]
        if p then showSlot(p) end
    end
end
-- Combat began or ended: slots set to "in combat only" follow.
function AS.SetFight(on)
    fight = on and true or false
    AS.Slots()
end
function AS.SetGrid(on)
    grid = on and true or false
    AS.Slots()
end
