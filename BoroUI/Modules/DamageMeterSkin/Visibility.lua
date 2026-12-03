local _, ns = ...

-- Visibility of the damage meter and a head that shows on mouse over (wish 30.11.2026).
-- Blizzard's own meter settings (bar height, spacing, numbers, spec icon, Edit Mode visibility)
-- are Edit Mode settings: Borometer does not write them, since Blizzard's meter code would then
-- run on addon values and fail on secret numbers in combat. What Borometer controls here is
-- alpha only:
--   * the whole meter on Borometer's holder (Holder_meter; our frame, no taint): always, only in
--     combat, only in a group or an instance, or dimmed out of combat; the mouse over it shows it
--     fully;
--   * the head of each window (type, session, settings, minimise): always or on mouse over.
-- A light poll (0.25 s) runs only while one of these is not "always".
local M = ns:NewModule("MeterVisibility")
ns.MeterVisibility = M

local poll

local function cfg() return ns.Config:Get("meter") end

local function holder()
    return _G.BorometerHolder_meter or DamageMeter
end

local HEAD_KEYS = { "DamageMeterTypeDropdown", "SessionDropdown", "SessionTimer", "SettingsDropdown", "MinimizeButton" }

local function headAlpha(win, a)
    for _, k in ipairs(HEAD_KEYS) do
        local f = win[k]
        if ns.Skin.IsWidget(f) and f.SetAlpha then f:SetAlpha(a) end
    end
    local regs = ns.DamageMeterSkin and ns.DamageMeterSkin.WindowRegions and ns.DamageMeterSkin.WindowRegions(win)
    if regs then
        if regs.headFill then regs.headFill:SetAlpha(a) end
        if regs.hair then regs.hair:SetAlpha(a) end
    end
end

-- What the poll set last: the head's alpha per window and the regions it reached (a window
-- skinned again gets new regions and is written again).
local WINDOWS = { "DamageMeterSessionWindow1", "DamageMeterSessionWindow2", "DamageMeterSessionWindow3" }
local headSet = setmetatable({}, { __mode = "k" })
local headFor = setmetatable({}, { __mode = "k" })

local function step(force)
    local o = cfg()
    local h = holder()
    if not ns.Skin.IsWidget(h) then return end
    -- The frame's own IsMouseOver: the global MouseIsOver is gone in 12.x (tested 01.12.2026).
    local over = h:IsMouseOver(6, -6, -6, 6)
    local combat = InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player"))
    local alpha = 1
    local mode = o.visibility or "always"
    if mode == "combat" and not combat then alpha = 0
    elseif mode == "group" then
        local inGroup = IsInGroup and IsInGroup()
        local inInstance = IsInInstance and select(1, IsInInstance())
        if not inGroup and not inInstance then alpha = 0 end
    elseif mode == "fade" and not combat then alpha = o.fadeAlpha or 0.35 end
    if over and alpha < 1 then alpha = 1 end
    h:SetAlpha(alpha)
    local head = (o.headMode == "hover" and not over) and 0 or 1
    for i = 1, 3 do
        local win = _G[WINDOWS[i]]
        if ns.Skin.IsWidget(win) then
            local regs = ns.DamageMeterSkin and ns.DamageMeterSkin.WindowRegions
                and ns.DamageMeterSkin.WindowRegions(win) or false
            if force == true or headSet[win] ~= head or headFor[win] ~= regs then
                headSet[win], headFor[win] = head, regs
                headAlpha(win, head)
            end
        end
    end
end
M.Step = function() step(true) end

function M:Apply()
    local o = cfg()
    local need = (o.visibility or "always") ~= "always" or o.headMode == "hover"
    if need and not poll then
        poll = ns.Scheduler:Every(0.25, function() step() end, M)
    elseif not need and poll then
        ns.Scheduler:Cancel(poll)
        poll = nil
    end
    step(true)
end

function M:OnEnable()
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function() M:Apply() end)
end
