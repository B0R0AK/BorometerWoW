local _, ns = ...

-- Visibility of the bars BoroUI arranges. Alpha is not protected, so it follows in combat too.
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = ns.Skin.IsWidget

local V = {}
ns.ActionBarVisibility = V

local PAD = 5        -- the plate reaches this far around the buttons
local INTERVAL = 0.1
local FADE_STEP = 0.03
local plates = {}    -- bar index -> plate on the holder
local shownAlpha = {}  -- bar index -> alpha its buttons have now
local goal = {}      -- bar index -> alpha its buttons fade to
local over = {}      -- bar index -> the pointer is over it (bars shown under the pointer only)
local polled = {}    -- indices of the bars the poll looks at
local task, fader
local inCombat = false  -- from the regen events: InCombatLockdown is still false when combat starts
local hasTarget, grid = false, false  -- a target exists; a spell hangs on the pointer

local function module() return ns.ActionBarsModule end

-- When a bar shows: "always", "combat", "hover" (under the pointer) or "target".
V.MODES = { { "always", "Immer" }, { "combat", "Im Kampf" }, { "hover", "Maus darüber" }, { "target", "Mit Ziel" } }
local function modeOf(o) return o.show or (o.fade and "hover") or "always" end
V.Mode = modeOf
function V.SetMode(o, mode) o.show, o.fade = mode, mode == "hover" end

-- Is the pointer over the bar or over a bar coupled with it (either way round)?
local function hovered(i, o)
    if over[i] or (o.with and over[o.with]) then return true end
    local M = module()
    for _, j in ipairs(polled) do
        if over[j] and M.BarConfig(j).with == i then return true end
    end
    return false
end

-- The opacity a bar has right now. hover: the pointer is over it.
local function target(o, hover)
    local mode = modeOf(o)
    local on = mode == "always" or (mode == "hover" and hover) or (mode == "combat" and inCombat)
        or (mode == "target" and (hasTarget or inCombat)) or (grid and o.gridShow ~= false)
    if not on then return 0 end
    local a = o.alpha
    if not inCombat and type(o.alphaOOC) == "number" then a = o.alphaOOC end
    return type(a) == "number" and a or 1
end
V.Target = target

local function plateOf(i, holder)
    local p = plates[i]
    if not p then
        p = Theme:Plate(holder, { radius = R.popover, grad = Theme.grad.bar, ring = C.hairStrong, lit = true, inset = -PAD })
        plates[i] = p
    end
    return p
end

local function paint(i, a)
    local M = module()
    shownAlpha[i] = a
    for _, b in ipairs(M.Buttons(M.BARS[i])) do b:SetAlpha(a) end
    M.holders[i]:SetAlpha(a)  -- the plate fades with its buttons
end

-- Moves the bars a step towards their opacity; stops when all are there.
local function fadeStep()
    local M = module()
    local busy = false
    for i = 1, #M.BARS do
        local a, g = shownAlpha[i], goal[i]
        if a and g and a ~= g then
            local time = tonumber(M.BarConfig(i).fadeTime) or 0.2
            local d = time > 0 and FADE_STEP / time or 1
            a = a < g and math.min(g, a + d) or math.max(g, a - d)
            paint(i, a)
            if a ~= g then busy = true end
        end
    end
    if not busy and fader then
        ns.Scheduler:Cancel(fader)
        fader = nil
    end
end

-- force: at once (a setting changed, a layout); else the bar fades over its time.
local function step(i, force)
    local M = module()
    local holder = M.holders[i]
    if not holder then return end
    local o = M.BarConfig(i)
    if not o.enabled then
        if plates[i] then plates[i]:SetShown(false) end
        -- A bar faded out by a rule comes back when BoroUI lets go of it.
        if goal[i] and goal[i] < 1 then paint(i, 1) end
        goal[i] = nil
        return
    end
    local a = target(o, hovered(i, o))
    goal[i] = a
    if force or shownAlpha[i] == nil or (tonumber(o.fadeTime) or 0.2) <= 0 then
        if force or shownAlpha[i] ~= a then paint(i, a) end
    elseif shownAlpha[i] ~= a and not fader then
        fader = ns.Scheduler:Every(FADE_STEP, fadeStep, V)
    end
    if o.plate or plates[i] then
        -- Blizzard hides a bar itself: the plate follows.
        local bar = rawget(_G, M.BARS[i].frame)
        local on = o.plate and isWidget(bar) and bar:IsVisible() and true or false
        plateOf(i, holder):SetShown(on)
    end
