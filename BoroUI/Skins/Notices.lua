local _, ns = ...

-- Texts in the middle of the screen: raid warnings and boss emotes, and the bar of the start countdown.
-- Only fonts, textures and colours change. We use "hooks" (our code runs after Blizzard's own) and
-- never write into Blizzard's frames: that "taints" them (marks them as addon-touched).
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local N = {}
ns.NoticeSkin = N

local done = setmetatable({}, { __mode = "k" })  -- what is dressed already

-- Raid warnings and boss emotes share one frame with a pool of text lines.
-- The text may be a "secret value" (hidden from addons in combat): we never read it.
function N.Lines(frame)
    local pool = frame.fontStringPool
    if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
    for fs in pool:EnumerateActive() do
        if isWidget(fs) and not done[fs] then
            done[fs] = true
            -- Blizzard's size (20) stays; its grow-and-shrink animation keeps working.
            fs:SetFont(Theme.bodyBold, 20, "OUTLINE")
            Theme:ApplyShadow(fs, 1, 0.9)
        end
    end
end

function N.HookWarnings()
    local frame = rawget(_G, "RaidWarningFrame")
    if not isWidget(frame) or type(frame.AddMessage) ~= "function" then return end
    hooksecurefunc(frame, "AddMessage", function(self) ns.Debug.Guard("Skin:RaidWarning", N.Lines, self) end)
end

-- One countdown bar (pull timer, battleground start): flat bar on a dark plate.
function N.Bar(timer)
    local bar = timer.bar
    if done[timer] or not isWidget(bar) then return end
    done[timer] = true
    -- Blizzard's border and backdrop go; the fill and the time stay.
    local fill, text = bar:GetStatusBarTexture(), bar.timeText
    for _, region in ipairs({ bar:GetRegions() }) do
        if isWidget(region) and region ~= fill and region ~= text then region:SetAlpha(0) end
    end
    bar:SetStatusBarTexture(Theme.bar)
    bar:SetStatusBarColor(C.amber[1], C.amber[2], C.amber[3])
    -- The plate belongs to the bar, so it fades in and out with it.
    Theme:Plate(bar, { inset = -1, radius = R.control, grad = Theme.grad.bar, ring = C.hairStrong, keepRing = true })
    if isWidget(text) then
        text:SetFont(Theme.bodyBold, Theme.fs.sm, "OUTLINE")
        text:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
    end
end

function N.Bars(tracker)
    if type(tracker) ~= "table" or type(tracker.timerList) ~= "table" then return end
    for _, timer in ipairs(tracker.timerList) do
        if isWidget(timer) then N.Bar(timer) end
    end
end

function N.HookCountdown()
    if type(rawget(_G, "TimerTracker_StartTimerOfType")) ~= "function" then return end
    hooksecurefunc("TimerTracker_StartTimerOfType", function(tracker) ns.Debug.Guard("Skin:Countdown", N.Bars, tracker) end)
end

Skin:Register("RaidWarning", nil, N.HookWarnings)
Skin:Register("Countdown", nil, N.HookCountdown)
