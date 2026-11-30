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

local function styleButton(b)
    if not Skin.Once(b) then return end
    -- Frame art: slot, background, the rounded frame and its pushed variant.
    Skin.Hide(b.SlotArt)
    Skin.Hide(b.SlotBackground)
    Skin.Hide(b:GetNormalTexture())
    Skin.Hide(b:GetPushedTexture())
    Skin.Hide(b:GetHighlightTexture())
    -- Square icon: the rounded mask off, edges cropped.
    local icon = b.icon
    if Skin.IsWidget(icon) then
        if Skin.IsWidget(b.IconMask) and icon.RemoveMaskTexture then icon:RemoveMaskTexture(b.IconMask) end
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    -- A square mark with a cool hairline; gold under the pointer (hover = the one gold edge).
    local plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
    b:HookScript("OnEnter", function() plate:SetRing(C.gold) end)
    b:HookScript("OnLeave", function() plate:SetRing(C.hairStrong) end)
    -- Active (stance, auto attack, toggled): Blizzard's checked frame, tinted gold.
    Skin.Tint(b:GetCheckedTexture(), C.gold, true)
    local text = b.TextOverlayContainer
    if Skin.IsWidget(b.HotKey) then Skin.Font(b.HotKey, "hint", C.dim) end
    if Skin.IsWidget(b.Count) then Skin.Font(b.Count, "value", C.inkHi) end
    if Skin.IsWidget(b.Name) then Skin.Font(b.Name, "hint", C.inkSoft) end
    if Skin.IsWidget(text) then
        if Skin.IsWidget(text.HotKey) then Skin.Font(text.HotKey, "hint", C.dim) end
        if Skin.IsWidget(text.Count) then Skin.Font(text.Count, "value", C.inkHi) end
    end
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
