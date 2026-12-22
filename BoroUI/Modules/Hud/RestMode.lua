local _, ns = ...

-- Rest mode: out of combat BoroUI's elements fade to a low alpha (see-through). Combat, a
-- target or the mouse over one of them brings all back. One slow tick; no OnUpdate.
local M = {}
ns.RestMode = M

ns.Config:Register("restmode", {
    enabled = false,
    alpha = 0.35,     -- how visible the elements are while resting
    delay = 3,        -- seconds without a reason to wake before the elements fade
    target = true,    -- a target keeps the elements awake
    mouse = true,     -- the mouse over an element wakes them
    chat = true,      -- Blizzard's chat windows fade too
})

local STEPS, STEP_TIME = 5, 0.04
local dimmed = {}       -- frame -> the alpha this module gave it
local resting = false
local lastAwake = 0
local ticker
local fade = 0          -- counts fades; an older fade stops when a newer one starts

local function cfg() return ns.Config:Get("restmode") end

-- Every frame that rests: BoroUI's elements and, if wanted, Blizzard's chat windows (they do
-- not hang on BoroUI's frame for the chat, so they are named here).
local function each(fn)
    ns.Mover.Each(function(_, entry) fn(entry.frame) end)
    if not cfg().chat then return end
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local chat = rawget(_G, "ChatFrame" .. i)
        if chat then fn(chat) end
    end
end

-- Is there a reason to show everything now?
local function busy()
    local o = cfg()
    if M.inCombat or InCombatLockdown() then return true end
    if ns.Mover:IsUnlocked() then return true end
    local settings = rawget(_G, "BorometerSettings")
    if settings and settings:IsShown() then return true end
    if o.target and UnitExists("target") then return true end
    if o.mouse then
        local over = false
        each(function(frame)
            if not over and frame:IsVisible() and frame:IsMouseOver() then over = true end
        end)
        if over then return true end
    end
    return false
end

-- Full alpha for every element this module faded. An element another part of BoroUI changed
-- in between is left alone.
local function wake()
    fade = fade + 1
    resting = false
    for frame, alpha in pairs(dimmed) do
        local a = frame:GetAlpha()
        if ns.IsPlain(a) and math.abs(a - alpha) < 0.01 then frame:SetAlpha(1) end
        dimmed[frame] = nil
    end
end
M.Wake = wake

-- Fades every fully visible element down in a few steps.
local function rest()
    if resting then return end
    resting = true
    fade = fade + 1
    local mine, target = fade, cfg().alpha
    each(function(frame)
        -- A frame faded by range carries a secret alpha (hidden from addons): left alone.
        local a = frame:IsShown() and frame:GetAlpha()
        if a and ns.IsPlain(a) and a > 0.99 then dimmed[frame] = 1 end
    end)
    local function step(i)
        if fade ~= mine then return end
        local alpha = 1 - (1 - target) * i / STEPS
        for frame, was in pairs(dimmed) do
            local a = frame:GetAlpha()
            if ns.IsPlain(a) and math.abs(a - was) < 0.01 then
                frame:SetAlpha(alpha)
                dimmed[frame] = alpha
            else
                dimmed[frame] = nil
            end
        end
        if i < STEPS then C_Timer.After(STEP_TIME, function() step(i + 1) end) end
    end
    step(1)
end

local function tick()
    if busy() then
        lastAwake = GetTime()
        if resting then wake() end
    elseif GetTime() - lastAwake >= cfg().delay then
        rest()
    end
end
M.Tick = tick
function M.Resting() return resting end

function M:Apply()
    ns.Events:UnregisterAll(M)
    if ticker then
        ns.Scheduler:Cancel(ticker)
        ticker = nil
    end
    wake()
    M.inCombat = InCombatLockdown() and true or false
    if not cfg().enabled then return end
    lastAwake = GetTime()
    -- PLAYER_REGEN_DISABLED comes just before combat starts: everything is back in time.
    ns.Events:Register("PLAYER_REGEN_DISABLED", M, function()
        M.inCombat = true
        wake()
    end)
    ns.Events:Register("PLAYER_REGEN_ENABLED", M, function()
        M.inCombat = false
        lastAwake = GetTime()
    end)
    ns.Events:Register("PLAYER_TARGET_CHANGED", M, tick)
    ticker = ns.Scheduler:Every(0.25, tick, M)
end

ns.Events:Register("PLAYER_LOGIN", M, function() M:Apply() end)
