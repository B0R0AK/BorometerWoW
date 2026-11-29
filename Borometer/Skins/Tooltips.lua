local _, ns = ...

-- Tooltips: Blizzard re-applies the NineSlice layout and center color in
-- SharedTooltip_SetBackdropStyle every time a tooltip is shown, so the recolor is a post-hook.
-- Only colors change; tooltip contents (which can be secret) are never read.
local Skin = ns.Skin
local C = ns.Theme.color

local function recolor(tooltip)
    local nine = tooltip and tooltip.NineSlice
    if not Skin.IsWidget(nine) or type(nine.SetCenterColor) ~= "function" then return end
    local bg, edge = C.comb, C.ridge
    nine:SetCenterColor(bg[1], bg[2], bg[3], 0.95)
    nine:SetBorderColor(edge[1], edge[2], edge[3], 1)
end

Skin:Register("Tooltips", nil, function()
    if type(SharedTooltip_SetBackdropStyle) == "function" then
        hooksecurefunc("SharedTooltip_SetBackdropStyle", recolor)
    end
    for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2",
        "EmbeddedItemTooltip" }) do
        recolor(_G[name])
    end
    local bar = GameTooltipStatusBar
    if Skin.IsWidget(bar) then
        bar:SetStatusBarTexture(ns.Theme.bar)
        Skin.Box(bar, bar, C.pitch, 0.8, -1)
    end
end)
