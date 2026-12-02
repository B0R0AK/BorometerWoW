local _, ns = ...

-- "Ziel: <Name>" under a unit tooltip: whom the unit targets, in class or reaction colour, and
-- "DICH" when it is the player.
--
-- The name of the target can be secret (UnitName: SecretWhenUnitNameIdentityRestricted). Whether
-- GameTooltip:AddDoubleLine takes a secret from addon code is not documented (the tooltip's line
-- methods are missing in FrameAPITooltipDocumentation; only SetText is listed, AllowedWhenTainted),
-- so a secret name is not handed on: the line is left out. The comparison with the player
-- (UnitIsUnit with a compound token) is secret on addon-restricted maps; then there is no "DICH",
-- only the name, if that is plain.
--
-- Kept up to date while the tooltip is open: there is no event for the target of "mouseover"
-- (UNIT_TARGET only fires for unit tokens that have events), so the shared 0.25 s tick of
-- Core.lua asks again while this unit tooltip is on screen, and rewrites the one line only when
-- the answer changed. Nothing runs per frame, and nothing once the tooltip is gone.
local Tips = ns.Tips
local plain = ns.IsPlain
local C = ns.Theme.color
local L = ns.L

local UT = {}
ns.TipsUnitTarget = UT

-- text, r, g, b; nil when there is no target or it may not be named.
local function targetOf(unit)
    local target = unit .. "target"
    local exists = UnitExists(target)
    if not plain(exists) or not exists then return nil end
    if Tips.CompareOpen(target, "player") then
        local me = UnitIsUnit(target, "player")
        if plain(me) and me == true then
            local c = C.neg
            return L("DICH"), c[1], c[2], c[3]
        end
    end
    if not Tips.IdentityOpen(target) then return nil end
    local name = UnitName(target)
    if not plain(name) or type(name) ~= "string" or name == "" then return nil end
    return name, Tips.UnitColor(target)
end
UT._targetOf = targetOf  -- tests

-- The line of the tooltip built last: its data, its index, the text it shows.
local state = {}

local function write(tooltip, text, r, g, b)
    if state.index then
        local right = Tips.Font(tooltip, state.index, true)
        if not right then return end
        local t = C.text
        right:SetText(text or "\226\128\147")
        right:SetTextColor(r or t[1], g or t[2], b or t[3])
    elseif text then
        Tips.Pair(tooltip, "Ziel", text, r, g, b)
        state.index = Tips.NumLines(tooltip)
    end
    state.text = text
end

Tips.Handle("Unit", function(tooltip, data)
    state.data, state.index, state.text = nil, nil, nil
    if not Tips.On("target") or not Tips.Game(tooltip) then return end
    local unit = Tips.Unit(data)
    if not unit then return end
    state.data = data
    write(tooltip, targetOf(unit))
    Tips.Watch(data, unit)
end)

Tips.OnLive(function(tooltip, unit)
    if not state.data or not Tips.On("target") then return end
    local text, r, g, b = targetOf(unit)
    if text == state.text then return end
    write(tooltip, text, r, g, b)
    tooltip:Show()  -- sizes the tooltip to the changed line
end, function() state.data = nil end)
