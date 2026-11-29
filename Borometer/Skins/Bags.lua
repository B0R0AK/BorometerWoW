local _, ns = ...

-- Bags: the per-bag ContainerFrames and the combined backpack (PortraitFrameFlatTemplate).
-- Item buttons are reused per bag size, so they are styled from a post-hook of UpdateItems,
-- which runs on every open and content change. The quality border (IconBorder) stays.
local Skin = ns.Skin

local BAG_ART = { "Background1Slot" }

local function styleItems(bag)
    if type(bag.EnumerateValidItems) ~= "function" then return end
    for _, button in bag:EnumerateValidItems() do Skin.ItemSlot(button) end
end

local function styleBag(bag)
    if not Skin.IsWidget(bag) then return end
    Skin.Window(bag, { hide = BAG_ART, scan = false })
    if type(bag.UpdateItems) == "function" then
        hooksecurefunc(bag, "UpdateItems", styleItems)
    end
    styleItems(bag)
end

Skin:Register("Bags", "Blizzard_UIPanels_Game", function()
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do styleBag(_G["ContainerFrame" .. i]) end
    styleBag(ContainerFrameCombinedBags)
end)
