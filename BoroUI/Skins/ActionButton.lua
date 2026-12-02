local _, ns = ...

-- The look of one action button (Blizzard_ActionBar, Forever 1.60.1; redesign 02.12.2026). The
-- buttons are protected and their bars are Edit Mode systems, so, like the micro menu
-- (Skins/MicroMenu.lua): no field in a button's or bar's table, no hooksecurefunc, no HookScript,
-- no SetScript, no call of one of Blizzard's Lua methods. BoroUI only adds textures to the button
-- and calls widget methods on the button's own regions. What BoroUI remembers per button lives in
-- weak tables here.
-- The states come from the client itself, through the button's own state textures:
--   pointer   the highlight texture, a light wash over the symbol
--   pressed   the pushed texture, a gold wash (click and key; Blizzard sets the pushed state)
--   active    the checked texture (stance on, auto attack, toggled): a gold ring (Glut rule)
-- Blizzard re-sets the normal and pushed atlas in UpdateButtonArt (Mainline/ActionButtonOverrides);
-- alpha survives that, the pushed wash is set again in every pass (AS.Style is repeatable).
-- Untouched and visible: Blizzard's tint of the symbol (unusable, no mana), the red key binding
-- out of range, cooldown swipe, charges, proc glow (spell alert frames), flash, auto-cast marks,
-- the green border of equipped items, flyout arrows.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local AS = {}
ns.ActionButtonSkin = AS
AS.RING = "Interface\\AddOns\\BoroUI\\Media\\slotring.tga"
AS.FRAMES = { { "metal", "Metallkante" }, { "hair", "Feine Linie" }, { "none", "Ohne" } }
AS.EMPTY = { { "well", "Mulde" }, { "hidden", "Ausblenden" } }
-- Width of the edge around the symbol in screen pixels of the interface, per frame style.
local EDGE = { metal = 2, hair = 1, none = 0 }
local CROP = 0.08

local parts = setmetatable({}, { __mode = "k" })  -- button -> its BoroUI regions
local list = {}                                   -- styled buttons, in order
local grid = false                                -- a spell hangs on the pointer: every slot shows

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

-- Button units for `px` interface pixels: BoroUI's layout scales the buttons (SetScale), an edge
-- of two units would be little more than one pixel on a small bar.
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

-- Blizzard's frame art, quiet. Alpha survives the atlases UpdateButtonArt sets again.
local function quiet(b)
    Skin.Hide(b.SlotArt)
    Skin.Hide(b.SlotBackground)
    Skin.Hide(get(b, "GetNormalTexture"))
    -- Extra action button and zone ability carry the frame as NormalTexture only.
end

-- Geometry and state textures of one button, from the settings. Repeatable; out of combat.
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
    -- Pressed: gold wash. Blizzard puts its own pushed atlas back in UpdateButtonArt; the next
    -- pass makes it the wash again (vertex colour, blend mode and anchors stay in between).
    p.pushed = wash(b, "SetPushedTexture", "GetPushedTexture", C.gold, 0.38, over)
    -- Active: the gold ring over the edge.
    if type(b.SetCheckedTexture) == "function" then
        b:SetCheckedTexture(AS.RING)
        local t = get(b, "GetCheckedTexture")
        if t then
            if type(t.SetTextureSliceMargins) == "function" then
                t:SetTextureSliceMargins(10, 10, 10, 10)
                t:SetTextureSliceMode(Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0)
            end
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

-- Whether a slot shows its plate: always with a symbol, without one only as a well (setting) or
-- while a spell hangs on the pointer. Own regions only, so this also runs in combat.
local function showSlot(p)
    local o = cfg()
    local filled = p.icon == nil or p.icon:IsShown()
    local on = filled or o.empty ~= "hidden" or grid
    local rim = on and p.style ~= "none"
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

-- Styles a button (first call builds BoroUI's regions). Out of combat only: callers go through
-- ns.Combat:Defer.
function AS.Style(b)
    if not usable(b) then return end
    local p = parts[b] or build(b)
    apply(b, p)
    showSlot(p)
    return p
end

function AS.Parts(b) return parts[b] end
function AS.Buttons() return list end

-- The settings changed, or Blizzard laid its bars out again: every styled button once more.
function AS.Apply()
    ns.Combat:Defer(function()
        for i = 1, #list do
            local b = list[i]
            if usable(b) then ns.Debug.Guard("Skin:ActionButton", AS.Style, b) end
        end
    end)
end

-- Slots filled or emptied (events, one frame later): only BoroUI's own regions are shown or hidden.
function AS.Slots()
    for i = 1, #list do
        local p = parts[list[i]]
        if p then showSlot(p) end
    end
end
function AS.SetGrid(on)
    grid = on and true or false
    AS.Slots()
end
