local _, ns = ...

-- Bags: the per-bag ContainerFrames and the combined backpack (PortraitFrameFlatTemplate).
-- Item buttons are reused per bag size, so they are styled from a post-hook of UpdateItems,
-- which runs on every open and content change. The quality border (IconBorder) stays.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

local BAG_ART = { "Background1Slot" }

-- Empty slots (wish 01.12.2026: the dark bag pictures in every empty slot looked busy): Blizzard
-- sets the slot's background atlas into the icon texture (SetItemButtonTexture(nil) →
-- "bags-item-slot64"); BoroUI hides the icon then, the slot's own well shows. A real icon gets
-- the crop back (Blizzard resets the tex coords on every set).
local emptyHooked = setmetatable({}, { __mode = "k" })
local function onTexture(button, texture)
    local icon = button.icon or button.Icon
    if not Skin.IsWidget(icon) then return end
    if texture == nil then
        icon:SetAlpha(0)
    else
        icon:SetAlpha(1)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end

local function styleItem(button)
    -- The iterator can hand out an empty place (tested 01.12.2026: "index local 'button'").
    if not Skin.IsWidget(button) then return end
    local plate = Skin.ItemSlot(button)
    if plate then plate:SetFill(C.well, 0.9) end
    if not emptyHooked[button] and type(button.SetItemButtonTexture) == "function" then
        emptyHooked[button] = true
        hooksecurefunc(button, "SetItemButtonTexture", onTexture)
        local icon = button.icon or button.Icon
        local has = type(button.HasItem) == "function" and button:HasItem()
        if Skin.IsWidget(icon) and not has then icon:SetAlpha(0) end
    end
end

local function styleItems(bag)
    if type(bag.EnumerateValidItems) ~= "function" then return end
    for _, button in bag:EnumerateValidItems() do styleItem(button) end
end

-- Money line: Blizzard's gold-edged bar becomes a quiet well.
local function styleMoney(bag)
    local m = bag.MoneyFrame
    if not Skin.IsWidget(m) or not Skin.Once(m) then return end
    local b = m.Border
    if Skin.IsWidget(b) then
        for _, k in ipairs({ "Left", "Middle", "Right" }) do Skin.Hide(b[k]) end
        Theme:Plate(b, { radius = R.control, fill = C.wellDeep, ring = C.hair, inset = -1 })
    end
end

local function styleBag(bag)
    if not Skin.IsWidget(bag) then return end
    Skin.Window(bag, { hide = BAG_ART, scan = false })
    styleMoney(bag)
    if type(bag.UpdateItems) == "function" then
        hooksecurefunc(bag, "UpdateItems", styleItems)
    end
    styleItems(bag)
end

Skin:Register("Bags", "Blizzard_UIPanels_Game", function()
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do styleBag(_G["ContainerFrame" .. i]) end
    styleBag(ContainerFrameCombinedBags)
    -- Search field and the sort button (shared by all bags).
    if Skin.IsWidget(BagItemSearchBox) then Skin.EditBox(BagItemSearchBox) end
    local sort = BagItemAutoSortButton
    if Skin.IsWidget(sort) and Skin.Once(sort) then
        local plate = Theme:Plate(sort, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, inset = 2 })
        sort:HookScript("OnEnter", function() plate:SetRing(C.ctlEdgeHi) end)
        sort:HookScript("OnLeave", function() plate:SetRing(C.ctlEdge) end)
    end
end)

Skin.BagForTest = styleBag  -- tests
