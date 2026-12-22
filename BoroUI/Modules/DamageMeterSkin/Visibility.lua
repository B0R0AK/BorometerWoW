local _, ns = ...

-- Visibility of the meter and its heads, by alpha only (Blizzard's settings are not written). A
-- 0.25 s poll runs only while needed.
local M = ns:NewModule("MeterVisibility")
ns.MeterVisibility = M

local poll

local function cfg() return ns.Config:Get("meter") end

-- BoroUI's holder only while it carries the meter, else Blizzard's own frame.
local function holder()
    return ns.Holder:IsHeld("meter") and _G.BorometerHolder_meter or DamageMeter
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
        if regs.headPlate and regs.headPlate.SetAlpha then regs.headPlate:SetAlpha(a) end
        if regs.hair then regs.hair:SetAlpha(a) end
    end
end

-- What the poll set last, per window.
local WINDOWS = { "DamageMeterSessionWindow1", "DamageMeterSessionWindow2", "DamageMeterSessionWindow3" }
local headSet = setmetatable({}, { __mode = "k" })
local headFor = setmetatable({}, { __mode = "k" })

local function step(force)
    local o = cfg()
    local h = holder()
    if not ns.Skin.IsWidget(h) then return end
    -- The frame's own IsMouseOver; the global MouseIsOver is gone in 12.x.
    local over = h:IsMouseOver(6, -6, -6, 6)
    -- Windows 2 and 3 stand free of the first: the pointer over any of them counts.
    for i = 2, 3 do
        local win = _G[WINDOWS[i]]
        if not over and ns.Skin.IsWidget(win) and win:IsShown() and win:IsMouseOver(6, -6, -6, 6) then over = true end
    end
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
