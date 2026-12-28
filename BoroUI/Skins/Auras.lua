local _, ns = ...

-- Buffs and debuffs: square icon on a dark mark, duration and count in BoroUI's type.
-- The debuff border colour comes from aura data that can be secret: left alone. Only setters are called.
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
        if o.crop then ns.TexCoord(icon, 0.08, 0.92, 0.08, 0.92) else ns.TexCoord(icon, 0, 1, 0, 1) end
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

-- Hottest spot of the skin (Blizzard tints the duration every frame): one shared function, returns early when already neutral.
local function holdNeutral(self, r, g, b)
    if r == 1 and g == 1 and b == 1 then return end
    self:SetVertexColor(1, 1, 1, 1)
end

local function styleAura(button)
    if styled[button] ~= nil then return end
    local icon = button.Icon
    -- Icon is not always a texture in 12.x.
    if Skin.IsWidget(icon) and type(icon.SetTexCoord) == "function" then
        styled[button] = Theme:Plate(button, { anchor = icon, fill = C.pitch, ring = C.hairStrong, inset = -1,
            keepRing = true })
    else
        styled[button] = false
    end
    Skin.Hide(button.TempEnchantBorder)
    -- Blizzard's vertex colour multiplies our ink, so it is held neutral.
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
    -- Aura buttons are created as auras come; style the new ones after Blizzard's update.
    for _, f in ipairs({ BuffFrame, DebuffFrame }) do
        if Skin.IsWidget(f) and type(f.UpdateAuraButtons) == "function" then
            hooksecurefunc(f, "UpdateAuraButtons", function(self) styleFrame(self) end)
        end
    end
    -- Edit Mode gives every aura's time Blizzard's font again: BoroUI's comes back when it closes.
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("EditMode.Exit", function() Skin.ApplyAuras() end, Skin.ApplyAuras)
    end
end)
