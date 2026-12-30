local _, ns = ...

-- Health in per cent at a unit tooltip: at the skin's head line (as or beside its number), else under
-- the tooltip. UnitHealth is secret (hidden from addons in combat): nothing is computed.
local Tips = ns.Tips
local plain = ns.IsPlain
local C = ns.Theme.color

local TH = {}
ns.TipsHealth = TH

local holder, own, label  -- BoroUI's frame and text under the tooltip; `label` is the text written to
local function hide()
    if holder then holder:Hide() end
end
-- Also empties the head's number. Only while the tooltip still shows the unit: afterwards the
-- number is the skin's again (an item's level).
local function blank()
    if label and label ~= own then label:SetText("") end
    hide()
end

local function place(tooltip)
    -- The head line's number (the skin kept room for it beside the name).
    local skin = ns.TooltipSkin
    local num = skin and skin.Percent and skin.Percent(tooltip)
    if num then
        if holder then holder:Hide() end
        label = num
        return
    end
    if not holder then
        holder = CreateFrame("Frame", nil, tooltip)
        holder:SetSize(60, 14)
        own = ns.Theme:Text(holder, 11, C.inkSoft, "hint")
        own:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
        TH.holder, TH.label = holder, own  -- tests
    end
    label = own
    -- Under the tooltip's right corner; below the bar when that sits under the tooltip.
    local below = ns.Config:Get("tooltips").bar == "below"
    holder:ClearAllPoints()
    holder:SetPoint("TOPRIGHT", tooltip, "BOTTOMRIGHT", -4, below and -9 or -2)
end

local function write(unit)
    local curve = rawget(_G, "CurveConstants") and CurveConstants.ScaleTo100
    if type(UnitHealthPercent) ~= "function" or not curve then return blank() end
    local dead = UnitIsDeadOrGhost(unit)
    if plain(dead) and dead == true then return blank() end
    label:SetFormattedText("%.0f\194\160%%", UnitHealthPercent(unit, true, curve))
    if label == own then holder:Show() end
end

local active = false
-- Only with the page's switch on.
local function wanted() return Tips.On("healthText") end
Tips.Handle("Unit", function(tooltip, data)
    active = false
    if not Tips.Game(tooltip) or not wanted(tooltip) then return hide() end
    local unit = Tips.Unit(data)
    if not unit then return hide() end
    place(tooltip)
    active = true
    write(unit)
    Tips.Watch(data, unit)
end)

Tips.OnLive(function(tooltip, unit)
    if active and wanted(tooltip) then write(unit) else blank() end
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
