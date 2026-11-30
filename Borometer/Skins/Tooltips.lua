local _, ns = ...

-- Tooltips: Blizzard re-applies the NineSlice layout and center color in
-- SharedTooltip_SetBackdropStyle every time a tooltip is shown, so the recolor is a post-hook.
-- Only colors change; tooltip contents (which can be secret) are never read.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local function recolor(tooltip)
    local nine = tooltip and tooltip.NineSlice
    if not Skin.IsWidget(nine) or type(nine.SetCenterColor) ~= "function" then return end
    -- DESIGN.md, Tooltips: surf-tip (#1a1108 -> #0a0603) with a floating cool ring. NineSlice takes
    -- one center color, so the middle of the gradient; the border art is tinted to the ring.
    local top, foot = Theme.grad.surfTip[1], Theme.grad.surfTip[2]
    nine:SetCenterColor((top[1] + foot[1]) / 2, (top[2] + foot[2]) / 2, (top[3] + foot[3]) / 2, 0.97)
    local ring = C.ctlEdge
    nine:SetBorderColor(ring[1], ring[2], ring[3], 0.55)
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
        Theme:Plate(bar, { fill = C.well, ring = false, inset = -1 })
    end
end)
