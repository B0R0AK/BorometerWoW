local _, ns = ...

-- Linked meter windows: 2 hangs on 1, 3 on 2 (below, above, right, left) and follows it. Only
-- anchors of the secondary windows change.
local Link = {}
ns.MeterLink = Link

local SIDES = {
    below = { "TOPLEFT", "BOTTOMLEFT", "TOPRIGHT", "BOTTOMRIGHT", 0, -1 },
    above = { "BOTTOMLEFT", "TOPLEFT", "BOTTOMRIGHT", "TOPRIGHT", 0, 1 },
    right = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", 1, 0 },
    left = { "TOPRIGHT", "TOPLEFT", "BOTTOMRIGHT", "BOTTOMLEFT", -1, 0 },
}

local function cfg() return ns.Config:Get("meter") end
local function window(i) return _G["DamageMeterSessionWindow" .. i] end

local hooked = {}
local placing = false

-- Windows BoroUI hangs on their neighbour right now.
local attached = setmetatable({}, { __mode = "k" })

-- "Free" again: the window stays where it is, anchored to the screen instead of the neighbour.
local function release(w)
    -- In combat the window may not be moved: tried again after it.
    if InCombatLockdown() then ns.Combat:Defer(function() Link:Apply() end) return end
    attached[w] = nil
    local left, top, width, height = w:GetLeft(), w:GetTop(), w:GetWidth(), w:GetHeight()
    if not (ns.IsPlain(left) and ns.IsPlain(top) and ns.IsPlain(width) and ns.IsPlain(height) and left and top) then return end
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    -- The two anchors gave the size until now.
    w:SetSize(width, height)
end

function Link:Place(i)
    local w, prev = window(i), window(i - 1)
    local side = cfg().link and cfg().link[i]
    if ns.Skin.IsWidget(w) and not SIDES[side] and attached[w] then release(w) end
    if placing or not ns.Skin.IsWidget(w) or not ns.Skin.IsWidget(prev) or not SIDES[side] then return end
    local s, gap = SIDES[side], cfg().linkGap or 0
    placing = true
    attached[w] = true
    local h, wd = w:GetHeight(), w:GetWidth()
    -- A secret size (hidden from addons in combat) cannot be compared: treat it as unknown.
    if not ns.IsPlain(h) then h = nil end
    if not ns.IsPlain(wd) then wd = nil end
    w:ClearAllPoints()
    w:SetPoint(s[1], prev, s[2], s[5] * gap, s[6] * gap)
    w:SetPoint(s[3], prev, s[4], s[5] * gap, s[6] * gap)
    -- Below/above take the width from the anchors, right/left the height.
    if s[6] ~= 0 then
        if h and h > 0 then w:SetHeight(h) end
    elseif wd and wd > 0 then
        w:SetWidth(wd)
    end
    placing = false
end

function Link:Apply()
    for i = 2, 3 do
        local w = window(i)
        if ns.Skin.IsWidget(w) and not hooked[w] then
            hooked[w] = true
            hooksecurefunc(w, "StopMovingOrSizing", function() Link:Place(i) end)
        end
        self:Place(i)
    end
end

function Link:IsLinked(i)
    return SIDES[cfg().link and cfg().link[i]] ~= nil
end

local started = false
function Link:Start()
    if started or not DamageMeter then return end
    started = true
    if type(DamageMeter.SetupSessionWindow) == "function" then
        hooksecurefunc(DamageMeter, "SetupSessionWindow", function() Link:Apply() end)
    end
    self:Apply()
end

ns.Events:Register("ADDON_LOADED", Link, function(_, _, addon)
    if addon == "Blizzard_DamageMeter" then Link:Start() end
end)
ns.Events:Register("PLAYER_LOGIN", Link, function()
    Link:Start()
    -- Blizzard restores saved places after login; link once more.
    if C_Timer then C_Timer.After(1, function() Link:Apply() end) end
end)
