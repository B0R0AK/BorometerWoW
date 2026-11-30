local _, ns = ...

-- Bag bar (Blizzard_MainMenuBarBagButtons, Forever 1.60.1: BagsBar, an Edit Mode system with the
-- backpack, four bag slots, the key ring and the expand toggle). The slots become square marks
-- like item slots, the action-bar frame art a well. Edit Mode in Forever has no "hidden" for the
-- bag bar, so the menu offers it (Hub: hide.bagBar); bags still open with their key binding.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local SLOTS = { "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot",
    "CharacterBag3Slot", "CharacterReagentBag0Slot", "KeyRingButton" }

local function styleSlot(button)
    if not Skin.IsWidget(button) then return end
    Skin.ItemSlot(button)
    Skin.Hide(button.SlotHighlightTexture)
    local fs = button.FreeSlots
    if Skin.IsWidget(fs) then Skin.Font(fs, "value", C.inkHi) end
    local count = button.Count
    if Skin.IsWidget(count) then Skin.Font(count, "value", C.inkHi) end
end

Skin:Register("BagBar", "Blizzard_MainMenuBarBagButtons", function()
    local bar = BagsBar
    if not Skin.IsWidget(bar) then return end
    Skin.Hide(bar.BorderArt)
    Theme:Plate(bar, { radius = Theme.radius.nest, fill = C.well, ring = C.hair, inset = -4 })
    for _, name in ipairs(SLOTS) do styleSlot(_G[name]) end
    if Skin.IsWidget(BagBarExpandToggle) then Skin.Tint(BagBarExpandToggle:GetNormalTexture(), C.dim, true) end
end)
