local _, ns = ...

-- The name line of a player in class colour. The text is neither read nor rewritten (may be secret).
local Tips = ns.Tips
local plain = ns.IsPlain
local cfg = Tips.Config

local UL = {}
ns.TipsUnitLines = UL

local function lineTypes() return Enum and Enum.TooltipDataLineType or {} end

local function nameLine(tooltip, data, unit)
    local o = cfg()
    local text = UL.NameText and UL.NameText(unit, o)
    if not (o.classColor or text) then return end
    local _, index = Tips.FindLine(data, lineTypes().UnitName)
    local fs = index and Tips.Font(tooltip, index)
    if not fs then return end
    if text then fs:SetText(text) end
    -- With the skin's head band the colour is the line under the name: the name stays light.
    local skin = ns.TooltipSkin
    if o.classColor and not (skin and skin.Colored and skin.Colored(tooltip)) then
        local r, g, b = Tips.ClassColor(unit)
        if r then fs:SetTextColor(r, g, b) end
    end
end

Tips.Handle("Unit", function(tooltip, data)
    if not Tips.Game(tooltip) then return end
    local unit = Tips.Unit(data)
    -- Players only; a secret answer to "is it a player" or a restricted identity: Blizzard's lines.
    if not unit or not Tips.IsPlayer(unit) or not Tips.IdentityOpen(unit) then return end
    nameLine(tooltip, data, unit)
    if UL.Guild then UL.Guild(tooltip, data, unit) end
    if UL.Quiet then UL.Quiet(tooltip, data, unit) end
end)
