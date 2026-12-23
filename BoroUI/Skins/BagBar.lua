local _, ns = ...

-- Bag bar: the micro menu's common bar behind Blizzard's bag places; can be hidden from the menu.
-- No script and no hook (own code after Blizzard's) on the places; none is moved.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local BACKPACK = "MainMenuBarBackpackButton"
local SLOTS = { BACKPACK, "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot",
    "CharacterBag3Slot", "CharacterReagentBag0Slot", "KeyRingButton" }

local hovers = setmetatable({}, { __mode = "k" })  -- bag place -> gold edge under the mouse
ns.BagBarSkin = { Hover = function(button) return hovers[button] end }  -- tests

local function styleSlot(button, isBackpack)
    if not Skin.IsWidget(button) or hovers[button] then return end
    local plate = Skin.ItemSlot(button)
    Skin.Hide(button.SlotHighlightTexture)
    Skin.Hide(button:GetPushedTexture())
    -- Blizzard adds this picture's colour to the place; black adds nothing. Its alpha is set again and again.
    Skin.Tint(button:GetHighlightTexture(), { 0, 0, 0 })
    -- The game draws the HIGHLIGHT layer only while the mouse is on the button.
    hovers[button] = Theme:Plate(button, { layer = "HIGHLIGHT", fill = C.pitch, alpha = 0, ring = C.gold, inset = -1, keepRing = true })
    if isBackpack then
        if plate then plate:SetRing(C.ctlEdge) end
    else
        -- A thin shade keeps the bags quieter than the backpack.
        local shade = button:CreateTexture(nil, "ARTWORK", nil, -8)
        shade:SetTexture(Theme.bar)
        shade:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.3)
        shade:SetAllPoints(button)
    end
    for _, key in ipairs({ "FreeSlots", "Count" }) do
        if Skin.IsWidget(button[key]) then Skin.Font(button[key], "value", C.gold) end
    end
end

-- Blizzard's lines between the places.
local function hideDividers(pool)
    if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
    for line in pool:EnumerateActive() do Skin.Hide(line) end
end

Skin:Register("BagBar", "Blizzard_MainMenuBarBagButtons", function()
    local bar = BagsBar
    if not Skin.IsWidget(bar) then return end
    Skin.Hide(bar.BorderArt)
    hideDividers(bar.HorizontalDividersPool)
    hideDividers(bar.VerticalDividersPool)
    ns.BagBarSkin.plate = Skin.Strip(bar)
    for _, name in ipairs(SLOTS) do styleSlot(_G[name], name == BACKPACK) end
    -- The fold arrow (Retail only; Forever hides it).
    local arrow = BagBarExpandToggle
    if Skin.IsWidget(arrow) then
        Skin.Tint(arrow:GetNormalTexture(), C.dim, true)
        Skin.Tint(arrow:GetPushedTexture(), C.dim, true)
        Skin.Tint(arrow:GetHighlightTexture(), C.inkHi, true)
    end
end)
