local _, ns = ...

-- Tooltips in the Borometer style (wish 30.11.2026: "auch im Borometer-Stil skinnen"; before only
-- Blizzard's frame was tinted). Blizzard re-applies the NineSlice layout in
-- SharedTooltip_SetBackdropStyle on every show; a post-hook hides it and lays a Borometer card
-- under the tooltip (DESIGN.md, Tooltips: surf-tip gradient, gold light edge, floating cool ring).
-- Blizzard's border colour carries meaning on items (quality): its SetBorderColor is mirrored on
-- our ring; the neutral white border becomes the cool ring. Fonts: Blizzard's tooltip font objects
-- take Borometer's faces at their own size. Tooltip contents (which can be secret) are never read.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local plates = setmetatable({}, { __mode = "k" })

local function ring(tooltip, r, g, b)
    local p = plates[tooltip]
    if not p then return end
    if r == nil or (issecretvalue and issecretvalue(r)) or (r > 0.95 and g > 0.95 and b > 0.95) then
        p:SetRing(C.ctlEdge)
    else
        p:SetRing({ r, g, b, 1 })
    end
end

local function style(tooltip)
    local nine = tooltip and tooltip.NineSlice
    if not Skin.IsWidget(tooltip) or not Skin.IsWidget(nine) then return end
    nine:SetAlpha(0)
    if plates[tooltip] then return end
    plates[tooltip] = Theme:Plate(tooltip, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.ctlEdge,
        lit = true, keepRing = true, alpha = 0.97 })
    if type(nine.SetBorderColor) == "function" then
        hooksecurefunc(nine, "SetBorderColor", function(_, r, g, b) ring(tooltip, r, g, b) end)
    end
end
Skin.StyleTooltip = style  -- other tooltips (SettingsTooltip, Skins/Settings.lua)

local FONTS = { GameTooltipHeaderText = "bodyBold", GameTooltipText = "body", GameTooltipTextSmall = "body" }
local function fonts()
    for name, face in pairs(FONTS) do
        local f = _G[name]
        if type(f) == "table" and type(f.GetFont) == "function" then
            local _, size, flags = f:GetFont()
            if size then f:SetFont(Theme[face] or Theme.body, size, flags or "") end
        end
    end
end

Skin:Register("Tooltips", nil, function()
    if type(SharedTooltip_SetBackdropStyle) == "function" then
        hooksecurefunc("SharedTooltip_SetBackdropStyle", function(tooltip) style(tooltip) end)
    end
    for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2",
        "EmbeddedItemTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2", "QuestScrollFrame.StoryTooltip" }) do
        style(_G[name])
    end
    fonts()
    local bar = GameTooltipStatusBar
    if Skin.IsWidget(bar) then
        bar:SetStatusBarTexture(Theme.bar)
        if Skin.Once(bar) then
            Theme:Plate(bar, { radius = Theme.radius.control, fill = C.well, ring = C.hair, inset = -1 })
        end
    end
end)
