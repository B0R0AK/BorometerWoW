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
AS.FRAMES = { { "metal", "Metallkante" }, { "hair", "Feine Linie" }, { "none", "Ohne" }, { "free", "Frei" } }
-- "ooc": empty slots show in combat only.
AS.EMPTY = { { "well", "Dunkles Feld" }, { "hidden", "Ausblenden" }, { "ooc", "Nur im Kampf" } }
-- Edge width in interface pixels, per frame style. "free": round corners, no plate, a soft shadow.
local EDGE = { metal = 2, hair = 1, none = 0, free = 1 }
local ROUND = Theme.minimapShape.rounded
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

-- One of the client's state textures as BoroUI's flat wash over the symbol.
local function wash(b, setter, getter, color, alpha, anchor)
    if type(b[setter]) ~= "function" then return end
    b[setter](b, Theme.bar)
    local t = get(b, getter)
    if not t then return end
    t:SetDesaturated(false)
    t:SetVertexColor(color[1], color[2], color[3], 1)
    t:SetAlpha(alpha)
    t:SetBlendMode("ADD")
    t:ClearAllPoints()
    t:SetAllPoints(anchor)
    return t
end

-- A gold ring that fits the edge style: round corners for "free", else the square ring.
function AS.Ring(t)
    local free = cfg().frame == "free"
    t:SetTexture(free and ROUND.ring or AS.RING)
    if type(t.SetTextureSliceMargins) == "function" then
        local m = free and 0 or 10
        t:SetTextureSliceMargins(m, m, m, m)
        t:SetTextureSliceMode(Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0)
    end
end

-- Cuts a region to round corners, or gives it its corners back.
local function cut(p, region, on)
    if not region or type(region.AddMaskTexture) ~= "function" then return end
    p.cut = p.cut or {}
    if p.cut[region] == on then return end
    p.cut[region] = on
    if on then region:AddMaskTexture(p.mask) else region:RemoveMaskTexture(p.mask) end
end

-- The parts only "free" needs: mask, dark ground and shadow. Built on first use.
local function freeParts(b, p)
    if p.mask then return end
    p.mask = b:CreateMaskTexture()
    p.mask:SetTexture(ROUND.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    p.mask:SetAllPoints(p.icon or b)
    p.back = b:CreateTexture(nil, "BACKGROUND", nil, -5)
    p.back:SetTexture(ROUND.fill)
    p.back:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 1)
    p.back:SetAllPoints(b)
    p.drop = b:CreateTexture(nil, "BACKGROUND", nil, -6)
    p.drop:SetTexture(ROUND.fill)
    p.drop:SetVertexColor(0, 0, 0, 0.45)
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

-- Geometry and state textures of one button. Repeatable; out of combat.
local function apply(b, p)
    local o = cfg()
    local style = EDGE[o.frame] and o.frame or "metal"
    local icon = p.icon
    quiet(b)
    if icon then
        -- Square symbol: the rounded mask off, the edges cropped.
        if isRegion(b.IconMask) and type(icon.RemoveMaskTexture) == "function" then icon:RemoveMaskTexture(b.IconMask) end
        if o.crop ~= false then icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP) else icon:SetTexCoord(0, 1, 0, 1) end
        local e = units(b, EDGE[style])
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", b, "TOPLEFT", e, -e)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -e, e)
        -- The swipe covers the square symbol (Blizzard insets it for the rounded frame).
        local cd = usable(b.cooldown) and b.cooldown or (usable(b.Cooldown) and b.Cooldown) or nil
        if cd and type(cd.SetAllPoints) == "function" then
            cd:ClearAllPoints()
            cd:SetAllPoints(icon)
        end
    end
    p.shade:SetHeight(units(b, 3))
    local free = style == "free"
    if free then
        freeParts(b, p)
        local d = units(b, 2)
        p.drop:ClearAllPoints()
        p.drop:SetPoint("TOPLEFT", b, "TOPLEFT", -d / 2, -d)
        p.drop:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", d / 2, -d)
    end
    -- The swipe of the cooldown takes the round shape too; the plain one comes back with the corners.
    local swipe = icon and (usable(b.cooldown) and b.cooldown or (usable(b.Cooldown) and b.Cooldown)) or nil
    if swipe and type(swipe.SetSwipeTexture) == "function" and (free or p.swipe) then
        swipe:SetSwipeTexture(free and ROUND.mask or Theme.bar)
        swipe:SetSwipeColor(0, 0, 0, 0.64)
        p.swipe = free
    end
    if style == "metal" then
        p.rim:SetFill(Theme.grad.lift2)
        p.rim:SetRing(C.hairStrong)
    else
        p.rim:SetFill(C.pitch)
        p.rim:SetRing(C.hairStrong)
    end
    if p.rim.lit then p.rim.lit:SetAlpha(style == "metal" and 1 or 0) end
    p.style = style
    local over = icon or b
    -- Pointer: a light wash, shown by the client. Off: no highlight at all.
    local h = wash(b, "SetHighlightTexture", "GetHighlightTexture", C.inkHi, o.hover ~= false and 0.14 or 0, over)
    p.highlight = h
    -- Pressed: gold wash; Blizzard puts its atlas back, the next pass sets the wash again.
    p.pushed = wash(b, "SetPushedTexture", "GetPushedTexture", C.gold, 0.38, over)
    if p.mask then
        for _, r in ipairs({ icon or false, p.well, p.shade, h or false, p.pushed or false }) do cut(p, r or nil, free) end
    end
    -- Active: the gold ring over the edge.
    if type(b.SetCheckedTexture) == "function" then
        b:SetCheckedTexture(AS.RING)
        local t = get(b, "GetCheckedTexture")
        if t then
            AS.Ring(t)
            t:SetDesaturated(false)
            t:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
            t:SetAlpha(1)
            t:SetBlendMode("BLEND")
            t:ClearAllPoints()
            t:SetAllPoints(b)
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
    local free = p.style == "free"
    local rim = on and p.style ~= "none" and not free
    if p.back and p.backOn ~= (on and free) then
        p.backOn = on and free
        p.back:SetShown(p.backOn)
        p.drop:SetShown(p.backOn)
    end
    if p.rimOn ~= rim then
        p.rimOn = rim
        p.rim:SetShown(rim)
    end
    if p.wellOn ~= on then
        p.wellOn = on
        p.well:SetShown(on)
    end
    local shade = filled and p.style ~= "none"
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
