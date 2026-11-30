local _, ns = ...

-- Micro menu (Blizzard_MicroMenu, Forever 1.60.1: MicroMenu inside MicroMenuContainer, an Edit
-- Mode system that stays where Blizzard puts it). Each button becomes a forged plate with the
-- hover of Skin.Hover; while its window is open (SetPushed) it is the active choice: surf-on
-- plate with the cool ring. The icon (NormalTexture) and the notification dot stay Blizzard's.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local function styleButton(button)
    if not Skin.Once(button) then return end
    Skin.Hide(button.Background)
    Skin.Hide(button.PushedBackground)
    Skin.Hide(button:GetHighlightTexture())
    local plate = Theme:Plate(button, { radius = Theme.radius.control, grad = Theme.grad.lift2,
        ring = C.ctlEdge, lit = true, inset = 1 })
    local on = Theme:Plate(button, { radius = Theme.radius.control, grad = Theme.grad.surfOn,
        ring = C.gold, inset = 1, base = 1 })
    on:SetShown(false)
    Skin.Hover(button, plate)
    if type(button.SetPushed) == "function" then
        hooksecurefunc(button, "SetPushed", function() on:SetShown(true) end)
    end
    if type(button.SetNormal) == "function" then
        hooksecurefunc(button, "SetNormal", function() on:SetShown(false) end)
    end
end

Skin:Register("MicroMenu", "Blizzard_MicroMenu", function()
    local menu = MicroMenu
    if not Skin.IsWidget(menu) then return end
    -- The action-bar frame art around the buttons becomes a well.
    Skin.Hide(menu.BorderArt)
    Skin.Hide(menu.BackgroundArt)
    Theme:Plate(menu, { radius = Theme.radius.nest, fill = C.well, ring = C.hair, inset = -4 })
    for i = 1, select("#", menu:GetChildren()) do
        local child = select(i, menu:GetChildren())
        if Skin.IsWidget(child) and Skin.IsWidget(child.Background) and Skin.IsWidget(child.PushedBackground) then
            styleButton(child)
        end
    end
end)
