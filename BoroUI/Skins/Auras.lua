local _, ns = ...

-- Buffs and debuffs (Blizzard_BuffFrame: BuffFrame, DebuffFrame, Forever 1.60.1). Each aura button
-- gets a square icon on a dark mark, the duration and the stack count in Borometer type. The
-- debuff border keeps Blizzard's dispel colour (magic, poison, curse …): it is set from aura data
-- that can be secret, so it is left alone, only drawn on top of ours. Only setters are called;
-- nothing is read from the buttons. Settings (wish 30.11.2026): ring colour, duration size and
-- ink, count size, square crop; page "Buffs und Debuffs".
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("auralook", { border = "hair", durationSize = 11.5, durationColor = "soft", countSize = 14,
    crop = true })
local function cfg() return ns.Config:Get("auralook") end

local styled = setmetatable({}, { __mode = "k" })  -- button -> plate

local function ringColor()
    local b = cfg().border
    if b == "accent" then return C.gold end
    if b == "none" then return { 0, 0, 0, 0 } end
    return C.hairStrong
end

local function paint(button)
    local plate = styled[button]
    local o = cfg()
    local icon = button.Icon
    if Skin.IsWidget(icon) and type(icon.SetTexCoord) == "function" then
        if o.crop then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else icon:SetTexCoord(0, 1, 0, 1) end
    end
    if plate then plate:SetRing(ringColor()) end
    local ink = (o.durationColor == "accent" and C.lite) or (o.durationColor == "white" and C.inkHi) or C.inkSoft
    if Skin.IsWidget(button.Duration) and type(button.Duration.SetFont) == "function" then
        Skin.Font(button.Duration, "hint", ink)
        button.Duration:SetFont(Theme.body, o.durationSize, Theme:Flags("OUTLINE"))
    end
    if Skin.IsWidget(button.Count) and type(button.Count.SetFont) == "function" then
        Skin.Font(button.Count, "value", C.inkHi)
        button.Count:SetFont(Theme.display, o.countSize, Theme:Flags("OUTLINE"))
    end
    if Skin.IsWidget(button.Symbol) then Skin.Font(button.Symbol, "hint", C.inkHi) end
end

-- Blizzard's AuraButtonMixin:UpdateDuration sets the duration's vertex colour on every frame for
-- every aura with a duration, so this hook is the hottest spot of the skin (performance review
-- 03.12.2026): one function for all buttons, no closure and no flag per button. A call that is
-- already neutral (Blizzard's white, and the hook's own call coming back) returns after one
-- comparison; the colours are plain numbers out of Blizzard's colour tables.
local function holdNeutral(self, r, g, b)
    if r == 1 and g == 1 and b == 1 then return end
    self:SetVertexColor(1, 1, 1, 1)
end

local function styleAura(button)
    if styled[button] ~= nil then return end
    local icon = button.Icon
    -- In 12.x Icon is not always a texture (tested 30.11.2026: SetTexCoord was nil).
    if Skin.IsWidget(icon) and type(icon.SetTexCoord) == "function" then
        styled[button] = Theme:Plate(button, { anchor = icon, fill = C.pitch, ring = C.hairStrong, inset = -1,
            keepRing = true })
    else
        styled[button] = false
    end
    Skin.Hide(button.TempEnchantBorder)
    -- Blizzard tints the duration with SetVertexColor on every update (gold/white by time left,
    -- review 30.11.2026); the vertex colour multiplies our ink, so it is held neutral.
    local dur = button.Duration
    if Skin.IsWidget(dur) and type(dur.SetVertexColor) == "function" then
        hooksecurefunc(dur, "SetVertexColor", holdNeutral)
    end
    paint(button)
end

local function styleFrame(frame)
    if not Skin.IsWidget(frame) then return end
    for _, aura in ipairs(type(frame.auraFrames) == "table" and frame.auraFrames or {}) do
        if Skin.IsWidget(aura) and Skin.IsWidget(aura.Icon) then styleAura(aura) end
    end
end

function Skin.ApplyAuras()
    styleFrame(BuffFrame)
    styleFrame(DebuffFrame)
    for button in pairs(styled) do paint(button) end
end

Skin:Register("Auras", "Blizzard_BuffFrame", function()
    styleFrame(BuffFrame)
    styleFrame(DebuffFrame)
    -- Aura buttons are created as more auras come; style the new ones after Blizzard's update.
    for _, f in ipairs({ BuffFrame, DebuffFrame }) do
        if Skin.IsWidget(f) and type(f.UpdateAuraButtons) == "function" then
            hooksecurefunc(f, "UpdateAuraButtons", function(self) styleFrame(self) end)
        end
    end
end)
