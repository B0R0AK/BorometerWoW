local _, ns = ...

-- Health in per cent at the health bar of a unit tooltip (package 3, off by default).
--
-- UnitHealth is always secret for addons, so nothing is computed. The engine evaluates the
-- percentage itself: UnitHealthPercent(unit, true, CurveConstants.ScaleTo100) (Blizzard's own
-- curve, Blizzard_SharedXMLBase/CurveConstants.lua), and the result goes straight into
-- SetFormattedText of BoroUI's own font string: no comparison, no arithmetic, never read back.
-- This is the way the unit frames' texts already take (Modules/OwnFrames/Texts.lua).
--
-- Kept away from, on purpose: Blizzard's health bar itself. GameTooltip.lua (Mainline, at
-- GameTooltipUnitHealthBarMixin) notes that the bar keeps its GUID in an attribute because "there's
-- a taint path for some addon tooltip customizations that persists between hiding and showing a
-- tooltip for a different unit, which can fail catastrophically in the OnUpdate handler when
-- health data is secret". So BoroUI sets no field, attribute, script or hook on the bar, reads no
-- value from it and anchors nothing to it (a bar that holds a secret value makes its geometry
-- secret for everything anchored to it): the text hangs on a frame of BoroUI's own, a child of
-- the tooltip, anchored to the tooltip's corner.
--
-- The text follows the unit through the shared 0.25 s tick (there is no health event for
-- "mouseover") and is hidden when the tick ends, when the tooltip is styled anew on hide, and
-- with the tooltip itself.
local Tips = ns.Tips
local plain = ns.IsPlain
local C = ns.Theme.color

local TH = {}
ns.TipsHealth = TH

local holder, label
local function hide()
    if holder then holder:Hide() end
end

local function place(tooltip)
    if not holder then
        holder = CreateFrame("Frame", nil, tooltip)
        holder:SetSize(60, 14)
        label = ns.Theme:Text(holder, 11, C.inkSoft, "hint")
        label:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
        TH.holder, TH.label = holder, label  -- tests
    end
    -- Under the tooltip's right corner; below the bar when that sits under the tooltip.
    local below = ns.Config:Get("tooltips").bar == "below"
    holder:ClearAllPoints()
    holder:SetPoint("TOPRIGHT", tooltip, "BOTTOMRIGHT", -4, below and -9 or -2)
end

local function write(unit)
    local curve = rawget(_G, "CurveConstants") and CurveConstants.ScaleTo100
    if type(UnitHealthPercent) ~= "function" or not curve then return hide() end
    local dead = UnitIsDeadOrGhost(unit)
    if plain(dead) and dead == true then return hide() end
    label:SetFormattedText("%.0f\194\160%%", UnitHealthPercent(unit, true, curve))
    holder:Show()
end

local active = false
Tips.Handle("Unit", function(tooltip, data)
    active = false
    if not Tips.On("healthText") or not Tips.Game(tooltip) then return hide() end
    local unit = Tips.Unit(data)
    if not unit then return hide() end
    place(tooltip)
    active = true
    write(unit)
    Tips.Watch(data, unit)
end)

Tips.OnLive(function(_, unit)
    if active and Tips.On("healthText") then write(unit) else hide() end
end, function()
    active = false
    hide()
end)

-- The skin's style hook runs on every hide of a tooltip (Skins/Tooltips.lua): the live part of
-- GameTooltip ends there at once instead of with the next tick.
if ns.TooltipSkin then
    ns.TooltipSkin.OnReset = function(tooltip)
        if tooltip == rawget(_G, "GameTooltip") and Tips.Watching() then Tips.StopLive() end
    end
end
