local _, ns = ...

-- A hairline above the lines that addons add under Blizzard's own. BoroUI cannot move or sort
-- those lines; it only marks where they start. Needs the tooltip skin: its hooks tell when a
-- tooltip is emptied.
local Tips = ns.Tips
local plain = ns.IsPlain

local TF = {}
ns.TipsFoot = TF

local rules = setmetatable({}, { __mode = "k" })    -- tooltip -> its hairline
local first = setmetatable({}, { __mode = "k" })    -- tooltip -> index of the first added line
local primary = setmetatable({}, { __mode = "k" })  -- tooltip -> the data it showed at the count
TF._rules, TF._first = rules, first  -- tests

local function hide(tooltip)
    first[tooltip] = nil
    local rule = rules[tooltip]
    if rule then rule:Hide() end
end

local function owner(tooltip)
    return tooltip ~= nil and (tooltip == rawget(_G, "GameTooltip") or tooltip == rawget(_G, "ItemRefTooltip"))
end
local function number(v) return plain(v) and type(v) == "number" end

-- Is there a line after Blizzard's last one? Then the hairline goes 1 px above it. Places are
-- only read, never set on Blizzard's lines; a secret place (hidden from addons in combat): no line.
local function look(tooltip)
    local index = first[tooltip]
    if not index or not Tips.Usable(tooltip) then return end
    if not tooltip:IsShown() or tooltip:GetPrimaryTooltipData() ~= primary[tooltip] then return hide(tooltip) end
    local count = Tips.NumLines(tooltip)
    local line = count and count >= index and Tips.Font(tooltip, index)
    if not line then return end
    local top, lineTop = tooltip:GetTop(), line:GetTop()
    if not (number(top) and number(lineTop)) then return end
    local rule = rules[tooltip]
    if not rule then
        rule = tooltip:CreateTexture(nil, "ARTWORK")
        rule:SetTexture(ns.Theme.bar)
        rule:SetHeight(1)
        local c = ns.Theme.color.hairStrong
        rule:SetVertexColor(c[1], c[2], c[3], c[4])
        rules[tooltip] = rule
    end
    local x = ns.TooltipSkin.Poster() and 10 or 1  -- "Plakat" has a coloured edge at the left
    rule:ClearAllPoints()
    rule:SetPoint("TOPLEFT", tooltip, "TOPLEFT", x, lineTop - top + 1)
    rule:SetPoint("TOPRIGHT", tooltip, "TOPRIGHT", -x, lineTop - top + 1)
    rule:Show()
end

-- One look for all waiting tooltips, one frame after the build: the addons have added their lines.
local waiting = false
local function lookAll()
    waiting = false
    for tooltip in pairs(first) do Tips.Safe(look, tooltip) end
end
TF._look = lookAll  -- tests

-- Blizzard calls this before the handlers of single types: the lines so far are Blizzard's.
Tips.Handle("ALL", function(tooltip)
    if not owner(tooltip) or not Tips.Usable(tooltip) then return end
    hide(tooltip)
    local skin = ns.TooltipSkin
    if not Tips.On("foot") or not (skin and skin.Styled and skin.Styled(tooltip)) then return end
    local count = Tips.NumLines(tooltip)
    if not count or type(tooltip.GetPrimaryTooltipData) ~= "function" then return end
    first[tooltip], primary[tooltip] = count + 1, tooltip:GetPrimaryTooltipData()
    if waiting then return end
    waiting = true
    ns.Scheduler:After(0, lookAll)
end)

-- The skin tells when a tooltip is hidden or emptied: the hairline goes with its lines.
local skin = ns.TooltipSkin
if skin then
    local reset = skin.OnReset
    skin.OnReset = function(tooltip)
        if reset then reset(tooltip) end
        hide(tooltip)
    end
    skin.OnClear = hide
end
