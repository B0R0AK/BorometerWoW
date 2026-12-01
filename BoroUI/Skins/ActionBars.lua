local _, ns = ...

-- Action bars (Blizzard_ActionBar, Forever 1.60.1). The buttons are secure: only their look
-- changes, never position, size, visibility or scripts, and only out of combat (the skin registry
-- defers skins to the end of combat). Layout stays with Edit Mode. Same approach as Masque/ElvUI.
-- Blizzard re-sets the frame atlases in UpdateButtonArt; alpha on those textures survives that.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

-- ActionButtonUtil.ActionBarButtonNames (Shared/ActionButtonUtil.lua) plus stance and pet bar.
local BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarLeftButton",
    "MultiBarRightButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button", "StanceButton",
    "PetActionButton" }

local styled = {}
local function styleButton(b)
    if not Skin.Once(b) then return end
    -- Frame art: slot, background, the rounded frame and its pushed variant.
    Skin.Hide(b.SlotArt)
    Skin.Hide(b.SlotBackground)
    Skin.Hide(b:GetNormalTexture())
    Skin.Hide(b:GetHighlightTexture())
    -- Pressed (click or key): the button's own pushed texture becomes a gold wash; the client
    -- shows it by itself on a click, and Blizzard sets the pushed state on a key press
    -- (tested 30.11.2026: hiding it left no feedback at all). Blizzard re-sets the pushed atlas in
    -- UpdateButtonArt; the hook turns it into the wash again (in combat only colour and alpha are
    -- touched, no new texture is set on the protected button).
    local busy = false
    local function pressed(self)
        if busy then return end
        busy = true
        if not InCombatLockdown() then self:SetPushedTexture(Theme.bar) end
        local t = self:GetPushedTexture()
        if Skin.IsWidget(t) then
            local g = C.gold
            t:SetDesaturated(true)
            t:SetVertexColor(g[1], g[2], g[3], 1)
            t:SetAlpha(0.35)
            t:SetBlendMode("ADD")
            if not InCombatLockdown() then
                t:ClearAllPoints()
                t:SetAllPoints(b.icon or self)
            end
        end
        busy = false
    end
    for _, method in ipairs({ "SetPushedAtlas", "SetPushedTexture" }) do
        if type(b[method]) == "function" then hooksecurefunc(b, method, pressed) end
    end
    pressed(b)
    -- Square icon: the rounded mask off, edges cropped.
    local icon = b.icon
    if Skin.IsWidget(icon) then
        if Skin.IsWidget(b.IconMask) and icon.RemoveMaskTexture then icon:RemoveMaskTexture(b.IconMask) end
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    -- A square mark with a cool hairline; gold under the pointer (hover = the one gold edge).
    local plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
    -- Hover in the bright control edge; gold stays for the active state (Glut rule; review 30.11.2026).
    b:HookScript("OnEnter", function() plate:SetRing(C.ctlEdgeHi) end)
    b:HookScript("OnLeave", function() plate:SetRing(C.hairStrong) end)
    -- Active (stance, auto attack, toggled): Blizzard's checked frame, tinted gold.
    Skin.Tint(b:GetCheckedTexture(), C.gold, true)
    styled[#styled + 1] = b
    Skin.ActionText(b)
    -- Blizzard re-anchors and shows the key binding in UpdateHotkeys (a mixin method, there is no
    -- global function): place and switch it again after every call (review 30.11.2026).
    if type(b.UpdateHotkeys) == "function" then
        hooksecurefunc(b, "UpdateHotkeys", function(self) Skin.ActionText(self) end)
    end
end

-- Key binding, count and macro name: light bold type with a black outline, so it reads on bright
-- icons too (tested 30.11.2026: small smoke-grey text without outline vanished on the icons).
-- Sizes from the action bar settings. Blizzard tints the key binding red when out of range; the
-- tint is a vertex colour on top of ours and stays.
function Skin.ActionText(b)
    local o = ns.Config:Get("actionbars")
    local key, count, name = b.HotKey, b.Count, b.Name
    local text = b.TextOverlayContainer
    if Skin.IsWidget(text) then
        key = Skin.IsWidget(text.HotKey) and text.HotKey or key
        count = Skin.IsWidget(text.Count) and text.Count or count
    end
    if Skin.IsWidget(key) and type(key.SetFont) == "function" then
        key:SetFont(Theme.bodyBold, o.hotkeySize or 12, Theme:Flags("OUTLINE"))
        key:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
        key:SetShadowColor(0, 0, 0, 1)
        key:SetShadowOffset(1, -1)
        key:ClearAllPoints()
        key:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -3)
        key:SetJustifyH("RIGHT")
        key:SetShown(o.showHotkey ~= false)
    end
    if Skin.IsWidget(count) and type(count.SetFont) == "function" then
        count:SetFont(Theme.display, o.countSize or 14, Theme:Flags("OUTLINE"))
        count:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
    end
    if Skin.IsWidget(name) and type(name.SetFont) == "function" then
        name:SetFont(Theme.body, 10, Theme:Flags("OUTLINE"))
        name:SetTextColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3])
        name:SetShown(o.showMacroName ~= false)
    end
end

function Skin.ApplyActionText()
    -- The buttons are protected: their regions are touched out of combat only (rule 3).
    ns.Combat:Defer(function()
        for _, b in ipairs(styled) do Skin.ActionText(b) end
    end)
end

Skin:Register("ActionBars", "Blizzard_ActionBar", function()
    for _, prefix in ipairs(BARS) do
        for i = 1, 12 do
            local b = _G[prefix .. i]
            if Skin.IsWidget(b) then styleButton(b) end
        end
    end
    -- The main bar's frame art (Edit Mode can also hide it per bar).
    if Skin.IsWidget(MainActionBar) then Skin.Hide(MainActionBar.BorderArt) end
end)
