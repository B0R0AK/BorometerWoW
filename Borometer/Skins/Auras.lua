local _, ns = ...

-- Buffs and debuffs at the top right (Blizzard_BuffFrame: BuffFrame, DebuffFrame, Forever
-- 1.60.1). Each aura button gets a square icon on a dark mark, the duration in soft ink and the
-- stack count in Anton. The debuff border keeps Blizzard's dispel colour (magic, poison, curse …):
-- it is set from aura data that can be secret, so it is left alone, only drawn on top of ours.
-- Only setters are called; nothing is read from the buttons.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local function styleAura(button)
    if not Skin.Once(button) then return end
    local icon = button.Icon
    -- In 12.x Icon is not always a texture (tested 30.11.2026: SetTexCoord was nil).
    if Skin.IsWidget(icon) and type(icon.SetTexCoord) == "function" then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        Theme:Plate(button, { anchor = icon, fill = C.pitch, ring = C.hairStrong, inset = -1 })
    end
    Skin.Hide(button.TempEnchantBorder)
    if Skin.IsWidget(button.Duration) then Skin.Font(button.Duration, "hint", C.inkSoft) end
    if Skin.IsWidget(button.Count) then Skin.Font(button.Count, "value", C.inkHi) end
    if Skin.IsWidget(button.Symbol) then Skin.Font(button.Symbol, "hint", C.inkHi) end
end

local function styleFrame(frame)
    if not Skin.IsWidget(frame) then return end
    for _, aura in ipairs(type(frame.auraFrames) == "table" and frame.auraFrames or {}) do
        if Skin.IsWidget(aura) and Skin.IsWidget(aura.Icon) then styleAura(aura) end
    end
end

Skin:Register("Auras", "Blizzard_BuffFrame", function()
    styleFrame(BuffFrame)
    styleFrame(DebuffFrame)
end)
