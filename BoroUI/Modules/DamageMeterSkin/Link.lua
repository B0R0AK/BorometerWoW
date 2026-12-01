local _, ns = ...

-- Linked damage meter windows (wish 30.11.2026): Blizzard's meter has up to three session windows
-- (DamageMeterSessionWindow1..3). Window 1 belongs to Edit Mode (its place and size are set there),
-- 2 and 3 are moved freely. A linked window hangs on the window before it (2 on 1, 3 on 2): below,
-- above, right or left, edge to edge, and follows it, also when window 1 moves in Edit Mode.
-- Below/above take the width of the window before, right/left its height. Only anchors of the
-- secondary windows change (not protected); Blizzard's own drag and resize end in
-- StopMovingOrSizing, a hook there puts a linked window back.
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

function Link:Place(i)
    local w, prev = window(i), window(i - 1)
    local side = cfg().link and cfg().link[i]
    if placing or not ns.Skin.IsWidget(w) or not ns.Skin.IsWidget(prev) or not SIDES[side] then return end
    local s, gap = SIDES[side], cfg().linkGap or 0
    placing = true
    local h, wd = w:GetHeight(), w:GetWidth()
    w:ClearAllPoints()
    w:SetPoint(s[1], prev, s[2], s[5] * gap, s[6] * gap)
    w:SetPoint(s[3], prev, s[4], s[5] * gap, s[6] * gap)
    -- Below/above: width from the anchors, own height; right/left: height from the anchors.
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
    -- Blizzard restores the windows' saved places after login; link once more after that.
    if C_Timer then C_Timer.After(1, function() Link:Apply() end) end
end)
