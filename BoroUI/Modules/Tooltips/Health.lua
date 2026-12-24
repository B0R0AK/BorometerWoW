local _, ns = ...

-- Health in per cent at a unit tooltip: in the head band, else under the tooltip.
-- UnitHealth is secret (hidden from addons in combat): nothing is computed.
local Tips = ns.Tips
local plain = ns.IsPlain
local C = ns.Theme.color

local TH = {}
ns.TipsHealth = TH

-- The skin's head band of a tooltip, nil without one.
local function band(tooltip)
    local skin = ns.TooltipSkin
    return skin and skin.Band and skin.Band(tooltip) or nil
end

-- Width the number needs beside the name: the tooltip's two margins, a gap and "100 %".
local ROOM = 70
-- Makes the tooltip wide enough for name and number, through its minimum width (Blizzard's own
-- way; it ends with the tooltip's lines). false when a width is secret: nothing is computed then.
local function reserve(tooltip)
    local name = tooltip.TextLeft1
    if not Tips.Usable(name) then return false end
    local text, least = name:GetStringWidth(), tooltip:GetMinimumWidth()
    if not (plain(text) and plain(least)) or type(text) ~= "number" or type(least) ~= "number" then return false end
    if least < text + ROOM then tooltip:SetMinimumWidth(text + ROOM) end
    return true
end

local holder, label, inBand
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
    -- In the head band as a gold number, on the middle of the name's line (4 px under the band's own).
    local strip = band(tooltip)
    local inside = strip ~= nil and reserve(tooltip)
    if inside ~= inBand then
        inBand = inside
        if inside then ns.Theme:SetRole(label, "headline", C.gold, 14) else ns.Theme:SetRole(label, "hint", C.inkSoft, 11) end
    end
    holder:ClearAllPoints()
    if inside then
        holder:SetPoint("RIGHT", strip, "RIGHT", -9, -4)
    else
        -- Under the tooltip's right corner; below the bar when that sits under the tooltip.
        local below = ns.Config:Get("tooltips").bar == "below"
        holder:SetPoint("TOPRIGHT", tooltip, "BOTTOMRIGHT", -4, below and -9 or -2)
    end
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
-- The number belongs to the head band; without a band the switch of the page decides.
local function wanted(tooltip) return Tips.On("healthText") or band(tooltip) ~= nil end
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
    if active and wanted(tooltip) then write(unit) else hide() end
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
