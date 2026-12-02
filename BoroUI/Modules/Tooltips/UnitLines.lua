local _, ns = ...

-- Blizzard's own lines of a unit tooltip, restyled: the name line of a player in class colour.
-- (Title, realm, guild, faction and PvP line follow below.)
--
-- Which way to the colour (checked in the Forever source, TooltipDataRules.lua and
-- TooltipDataHandler.lua): Blizzard colours the name by writing lineData.leftColor in a line pre
-- call (TooltipDataRules.UnitName). An addon could do the same, but its pre call runs after
-- Blizzard's and writes a tainted field into Blizzard's line table, which AddLineDataText then
-- reads in the middle of the build: the rest of the build (the health bar's SetWatch among it)
-- would run tainted, with secret values in reach. So BoroUI leaves the data alone and sets the
-- colour of the finished line in the tooltip post call: SetTextColor on the line's font string,
-- found through lineData.lineIndex. The text is neither read nor rewritten, so it may be secret.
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
    if o.classColor then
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