end

-- The poll: only the bars that wait for the pointer or carry a plate.
local function tick()
    local M = module()
    if not (M and M:IsActive()) then return end
    for _, i in ipairs(polled) do
        local o = M.BarConfig(i)
        over[i] = modeOf(o) == "hover" and M.holders[i]:IsMouseOver(PAD, -PAD, -PAD, PAD) or false
    end
    for _, i in ipairs(polled) do step(i) end
end

-- Lists the bars the poll needs: shown under the pointer, coupled to such a bar, or with a plate.
local function collect()
    local M = module()
    for k in pairs(polled) do polled[k] = nil end
    local need = {}
    for i = 1, #M.BARS do
        local o = M.BarConfig(i)
        if o.enabled then
            if modeOf(o) == "hover" then
                need[i] = true
                if o.with then need[o.with] = true end
            elseif o.plate then
                need[i] = true
            end
        end
    end
    for i = 1, #M.BARS do
        if need[i] and M.holders[i] then polled[#polled + 1] = i else over[i] = nil end
    end
    return #polled > 0
end

local function refresh(i, force)
    local M = module()
    if i then step(i, force) else for n = 1, #M.BARS do step(n, force) end end
end

-- A bar's settings changed, or it was laid out (i = nil: all bars).
function V.Apply(i)
    local M = module()
    if not (M and M:IsActive()) then return end
    local want = collect()
    refresh(i, true)
    if want and not task then
        task = ns.Scheduler:Every(INTERVAL, tick, V)
    elseif not want and task then
        ns.Scheduler:Cancel(task)
        task = nil
    end
    V.QuietBoxes()
end
function V.Polling() return task ~= nil end  -- tests
function V.Plate(i) return plates[i] end

-- Blizzard's bars stay, but their Edit Mode boxes would stand empty where the buttons used to be.
local function quietBox(owner, on)
    local sel = isWidget(owner) and owner.Selection
    if not isWidget(sel) or (type(sel.IsForbidden) == "function" and sel:IsForbidden()) then return end
    sel:SetAlpha(on and 0 or 1)
    if type(sel.EnableMouse) == "function" then sel:EnableMouse(not on) end
end
local function quietBoxes()
    local M = module()
    for i, bar in ipairs(M.BARS) do quietBox(rawget(_G, bar.frame), M.BarConfig(i).enabled) end
    local main = rawget(_G, "MainActionBar")
    local caps = isWidget(main) and main.EndCaps
    if isWidget(caps) then
        for _, key in ipairs({ "LeftEndCap", "RightEndCap" }) do quietBox(caps[key], M.BarConfig(1).enabled) end
    end
end
function V.QuietBoxes()
    local M = module()
    if not (M and M:IsActive()) then return end
    ns.Combat:Defer(quietBoxes)
end

local function targetNow()
    local e = UnitExists and UnitExists("target")
    hasTarget = ns.IsPlain(e) and e and true or false
end

function V.Start()
    inCombat = InCombatLockdown() and true or false
    targetNow()
    ns.Events:Register("PLAYER_REGEN_DISABLED", V, function() inCombat = true refresh() end)
    ns.Events:Register("PLAYER_REGEN_ENABLED", V, function() inCombat = false refresh() end)
    ns.Events:Register("PLAYER_TARGET_CHANGED", V, function() targetNow() refresh() end)
    -- A spell on the pointer: bars that are hidden show, so it can be dropped on them.
    ns.Events:Register("ACTIONBAR_SHOWGRID", V, function() grid = true refresh() end)
    ns.Events:Register("ACTIONBAR_HIDEGRID", V, function() grid = false refresh() end)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        -- One frame later: Edit Mode shows its boxes while it opens.
        EventRegistry:RegisterCallback("EditMode.Enter", function() C_Timer.After(0, V.QuietBoxes) end, V)
    end
end
