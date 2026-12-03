local _, ns = ...

-- Health in per cent at the bar of a unit tooltip. UnitHealth is secret: nothing is computed.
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

-- The skin's style hook runs on every hide of a tooltip.
if ns.TooltipSkin then
    ns.TooltipSkin.OnReset = function(tooltip)
        if tooltip == rawget(_G, "GameTooltip") and Tips.Watching() then Tips.StopLive() end
    end
end
