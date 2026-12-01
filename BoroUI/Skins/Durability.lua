local _, ns = ...
local L = ns.L

-- The durability figure (Blizzard_DurabilityFrame: DurabilityFrame, an Edit Mode system that shows
-- while gear is damaged; wish 01.12.2026: "Equipment durability Frame noch nicht geskinnt").
-- Blizzard colours the pieces of the figure itself (yellow damaged, red broken, white faint for
-- the rest; DurabilityFrameMixin:SetAlerts) - those colours are the message and stay. BoroUI puts
-- its card behind the figure and the lowest durability of the worn gear under it, in Anton
-- (GetInventoryItemDurability, plain values; read when Blizzard updates the figure).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local function lowest()
    if type(GetInventoryItemDurability) ~= "function" then return nil end
    local low
    for slot = 1, 19 do
        local cur, max = GetInventoryItemDurability(slot)
        if type(cur) == "number" and type(max) == "number" and max > 0
            and not ns.IsSecret(cur) and not ns.IsSecret(max) then
            local p = cur / max
            if not low or p < low then low = p end
        end
    end
    return low
end

Skin:Register("Durability", "Blizzard_DurabilityFrame", function()
    local f = DurabilityFrame
    if not Skin.IsWidget(f) then return end
    local card = CreateFrame("Frame", nil, f)
    card:SetPoint("TOPLEFT", f, "TOPLEFT", -6, 6)
    card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 6, -20)
    card:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
    Theme:Plate(card, { radius = Theme.radius.nest, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true,
        alpha = 0.92 })
    local pct = card:CreateFontString(nil, "OVERLAY")
    pct:SetFont(Theme.display, 13, Theme:Flags(""))
    pct:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
    pct:SetPoint("BOTTOM", card, "BOTTOM", 0, 5)
    local function update()
        local low = lowest()
        pct:SetText(low and ("%d\194\160%%"):format(math.floor(low * 100 + 0.5)) or "")
    end
    if type(f.SetAlerts) == "function" then
        hooksecurefunc(f, "SetAlerts", function() ns.Debug.Guard("Skin:Durability", update) end)
    end
    f:HookScript("OnShow", update)
    update()
    card.searchText = L("Haltbarkeit")
end)
