local _, ns = ...

-- Visibility of the bars BoroUI arranges (Modules/ActionBars/ActionBars.lua): opacity in and out
-- of combat, fading until the pointer is over the bar, the common plate behind a bar, and the
-- Edit Mode boxes of Blizzard's bars.
-- Hookless (02.12.2026; before: HookScript OnEnter/OnLeave on every button and hooksecurefunc on
-- the selection boxes). The pointer is asked from BoroUI's own holder a few times a second, only
-- while a bar fades or carries a plate (ns.Scheduler; no OnUpdate of its own). Alpha is not
-- protected, so it follows in combat too; nothing is shown, hidden or anchored on a protected
-- frame here. The plate is a texture set on BoroUI's holder: a child frame in one of Blizzard's
-- bars would be measured by the bar's own layout (ResizeLayoutFrame reads every shown child).
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = ns.Skin.IsWidget

local V = {}
ns.ActionBarVisibility = V

local PAD = 5        -- the plate reaches this far around the buttons
local INTERVAL = 0.1
local plates = {}    -- bar index -> plate on the holder
local shownAlpha = {}  -- bar index -> alpha last given to its buttons
local task
local inCombat = false  -- from the regen events: InCombatLockdown is still false when combat starts

local function module() return ns.ActionBarsModule end

-- The opacity a bar has right now.
local function target(o, hover)
    if o.fade and not hover then return 0 end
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

local function step(i, force)
    local M = module()
    local holder = M.holders[i]
    if not holder then return end
    local o = M.BarConfig(i)
    if not o.enabled then
        if plates[i] then plates[i]:SetShown(false) end
        return
    end
    local hover = o.fade and holder:IsMouseOver(PAD, -PAD, -PAD, PAD)
    local a = target(o, hover)
    if force or shownAlpha[i] ~= a then
        shownAlpha[i] = a
        for _, b in ipairs(M.Buttons(M.BARS[i])) do b:SetAlpha(a) end
        holder:SetAlpha(a)  -- the plate fades with its buttons
    end
    if o.plate or plates[i] then
        -- Blizzard hides a bar itself (switched off in Edit Mode, no stance forms, a vehicle): the
        -- plate follows. IsVisible is the widget's own; the bar's IsShown is an Edit Mode override.
        local bar = rawget(_G, M.BARS[i].frame)
        local on = o.plate and isWidget(bar) and bar:IsVisible() and true or false
        plateOf(i, holder):SetShown(on)
    end
end

local function tick()
    local M = module()
    if not (M and M:IsActive()) then return end
    for i = 1, #M.BARS do step(i) end
end

-- The poll runs only while some bar needs it.
local function wanted()
    local M = module()
    for i = 1, #M.BARS do
        local o = M.BarConfig(i)
        if o.enabled and (o.fade or o.plate) then return true end
    end
    return false
end

local function refresh(i)
    local M = module()
    if i then step(i, true) else for n = 1, #M.BARS do step(n, true) end end
end

-- A bar's settings changed, or it was laid out (i = nil: all bars).
function V.Apply(i)
    local M = module()
    if not (M and M:IsActive()) then return end
    refresh(i)
    local want = wanted()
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

-- Blizzard's bars stay (they are the buttons' parents), but their Edit Mode boxes would stand
-- empty where the buttons used to be (wish 30.11.2026). The box is the bar's Selection frame:
-- invisible and without mouse while BoroUI arranges that bar. Edit Mode only shows and hides the
-- box (EditModeSystemSelectionBaseMixin:ShowHighlighted and ShowSelected set no alpha and no
-- mouse), so setting both once is enough; it is set again when Edit Mode opens, for bars whose
-- setting changed. The end caps of bar 1 are Edit Mode systems of their own.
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

function V.Start()
    inCombat = InCombatLockdown() and true or false
    ns.Events:Register("PLAYER_REGEN_DISABLED", V, function() inCombat = true refresh() end)
    ns.Events:Register("PLAYER_REGEN_ENABLED", V, function() inCombat = false refresh() end)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        -- One frame later: Edit Mode shows its boxes while it opens.
        EventRegistry:RegisterCallback("EditMode.Enter", function() C_Timer.After(0, V.QuietBoxes) end, V)
    end
end
